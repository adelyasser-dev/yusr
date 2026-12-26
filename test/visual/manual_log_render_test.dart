import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/features/reading/manual/manual_log_screen.dart';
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
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('MaterialIcons',
        '/tmp/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');

    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();

    final now = DateTime.now();
    final logs = <String, DailyLog>{};
    var day = 1;
    for (var back = 3; back >= 0; back--) {
      final d = now.subtract(Duration(days: back));
      final key =
          '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      final log = DailyLog.empty(key, day);
      logs[key] = log.addSession(ReadingSession(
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
    state = AppState();
    await state.init();
    state.setCurrentPage(342);
    await state.updateSettings(state.settings.copyWith(
        firstRamadanDay: DateTime.now().subtract(const Duration(days: 3))));
  });

  testWidgets('manual log screen', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            theme: AppTheme.dark,
            debugShowCheckedModeBanner: false,
            locale: const Locale('ar'),
            supportedLocales: const [Locale('ar')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: const ManualLogScreen(),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2.0);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory('/tmp/dir_shots')..createSync(recursive: true);
      final file = File('${dir.path}/manual_log.png');
      file.writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      print('SHOT ${file.path} ${img.width}x${img.height}');
    });
    expect(tester.takeException(), isNull);
  });
}
