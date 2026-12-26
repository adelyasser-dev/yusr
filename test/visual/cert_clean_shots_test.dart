import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/analytics/certificate_screen.dart';
import 'package:khatma_pro/features/analytics/khatma_certificate.dart';
import 'package:khatma_pro/features/home/home_screen.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

late AppState state;

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(f.readAsBytesSync().buffer)));
  await loader.load();
}

Future<void> _shot(WidgetTester t, GlobalKey key, String name, double ratio) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
  await t.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: ratio);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory('/tmp/certclean').createSync(recursive: true);
    File('/tmp/certclean/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    // ignore: avoid_print
    print('SHOT $name ${img.width}x${img.height}');
  });
}

final _khatma = Khatma(
  id: 'k1',
  startedAt: DateTime(2026, 3, 1),
  finishedAt: DateTime(2026, 4, 10),
  pagesRead: 604,
  intention: 'صدقة جارية لوالدي رحمه الله',
);

Widget _app(Widget home, GlobalKey key, {required bool dark}) => RepaintBoundary(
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
          home: home,
        ),
      ),
    );

void main() {
  setUpAll(() async {
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('ArefRuqaa', 'assets/fonts/ArefRuqaa-Regular.ttf');
    await _font('ArefRuqaa', 'assets/fonts/ArefRuqaa-Bold.ttf');
    await _font('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    state = AppState();
    await state.init();
    final now = DateTime.now();
    await state.updateSettings(state.settings.copyWith(
      planStart: DateTime(now.year, now.month, now.day),
      planDays: 60,
      planName: 'الخطة',
    ));
  });

  testWidgets('cert card light 4x', (t) async {
    t.view.physicalSize = const Size(1440, 2036);
    t.view.devicePixelRatio = 4.0;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(_app(
        Scaffold(
          backgroundColor: const Color(0xFFEFE7D8),
          body: Center(
            child: KhatmaCertificate(
              name: 'أحمد عبد الرحمن',
              startedAt: _khatma.startedAt,
              finishedAt: _khatma.finishedAt,
              pages: _khatma.pagesRead,
            ),
          ),
        ),
        key,
        dark: false));
    await _shot(t, key, 'cert_card_light', 4.0);
  });

  testWidgets('cert card dark 4x', (t) async {
    t.view.physicalSize = const Size(1440, 2036);
    t.view.devicePixelRatio = 4.0;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(_app(
        Scaffold(
          backgroundColor: const Color(0xFF0E1A14),
          body: Center(
            child: KhatmaCertificate(
              name: 'أحمد عبد الرحمن',
              startedAt: _khatma.startedAt,
              finishedAt: _khatma.finishedAt,
              pages: _khatma.pagesRead,
            ),
          ),
        ),
        key,
        dark: true));
    await _shot(t, key, 'cert_card_dark', 4.0);
  });

  testWidgets('cert screen 4x (real export path)', (t) async {
    t.view.physicalSize = const Size(1179, 2556);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(_app(CertificateScreen(khatma: _khatma), key, dark: false));
    await _shot(t, key, 'cert_screen_light', 3.0);
  });

  testWidgets('home light', (t) async {
    t.view.physicalSize = const Size(1179, 2556);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(_app(
        Scaffold(body: HomeScreen(onOpenSettings: () {})), key, dark: false));
    await _shot(t, key, 'home_light', 3.0);
  });

  testWidgets('home scrolled countdown', (t) async {
    t.view.physicalSize = const Size(1179, 2556);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(_app(
        Scaffold(body: HomeScreen(onOpenSettings: () {})), key, dark: false));
    await t.pump();
    await t.drag(find.byType(Scrollable).first, const Offset(0, -560));
    await _shot(t, key, 'home_countdown', 3.0);
  });

  testWidgets('home scrolled challenges', (t) async {
    t.view.physicalSize = const Size(1179, 2556);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(_app(
        Scaffold(body: HomeScreen(onOpenSettings: () {})), key, dark: false));
    await t.pump();
    await t.drag(find.byType(Scrollable).first, const Offset(0, -1050));
    await _shot(t, key, 'home_challenges', 3.0);
  });

  testWidgets('home before start', (t) async {
    final n = DateTime.now().add(const Duration(days: 2));
    await t.runAsync(() => state.updateSettings(state.settings.copyWith(
          planStart: DateTime(n.year, n.month, n.day),
          planDays: 60,
          planName: 'الخطة',
        )));
    t.view.physicalSize = const Size(1179, 2556);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(_app(
        Scaffold(body: HomeScreen(onOpenSettings: () {})), key, dark: false));
    await t.pump();
    await t.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await _shot(t, key, 'home_before_start', 3.0);
  });
}
