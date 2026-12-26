import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/home/home_screen.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/features/reading/digital/mushaf_screen.dart';
import 'package:khatma_pro/features/reading/digital/quran_repository.dart';
import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// رندرين للصفحة التعريفية: صفحة المصحف مفتوحة، ومواقيت النهاردة.
/// عرض تليفون ٣٩٣ نقطة، من غير أي إطار جهاز.
void main() {
  const outDir = '/tmp/landing_shots';
  late AppState state;

  Future<void> font(String family, String path) async {
    final f = File(path);
    if (!f.existsSync()) return;
    final bytes = f.readAsBytesSync();
    final loader = FontLoader(family)
      ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }

  setUpAll(() async {
    await font('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
    await font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await font('ArefRuqaa', 'assets/fonts/ArefRuqaa-Regular.ttf');
    await font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    await QuranRepository.instance.ensureLoaded();

    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();

    // خطة شغّالة + موقع القاهرة، عشان شريط الصلاة يرسم المواقيت مش «مفيش موقع».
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
    await prefs.setDouble('prayer_lat', 30.0444);
    await prefs.setDouble('prayer_lng', 31.2357);

    state = AppState();
    await state.init();
    state.setCurrentPage(342);
    await state.updateSettings(state.settings.copyWith(
        firstRamadanDay: now.subtract(const Duration(days: 3))));
  });

  Future<void> shot(WidgetTester tester, GlobalKey key, String name) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 3.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory(outDir).createSync(recursive: true);
      File('$outDir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      image.dispose();
    });
    // ignore: avoid_print
    print('SHOT $outDir/$name.png');
  }

  Widget app(GlobalKey key, Widget home) => RepaintBoundary(
        key: key,
        child: ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            locale: const Locale('ar'),
            builder: (context, child) => Directionality(
              textDirection: TextDirection.rtl,
              child: child ?? const SizedBox.shrink(),
            ),
            home: Directionality(textDirection: TextDirection.rtl, child: home),
          ),
        ),
      );

  testWidgets('mushaf page', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340); // 360x780 @3x
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    AppColors.palette = AppPalette.light;
    if (state.nightMode) await tester.runAsync(state.toggleNightMode);

    final key = GlobalKey();
    await tester.pumpWidget(app(key, const MushafScreen(startPage: 3)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    await shot(tester, key, 'mushaf-page-light');
  });

  testWidgets('prayer times today', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340); // 360x780 @3x
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    AppColors.palette = AppPalette.light;
    if (state.nightMode) await tester.runAsync(state.toggleNightMode);

    final key = GlobalKey();
    await tester.pumpWidget(app(
        key,
        Scaffold(
          backgroundColor: AppColors.bg,
          body: HomeScreen(onOpenSettings: () {}, active: true),
        )));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));

    // كارت الصلاة بقى جوه الرئيسية نفسها: مفيش شيت يفتح.
    expect(find.text('الصلاة الجاية'), findsOneWidget);
    await shot(tester, key, 'prayer-times-light');
  });
}
