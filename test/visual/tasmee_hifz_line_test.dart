import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/hifz/hifz_today.dart';
import 'package:khatma_pro/features/tasmee/tasmee_hifz_line.dart';

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

Future<void> _shot(WidgetTester tester, GlobalKey key, String name,
    {double pixelRatio = 3.0}) async {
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
    await _font(
        'IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
  });

  setUp(() => AppColors.palette = AppPalette.dark);

  Widget host(Widget child) => MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            backgroundColor: AppColors.bg,
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: Align(alignment: Alignment.topCenter, child: child),
            ),
          ),
        ),
      );

  testWidgets('سطر «اللي فاضل في خطة الحفظ» — ورد النهاردة', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(host(RepaintBoundary(
      key: key,
      child: TasmeeHifzLine(
        page: 582,
        today: HifzToday(
          todayPages: const <int>[582, 583],
          isRest: false,
          pagesLeft: 41,
          finishDate: DateTime(2027, 3, 2),
        ),
      ),
    )));
    await _shot(tester, key, 'tasmee_hifz_line_on_today');
  });

  testWidgets('سطر «اللي فاضل في خطة الحفظ» — مش على ورد النهاردة',
      (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(host(RepaintBoundary(
      key: key,
      child: TasmeeHifzLine(
        page: 560,
        today: HifzToday(
          todayPages: const <int>[582],
          isRest: false,
          pagesLeft: 41,
          finishDate: DateTime(2027, 3, 2),
        ),
      ),
    )));
    await _shot(tester, key, 'tasmee_hifz_line_other_page');
  });

  testWidgets('سطر «اللي فاضل في خطة الحفظ» — مفيش خطة', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(host(RepaintBoundary(
      key: key,
      child: const TasmeeHifzLine(page: 1, today: null),
    )));
    await _shot(tester, key, 'tasmee_hifz_line_no_plan');
  });
}
