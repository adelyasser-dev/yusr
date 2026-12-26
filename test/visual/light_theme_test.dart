import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/constants/app_constants.dart';
import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/analytics/analytics_screen.dart';
import 'package:khatma_pro/features/home/home_screen.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/features/reading/digital/mushaf_screen.dart';
import 'package:khatma_pro/features/reading/digital/quran_repository.dart';
import 'package:khatma_pro/features/settings/settings_screen.dart';
import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// صور للوضع الفاتح — تتعاين بالعين مش بالافتراض.
///   flutter test test/visual/light_theme_test.dart
///   الصور في /tmp/light_shots/

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

late AppState state;

Future<void> _shot(WidgetTester tester, GlobalKey key, String name) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2.0);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('/tmp/light_shots')..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

Widget _wrap(Widget child, GlobalKey key, {bool dark = false}) => RepaintBoundary(
      key: key,
      child: ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: child),
          ),
        ),
      ),
    );

void main() {
  setUpAll(() async {
    AppColors.palette = AppPalette.light;
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    QuranRepository.instance
        .loadFromText(File('assets/quran/mushaf.dat').readAsStringSync());

    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();

    final now = DateTime.now();
    final logs = <String, DailyLog>{};
    var day = 1;
    for (var back = 3; back >= 0; back--) {
      final d = now.subtract(Duration(days: back));
      final key =
          '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      logs[key] = DailyLog.empty(key, day).addSession(ReadingSession(
        id: 'seed-$key',
        dateKey: key,
        ramadanDay: day,
        pagesRead: 18,
        prayer: 'isha',
        mode: 'manual',
        durationSecs: 900,
        createdAt: d,
      ));
      day++;
    }
    await StorageService.saveAllLogs(logs);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('streak_count', 4);

    state = AppState();
    await state.init();
    state.setCurrentPage(342);
    await state.updateSettings(state.settings.copyWith(
        firstRamadanDay: now.subtract(const Duration(days: 3))));
  });

  Future<void> render(WidgetTester tester, Widget child, String name) async {
    AppColors.palette = AppPalette.light;
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(child, key));
    await _shot(tester, key, name);
    expect(tester.takeException(), isNull);
  }

  testWidgets('home', (t) => render(t, HomeScreen(onOpenSettings: () {}), 'light_home'));
  testWidgets('analytics', (t) => render(t, const AnalyticsScreen(), 'light_analytics'));
  testWidgets('settings', (t) => render(t, const SettingsScreen(), 'light_settings'));
  testWidgets('mushaf', (t) => render(t, const MushafScreen(startPage: 342), 'light_mushaf'));
  testWidgets('settings bottom', (tester) async {
    AppColors.palette = AppPalette.light;
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(const SettingsScreen(), key));
    await tester.pump();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -1400));
    await _shot(tester, key, 'light_settings_bottom');
    expect(tester.takeException(), isNull);
  });

  Future<void> about(WidgetTester tester, String name, bool dark) async {
    AppColors.palette = dark ? AppPalette.dark : AppPalette.light;
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(const SettingsScreen(), key, dark: dark));
    await tester.pump();
    await tester.scrollUntilVisible(find.text(AppConstants.dedication), 240,
        scrollable: find.byType(Scrollable).first);
    await tester.pump();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -120));
    await _shot(tester, key, name);
    expect(tester.takeException(), isNull);
  }

  testWidgets('about light', (t) => about(t, 'about_light', false));
  testWidgets('about dark', (t) => about(t, 'about_dark', true));
}
