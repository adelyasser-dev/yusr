import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// محاكاة لتصميم ودجت شاشة القفل فوق وولبرين: فاتح وغامق.
/// دي **مش** لقطة من الجهاز: الودجت الحقيقي RemoteViews بيرسمه اللانشر من
/// `res/layout/widget_lock_screen.xml`. القيم هنا (الخطوط، الأحجام، الألوان،
/// الظل) منقولة من نفس الملف عشان نحكم على القراية على وولبر فاتح وغامق.
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

Widget _card() {
  const shadow = <Shadow>[
    Shadow(color: Color(0xD9000000), blurRadius: 10, offset: Offset(0, 1)),
    Shadow(color: Color(0x99000000), blurRadius: 3, offset: Offset(0, 1)),
  ];
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      const Text('٨ رجب ١٤٤٨',
          textDirection: TextDirection.rtl,
          style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 17,
              height: 1.2,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              shadows: shadow)),
      const SizedBox(height: 4),
      Row(children: [
        const Expanded(
          child: Text('العصر ٣:٣٩ م',
              textDirection: TextDirection.rtl,
              style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 20,
                  height: 1.2,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  shadows: shadow)),
        ),
        const Text('٠١:٢٤',
            style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 15,
                color: Colors.white,
                shadows: shadow)),
      ]),
      const SizedBox(height: 2),
      const Text('وردك النهاردة: ٣ من ٨ صفحة',
          textDirection: TextDirection.rtl,
          style: TextStyle(
              fontFamily: 'IBMPlexSansArabic',
              fontSize: 13,
              color: Colors.white,
              shadows: shadow)),
      const SizedBox(height: 5),
      ClipRRect(
        borderRadius: BorderRadius.circular(2),
        child: LinearProgressIndicator(
          value: 0.375,
          minHeight: 3,
          backgroundColor: const Color(0x59808080),
          valueColor: const AlwaysStoppedAnimation(Color(0xFFF0D08A)),
        ),
      ),
    ],
  );
}

void main() {
  setUpAll(() async {
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
  });

  Future<void> shot(WidgetTester tester, String name, List<Color> wallpaper,
      Color clockColor) async {
    tester.view.physicalSize = const Size(1080, 900);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: wallpaper,
            ),
          ),
          padding: const EdgeInsets.fromLTRB(40, 70, 40, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // الساعة والنص التانيين بتوع شاشة القفل، للسياق بس.
              Text('٩:٤١',
                  style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 64,
                      fontWeight: FontWeight.w300,
                      color: clockColor)),
              const SizedBox(height: 28),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: _card(),
              ),
            ],
          ),
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2.0);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      Directory('/tmp/lock_widget_shots').createSync(recursive: true);
      File('/tmp/lock_widget_shots/$name.png')
          .writeAsBytesSync(data!.buffer.asUint8List());
    });
  }

  testWidgets('وولبر غامق', (tester) async {
    await shot(tester, 'lock_widget_dark',
        const [Color(0xFF1B2430), Color(0xFF3A2E2A)], Colors.white70);
    expect(tester.takeException(), isNull);
  });

  testWidgets('وولبر فاتح', (tester) async {
    await shot(tester, 'lock_widget_light',
        const [Color(0xFFF4EFE6), Color(0xFFD8C7A8)], const Color(0xFF3A3327));
    expect(tester.takeException(), isNull);
  });
}
