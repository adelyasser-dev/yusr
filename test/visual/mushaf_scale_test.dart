import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/features/reading/digital/mushaf_screen.dart';
import 'package:khatma_pro/features/reading/digital/quran_repository.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

late AppState state;

void main() {
  setUpAll(() async {
    QuranRepository.instance.loadFromText(
      File('assets/quran/mushaf.dat').readAsStringSync(),
    );
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
    await _font('MaterialIcons',
        '/tmp/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');

    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    state = AppState();
    await state.init();
  });

  Future<void> shoot(WidgetTester tester, int page, double scale, String name,
      {bool scrollBottom = false}) async {
    tester.view.physicalSize = const Size(1179, 2556);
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
            home: MushafScreen(startPage: page),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    if (scrollBottom) {
      final sc = find.byType(Scrollable);
      if (sc.evaluate().isNotEmpty) {
        await tester.drag(sc.last, const Offset(0, -600));
        await tester.pump();
      }
    }

    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2.0);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory('/tmp/scale_shots')..createSync(recursive: true);
      final file = File('${dir.path}/$name.png');
      file.writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      print('SHOT ${file.path} ${img.width}x${img.height}');
    });
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }

  testWidgets('page2 max', (t) async {
    await t.runAsync(() async {
      await state.updateSettings(state.settings.copyWith(mushafScale: 1.3));
    });
    await shoot(t, 2, 1.3, 'page2_max');
  });

  testWidgets('page2 max bottom', (t) async {
    await t.runAsync(() async {
      await state.updateSettings(state.settings.copyWith(mushafScale: 1.3));
    });
    await shoot(t, 2, 1.3, 'page2_max_bottom', scrollBottom: true);
  });

  testWidgets('page1 max', (t) async {
    await t.runAsync(() async {
      await state.updateSettings(state.settings.copyWith(mushafScale: 1.3));
    });
    await shoot(t, 1, 1.3, 'page1_max');
  });

  testWidgets('page2 min', (t) async {
    await t.runAsync(() async {
      await state.updateSettings(state.settings.copyWith(mushafScale: 0.85));
    });
    await shoot(t, 604, 0.85, 'page604_min');
  });
}
