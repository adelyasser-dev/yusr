import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/reading/digital/mushaf_screen.dart';

/// قائمة الآية على ٣٦٠.
void _noop() {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const outDir = '/tmp/ayah_menu_shots';

  Future<void> font(String family, String path) async {
    final f = File(path);
    if (!f.existsSync()) return;
    final bytes = f.readAsBytesSync();
    final loader = FontLoader(family)
      ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }

  setUpAll(() async {
    await font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  testWidgets('قائمة الآية', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    AppColors.palette = AppPalette.light;

    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const <Locale>[Locale('ar')],
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: RepaintBoundary(
          key: key,
          child: Scaffold(
            backgroundColor: AppColors.bg,
            body: const Align(
              alignment: Alignment.bottomCenter,
              child: AyahMenuSheet(surahName: 'البقرة', ayah: 255),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('البقرة · آية ٢٥٥'), findsOneWidget);
    expect(find.text('شغّل الآية دي'), findsOneWidget);
    expect(find.text('شغّل من هنا'), findsOneWidget);
    expect(find.text('حدد نهاية'), findsOneWidget);
    expect(find.text('التفسير'), findsOneWidget);

    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3.0);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory(outDir)..createSync(recursive: true);
      File('${dir.path}/ayah-menu-360.png')
          .writeAsBytesSync(data!.buffer.asUint8List());
      img.dispose();
      // ignore: avoid_print
      print('SHOT ${dir.path}/ayah-menu-360.png');
    });
    // شارة «بيتقرا دلوقتي» — نفس الودجت اللي بتتعرض فوق الصفحة.
    final k2 = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const <Locale>[Locale('ar')],
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: RepaintBoundary(
          key: k2,
          child: Scaffold(
            backgroundColor: AppColors.bg,
            // PlayingPill جواها Positioned، فبتتحط في Stack على طول.
            body: const Stack(children: [
              PlayingPill(
                top: 40,
                label: 'البقرة · آية ٢٥٥',
                onStop: _noop,
              ),
            ]),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('البقرة · آية ٢٥٥'), findsOneWidget);
    await tester.runAsync(() async {
      final b2 = k2.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img2 = await b2.toImage(pixelRatio: 3.0);
      final d2 = await img2.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory(outDir)..createSync(recursive: true);
      File('${dir.path}/playing-pill-360.png')
          .writeAsBytesSync(d2!.buffer.asUint8List());
      img2.dispose();
      // ignore: avoid_print
      print('SHOT ${dir.path}/playing-pill-360.png');
    });

  });
}
