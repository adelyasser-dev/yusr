import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/utils/arabic_numbers.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/features/reading/digital/mushaf_screen.dart';
import 'package:khatma_pro/features/reading/digital/quran_repository.dart';
import 'package:khatma_pro/features/tafsir/tafsir_service.dart';
import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/day_boundary.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// هارنس اختبارات الضغطة المطوّلة على الآية: شاشة المصحف الحقيقية،
/// بخطوط التطبيق وأصوله الحقيقية.
class TafsirHarness {
  late AppState state;
  static const int page = 42;

  static Future<void> loadFonts() async {
    Future<void> one(String family, String path) async {
      final f = File(path);
      if (!f.existsSync()) return;
      final bytes = f.readAsBytesSync();
      final loader = FontLoader(family)
        ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
      await loader.load();
    }

    await one('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await one('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await one(
        'IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await one('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
    await QuranRepository.instance.ensureLoaded();
  }

  /// أول تشغيل: مفيش تحميل للتفسير ولا للخطوط.
  Future<void> reset() async {
    TafsirService.debugReset();
    SharedPreferences.setMockInitialValues(<String, Object>{
      'app_settings': jsonEncode(AppSettings().toJson()),
    });
    await StorageService.init();
    DayBoundary.debugReset();
    DayBoundary.setLocation(30.0444, 31.2357);
    state = AppState();
    await state.init();
  }

  /// مقاس تليفون حقيقي افتراضيًا: ١٠٨٠×٢٤٠٠ بكثافة ٣ = ٣٦٠×٨٠٠ منطقي.
  Future<void> pumpMushaf(WidgetTester tester,
      {Size logical = const Size(360, 800), double dpr = 3.0}) async {
    tester.view.physicalSize = logical * dpr;
    tester.view.devicePixelRatio = dpr;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(home: const MushafScreen(startPage: page)),
    ));
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 40));
    }
  }

  Future<void> settleSheet(WidgetTester tester) async {
    for (var i = 0; i < 25; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 40));
    }
  }

  /// مكان نص آية معيّنة على الشاشة، محسوب من صندوق النص نفسه.
  Offset centerOfVerse(WidgetTester tester, int verseIndex) {
    final paragraph = tester.renderObject<RenderParagraph>(find
        .descendant(
            of: find.byType(MushafPageText), matching: find.byType(RichText))
        .first);
    final verses = QuranRepository.instance.page(page).verses;
    var start = 0;
    for (var i = 0; i < verseIndex; i++) {
      start +=
          verses[i].text.length + 1 + arabicNumber(verses[i].ayah).length + 2;
    }
    final v = verses[verseIndex];
    final boxes = paragraph.getBoxesForSelection(TextSelection(
        baseOffset: start, extentOffset: start + v.text.length));
    expect(boxes, isNotEmpty, reason: 'الآية لازم تكون لها صناديق نص');
    return paragraph.localToGlobal(boxes.first.toRect().center);
  }

  Future<void> dispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 6));
  }
}
