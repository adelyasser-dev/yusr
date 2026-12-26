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

/// رندر الشاشات الحقيقية للفهرس والبحث والتظليل — من غير أي ودجت تصميم.
void main() {
  const outDir = '/tmp/mushaf_shots';
  final key = GlobalKey();
  late AppState state;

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
      final image = await boundary.toImage(pixelRatio: 2.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory(outDir).createSync(recursive: true);
      File('$outDir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      image.dispose();
    });
    // ignore: avoid_print
    print('SHOT $outDir/$name.png');
  }

  Future<void> pumpMushaf(WidgetTester tester,
      {AppPalette palette = AppPalette.light, bool night = false}) async {
    tester.view.physicalSize = const Size(860, 1864);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    AppColors.palette = palette;
    if (state.nightMode != night) await tester.runAsync(state.toggleNightMode);
    // الحدود حوالين MaterialApp كله، مش حوالين الشاشة بس — الشيت بيتفتح
    // على الـNavigator الجذري، فلو الحدود جواه مش هيظهر في الصورة.
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: palette.isDark ? AppTheme.dark : AppTheme.light,
            locale: const Locale('ar'),
            // التطبيق بيبقى RTL بالـlocalizations؛ هنا بنفرضه عشان
            // الشيت اللي بيتفتح على الـNavigator الجذري يطلع صح.
            builder: (context, child) => Directionality(
              textDirection: TextDirection.rtl,
              child: child ?? const SizedBox.shrink(),
            ),
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: MushafScreen(startPage: 1),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  Future<void> openIndex(WidgetTester tester) async {
    // زرار الفهرس في الشريط العلوي
    final jump = find.text('صفحة ١ من ٦٠٤');
    expect(jump, findsOneWidget);
    await tester.tap(jump);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('الفهرس'), findsOneWidget);
  }

  testWidgets('m1 surah index light', (tester) async {
    await pumpMushaf(tester);
    await openIndex(tester);
    await shot(tester, 'm1_surah_light');
  });

  testWidgets('m2 juz index light', (tester) async {
    await pumpMushaf(tester);
    await openIndex(tester);
    await tester.tap(find.text('أجزاء'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await shot(tester, 'm2_juz_light');
  });

  testWidgets('m3 search results light', (tester) async {
    await pumpMushaf(tester);
    await openIndex(tester);
    await tester.enterText(find.byType(TextField).first, 'الصبر');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await shot(tester, 'm3_search_light');
  });

  testWidgets('m4 page with highlighted ayah light', (tester) async {
    await pumpMushaf(tester);
    await openIndex(tester);
    await tester.enterText(find.byType(TextField).first, 'الصبر');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.textContaining('البقرة ٤٥'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await shot(tester, 'm4_highlight_light');
  });

  testWidgets('m5 surah index dark', (tester) async {
    await pumpMushaf(tester, palette: AppPalette.dark, night: true);
    await openIndex(tester);
    await shot(tester, 'm5_surah_dark');
  });

  testWidgets('m6 search results dark', (tester) async {
    await pumpMushaf(tester, palette: AppPalette.dark, night: true);
    await openIndex(tester);
    await tester.enterText(find.byType(TextField).first, 'الصبر');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await shot(tester, 'm6_search_dark');
  });

  testWidgets('m7 page with highlighted ayah dark', (tester) async {
    await pumpMushaf(tester, palette: AppPalette.dark, night: true);
    await openIndex(tester);
    await tester.enterText(find.byType(TextField).first, 'الصبر');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.textContaining('البقرة ٤٥'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await shot(tester, 'm7_highlight_dark');
  });
}

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}
