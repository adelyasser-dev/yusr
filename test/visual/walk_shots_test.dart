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
import 'package:khatma_pro/features/home/achievements_widget.dart';
import 'package:khatma_pro/features/home/home_screen.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/spiritual_assistant_service.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// مشي حقيقي على المسار: خلّص الختمة → ابدأ اللي بعدها → اقرا ١٠٠ صفحة → الإنجازات.
/// كل مرحلة تست لوحدها عشان مسار الإشعارات ما يعلّقش الرندر.
void main() {
  const outDir = '/tmp/walk_shots';
  final key = GlobalKey();

  setUpAll(() async {
    // قنوات البلجنز مش موجودة في التست: بنرد عليها فورًا عشان مسار
    // الإشعارات ما يفضلش معلّق ويعلّق الرندر.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('dexterous.com/flutter/local_notifications'),
      (call) async => null,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('flutter_timezone'),
      (call) async => 'Africa/Cairo',
    );
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('AmiriQuran', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('ArefRuqaa', 'assets/fonts/ArefRuqaa-Regular.ttf');
    await _font('ArefRuqaa', 'assets/fonts/ArefRuqaa-Bold.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  Widget wrap(AppState state, Widget child) =>
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('ar'),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: RepaintBoundary(key: key, child: Scaffold(body: child)),
          ),
        ),
      );

  /// state جاهز: ختمة مفتوحة على ٦٠٣ صفحة + سجل ١٠ أيام.
  Future<AppState> seed() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    await SpiritualAssistantService.init();
    final now = DateTime.now();
    final logs = <String, DailyLog>{};
    var day = 1;
    for (var back = 9; back >= 0; back--) {
      final d = now.subtract(Duration(days: back));
      final k = '${d.year}-${d.month.toString().padLeft(2, '0')}'
          '-${d.day.toString().padLeft(2, '0')}';
      logs[k] = DailyLog.empty(k, day).addSession(ReadingSession(
        id: 'seed-$k',
        dateKey: k,
        ramadanDay: day,
        pagesRead: back == 0 ? 63 : 60,
        prayer: 'isha',
        mode: 'manual',
        durationSecs: 900,
        createdAt: d,
      ));
      day++;
    }
    await StorageService.saveAllLogs(logs);
    await StorageService.saveKhatmas([
      Khatma(
        id: 'k-open',
        startedAt: now.subtract(const Duration(days: 9)),
        pagesRead: 603,
      ),
    ]);
    final state = AppState();
    await state.init();
    await state.updateSettings(state.settings.copyWith(
      planStart: now.subtract(const Duration(days: 9)),
      planDays: 10,
      planName: 'ختمة الأسبوع',
    ));
    return state;
  }

  Future<void> shot(WidgetTester tester, String name) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    // toImage لازم يكون جوه runAsync وإلا التست بيفضل معلّق بعد آخر صورة.
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory(outDir).createSync(recursive: true);
      File('$outDir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      image.dispose();
    });
    // ignore: avoid_print
    print('SHOT $outDir/$name.png');
  }

  Future<void> setupView(WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 1960);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    AppColors.palette = AppPalette.light;
  }

  testWidgets('v1 after finishing the khatma', (tester) async {
    await setupView(tester);
    late AppState state;
    await tester.runAsync(() async {
      state = await seed();
      // آخر صفحة: الختمة تخلص
      await state.logManualSession(pages: 1, prayer: 'isha', durationSecs: 60);
    });
    await tester.pumpWidget(wrap(state, HomeScreen(onOpenSettings: () {})));
    await shot(tester, 'v1_after_finish');
  });

  testWidgets('v2 after starting the next khatma', (tester) async {
    await setupView(tester);
    late AppState state;
    await tester.runAsync(() async {
      state = await seed();
      await state.logManualSession(pages: 1, prayer: 'isha', durationSecs: 60);
      await state.startNextKhatma();
    });
    await tester.pumpWidget(wrap(state, HomeScreen(onOpenSettings: () {})));
    await shot(tester, 'v2_after_start');
    expect(find.text('٠ من ٦٠٤ صفحة'), findsOneWidget);
    expect(find.text('٠ من ٦١ صفحة'), findsOneWidget);
    expect(find.text('أتممت ورد اليوم!'), findsNothing);
  });

  testWidgets('v3 after 100 pages in the new khatma', (tester) async {
    await setupView(tester);
    late AppState state;
    await tester.runAsync(() async {
      state = await seed();
      await state.logManualSession(pages: 1, prayer: 'isha', durationSecs: 60);
      await state.startNextKhatma();
      await state.logManualSession(pages: 100, prayer: 'isha', durationSecs: 900);
    });
    await tester.pumpWidget(wrap(state, HomeScreen(onOpenSettings: () {})));
    await shot(tester, 'v3_after_100_pages');
    expect(find.text('١٠٠ من ٦٠٤ صفحة'), findsOneWidget);
    expect(find.text('١٠٠ من ٦١ صفحة'), findsOneWidget);
  });

  testWidgets('v4 achievements after the khatma', (tester) async {
    await setupView(tester);
    late AppState state;
    await tester.runAsync(() async {
      state = await seed();
      await state.logManualSession(pages: 1, prayer: 'isha', durationSecs: 60);
    });
    await tester.pumpWidget(wrap(
      state,
      const SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: AchievementsWidget(),
      ),
    ));
    await shot(tester, 'v4_achievements');
  });
}

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}
