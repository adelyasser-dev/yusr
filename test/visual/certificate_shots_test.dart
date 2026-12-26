import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/analytics/certificate_screen.dart';
import 'package:khatma_pro/features/analytics/khatma_certificate.dart';
import 'package:khatma_pro/features/home/home_screen.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// شهادة الختمة: الشهادة لوحدها ٤x، وشاشتها فاتح وغامق.
///   flutter test test/visual/certificate_shots_test.dart
///   الصور في /tmp/cert/

Future<void> _font(String family, String path, {FontWeight? weight}) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

Future<void> _shot(WidgetTester tester, GlobalKey key, String name,
    {double ratio = 3.0}) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: ratio);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('/tmp/cert')..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

final _khatma = Khatma(
  id: 'k1',
  startedAt: DateTime(2026, 3, 1),
  finishedAt: DateTime(2026, 4, 10),
  pagesRead: 604,
  intention: 'صدقة جارية لوالدي رحمه الله',
);

Widget _wrap(Widget child, GlobalKey key, {required bool dark}) =>
    RepaintBoundary(
      key: key,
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
          child: child,
        ),
      ),
    );

void main() {
  setUpAll(() async {
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font(
        'IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('ArefRuqaa', 'assets/fonts/ArefRuqaa-Regular.ttf');
    await _font('ArefRuqaa', 'assets/fonts/ArefRuqaa-Bold.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  testWidgets('certificate + screen', (tester) async {
    // ── الشهادة لوحدها، ٤x = ١٤٤٠×٢٠٣٦
    AppColors.palette = AppPalette.light;
    final cardKey = GlobalKey();
    tester.view.physicalSize = const Size(1440, 2036);
    tester.view.devicePixelRatio = 4.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(
      Center(
        child: RepaintBoundary(
          key: cardKey,
          child: KhatmaCertificate(
            name: 'محمد أحمد عبد الرحمن',
            startedAt: _khatma.startedAt,
            finishedAt: _khatma.finishedAt,
            pages: 604,
          ),
        ),
      ),
      GlobalKey(),
      dark: false,
    ));
    await _shot(tester, cardKey, 'certificate', ratio: 4.0);

    // ── الشهادة بالنيّة مفعّلة، وطالبة
    final cardKey2 = GlobalKey();
    await tester.pumpWidget(_wrap(
      Center(
        child: RepaintBoundary(
          key: cardKey2,
          child: KhatmaCertificate(
            name: 'فيروز محمد',
            startedAt: _khatma.startedAt,
            finishedAt: _khatma.finishedAt,
            pages: 604,
            showIntention: true,
            intention: _khatma.intention,
          ),
        ),
      ),
      GlobalKey(),
      dark: false,
    ));
    await _shot(tester, cardKey2, 'certificate_intention', ratio: 4.0);

    // ── الشاشة كاملة، فاتح وغامق
    for (final dark in [false, true]) {
      AppColors.palette = dark ? AppPalette.dark : AppPalette.light;
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3.0;
      tester.view.padding = const FakeViewPadding(top: 72, bottom: 72);
      tester.view.viewPadding = const FakeViewPadding(top: 72, bottom: 72);
      final key = GlobalKey();
      await tester.pumpWidget(_wrap(
        CertificateScreen(khatma: _khatma),
        key,
        dark: dark,
      ));
      await tester.pump();
      await tester.enterText(
          find.byType(TextField).first, 'محمد أحمد عبد الرحمن');
      await tester.pump(const Duration(milliseconds: 300));
      await _shot(tester, key, dark ? 'cert_screen_dark' : 'cert_screen_light');
    }
  });

  testWidgets('home with a finished khatma (certificate entry)',
      (tester) async {
    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await StorageService.init();
    });
    final now = DateTime.now();
    final logs = <String, DailyLog>{};
    var day = 1;
    for (var back = 3; back >= 0; back--) {
      final d = now.subtract(Duration(days: back));
      final key = '${d.year}-${d.month.toString().padLeft(2, '0')}'
          '-${d.day.toString().padLeft(2, '0')}';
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
    await tester.runAsync(() async {
      await StorageService.saveAllLogs(logs);
      await StorageService.saveKhatmas([
        Khatma(
          id: 'k-old',
          startedAt: now.subtract(const Duration(days: 60)),
          finishedAt: now.subtract(const Duration(days: 30)),
          pagesRead: 604,
          intention: 'صدقة جارية لوالدي رحمه الله',
        ),
        Khatma(
          id: 'k-now',
          startedAt: now.subtract(const Duration(days: 4)),
          pagesRead: 72,
        ),
      ]);
    });
    final state = AppState();
    await tester.runAsync(() async {
      await state.init();
      await state.updateSettings(state.settings.copyWith(
          planStart: now.subtract(const Duration(days: 3)),
          planDays: 30,
          planName: 'ختمة الشهر'));
    });

    for (final dark in [false, true]) {
      AppColors.palette = dark ? AppPalette.dark : AppPalette.light;
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3.0;
      tester.view.padding = const FakeViewPadding(top: 72, bottom: 72);
      tester.view.viewPadding = const FakeViewPadding(top: 72, bottom: 72);
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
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
              child: Scaffold(body: HomeScreen(onOpenSettings: () {})),
            ),
          ),
        ),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      // ننزل لحد كارت الختمات
      await tester.drag(
          find.byType(SingleChildScrollView), const Offset(0, -900));
      await tester.pump(const Duration(milliseconds: 300));
      await _shot(
          tester, key, dark ? 'home_khatmas_dark' : 'home_khatmas_light');
    }
  });
}
