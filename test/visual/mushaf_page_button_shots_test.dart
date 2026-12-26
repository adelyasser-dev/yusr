import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/features/reading/digital/mushaf_screen.dart';
import 'package:khatma_pro/features/reading/digital/quran_repository.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// رندر زرار الفهرس في الشريط العلوي: عادي، ليلي، ومضغوط.
void main() {
  const outDir = '/tmp/page_button_shots';
  final key = GlobalKey();
  late AppState state;
  var _ratio = 2.0;

  setUpAll(() async {
    await _font('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('ArefRuqaa', 'assets/fonts/ArefRuqaa-Regular.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    await QuranRepository.instance.ensureLoaded();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    state = AppState();
    await state.init();
  });

  Future<void> shot(WidgetTester tester, String name) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: _ratio);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory(outDir).createSync(recursive: true);
      File('$outDir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      image.dispose();
    });
    // ignore: avoid_print
    print('SHOT $outDir/$name.png');
  }

  Future<void> pumpMushaf(WidgetTester tester,
      {AppPalette palette = AppPalette.light,
      bool night = false,
      int page = 1,
      double ratio = 2.0}) async {
    tester.view.physicalSize = const Size(860, 1864);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    AppColors.palette = palette;
    if (state.nightMode != night) await tester.runAsync(state.toggleNightMode);
    _ratio = ratio;
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: palette.isDark ? AppTheme.dark : AppTheme.light,
            locale: const Locale('ar'),
            builder: (context, child) => Directionality(
              textDirection: TextDirection.rtl,
              child: child ?? const SizedBox.shrink(),
            ),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: MushafScreen(startPage: page),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  testWidgets('page button light', (tester) async {
    await pumpMushaf(tester);
    expect(find.text('صفحة ١ من ٦٠٤'), findsOneWidget);
    await shot(tester, 'b1_page_button_light');
  });

  testWidgets('page button dark', (tester) async {
    await pumpMushaf(tester, palette: AppPalette.dark, night: true);
    await shot(tester, 'b2_page_button_dark');
  });

  testWidgets('page button pressed', (tester) async {
    await pumpMushaf(tester);
    final target = find.text('صفحة ١ من ٦٠٤');
    final g = await tester.startGesture(tester.getCenter(target));
    await tester.pump(const Duration(milliseconds: 120));
    await shot(tester, 'b3_page_button_pressed');
    await g.up();
    await tester.pump();
  });

  testWidgets('site shot: page 2, light, 3x', (tester) async {
    await pumpMushaf(tester, page: 2, ratio: 3.0);
    await shot(tester, 'site_mushaf_page2_light_3x');
  });

  testWidgets('site shot: page 604, light, 3x', (tester) async {
    await pumpMushaf(tester, page: 604, ratio: 3.0);
    await shot(tester, 'site_mushaf_page604_light_3x');
  });

  testWidgets('site shot: page 100, light, 3x', (tester) async {
    await pumpMushaf(tester, page: 100, ratio: 3.0);
    await shot(tester, 'site_mushaf_page100_light_3x');
  });

  testWidgets('site shot: page 250, light, 3x', (tester) async {
    await pumpMushaf(tester, page: 250, ratio: 3.0);
    await shot(tester, 'site_mushaf_page250_light_3x');
  });

  testWidgets('site shot: page 342, light, 3x', (tester) async {
    await pumpMushaf(tester, page: 342, ratio: 3.0);
    await shot(tester, 'site_mushaf_page342_light_3x');
  });

  testWidgets('tapping the number still opens the index', (tester) async {
    await pumpMushaf(tester);
    await tester.tap(find.text('صفحة ١ من ٦٠٤'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('الفهرس'), findsOneWidget);
  });
}

Future<void> _font(String family, String path) async {
  final loader = FontLoader(family);
  final bytes = File(path).readAsBytesSync();
  loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}
