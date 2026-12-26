import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/features/analytics/khatma_dua_card.dart';

/// كارت دعاء الختم: صور من الويدجت اللي بيتشحن فعلًا، في الوضعين، ومقاس
/// الصورة اللي بتتبعت.
///   flutter test test/visual/dua_card_shots_test.dart

class _FakePathProvider extends PathProviderPlatform {
  final String root;
  _FakePathProvider(this.root);
  @override
  Future<String?> getApplicationDocumentsPath() async => root;
  @override
  Future<String?> getTemporaryPath() async => root;
}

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
  await tester.pump(const Duration(milliseconds: 250));
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2.0);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('/tmp/dua_card_shots')..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

Widget _wrap(Widget child, GlobalKey key) => RepaintBoundary(
      key: key,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            backgroundColor: AppColors.bg,
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                child,
                const SizedBox(height: 14),
                const DuaShareButton(),
              ]),
            ),
          ),
        ),
      ),
    );

Future<GlobalKey> _pump(WidgetTester tester, {required bool dark}) async {
  AppColors.palette = dark ? AppPalette.dark : AppPalette.light;
  tester.view.physicalSize = const Size(393 * 3, 900 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  final key = GlobalKey();
  await tester.pumpWidget(_wrap(const KhatmaDuaCard(), key));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
  return key;
}

void main() {
  setUpAll(() async {
    final docs = Directory('/tmp/dua_card_docs');
    if (docs.existsSync()) docs.deleteSync(recursive: true);
    docs.createSync(recursive: true);
    PathProviderPlatform.instance = _FakePathProvider(docs.path);
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
  });

  testWidgets('light', (tester) async {
    final key = await _pump(tester, dark: false);
    await _shot(tester, key, 'card_light');
    expect(tester.takeException(), isNull);
  });

  testWidgets('dark', (tester) async {
    final key = await _pump(tester, dark: true);
    await _shot(tester, key, 'card_dark');
    expect(tester.takeException(), isNull);
  });

  testWidgets('paper card export is 1440x2036', (tester) async {
    AppColors.palette = AppPalette.light;
    tester.view.physicalSize = const Size(393 * 3, 900 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.rtl,
      child: MaterialApp(
        home: Center(
          child: RepaintBoundary(
            key: key,
            child: const KhatmaDuaPaperCard(),
          ),
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    late File out;
    late int w;
    late int h;
    late int len;
    await tester.runAsync(() async {
      out = await exportDuaCard(key);
      final bytes = out.readAsBytesSync();
      len = bytes.length;
      final codec = await ui.instantiateImageCodec(bytes);
      final img = (await codec.getNextFrame()).image;
      w = img.width;
      h = img.height;
    });
    expect(out.existsSync(), isTrue);
    // ignore: avoid_print
    print('export size ${w}x$h bytes $len');
    expect(w, 1440);
    expect(h, 2036);
  });
}
