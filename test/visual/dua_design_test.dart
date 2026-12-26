import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';

/// تصميم كارت «دعاء الختم» — يتعاين بالعين قبل أي كود في التطبيق.
///   flutter test test/visual/dua_design_test.dart
///
/// النص زي ما المستخدم كتبه بالحرف، بعلاماته، من غير أي تعديل.

const String _dua = 'إنَّ عندَ كُلِّ خَتمةٍ القرآنَ دعوةً مُستجابةً.';
const String _athar =
    'عن قَتادةَ: أنَّ أنسًا كان إذا ختَم القرآنَ جمَع أهلَه ودعا';

/// نفس الكلمات بالحرف، بس بفاصل سطر في مكان طبيعي: «القرآنَ» آخر السطر
/// الأول و«دعوةً مُستجابةً.» سطر لوحده. مفيش أي حرف اتغيّر أو اتشال.
const String _duaTwoLines = 'إنَّ عندَ كُلِّ خَتمةٍ القرآنَ\nدعوةً مُستجابةً.';
const String _atharTwoLines =
    'عن قَتادةَ: أنَّ أنسًا كان إذا ختَم القرآنَ\nجمَع أهلَه ودعا';

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

Future<void> _shot(WidgetTester tester, GlobalKey key, String name,
    {double ratio = 2.0}) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: ratio);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('/tmp/dua_shots')..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

Future<void> pump(WidgetTester tester, Widget child, GlobalKey key,
    {bool dark = false, double height = 900}) async {
  AppColors.palette = dark ? AppPalette.dark : AppPalette.light;
  tester.view.physicalSize = Size(393 * 3, height * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(RepaintBoundary(
    key: key,
    child: Directionality(
      textDirection: TextDirection.rtl,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: AppColors.bg,
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: child,
          ),
        ),
      ),
    ),
  ));
}

const _paper = Color(0xFFFFFCF4);
const _ink = Color(0xFF0D3D28);
const _gold = Color(0xFF9C7622);
const _muted = Color(0xFF6E6552);
const _edge = Color(0xFFE7DCC2);

Widget _diamond(double size, Color color) => Transform.rotate(
      angle: 0.785398,
      child: Container(width: size, height: size, color: color),
    );

Widget _rule(Color color) => Expanded(
      child: Container(height: 1, color: color.withOpacity(0.45)),
    );

/// أ: الدعاء كبير في النص، والأثر تحته بخط فاصل رفيع.
Widget cardA({bool paper = false}) => Container(
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
      decoration: BoxDecoration(
        color: paper ? _paper : AppColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: paper ? _edge : AppColors.divider, width: 1),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          _rule(paper ? _gold : AppColors.gold),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: _diamond(6, paper ? _gold : AppColors.gold),
          ),
          _rule(paper ? _gold : AppColors.gold),
        ]),
        const SizedBox(height: 18),
        Text(
          _duaTwoLines,
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: TextStyle(
            fontFamily: 'Amiri',
            fontSize: 26,
            height: 1.85,
            color: paper ? _ink : AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 14),
        Row(children: [
          _rule(paper ? _gold : AppColors.gold),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: _diamond(4, paper ? _gold : AppColors.gold),
          ),
          _rule(paper ? _gold : AppColors.gold),
        ]),
        const SizedBox(height: 12),
        Text(
          _atharTwoLines,
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: TextStyle(
            fontFamily: 'Amiri',
            fontSize: 16,
            height: 1.85,
            color: paper ? _muted : AppColors.textMuted,
          ),
        ),
      ]),
    );

/// ب: الدعاء في النص، والأثر في صندوق مغمور بلون الدهبي.
Widget cardB({bool paper = false}) => Container(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 18),
      decoration: BoxDecoration(
        color: paper ? _paper : AppColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: paper ? _edge : AppColors.divider, width: 1),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(
          _dua,
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: TextStyle(
            fontFamily: 'Amiri',
            fontSize: 25,
            height: 1.95,
            color: paper ? _ink : AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: _gold.withOpacity(paper ? 0.07 : 0.10),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _gold.withOpacity(0.30)),
          ),
          child: Text(
            _athar,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: 'Amiri',
              fontSize: 17,
              height: 1.9,
              color: paper ? _muted : AppColors.textMuted,
            ),
          ),
        ),
      ]),
    );

/// نسخة الصورة القابلة للمشاركة: ورق ٣٦٠×٥٠٩ زي الشهادة.
Widget shareCard() => Container(
      width: 360,
      height: 509,
      color: _paper,
      padding: const EdgeInsets.all(11),
      child: Container(
        decoration: BoxDecoration(
            border: Border.all(color: _gold.withOpacity(0.80), width: 1.8)),
        padding: const EdgeInsets.all(5),
        child: Container(
          decoration: BoxDecoration(
              border: Border.all(color: _gold.withOpacity(0.32), width: 0.9)),
          padding: const EdgeInsets.fromLTRB(20, 26, 20, 20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(children: [
                _rule(_gold),
                Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: _diamond(6, _gold)),
                _rule(_gold),
              ]),
              const SizedBox(height: 26),
              const Text(_duaTwoLines,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 26,
                      height: 1.95,
                      color: _ink)),
              const SizedBox(height: 22),
              Row(children: [
                _rule(_gold),
                Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: _diamond(4, _gold)),
                _rule(_gold),
              ]),
              const SizedBox(height: 18),
              const Text(_atharTwoLines,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 17,
                      height: 1.95,
                      color: _muted)),
            ],
          ),
        ),
      ),
    );

Widget _fontRow(String family, String label) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: AppTextStyles.bodyMuted),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.all(12),
          color: AppColors.card,
          child: Column(children: [
            Text(_dua,
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                    fontFamily: family,
                    fontSize: 24,
                    height: 1.9,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 8),
            Text(_athar,
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                    fontFamily: family,
                    fontSize: 17,
                    height: 1.9,
                    color: AppColors.textMuted)),
          ]),
        ),
        const SizedBox(height: 14),
      ],
    );

/// موك: لحظة الختمة في التطبيق — الكارت مكانه تحت ملخص الختمة، وتحته زر
/// المشاركة وزر الشهادة. ده تخيّل للشكل، مش صورة من التطبيق.
Widget momentMock({required bool dark}) => Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.nightlight_round, size: 44, color: AppColors.gold),
        const SizedBox(height: 10),
        Text('تقبَّل الله منا ومنكم',
            style: AppTextStyles.headline2, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text('٦٠٤ صفحة · ختمة واحدة',
            style: AppTextStyles.bodyMuted, textAlign: TextAlign.center),
        const SizedBox(height: 18),
        cardA(),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.gold,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.ios_share, size: 18, color: AppColors.bg),
            const SizedBox(width: 8),
            Text('شارك الدعاء',
                style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    color: AppColors.bg,
                    fontSize: 15,
                    fontWeight: FontWeight.bold)),
          ]),
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.gold.withOpacity(0.5)),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.workspace_premium_outlined,
                size: 18, color: AppColors.gold),
            const SizedBox(width: 8),
            Text('شهادة الختمة',
                style: TextStyle(
                    fontFamily: 'IBMPlexSansArabic',
                    color: AppColors.gold,
                    fontSize: 15)),
          ]),
        ),
      ]),
    );

void main() {
  setUpAll(() async {
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
    await _font('ArefRuqaa', 'assets/fonts/ArefRuqaa-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  testWidgets('fonts', (tester) async {
    final key = GlobalKey();
    await pump(
      tester,
      Column(children: [
        _fontRow('Amiri', 'Amiri Quran'),
        _fontRow('KFGQPC', 'KFGQPC Hafs'),
        _fontRow('ArefRuqaa', 'Aref Ruqaa'),
        _fontRow('IBMPlexSansArabic', 'IBM Plex Sans Arabic'),
      ]),
      key,
      height: 1400,
    );
    await _shot(tester, key, 'fonts');
    expect(tester.takeException(), isNull);
  });

  testWidgets('card a', (tester) async {
    final key = GlobalKey();
    await pump(tester, cardA(), key);
    await _shot(tester, key, 'card_a_light');
    AppColors.palette = AppPalette.dark;
    await pump(tester, cardA(), key, dark: true);
    await _shot(tester, key, 'card_a_dark');
    expect(tester.takeException(), isNull);
  });

  testWidgets('card b', (tester) async {
    final key = GlobalKey();
    await pump(tester, cardB(), key);
    await _shot(tester, key, 'card_b_light');
    AppColors.palette = AppPalette.dark;
    await pump(tester, cardB(), key, dark: true);
    await _shot(tester, key, 'card_b_dark');
    expect(tester.takeException(), isNull);
  });

  testWidgets('moment mock', (tester) async {
    final key = GlobalKey();
    await pump(tester, momentMock(dark: false), key, height: 780);
    await _shot(tester, key, 'moment_light');
    AppColors.palette = AppPalette.dark;
    await pump(tester, momentMock(dark: true), key, dark: true, height: 780);
    await _shot(tester, key, 'moment_dark');
    expect(tester.takeException(), isNull);
  });

  testWidgets('share card', (tester) async {
    final key = GlobalKey();
    await pump(tester, shareCard(), key, height: 560);
    await _shot(tester, key, 'share_card', ratio: 3.0);
    expect(tester.takeException(), isNull);
  });
}
