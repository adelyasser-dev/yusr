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
import 'package:khatma_pro/features/reading/digital/mushaf_screen.dart'
    show MushafPageText, MushafPaper;
import 'package:khatma_pro/features/reading/digital/quran_repository.dart';

/// صفحة المصحف في وضع الحفظ: الكلمات مستورة (شريط رفيع)، اللي اتقال صح
/// بيتكشف، والغلط بيبان أحمر، والكلمة اللي بتتقرا دلوقتي عليها إطار دهبي.
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

Future<void> _shot(WidgetTester tester, GlobalKey key, String name,
    {double pixelRatio = 2.6}) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: pixelRatio);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('/tmp/tasmee_shots')..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    // ignore: avoid_print
    print('SHOT ${dir.path}/$name.png ${img.width}x${img.height}');
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
    await _font(
        'IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    await QuranRepository.instance.ensureLoaded();
  });

  setUp(() => AppColors.palette = AppPalette.dark);

  testWidgets('رندر صفحة المصحف في وضع الحفظ', (tester) async {
    final page = QuranRepository.instance.page(1);
    // حالة تمثيلية: أول ٤ كلمات صح، واحدة غلط، والباقي لسه.
    const correct = <String>{'1:1:0', '1:1:1', '1:1:2', '1:1:3', '1:2:0'};
    const wrong = <String>{'1:2:1'};
    const current = '1:2:2';

    TextStyle? styleFor(String verseKey, int i) {
      final k = '$verseKey:$i';
      if (correct.contains(k)) {
        return TextStyle(color: MushafPaper.ink);
      }
      if (wrong.contains(k)) return TextStyle(color: AppColors.danger);
      if (k == current) {
        return TextStyle(
          color: Colors.transparent,
          decoration: TextDecoration.underline,
          decorationColor: AppColors.gold,
          decorationThickness: 2.5,
        );
      }
      return TextStyle(
        color: Colors.transparent,
        decoration: TextDecoration.underline,
        decorationColor: AppColors.textMuted.withValues(alpha: 0.45),
        decorationThickness: 2,
      );
    }

    final key = GlobalKey();
    tester.view.physicalSize = const Size(393, 640) * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, c) => Directionality(
          textDirection: TextDirection.rtl,
          child: c ?? const SizedBox.shrink(),
        ),
        home: Scaffold(
          backgroundColor: AppColors.bg,
          body: Padding(
            padding: const EdgeInsets.all(12),
            child: Container(
              decoration: BoxDecoration(
                color: MushafPaper.paper,
                borderRadius: BorderRadius.circular(14),
              ),
              padding: const EdgeInsets.all(6),
              child: MushafPageText(
                page: page,
                ink: MushafPaper.ink,
                wordStyle: styleFor,
              ),
            ),
          ),
        ),
      ),
    ));
    await _shot(tester, key, 'tasmee_hifz_page');
  });
}
