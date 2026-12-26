import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/ui/app_icons.dart';

/// لوحة كل الأيقونات — تتشاف بالعين عشان أي أيقونة فاضية تبان.
///   flutter test test/visual/icon_sheet_test.dart
void main() {
  testWidgets('icon sheet', (tester) async {
    AppColors.palette = AppPalette.light;
    final f = File('assets/fonts/IBMPlexSansArabic-Regular.ttf');
    if (f.existsSync()) {
      final loader = FontLoader('IBMPlexSansArabic')
        ..addFont(Future<ByteData>.value(
            ByteData.view(f.readAsBytesSync().buffer)));
      await loader.load();
    }
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: AppColors.bg,
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Wrap(spacing: 18, runSpacing: 18, children: [
              for (final icon in AppIcons.values)
                Column(mainAxisSize: MainAxisSize.min, children: [
                  AppIcon(icon, size: 28, color: AppColors.gold, stroke: 1.8),
                  const SizedBox(height: 4),
                  SizedBox(
                    width: 74,
                    child: Text(icon.name,
                        style: const TextStyle(fontSize: 8),
                        textAlign: TextAlign.center),
                  ),
                ]),
            ]),
          ),
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3.0);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory('/tmp/icon_shots')..createSync(recursive: true);
      File('${dir.path}/icons.png').writeAsBytesSync(data!.buffer.asUint8List());
    });
  });
}
