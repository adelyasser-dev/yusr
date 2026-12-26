import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/features/reading/digital/mushaf_screen.dart';
import 'package:khatma_pro/features/reading/digital/quran_repository.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// اختبار بصري: بيرسم صفحات من المصحف كصور PNG عشان تتعاين بالعين
/// (شكل الحروف العثمانية، التشكيل، علامات الآيات، التخطيط).
///
///   flutter test test/visual/mushaf_render_test.dart
///   الصور بتطلع في /tmp/mushaf_shots/
Future<void> _loadFont(String family, String path) async {
  final bytes = File(path).readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void main() {
  setUpAll(() async {
    QuranRepository.instance.loadFromText(
      File('assets/quran/mushaf.dat').readAsStringSync(),
    );
    await _loadFont('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _loadFont('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
    await _loadFont('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _loadFont('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _loadFont('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
  });

  Future<void> shoot(WidgetTester tester, int page,
      {bool night = false, String? name}) async {
    final state = AppState();
    await state.init();
    if (night) await state.toggleNightMode();

    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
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
            home: MushafScreen(startPage: page),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory('/tmp/mushaf_shots')..createSync(recursive: true);
      final file = File(
          '${dir.path}/${name ?? 'page_$page${night ? '_night' : ''}'}.png');
      file.writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      print('SHOT ${file.path} ${image.width}x${image.height}');
    });

    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }

  testWidgets('صفحة ١', (t) => shoot(t, 1, name: 'page_001'));
  testWidgets('صفحة ٢ (زحمة)', (t) => shoot(t, 2, name: 'page_002'));
  testWidgets('صفحة ٢٩٣ (الكهف)', (t) => shoot(t, 293, name: 'page_293'));
  testWidgets('صفحة ٦٠٤', (t) => shoot(t, 604, name: 'page_604'));
  testWidgets('صفحة ٦٠٤ ليل', (t) => shoot(t, 604, night: true, name: 'page_604_night'));
}
