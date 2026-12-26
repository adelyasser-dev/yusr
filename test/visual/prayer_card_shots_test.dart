import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/home/prayer_day_card.dart';
import 'package:khatma_pro/features/prayer/prayer_times.dart';

/// رندر كارت الصلاة الجديد (اليوم كله في كارت) في تلات حالات.
void main() {
  const outDir = '/tmp/prayer_card_shots';
  final day = DateTime(2026, 12, 18);

  final times = PrayerTimes(
    fajr: DateTime(2026, 12, 18, 5, 12),
    sunrise: DateTime(2026, 12, 18, 6, 45),
    dhuhr: DateTime(2026, 12, 18, 11, 51),
    asr: DateTime(2026, 12, 18, 14, 39),
    maghrib: DateTime(2026, 12, 18, 16, 58),
    isha: DateTime(2026, 12, 18, 18, 21),
  );

  Future<void> font(String family, String path) async {
    final f = File(path);
    if (!f.existsSync()) return;
    final bytes = f.readAsBytesSync();
    final loader = FontLoader(family)
      ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }

  setUpAll(() async {
    await font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  Future<void> shot(WidgetTester tester, GlobalKey key, String name) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 3.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory(outDir).createSync(recursive: true);
      File('$outDir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      image.dispose();
    });
    // ignore: avoid_print
    print('SHOT $outDir/$name.png');
  }

  Future<void> pumpCard(WidgetTester tester, GlobalKey key,
      {required DateTime now, required List<int> done}) async {
    // ٨٨٠ مش ٧٠٠: الكارت بقى كارتين (هيرو + شريط)، والمقاس القديم كان
    // بيقص الشريط ٨.٧ بكسل.
    tester.view.physicalSize = const Size(1179, 880);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    AppColors.palette = AppPalette.light;
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: Scaffold(
            backgroundColor: AppColors.bg,
            body: Center(
              child: PrayerDayCardView(
                times: times,
                now: now,
                done: done,
                placeLabel: 'مصر',
                methodLabel: 'الهيئة المصرية',
                onToggle: (_) {},
                onAdhan: (_) {},
                onPlace: () {},
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('a normal day', (tester) async {
    final key = GlobalKey();
    await pumpCard(tester, key,
        now: DateTime(2026, 12, 18, 15, 40), done: const [0, 1]);
    await shot(tester, key, 'prayer-card-a-normal');
  });

  testWidgets('b near the adhan', (tester) async {
    final key = GlobalKey();
    await pumpCard(tester, key,
        now: DateTime(2026, 12, 18, 16, 52), done: const [0, 1]);
    await shot(tester, key, 'prayer-card-b-near');
  });

  testWidgets('c after isha, day done', (tester) async {
    final key = GlobalKey();
    await pumpCard(tester, key,
        now: DateTime(2026, 12, 18, 19, 5), done: const [0, 1, 2, 3, 4]);
    await shot(tester, key, 'prayer-card-c-done');
  });
}
