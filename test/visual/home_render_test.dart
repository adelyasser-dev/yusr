import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/main.dart';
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
    await _font('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');

    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();

    final now = DateTime.now();
    final logs = <String, DailyLog>{};
    var day = 1;
    for (var back = 3; back >= 0; back--) {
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
    await prefs.setInt('streak_count', 4);
    // القاهرة: شريط الصلاة يرسم المواقيت والعداد، مش حالة «مفيش موقع».
    await prefs.setDouble('prayer_lat', 30.0444);
    await prefs.setDouble('prayer_lng', 31.2357);

    state = AppState();
    await state.init();
    state.setCurrentPage(342);
    await state.updateSettings(state.settings.copyWith(
        firstRamadanDay: now.subtract(const Duration(days: 3))));
  });

  testWidgets('home screen', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556); // 393x852 dp @3x
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: ChangeNotifierProvider<AppState>.value(
          value: state,
          child: const KhatmaProApp(),
        ),
      ),
    );
    await tester.pump();
    // آية اليوم بتقرا mushaf.dat (١.٤ ميجا) — بنسيبها تخلص قبل الرندر،
    // وإلا الكارت بيطلع مخفي في الصورة.
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 600)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2.0);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory('/tmp/dir_shots')..createSync(recursive: true);
      final file = File('${dir.path}/home_live5.png');
      file.writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      print('SHOT ${file.path} ${img.width}x${img.height}');
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('home screen dark', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    // الحفظ على القرص مابيكمّلش جوه الـfake async، فبنعمله في وقت حقيقي.
    await tester.runAsync(() async {
      await state.updateSettings(state.settings.copyWith(themeMode: 'dark'));
    });
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: ChangeNotifierProvider<AppState>.value(
          value: state,
          child: const KhatmaProApp(),
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 600)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    // سؤال «نكمل من صفحة ٣٤٢؟» بيطلع مع الفتحة التانية — بنقوله لأ عشان
    // الصورة تبان من غير حوار فوقها.
    if (find.text('لا').evaluate().isNotEmpty) {
      await tester.tap(find.text('لا'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2.0);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      final file = File('/tmp/dir_shots/home_dark.png');
      file.writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      print('SHOT ${file.path} ${img.width}x${img.height}');
    });
    await tester.runAsync(() async {
      await state.updateSettings(state.settings.copyWith(themeMode: 'system'));
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('home screen 360dp', (tester) async {
    // أرخص تليفون شائع: ٣٦٠ نقطة عرض — أربع دوسات في صف واحد.
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: ChangeNotifierProvider<AppState>.value(
          value: state,
          child: const KhatmaProApp(),
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 600)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    if (find.text('لا').evaluate().isNotEmpty) {
      await tester.tap(find.text('لا'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3.0);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      final file = File('/tmp/dir_shots/home_360.png');
      file.writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      print('SHOT ${file.path} ${img.width}x${img.height}');
    });
    expect(tester.takeException(), isNull);
  });
}
