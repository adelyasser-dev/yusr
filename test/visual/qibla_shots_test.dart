import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/qibla/qibla_screen.dart';

/// رندرات شاشة القبلة — بتتعاين بالعين قبل ما تتبعت.
///   flutter test test/visual/qibla_shots_test.dart

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

Future<void> _shot(WidgetTester tester, GlobalKey key, String name) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2.0);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('/tmp/qibla_shots')..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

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
        home: child,
      ),
    );

void main() {
  setUpAll(() async {
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<GlobalKey> pump(WidgetTester tester, Widget screen,
      {required bool dark}) async {
    AppColors.palette = dark ? AppPalette.dark : AppPalette.light;
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(screen, key, dark: dark));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    return key;
  }

  testWidgets('qibla compass light (Cairo, heading 200)', (tester) async {
    final key = await pump(
        tester,
        const QiblaScreen(
            debugLat: 30.0444, debugLng: 31.2357, debugHeading: 200),
        dark: false);
    await _shot(tester, key, 'qibla_light_200');
    expect(tester.takeException(), isNull);
  });

  testWidgets('qibla compass dark, near qibla', (tester) async {
    final key = await pump(
        tester,
        const QiblaScreen(
            debugLat: 30.0444, debugLng: 31.2357, debugHeading: 134),
        dark: true);
    await _shot(tester, key, 'qibla_dark_near');
    expect(tester.takeException(), isNull);
  });

  testWidgets('qibla without stored location', (tester) async {
    // debugHeading بيمنع تشغيل الحسّاس في الاختبار (مفيش بلجن هنا)، والشاشة
    // في الحالة دي بتعرض رسالة الموقع قبل ما توصل للبوصلة.
    final key = await pump(tester, const QiblaScreen(debugHeading: 0), dark: false);
    await tester.pump(const Duration(milliseconds: 400));
    await _shot(tester, key, 'qibla_no_location');
    expect(tester.takeException(), isNull);
  });
}
