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
import 'package:khatma_pro/features/analytics/analytics_screen.dart';
import 'package:khatma_pro/features/adhkar/adhkar_service.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/main.dart';
import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/day_boundary.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// رندرات تبويب «عبادتك»: النهاردة، وآخر ٧ أيام، وكارت الصلاة بالتنبيه،
/// والرواتب، والعادات، والورد، والصلاة على النبي — وشريط التبويبات بالاسم
/// الجديد.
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
  await tester.pump(const Duration(milliseconds: 300));
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: pixelRatio);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('/tmp/worship_shots')..createSync(recursive: true);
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

    // صلوات سبع أيام: الفجر غايب يومين ورا بعض (عشان التنبيه)، والباقي
    // متسجل، وفيه قضاء واحد.
    final log = <String, dynamic>{};
    final qada = <String, dynamic>{};
    for (var back = 6; back >= 0; back--) {
      final k = _key(now.subtract(Duration(days: back)));
      // الفجر من غير تسجيل من تلات أيام: النهاردة (وقته لسه مفتوح، فمش
      // غياب)، وامبارح، واللي قبله — عشان التنبيه يبان في الرندر.
      final prayed = <int>[1, 2, 3];
      if (back > 2) prayed.add(0);
      if (back == 0) prayed.add(4);
      prayed.sort();
      log[k] = prayed;
    }
    qada[_key(now.subtract(const Duration(days: 4)))] = [4];

    final rawatib = <String, dynamic>{
      for (var back = 0; back < 5; back++)
        _key(now.subtract(Duration(days: back))): back == 0 ? [0, 1, 2] : [0, 1],
    };

    final adhkar = <String, int>{
      '${DayBoundary.keyFor(now)}|hisn/h-023/1': 23,
      '${DayBoundary.keyFor(now.subtract(const Duration(days: 1)))}|hisn/h-023/1':
          21,
      '${DayBoundary.keyFor(now.subtract(const Duration(days: 2)))}|hisn/h-023/1':
          9,
      // الورد: الفصول اللي في النسخة التجريبية بس (١، ٢٧، ٢٨) —
      // فبيطلع أربع بنود خلصت من اتناشر.
      // أذكار الصباح والمساء (فصل ٢٧) كاملة، والنوم والاستيقاظ.
      for (final v in ['@am', '@pm'])
        for (var i = 1; i <= 24; i++)
          '${DayBoundary.keyFor(now)}|hisn/h-027/$i$v': 99,
      for (var i = 1; i <= 4; i++)
        '${DayBoundary.keyFor(now)}|hisn/h-001/$i': 1,
      for (var i = 1; i <= 13; i++)
        '${DayBoundary.keyFor(now)}|hisn/h-028/$i': 1,
    };

    final logs = <String, DailyLog>{};
    const prayers = ['fajr', 'duhr', 'asr', 'maghrib', 'isha'];
    var day = 1;
    for (var back = 6; back >= 0; back--) {
      final d = now.subtract(Duration(days: back));
      final k = _key(d);
      logs[k] = DailyLog.empty(k, day).addSession(ReadingSession(
        id: 'seed-$k',
        dateKey: k,
        ramadanDay: day,
        pagesRead: back.isEven ? 14 : 0,
        prayer: prayers[back % prayers.length],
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
      'prayer_qada': jsonEncode(qada),
      'prayer_rawatib': jsonEncode(rawatib),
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
    // ignore: avoid_print
    print('SEED today=$today');
  });

  setUp(() => AppColors.palette = AppPalette.dark);

  Future<void> pumpTab(WidgetTester tester, GlobalKey key,
      {double height = 2556}) async {
    tester.view.physicalSize = Size(1179, height);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(const AnalyticsScreen(), key));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('worship top', (tester) async {
    final key = GlobalKey();
    await pumpTab(tester, key);
    await _shot(tester, key, 'worship_top');
    expect(tester.takeException(), isNull);
  });

  testWidgets('worship full', (tester) async {
    final key = GlobalKey();
    await pumpTab(tester, key, height: 7200);
    await _shot(tester, key, 'worship_full', pixelRatio: 1.0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('worship scrolled to quran and habits', (tester) async {
    final key = GlobalKey();
    await pumpTab(tester, key);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -700));
    await tester.pump(const Duration(milliseconds: 300));
    await _shot(tester, key, 'worship_quran_habits');
    expect(tester.takeException(), isNull);
  });

  testWidgets('worship scrolled to wird', (tester) async {
    final key = GlobalKey();
    await pumpTab(tester, key);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -1500));
    await tester.pump(const Duration(milliseconds: 300));
    await _shot(tester, key, 'worship_wird_salawat');
    expect(tester.takeException(), isNull);
  });

  testWidgets('worship scrolled to prayers', (tester) async {
    final key = GlobalKey();
    // شاشة أطول شوية عشان كارت الصلاة وكارت الرواتب يبانوا كاملين.
    await pumpTab(tester, key, height: 3300);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -9000));
    await tester.pump(const Duration(milliseconds: 300));
    await _shot(tester, key, 'worship_prayers');
    expect(tester.takeException(), isNull);
  });

  testWidgets('worship scrolled to prayers top', (tester) async {
    final key = GlobalKey();
    await pumpTab(tester, key, height: 3300);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -1500));
    await tester.pump(const Duration(milliseconds: 300));
    await _shot(tester, key, 'worship_prayers_top');
    expect(tester.takeException(), isNull);
  });

  testWidgets('bar with new label', (tester) async {
    final key = GlobalKey();
    tester.view.physicalSize = const Size(1179, 420);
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
          bottomNavigationBar:
              AppBottomNav(currentIndex: 2, onTap: (_) {}),
        ),
      ),
    ));
    await _shot(tester, key, 'bar_abadatk', pixelRatio: 3.0);
    expect(tester.takeException(), isNull);
  });
}
