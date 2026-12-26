import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/analytics/share_card.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void main() {
  late AppState state;

  setUpAll(() async {
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');

    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();

    final now = DateTime.now();
    final logs = <String, DailyLog>{};
    var day = 1;
    for (var back = 9; back >= 0; back--) {
      final d = now.subtract(Duration(days: back));
      final key =
          '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      logs[key] = DailyLog.empty(key, day).addSession(ReadingSession(
        id: 'seed-$key',
        dateKey: key,
        ramadanDay: day,
        pagesRead: 18,
        prayer: 'isha',
        mode: 'manual',
        durationSecs: 900,
        createdAt: d,
      ));
      day++;
    }
    await StorageService.saveAllLogs(logs);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('streak_count', 10);

    state = AppState();
    await state.init();
    await state.updateSettings(state.settings.copyWith(
      planStart: now.subtract(const Duration(days: 9)),
      planDays: 30,
      planName: 'ختمة الشهر',
    ));
  });

  testWidgets('share card', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        debugShowCheckedModeBanner: false,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Material(
            color: Colors.black,
            child: Center(
            child: ChangeNotifierProvider<AppState>.value(
              value: state,
              child: RepaintBoundary(
                key: key,
                child: ShareCard(state: state),
              ),
            ),
          ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      // زي ما التطبيق بيعمل بالظبط: 3x
      final shared = await b.toImage(pixelRatio: 3.0);
      final sd = await shared.toByteData(format: ui.ImageByteFormat.png);
      File('/tmp/share_card_3x.png').writeAsBytesSync(sd!.buffer.asUint8List());
      // ignore: avoid_print
      print('SHARE3X ${shared.width}x${shared.height} '
          'bytes=${sd.lengthInBytes}');

      final img = await b.toImage(pixelRatio: 2.0);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory('/tmp/share_shots')..createSync(recursive: true);
      File('${dir.path}/share_card.png').writeAsBytesSync(
          data!.buffer.asUint8List());
      // ignore: avoid_print
      print('SHOT ${dir.path}/share_card.png ${img.width}x${img.height}');
    });
    expect(tester.takeException(), isNull);
  });
}
