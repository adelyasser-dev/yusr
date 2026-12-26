import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/features/reading/digital/mushaf_screen.dart';
import 'package:khatma_pro/features/reading/digital/quran_repository.dart';
import 'package:khatma_pro/features/tafsir/tafsir_service.dart';
import 'package:khatma_pro/features/tafsir/tafsir_sheet.dart';
import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/day_boundary.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// رندرات شيت التفسير: طولي وعرضي، أصغر خط وأكبر خط، والطبعتين.
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

Future<void> _shot(WidgetTester tester, GlobalKey key, String name,
    {double pixelRatio = 2.75}) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: pixelRatio);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('/tmp/tafsir_shots')..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    // ignore: avoid_print
    print('SHOT ${dir.path}/$name.png ${img.width}x${img.height}');
  });
}

late AppState state;

Widget _wrap(Widget child, GlobalKey key) => RepaintBoundary(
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
          builder: (context, c) => Directionality(
            textDirection: TextDirection.rtl,
            child: c ?? const SizedBox.shrink(),
          ),
          home: child,
        ),
      ),
    );

void main() {
  setUpAll(() async {
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font(
        'IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');

    SharedPreferences.setMockInitialValues(<String, Object>{
      'app_settings': jsonEncode(AppSettings().toJson()),
    });
    await QuranRepository.instance.ensureLoaded();
    await StorageService.init();
    DayBoundary.debugReset();
    DayBoundary.setLocation(30.0444, 31.2357);
    await TafsirService.load();

    state = AppState();
    await state.init();
  });

  setUp(() => AppColors.palette = AppPalette.dark);

  /// بيمشي الزمن الحقيقي والوهمي لحد ما الشرط يتحقق.
  Future<void> settle(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 40 && !done(); i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 40));
    }
  }

  Future<void> open(
    WidgetTester tester,
    GlobalKey key, {
    Size size = const Size(393, 852),
    double textScale = 1.0,
    int page = 42,
    required int surah,
    required int ayah,
    required String ayahText,
  }) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3.0;
    if (textScale != 1.0) {
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    }
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(MushafScreen(startPage: page), key));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final ctx = tester.element(find.byType(MushafScreen));
    showTafsirSheet(ctx, surah: surah, ayah: ayah, ayahText: ayahText);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await settle(tester, () => find.byType(TafsirSheet).evaluate().isNotEmpty);
    // نص التفسير نفسه لازم يكون وصل قبل الصورة.
    await settle(tester, () => find.byType(CircularProgressIndicator).evaluate().isEmpty);
  }

  String ayahText(int surah, int ayah) {
    for (var p = 1; p <= 604; p++) {
      for (final v in QuranRepository.instance.page(p).verses) {
        if (v.surah == surah && v.ayah == ayah) return v.text;
      }
    }
    return '';
  }

  testWidgets('sheet 2:255 moyassar portrait', (tester) async {
    final key = GlobalKey();
    await open(tester, key,
        surah: 2, ayah: 255, ayahText: ayahText(2, 255), page: 42);
    await _shot(tester, key, 'sheet_2255_portrait');
    expect(tester.takeException(), isNull);
  });

  testWidgets('sheet 2:255 moyassar portrait largest font', (tester) async {
    final key = GlobalKey();
    await open(tester, key,
        surah: 2,
        ayah: 255,
        ayahText: ayahText(2, 255),
        page: 42,
        textScale: 1.3);
    await _shot(tester, key, 'sheet_2255_portrait_bigtext');
    expect(tester.takeException(), isNull);
  });

  testWidgets('sheet 2:255 moyassar landscape', (tester) async {
    final key = GlobalKey();
    await open(tester, key,
        surah: 2,
        ayah: 255,
        ayahText: ayahText(2, 255),
        page: 42,
        size: const Size(852, 393));
    await _shot(tester, key, 'sheet_2255_landscape');
    expect(tester.takeException(), isNull);
  });

  testWidgets('sheet 2:255 mokhtasar selected', (tester) async {
    final key = GlobalKey();
    await open(tester, key,
        surah: 2, ayah: 255, ayahText: ayahText(2, 255), page: 42);
    await tester.tap(find.byKey(const Key('tafsirEdition-mokhtasar')));
    await tester.pump();
    await settle(
        tester, () => find.byType(CircularProgressIndicator).evaluate().isEmpty);
    await _shot(tester, key, 'sheet_2255_mokhtasar');
    expect(tester.takeException(), isNull);
  });

  testWidgets('sheet 5:38 short ayah', (tester) async {
    final key = GlobalKey();
    await open(tester, key,
        surah: 5, ayah: 38, ayahText: ayahText(5, 38), page: 114);
    // اللقطة دي بتورّي الافتراضي، فلو الطبعة اللي فاضلة من اللقطة اللي قبلها
    // هي المختصر، بنرجّعها للميسر من نفس المفتاح اللي المستخدم بيستخدمه.
    if (state.settings.tafsirEdition != TafsirService.defaultEditionId) {
      await tester.tap(find.byKey(const Key('tafsirEdition-moyassar')));
      await tester.pump();
      await settle(tester,
          () => find.byType(CircularProgressIndicator).evaluate().isEmpty);
    }
    await _shot(tester, key, 'sheet_538_portrait');
    expect(tester.takeException(), isNull);
  });

  testWidgets('sheet 2:282 longest ayah, biggest text', (tester) async {
    final key = GlobalKey();
    await open(tester, key,
        surah: 2,
        ayah: 282,
        ayahText: ayahText(2, 282),
        page: 48,
        textScale: 1.3);
    await _shot(tester, key, 'sheet_2282_portrait_bigtext');
    expect(tester.takeException(), isNull);
  });

  testWidgets('sheet 2:255 scroll sequence', (tester) async {
    final key = GlobalKey();
    await open(tester, key,
        surah: 2, ayah: 255, ayahText: ayahText(2, 255), page: 42);
    final sheetScroll = find.descendant(
        of: find.byType(TafsirSheet), matching: find.byType(Scrollable));
    final st = tester.state<ScrollableState>(sheetScroll.first);
    final max = st.position.maxScrollExtent;
    for (final f in <double>[0.0, 0.25, 0.5, 0.75, 1.0]) {
      st.position.jumpTo(max * f);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      await _shot(tester, key, 'seq_${(f * 100).round()}');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('sheet 2:255 scrolled to the bottom edge', (tester) async {
    final key = GlobalKey();
    await open(tester, key,
        surah: 2, ayah: 255, ayahText: ayahText(2, 255), page: 42);
    // بنحرّك الشيت من الكونترولر بتاعه لآخر النص، من غير أي سحب بالإيد،
    // عشان اللقطة تورّي حالة الشيت نفسه مش حركة إصبع.
    final sheetScroll = find.descendant(
        of: find.byType(TafsirSheet), matching: find.byType(Scrollable));
    final st = tester.state<ScrollableState>(sheetScroll.first);
    st.position.jumpTo(st.position.maxScrollExtent);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await _shot(tester, key, 'sheet_2255_portrait_bottom');
    expect(tester.takeException(), isNull);
  });
}
