import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/adhkar/adhkar_models.dart';
import 'package:khatma_pro/features/adhkar/adhkar_screen.dart';
import 'package:khatma_pro/features/adhkar/adhkar_service.dart';
import 'package:khatma_pro/features/adhkar/adhkar_wird_screen.dart';
import 'package:khatma_pro/features/analytics/analytics_screen.dart';
import 'package:khatma_pro/features/home/home_screen.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/features/reading/digital/mushaf_screen.dart';
import 'package:khatma_pro/features/reading/digital/quran_repository.dart';
import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/day_boundary.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// رندرات البوست: شاشات التطبيق زي ما هي، بعرض ١٠٨٠ بكسل.
///
/// صورة للبوست العام مش للاختبار: مفيش بانر ديبج، ولا شريط حالة، ولا أي
/// بيانات شخصية — حالة عادية لتطبيق شغّال.
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

Future<void> _shot(WidgetTester tester, GlobalKey key, String name,
    {double pixelRatio = 2.75}) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    // ٣٩٣ × ٢٫٧٥ = ١٠٨٠ بكسل بالعرض.
    final img = await b.toImage(pixelRatio: pixelRatio);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('/tmp/post_shots')..createSync(recursive: true);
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
    await _font(
        'IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');

    final now = DateTime.now();
    final today = DayBoundary.keyFor(now);
    // حالة عادية: خطة ٣٠ يوم، قرأ ٦ أيام ورا بعض، وسجّل ٣ صلوات النهاردة.
    final log = <String, dynamic>{today: <int>[0, 1, 2, 3, 4]};
    final adhkar = <String, int>{
      '$today|hisn/h-023/1': 12,
      for (var i = 1; i <= 3; i++) '$today|hisn/h-025/$i': 1,
      for (var i = 1; i <= 6; i++) '$today|hisn/h-001/$i': 1,
    };
    final logs = <String, DailyLog>{};
    var day = 1;
    for (var back = 5; back >= 0; back--) {
      final d = now.subtract(Duration(days: back));
      final k = _key(d);
      logs[k] = DailyLog.empty(k, day).addSession(ReadingSession(
        id: 'seed-$k',
        dateKey: k,
        ramadanDay: day,
        pagesRead: 21,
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
    await QuranRepository.instance.ensureLoaded();
    await StorageService.init();
    DayBoundary.debugReset();
    DayBoundary.setLocation(30.0444, 31.2357);
    await AdhkarService.load();

    state = AppState();
    await state.init();
    await state.updateSettings(state.settings.copyWith(
      firstRamadanDay: now.subtract(const Duration(days: 5)),
      planStart: DateTime(now.year, now.month, now.day)
          .subtract(const Duration(days: 5)),
      planDays: 30,
      planName: 'ختمة الشهر',
    ));
    await state.toggleHabit('charity');
  });

  setUp(() => AppColors.palette = AppPalette.dark);

  Future<void> pump(WidgetTester tester, GlobalKey key, Widget child) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(child, key));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('post home', (tester) async {
    final key = GlobalKey();
    await pump(tester, key, HomeScreen(onOpenSettings: () {}));
    await _shot(tester, key, 'post_home');
    expect(tester.takeException(), isNull);
  });

  testWidgets('post mushaf', (tester) async {
    final key = GlobalKey();
    // شاشة أعرض شوية (٤١٢ نقطة زي بيكسل ٧) عشان شريط تحت ياخد راحته.
    tester.view.physicalSize = const Size(1236, 2745);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    // علامة على الصفحة عشان خانتها في الشريط تبان مليانة مش فاضية.
    await tester.runAsync(() async {
      await state.addBookmark(342, '');
    });
    await tester.pumpWidget(
        _wrap(const MushafScreen(startPage: 342), key));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    // بنقلّب صفحتين بالزمن الحقيقي بتاع العدّ (ثانيتين على الصفحة) عشان
    // عدّاد الجلسة تحت يبقى رقم حقيقي مش «٠ صفحة» في صورة للبوست.
    for (var i = 0; i < 2; i++) {
      await tester.drag(find.byType(PageView), const Offset(320, 0));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 2400));
    }
    await _shot(tester, key, 'post_mushaf', pixelRatio: 2.62);
    expect(tester.takeException(), isNull);
  });

  testWidgets('post adhkar', (tester) async {
    final key = GlobalKey();
    final c = AdhkarService.collections.firstWhere((x) => x.verbatim);
    final g = c.groups.firstWhere((x) => x.number == 25);
    await pump(tester, key, AdhkarItemsScreen(collection: c, group: g));
    await _shot(tester, key, 'post_adhkar');
    expect(tester.takeException(), isNull);
  });

  testWidgets('post wird', (tester) async {
    final key = GlobalKey();
    await pump(tester, key, const AdhkarWirdScreen());
    await _shot(tester, key, 'post_wird');
    expect(tester.takeException(), isNull);
  });

  testWidgets('post worship', (tester) async {
    final key = GlobalKey();
    await pump(tester, key, const AnalyticsScreen());
    final prayers = find.text('الصلوات الخمس').last;
    await tester.scrollUntilVisible(prayers, 200,
        scrollable: find.byType(Scrollable).first);
    // شريط «شارك عبادتك» ثابت فوق، فبنرجّع الشاشة شوية عشان عنوان الكارت
    // مايبقاش تحته.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 200));
    await tester.pump(const Duration(milliseconds: 300));
    await _shot(tester, key, 'post_worship');
    expect(tester.takeException(), isNull);
  });
}
