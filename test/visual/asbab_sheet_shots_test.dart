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
import 'package:khatma_pro/features/reading/digital/quran_repository.dart';
import 'package:khatma_pro/features/tafsir/tafsir_sheet.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// رندر ٣٦٠ لشيت التفسير بعد إضافة قسم «سبب النزول».
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const outDir = '/tmp/asbab_shots';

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
    await font('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
    await font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  setUp(() => AppColors.palette = AppPalette.light);

  Future<void> shot(WidgetTester tester, GlobalKey key, String name) async {
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3.0);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory(outDir)..createSync(recursive: true);
      File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
      img.dispose();
      // ignore: avoid_print
      print('SHOT ${dir.path}/$name.png ${img.width}x${img.height}');
    });
  }

  Future<GlobalKey> pumpSheet(
      WidgetTester tester, int surah, int ayah, String ayahText) async {
    tester.view.physicalSize = const Size(360 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    final state = AppState();
    await state.init();
    final key = GlobalKey();
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light,
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar'),
          supportedLocales: const <Locale>[Locale('ar')],
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: RepaintBoundary(
            key: key,
            child: Scaffold(
              backgroundColor: AppColors.bg,
              body: Align(
                alignment: Alignment.bottomCenter,
                child: TafsirSheet(
                  surah: surah,
                  ayah: ayah,
                  ayahText: ayahText,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 250)));
      await tester.pump();
    }
    return key;
  }

  testWidgets('شيت تفسير ٢٤:٣٣ مع سبب النزول', (tester) async {
    await tester.runAsync(() => QuranRepository.instance.ensureLoaded());
    // ندور على الآية في كل الصفحات (٢٤:٣٣ مش على صفحة واحدة معروفة).
    var verse = QuranRepository.instance.page(1).verses.first;
    for (var p = 1; p <= QuranRepository.pageCount; p++) {
      final hit = QuranRepository.instance
          .page(p)
          .verses
          .where((v) => v.surah == 24 && v.ayah == 33);
      if (hit.isNotEmpty) {
        verse = hit.first;
        break;
      }
    }
    expect(verse.surah, 24);
    final key = await pumpSheet(tester, 24, 33, verse.text);

    expect(tester.takeException(), isNull);
    // القسم تحت التفسير، فبيتبني لما نوصل له بالسحب (ListView بيبني
    // اللي في الشاشة بس).
    for (var i = 0; i < 4; i++) {
      await tester.drag(find.byType(ListView).first, const Offset(0, -600));
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const Key('tafsirAsbabSection')), findsOneWidget);
    expect(find.text('سبب النزول'), findsOneWidget);
    final t = tester.widget<Text>(find.byKey(const Key('tafsirAsbabText')));
    expect(t.data, contains('حُوَيْطب'));
    // الكريدت مكتوب تحت النص.
    expect(find.textContaining('الواحدي'), findsWidgets);
    await shot(tester, key, 'tafsir-sheet-asbab-360');
  });

  testWidgets('آية ملهاش سبب: مفيش قسم', (tester) async {
    final key = await pumpSheet(tester, 2, 3, 'الذين يؤمنون بالغيب');
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('tafsirAsbabSection')), findsNothing);
    await shot(tester, key, 'tafsir-sheet-no-asbab-360');
  });

  testWidgets('شيت تفسير فيه ﷺ مابيطلعش مربعات', (tester) async {
    // ١:٦ في الميسر فيه ﷺ — الرندر ده بيثبت إن الرمز بيترسم.
    final key = await pumpSheet(tester, 1, 6, 'اهدنا الصراط المستقيم');
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('tafsirAyahText')), findsOneWidget);
    await shot(tester, key, 'tafsir-sheet-sallallahu-360');
  });
}
