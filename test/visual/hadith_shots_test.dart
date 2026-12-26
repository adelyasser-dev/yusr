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
import 'package:khatma_pro/features/hadith/hadith_chapter_screen.dart';
import 'package:khatma_pro/features/hadith/hadith_home_screen.dart';
import 'package:khatma_pro/features/hadith/hadith_index_screen.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// رندر قسم الحديث على عرض ٣٦٠: المدخل، الفهرس، باب، والأربعين النووية.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const outDir = '/tmp/hadith_shots';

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

  setUp(() => AppColors.palette = AppPalette.light);

  Future<AppState> boot() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    final s = AppState();
    await s.init();
    return s;
  }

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

  testWidgets('شاشات الحديث على ٣٦٠', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 2280);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final state = await boot();
    Widget wrap(Widget child, GlobalKey key) =>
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
            home: RepaintBoundary(key: key, child: child),
          ),
        );

    Future<void> settle() async {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
    }

    // ١) المدخل
    final k1 = GlobalKey();
    await tester.pumpWidget(wrap(const HadithHomeScreen(), k1));
    await settle();
    expect(tester.takeException(), isNull);
    expect(find.text('الأربعين النووية'), findsOneWidget);
    expect(find.text('رياض الصالحين'), findsOneWidget);
    await shot(tester, k1, 'hadith-home-360');

    // ٢) الفهرس (الكتاب الأول مفتوح)
    final k2 = GlobalKey();
    await tester.pumpWidget(wrap(const HadithIndexScreen(), k2));
    await settle();
    expect(tester.takeException(), isNull);
    expect(find.text('كتاب المقدمات'), findsOneWidget);
    expect(find.text('باب الإخلاص وإحضارالنية'), findsOneWidget);
    await shot(tester, k2, 'hadith-index-360');

    // ٣) باب الصبر
    final k3 = GlobalKey();
    await tester.pumpWidget(
        wrap(const HadithChapterScreen(chapter: 3), k3));
    await settle();
    expect(tester.takeException(), isNull);
    expect(find.text('باب الصبر'), findsOneWidget);
    await shot(tester, k3, 'hadith-chapter-360');

    // ٤) الأربعين النووية
    final k4 = GlobalKey();
    await tester.pumpWidget(wrap(const HadithChapterScreen(), k4));
    await settle();
    expect(tester.takeException(), isNull);
    expect(find.text('الأربعين النووية'), findsWidgets);
    await shot(tester, k4, 'hadith-nawawi-360');
  });
}
