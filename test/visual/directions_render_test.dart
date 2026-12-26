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
import 'package:khatma_pro/design/directions.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/features/reading/digital/quran_repository.dart';
import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

Future<void> _loadFont(String family, String path) async {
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
    QuranRepository.instance.loadFromText(
      File('assets/quran/mushaf.dat').readAsStringSync(),
    );
    await _loadFont('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _loadFont('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _loadFont('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _loadFont('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _loadFont('MaterialIcons',
        '/tmp/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');

    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();

    // بيانات واقعية: ١٢ يوم قراءة، آخرها النهاردة.
    final now = DateTime.now();
    final logs = <String, DailyLog>{};
    var day = 1;
    for (var back = 11; back >= 0; back--) {
      final d = now.subtract(Duration(days: back));
      final key =
          '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      final pages = back == 0 ? 18 : 16 + (back % 5) * 4;
      final log = DailyLog.empty(key, day);
      logs[key] = log.addSession(ReadingSession(
        id: 'seed-$key',
        dateKey: key,
        ramadanDay: day,
        pagesRead: pages,
        prayer: 'isha',
        mode: 'manual',
        durationSecs: pages * 55,
        createdAt: d,
      ));
      day++;
    }
    await StorageService.saveAllLogs(logs);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('streak_count', 7);
    await prefs.setString('first_ramadan_day',
        now.subtract(const Duration(days: 11)).toIso8601String());

    state = AppState();
    await state.init();
    // وقفة القراءة مربوطة بعدد الصفحات اللي اتقرأت، مش رقم مستقل عنها.
    state.setCurrentPage(state.allPages + 1);
    await state.updateSettings(state.settings.copyWith(
        firstRamadanDay: DateTime.now().subtract(const Duration(days: 11))));
    // ignore: avoid_print
    print('SEED pages=${state.allPages} remaining=${state.remainingPages} '
        'pct=${state.monthlyPct.round()} page=${state.currentPage} '
        'target=${state.targetPages} daily=${state.dailyTarget}');
  });

  Future<void> shoot(
    WidgetTester tester, {
    required String name,
    required Widget child,
  }) async {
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
            home: Scaffold(body: child),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory('/tmp/dir_shots')..createSync(recursive: true);
      final file = File('${dir.path}/$name.png');
      file.writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      print('SHOT ${file.path} ${image.width}x${image.height}');
    });

    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }

  testWidgets('calm home',
      (t) => shoot(t, name: 'calm_home', child: const DirectionHome(direction: UiDirection.calm)));
  testWidgets('calm mushaf',
      (t) => shoot(t, name: 'calm_mushaf', child: const DirectionMushaf(direction: UiDirection.calm)));
  testWidgets('dash home',
      (t) => shoot(t, name: 'dash_home', child: const DirectionHome(direction: UiDirection.dashboard)));
  testWidgets('dash mushaf',
      (t) => shoot(t, name: 'dash_mushaf', child: const DirectionMushaf(direction: UiDirection.dashboard)));
  testWidgets('book home',
      (t) => shoot(t, name: 'book_home', child: const DirectionHome(direction: UiDirection.book)));
  testWidgets('book mushaf',
      (t) => shoot(t, name: 'book_mushaf', child: const DirectionMushaf(direction: UiDirection.book)));
}
