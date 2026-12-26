import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/adhkar/adhkar_screen.dart';
import 'package:khatma_pro/features/adhkar/adhkar_service.dart';
import 'package:khatma_pro/features/adhkar/adhkar_wird_screen.dart';
import 'package:khatma_pro/features/analytics/analytics_screen.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/features/reading/digital/mushaf_screen.dart';
import 'package:khatma_pro/features/reading/digital/quran_repository.dart';
import 'package:khatma_pro/main.dart';
import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/day_boundary.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// رندرات الوضع الأفقي: كل شاشة على ١١٧٩×٢٥٥٦ مقلوبة.
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

Future<void> _shot(WidgetTester tester, GlobalKey key, String name,
    {double pixelRatio = 2.0}) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: pixelRatio);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('/tmp/land_shots')..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    // ignore: avoid_print
    print('SHOT ${dir.path}/$name.png ${img.width}x${img.height}');
  });
}

late AppState state;

Widget _wrap(Widget child, GlobalKey key) => RepaintBoundary(
      key: key,
      child: ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.dark,
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, c) => Directionality(
            textDirection: TextDirection.rtl,
            child: c ?? const SizedBox.shrink(),
          ),
          home: Scaffold(backgroundColor: AppColors.bg, body: child),
        ),
      ),
    );

String _key(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

void main() {
  setUpAll(() async {
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');

    final now = DateTime.now();
    final today = DayBoundary.keyFor(now);
    final log = <String, dynamic>{};
    for (var back = 6; back >= 0; back--) {
      final k = _key(now.subtract(Duration(days: back)));
      final prayed = <int>[1, 2, 3];
      if (back > 2) prayed.add(0);
      if (back == 0) prayed.add(4);
      prayed.sort();
      log[k] = prayed;
    }
    final adhkar = <String, int>{
      '$today|hisn/h-023/1': 23,
      '${DayBoundary.keyFor(now.subtract(const Duration(days: 1)))}|hisn/h-023/1':
          21,
      for (final v in ['@am', '@pm'])
        for (var i = 1; i <= 24; i++) '$today|hisn/h-027/$i$v': 1,
      for (var i = 1; i <= 4; i++) '$today|hisn/h-001/$i': 1,
      for (var i = 1; i <= 13; i++) '$today|hisn/h-028/$i': 1,
      for (var i = 1; i <= 8; i++) '$today|hisn/h-025/$i': 3,
    };
    final logs = <String, DailyLog>{};
    var day = 1;
    for (var back = 6; back >= 0; back--) {
      final d = now.subtract(Duration(days: back));
      final k = _key(d);
      logs[k] = DailyLog.empty(k, day).addSession(ReadingSession(
        id: 'seed-$k',
        dateKey: k,
        ramadanDay: day,
        pagesRead: 14,
        prayer: 'isha',
        mode: 'manual',
        durationSecs: 900,
        createdAt: d,
      ));
      day++;
    }

    SharedPreferences.setMockInitialValues(<String, Object>{
      'prayer_lat': 30.0444,
      'prayer_lng': 31.2357,
      'prayer_log': jsonEncode(log),
      'prayer_rawatib': jsonEncode({today: [0, 1, 2]}),
      'adhkar_counts': jsonEncode(adhkar),
      'daily_logs': jsonEncode({
        for (final e in logs.entries) e.key: e.value.toJson(),
      }),
      'habits_list': jsonEncode([
        {'id': 'charity', 'name': 'صدقة'},
        {'id': 'kinship', 'name': 'صلة رحم'},
        {'id': 'reading', 'name': 'قراءة خارج الختمة'},
      ]),
    });
    // المصحف بيقرا نصه من الـ bundle بشكل async — لازم قبل أي شوت.
    await QuranRepository.instance.ensureLoaded();

    await StorageService.init();
    DayBoundary.debugReset();
    DayBoundary.setLocation(30.0444, 31.2357);
    await AdhkarService.load();

    state = AppState();
    await state.init();
    state.setCurrentPage(342);
    await state.updateSettings(state.settings.copyWith(
      firstRamadanDay: now.subtract(const Duration(days: 6)),
      planStart: DateTime(now.year, now.month, now.day),
      planDays: 60,
      planName: 'الخطة',
    ));
    await state.toggleHabit('charity');
  });

  setUp(() => AppColors.palette = AppPalette.dark);

  Future<void> pump(WidgetTester tester, GlobalKey key, Widget child,
      {Size size = const Size(2556, 1179),
      double dpr = 3.0,
      double textScale = 1.0}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = dpr;
    if (textScale != 1.0) {
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    }
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(child, key));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('landscape adhkar reading', (tester) async {
    final key = GlobalKey();
    final c = AdhkarService.collections.firstWhere((x) => x.verbatim);
    final g = c.groups.firstWhere((x) => x.number == 27);
    await pump(
        tester,
        key,
        AdhkarItemsScreen(
            collection: c,
            group: g,
            variants: const ['am', 'pm'],
            initialVariant: 'am'));
    await _shot(tester, key, 'land_adhkar_reading');
    expect(tester.takeException(), isNull);
  });

  testWidgets('landscape wird', (tester) async {
    final key = GlobalKey();
    await pump(tester, key, const AdhkarWirdScreen());
    await _shot(tester, key, 'land_wird');
    // الورد كله — الستة اللي عليهم تنبيه والستة اللي بيتعدّوا — لازم يبان
    // في الشاشة من غير تمرير. الرقم ده هو اللي بنقوله، فبيتأكد هنا.
    final pos =
        tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    expect(pos.maxScrollExtent, 0.0);
    expect(find.text('الاستغفار والتوبة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // شريط تنقّل تحت في العرض الأفقي: الورد بيسكرول شوية، بس مفيش حاجة
  // بتتقص — والسطر اللي تحت بيفضل فوق الشريط.
  testWidgets('landscape wird with a nav strip', (tester) async {
    final key = GlobalKey();
    tester.view.padding = const FakeViewPadding(bottom: 72);
    await pump(tester, key, const AdhkarWirdScreen());
    final pos =
        tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    expect(pos.maxScrollExtent, greaterThan(0));
    pos.jumpTo(pos.maxScrollExtent);
    await tester.pump();
    expect(tester.getRect(find.textContaining('واجبة').first).bottom,
        lessThanOrEqualTo(393.0 - 24.0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('portrait wird', (tester) async {
    final key = GlobalKey();
    await pump(tester, key, const AdhkarWirdScreen(),
        size: const Size(1179, 2556));
    await _shot(tester, key, 'port_wird');
    // بالطول السطور بتبقى مريحة، فالورد بيتمرر — وده المقصود.
    final pos =
        tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    expect(pos.maxScrollExtent, greaterThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('landscape worship tab', (tester) async {
    final key = GlobalKey();
    await pump(tester, key, const AnalyticsScreen());
    await _shot(tester, key, 'land_worship');
    expect(tester.takeException(), isNull);
  });

  testWidgets('landscape adhkar root', (tester) async {
    final key = GlobalKey();
    await pump(tester, key, const AdhkarScreen());
    await _shot(tester, key, 'land_adhkar_root');
    expect(tester.takeException(), isNull);
  });

  testWidgets('landscape mushaf', (tester) async {
    final key = GlobalKey();
    await pump(tester, key, const MushafScreen(startPage: 342));
    await _shot(tester, key, 'land_mushaf');
    expect(tester.takeException(), isNull);
  });

  testWidgets('portrait regression', (tester) async {
    final key = GlobalKey();
    final c = AdhkarService.collections.firstWhere((x) => x.verbatim);
    final g = c.groups.firstWhere((x) => x.number == 27);
    await pump(
        tester,
        key,
        AdhkarItemsScreen(
            collection: c,
            group: g,
            variants: const ['am', 'pm'],
            initialVariant: 'am'),
        size: const Size(1179, 2556));
    await _shot(tester, key, 'port_adhkar_reading');
    expect(tester.takeException(), isNull);
  });

  testWidgets('landscape mushaf phone', (tester) async {
    final key = GlobalKey();
    await pump(tester, key, const MushafScreen(startPage: 342));
    await _shot(tester, key, 'land_mushaf_phone');
    expect(tester.takeException(), isNull);
  });

  testWidgets('tablet spread', (tester) async {
    final key = GlobalKey();
    await pump(tester, key, const MushafScreen(startPage: 342),
        size: const Size(2048, 1536), dpr: 2.0);
    await _shot(tester, key, 'tab_mushaf_spread');
    expect(tester.takeException(), isNull);
  });

  testWidgets('landscape wird big text', (tester) async {
    final key = GlobalKey();
    await pump(tester, key, const AdhkarWirdScreen(), textScale: 1.3);
    await _shot(tester, key, 'land_wird_bigtext');
    expect(tester.takeException(), isNull);
  });

  testWidgets('landscape worship big text', (tester) async {
    final key = GlobalKey();
    await pump(tester, key, const AnalyticsScreen(), textScale: 1.3);
    await _shot(tester, key, 'land_worship_bigtext');
    expect(tester.takeException(), isNull);
  });

  // الترتيب الأفقي: في الورد المجموعتين جانب بعض، والأولى على اليمين.
  testWidgets('wird two columns', (tester) async {
    final key = GlobalKey();
    await pump(tester, key, const AdhkarWirdScreen());
    final a = tester.getTopLeft(find.text('بالمنبّه'));
    final b = tester.getTopLeft(find.text('بيتعدّ من غير تنبيه'));
    expect(a.dy, b.dy);
    expect(a.dx, greaterThan(b.dx));
    expect(tester.takeException(), isNull);
  });

  testWidgets('wird one column in portrait', (tester) async {
    final key = GlobalKey();
    await pump(tester, key, const AdhkarWirdScreen(),
        size: const Size(1179, 2556));
    final a = tester.getTopLeft(find.text('بالمنبّه'));
    final b = tester.getTopLeft(find.text('بيتعدّ من غير تنبيه'));
    expect(b.dy, greaterThan(a.dy));
    expect(tester.takeException(), isNull);
  });

  testWidgets('landscape bar', (tester) async {
    final key = GlobalKey();
    tester.view.physicalSize = const Size(2556, 420);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        theme: AppTheme.dark,
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, c) => Directionality(
          textDirection: TextDirection.rtl,
          child: c ?? const SizedBox.shrink(),
        ),
        home: Scaffold(
          backgroundColor: AppColors.bg,
          body: const SizedBox.expand(),
          bottomNavigationBar: AppBottomNav(currentIndex: 1, onTap: (_) {}),
        ),
      ),
    ));
    await _shot(tester, key, 'land_bar', pixelRatio: 3.0);
    expect(tester.takeException(), isNull);
  });
}
