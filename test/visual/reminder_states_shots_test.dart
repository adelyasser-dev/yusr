import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/reminders/dhikr_alarm_screen.dart';

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

/// شاشة التذكير في حالتين: شغّال في النص، وخلص.
void main() {
  setUpAll(() async {
    await _font('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  Future<void> shot(WidgetTester tester, String name,
      {required Duration position, required Duration duration, required bool playing}) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    AppColors.palette = AppPalette.light;
    DhikrAlarmScreen.debugNoAudio = true;
    DhikrAlarmScreen.debugForceClipId = 'dhikr-tasbih';
    DhikrAlarmScreen.debugPlayback =
        (position: position, duration: duration, playing: playing);
    addTearDown(() {
      DhikrAlarmScreen.debugNoAudio = false;
      DhikrAlarmScreen.debugForceClipId = null;
      DhikrAlarmScreen.debugPlayback = null;
    });
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        theme: AppTheme.light,
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        home: const DhikrAlarmScreen(),
      ),
    ));
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump();
    }
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3.0);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory('/tmp/dir_shots')..createSync(recursive: true);
      final file = File('${dir.path}/$name.png');
      file.writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      print('SHOT ${file.path}');
    });
    expect(tester.takeException(), isNull);
  }

  testWidgets('playing halfway', (tester) async {
    await shot(tester, 'reminder_playing',
        position: const Duration(milliseconds: 1800),
        duration: const Duration(seconds: 4),
        playing: true);
  });

  testWidgets('finished', (tester) async {
    await shot(tester, 'reminder_done',
        position: const Duration(seconds: 4),
        duration: const Duration(seconds: 4),
        playing: false);
  });
}
