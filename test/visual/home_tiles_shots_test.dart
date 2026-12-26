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
import 'package:khatma_pro/features/adhkar/adhkar_screen.dart';
import 'package:khatma_pro/features/hadith/hadith_home_screen.dart';
import 'package:khatma_pro/features/settings/settings_screen.dart';
import 'package:khatma_pro/features/analytics/worship_tab.dart';
import 'package:khatma_pro/features/home/home_screen.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/shared/services/day_boundary.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// رندر ٣٦٠ للرئيسية الجديدة، وشاشة الأذكار، وشاشة الحديث بعد توحيد الكروت.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const outDir = '/tmp/home_shots';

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

  testWidgets('الرئيسية الجديدة على ٣٦٠', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 2280);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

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
        () => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.takeException(), isNull, reason: 'مفيش overflow');
    final headerSize = tester.getSize(find.byKey(const Key('home-header')));
    // ignore: avoid_print
    print('HEADER_NEW ${headerSize.height.toStringAsFixed(1)}dp');
    // الشبكة الجديدة: بوكسات صغيرة بأسماء مختصرة.
    expect(find.text('الفوائت'), findsOneWidget);
    expect(find.text('الورد'), findsOneWidget);
    expect(find.text('الحديث'), findsOneWidget);
    expect(find.text('التلاوة'), findsOneWidget);
    await shot(tester, key, 'home-360');
  });

  testWidgets('ارتفاع الهيدر القديم للمقارنة', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 900);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final state = await boot();
    final key = GlobalKey();
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light,
          debugShowCheckedModeBanner: false,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              backgroundColor: AppColors.bg,
              body: RepaintBoundary(
                key: key,
                child: Container(
                  // نفس كود ١.١٣٫٣٢ بالحرف: حشو ٥٦/٢٠ ونفس المقاسات.
                  padding: const EdgeInsets.fromLTRB(20, 56, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('﷽',
                          style: TextStyle(
                              fontFamily: 'Amiri',
                              fontSize: 15,
                              height: 1.6,
                              color: AppColors.gold)),
                      const SizedBox(height: 4),
                      Text('يَسِر', style: AppTextStyles.headline1),
                      Text('تابع ختمك في خطتك',
                          style: AppTextStyles.bodyMuted),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final oldSize = tester.getSize(find.byKey(key));
    // ignore: avoid_print
    print('HEADER_OLD ${oldSize.height.toStringAsFixed(1)}dp');
  });

  testWidgets('شاشة الأذكار على ٣٦٠', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 2280);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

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
              body: const AdhkarScreen(),
            ),
          ),
        ),
      ),
    );
    // تحميل الأذكار بيقرا ملفات كتير؛ بنسيب دورة كاملة لكل ملف.
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 400)));
      await tester.pump();
    }

    expect(tester.takeException(), isNull, reason: 'مفيش overflow');
    expect(find.text('الأذكار'), findsOneWidget);
    await shot(tester, key, 'adhkar-360');
  });

  testWidgets('شاشة الإعدادات على ٣٦٠', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 2280);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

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
          home: RepaintBoundary(key: key, child: const SettingsScreen()),
        ),
      ),
    );
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 250)));
      await tester.pump();
    }
    expect(tester.takeException(), isNull, reason: 'مفيش overflow');
    await shot(tester, key, 'settings-360');
  });

  testWidgets('تبويب تقدمي على ٣٦٠', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 2280);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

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
              body: WorshipTab(footer: const SizedBox.shrink()),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 400)));
      await tester.pump();
    }
    expect(tester.takeException(), isNull, reason: 'مفيش overflow');
    await shot(tester, key, 'progress-360');
  });

  testWidgets('شاشة الحديث على ٣٦٠', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 2280);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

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
          home: RepaintBoundary(key: key, child: const HadithHomeScreen()),
        ),
      ),
    );
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(tester.takeException(), isNull, reason: 'مفيش overflow');
    await shot(tester, key, 'hadith-360');
  });
}
