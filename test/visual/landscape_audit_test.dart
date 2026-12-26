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
import 'package:khatma_pro/features/adhkar/adhkar_sources_screen.dart';
import 'package:khatma_pro/features/adhkar/adhkar_service.dart';
import 'package:khatma_pro/features/adhkar/wird_reminders_screen.dart';
import 'package:khatma_pro/features/analytics/analytics_screen.dart';
import 'package:khatma_pro/features/home/home_screen.dart';
import 'package:khatma_pro/features/home/quick_log_sheet.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/features/reading/digital/mushaf_index_sheet.dart';
import 'package:khatma_pro/features/reading/digital/quran_repository.dart';
import 'package:khatma_pro/features/reading/manual/manual_log_screen.dart';
import 'package:khatma_pro/features/settings/settings_screen.dart';
import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/day_boundary.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// جولة على باقي الشاشات في الوضع الأفقي: الرئيسية، الإعدادات، تسجيل
/// القراءة، تنبيهات الورد، المصادر، فهرس المصحف، وشيت التسجيل السريع.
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
    final dir = Directory('/tmp/land_audit')..createSync(recursive: true);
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
          home: child,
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
    final log = <String, dynamic>{};
    for (var back = 6; back >= 0; back--) {
      final k = _key(now.subtract(Duration(days: back)));
      final prayed = <int>[1, 2, 3];
      if (back > 2) prayed.add(0);
      if (back == 0) prayed.add(4);
      prayed.sort();
      log[k] = prayed;
    }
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

    await QuranRepository.instance.ensureLoaded();

    SharedPreferences.setMockInitialValues(<String, Object>{
      'prayer_lat': 30.0444,
      'prayer_lng': 31.2357,
      'prayer_log': jsonEncode(log),
      'prayer_rawatib': jsonEncode({today: [0, 1, 2]}),
      'adhkar_counts': jsonEncode(<String, int>{
        '$today|hisn/h-023/1': 23,
        for (var i = 1; i <= 8; i++) '$today|hisn/h-025/$i': 3,
      }),
      'daily_logs': jsonEncode({
        for (final e in logs.entries) e.key: e.value.toJson(),
      }),
      'habits_list': jsonEncode([
        {'id': 'charity', 'name': 'صدقة'},
        {'id': 'kinship', 'name': 'صلة رحم'},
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
  });

  setUp(() => AppColors.palette = AppPalette.dark);

  Future<void> pump(WidgetTester tester, GlobalKey key, Widget child) async {
    tester.view.physicalSize = const Size(2556, 1179);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(child, key));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('land home', (tester) async {
    final key = GlobalKey();
    await pump(
        tester,
        key,
        Scaffold(
            backgroundColor: AppColors.bg,
            body: HomeScreen(onOpenSettings: () {})));
    await _shot(tester, key, 'land_home');
    expect(tester.takeException(), isNull);
  });

  testWidgets('land settings', (tester) async {
    final key = GlobalKey();
    await pump(
        tester,
        key,
        Scaffold(backgroundColor: AppColors.bg, body: const SettingsScreen()));
    await _shot(tester, key, 'land_settings');
    expect(tester.takeException(), isNull);
  });

  testWidgets('land manual log', (tester) async {
    final key = GlobalKey();
    await pump(tester, key, const ManualLogScreen());
    await _shot(tester, key, 'land_manual_log');
    expect(tester.takeException(), isNull);
  });

  testWidgets('land wird reminders', (tester) async {
    final key = GlobalKey();
    await pump(tester, key, const WirdRemindersScreen());
    await _shot(tester, key, 'land_wird_reminders');
    expect(tester.takeException(), isNull);
  });

  testWidgets('land sources', (tester) async {
    final key = GlobalKey();
    await pump(tester, key, const AdhkarSourcesScreen());
    await _shot(tester, key, 'land_sources');
    expect(tester.takeException(), isNull);
  });

  testWidgets('land index sheet', (tester) async {
    final key = GlobalKey();
    await pump(
        tester,
        key,
        Scaffold(
          backgroundColor: AppColors.bg,
          body: MushafIndexSheet(
              repo: QuranRepository.instance, currentPage: 342),
        ));
    await _shot(tester, key, 'land_index_sheet');
    expect(tester.takeException(), isNull);
  });

  testWidgets('land quick log sheet', (tester) async {
    final key = GlobalKey();
    await pump(
        tester,
        key,
        Builder(
          builder: (ctx) => Scaffold(
            backgroundColor: AppColors.bg,
            body: Center(
              child: TextButton(
                onPressed: () => showQuickLogSheet(ctx, state),
                child: const Text('فتح'),
              ),
            ),
          ),
        ));
    await tester.tap(find.text('فتح'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await _shot(tester, key, 'land_quick_log');
    expect(tester.takeException(), isNull);
  });

  testWidgets('land worship full', (tester) async {
    final key = GlobalKey();
    // شاشة أعلى شوية (تابلت بالعرض) عشان كارت الصلوات والرواتب يبانوا
    // في نفس الصورة مع عمود اليوم — من غير تمرير.
    tester.view.physicalSize = const Size(2048, 1536);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(
        Scaffold(backgroundColor: AppColors.bg, body: const AnalyticsScreen()),
        key));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _shot(tester, key, 'land_worship_prayers');
    expect(tester.takeException(), isNull);
  });
}
