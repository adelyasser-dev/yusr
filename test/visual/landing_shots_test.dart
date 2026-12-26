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
import 'package:khatma_pro/features/analytics/analytics_screen.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/features/reading/digital/mushaf_screen.dart';
import 'package:khatma_pro/features/reading/digital/quran_repository.dart';
import 'package:khatma_pro/main.dart';
import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

import 'support/prayer_widget_design.dart';
import 'support/tracker_design.dart';
import 'support/wird_design.dart';

/// رندرات صفحة الهبوط من الشجرة الحالية (١.٧.٢١)، وضع فاتح.
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

late AppState state;

Future<void> _shot(WidgetTester tester, GlobalKey key, String name,
    {double pixelRatio = 2.0}) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: pixelRatio);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('/tmp/landing_shots')..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    // ignore: avoid_print
    print('SHOT ${dir.path}/$name.png ${img.width}x${img.height}');
  });
}

Widget _app(Widget child, GlobalKey key) => RepaintBoundary(
      key: key,
      child: ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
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

void main() {
  setUpAll(() async {
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
    await _font('ArefRuqaa', 'assets/fonts/ArefRuqaa-Regular.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    await QuranRepository.instance.ensureLoaded();

    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    AppColors.palette = AppPalette.light;

    final now = DateTime.now();
    final logs = <String, DailyLog>{};
    var day = 1;
    for (var back = 5; back >= 0; back--) {
      final d = DateTime(now.year, now.month, now.day - back);
      final key = '${d.year}-${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}';
      logs[key] = DailyLog.empty(key, day).addSession(ReadingSession(
        id: 'seed-$key',
        dateKey: key,
        ramadanDay: day,
        pagesRead: 20,
        prayer: 'isha',
        mode: 'manual',
        durationSecs: 900,
        createdAt: d,
      ));
      day++;
    }
    await StorageService.saveAllLogs(logs);
    await StorageService.saveKhatmas([
      Khatma(
          id: 'k0',
          startedAt: DateTime(now.year, now.month, now.day - 5),
          pagesRead: 120,
          intention: 'صدقة جارية لوالدي رحمه الله'),
    ]);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('streak_count', 6);

    state = AppState();
    await state.init();
    await state.updateSettings(state.settings.copyWith(
      themeMode: 'light',
      planDays: 30,
      planStart: DateTime(now.year, now.month, now.day - 5),
    ));
    state.setCurrentPage(342);
  });

  testWidgets('home light', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: ChangeNotifierProvider<AppState>.value(
        value: state,
        child: const KhatmaProApp(),
      ),
    ));
    await _shot(tester, key, 'landing_home_light');
    expect(tester.takeException(), isNull);
  });

  testWidgets('analytics light', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(_app(const Scaffold(body: AnalyticsScreen()), key));
    await _shot(tester, key, 'landing_analytics_light');
    expect(tester.takeException(), isNull);
  });

  testWidgets('mushaf with the index capsule', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(_app(
        const Scaffold(body: MushafScreen(startPage: 342)), key));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    await _shot(tester, key, 'landing_mushaf_light');
    expect(tester.takeException(), isNull);
  });

  testWidgets('five widgets light and dark', (tester) async {
    Widget label(String t, Color c) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(t,
              style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: c)),
        );

    Widget column({required bool dark}) => Container(
          width: 344,
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
          color: dark ? const Color(0xFF0B120E) : const Color(0xFFF7F1E3),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              label(dark ? 'داكن' : 'فاتح',
                  dark ? const Color(0xFFB9CFC1) : const Color(0xFF1F2A1E)),
              SizedBox(
                  width: 344,
                  height: 160,
                  child: PrayerWidgetDesign(dark: dark)),
              const SizedBox(height: 14),
              SizedBox(
                  width: 344,
                  height: 76,
                  child: PrayerWidgetDesign(dark: dark, compact: true)),
              const SizedBox(height: 14),
              SizedBox(
                  width: 344,
                  height: 160,
                  child: TrackerDesign(
                      kind: TrackerKind.prayers, dark: dark, done: 2)),
              const SizedBox(height: 14),
              SizedBox(
                  width: 344,
                  height: 460,
                  child: WirdDesign(dark: dark)),
            ],
          ),
        );

    tester.view.physicalSize = const Size(760, 960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(),
          child: Container(
            color: const Color(0xFF101010),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                column(dark: true),
                const SizedBox(width: 8),
                column(dark: false),
              ],
            ),
          ),
        ),
      ),
    ));
    await _shot(tester, key, 'landing_widgets', pixelRatio: 2.0);
    expect(tester.takeException(), isNull);
  });
}
