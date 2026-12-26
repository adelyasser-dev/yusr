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
import 'package:khatma_pro/shared/widgets/common_widgets.dart';
import 'package:khatma_pro/features/home/home_screen.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/features/reading/digital/quran_repository.dart';
import 'package:khatma_pro/shared/services/day_boundary.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// رندر ٣٦٠ للرئيسية بعد إضافة شريط «آية اليوم»، وقياس إن أول صف بوكسات
/// لسه ظاهر من غير تمرير على ٣٦٠.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const outDir = '/tmp/ayah_strip_shots';
  const viewH = 760.0; // ارتفاع شاشة ٣٦٠ المتعارف عليه (٢٢٨٠/٣)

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

  Future<AppState> boot() async {
    final today = DayBoundary.keyOfDate(DayBoundary.dayDate(DateTime.now()));
    SharedPreferences.setMockInitialValues(<String, Object>{
      'prayer_lat': 30.0444,
      'prayer_lng': 31.2357,
      'prayer_log': jsonEncode({
        today: [0, 1],
      }),
      'daily_logs': jsonEncode({
        today: {
          'date': today,
          'pagesRead': 4,
          'sessions': [],
        },
      }),
    });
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

  for (final h in <double>[760, 640]) {
  testWidgets('الرئيسية بشريط آية اليوم على ٣٦٠ × ${h.toInt()}', (tester) async {
    tester.view.physicalSize = Size(360 * 3, h * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    // ملف المصحف بيتحمّل من asset — بنحمّله جوه runAsync قبل الرسم.
    await tester.runAsync(() => QuranRepository.instance.ensureLoaded());
    final state = await boot();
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
              body: HomeScreen(onOpenSettings: () {}),
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.takeException(), isNull, reason: 'مفيش overflow');

    final headerH =
        tester.getSize(find.byKey(const Key('home-header'))).height;
    final strip = tester.getRect(find.byKey(const Key('home-ayah-strip')));
    final gridTop =
        tester.getRect(find.byKey(const Key('home-mini-grid'))).top;
    // آخر بوكس في الصف الأول: «الختمة» على ٣ في الصف.
    final firstRowBottom = tester
        .getRect(find
            .ancestor(of: find.text('الختمة'), matching: find.byType(GlassCard))
            .first)
        .bottom;

    // ignore: avoid_print
    print('VIEWPORT_H ${h.toInt()}');
    // ignore: avoid_print
    print('HEADER_H ${headerH.toStringAsFixed(1)}dp');
    // ignore: avoid_print
    print('AYAH_STRIP_H ${strip.height.toStringAsFixed(1)}dp '
        'top=${strip.top.toStringAsFixed(1)}');
    // ignore: avoid_print
    print('GRID_TOP ${gridTop.toStringAsFixed(1)}dp');
    // ignore: avoid_print
    print('FIRST_ROW_BOTTOM ${firstRowBottom.toStringAsFixed(1)}dp '
        'of ${h.toInt()}');
    // ignore: avoid_print
    print('VISIBLE_WITHOUT_SCROLL ${firstRowBottom <= h}');

    // الشريط بيحمل اسم السورة ورقم الآية.
    expect(find.textContaining('آية اليوم'), findsOneWidget);
    expect(find.textContaining('·'), findsWidgets);

    expect(firstRowBottom, lessThanOrEqualTo(h),
        reason: 'أول صف بوكسات لازم يبان كامل من غير تمرير');

    await shot(tester, key, 'home-360-ayah-strip-${h.toInt()}');

    // الدوسة تفتح المصحف.
    await tester.tap(find.byKey(const Key('home-ayah-strip')));
    await tester.pump();
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 600)));
    await tester.pump();
    // ignore: avoid_print
    print('TAP_OPENED_MUSHAF ${find.text('المصحف').evaluate().isNotEmpty || find.byType(Scaffold).evaluate().length > 1}');
  });
  }
}
