import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/home/home_screen.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/spiritual_assistant_service.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// الختمة اللي خلصت لازم تفتح باب اللي بعدها:
/// الكارت بيظهر بمجرد ما الختمة تخلص (ولو الخطة لسه شغالة)، وفيه زرار
/// بيبدأ ختمة جديدة بنفس الخطة من النهاردة، وبعدها الشاشة بترجع لليومي.
void main() {
  late AppState state;

  setUpAll(() async {
    // خطوط التطبيق: من غيرها مقاسات النص في الاختبار مختلفة والتخطيط بيتزنق.
    for (final f in <List<String>>[
      ['Amiri', 'assets/fonts/AmiriQuran-Regular.ttf'],
      ['IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf'],
      ['IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf'],
    ]) {
      final file = File(f[1]);
      if (!file.existsSync()) continue;
      final loader = FontLoader(f[0])
        ..addFont(Future<ByteData>.value(
            ByteData.view(file.readAsBytesSync().buffer)));
      await loader.load();
    }

    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    await SpiritualAssistantService.init();

    final now = DateTime.now();
    final today = '${now.year}-${now.month.toString().padLeft(2, '0')}'
        '-${now.day.toString().padLeft(2, '0')}';
    await StorageService.saveAllLogs(<String, DailyLog>{
      today: DailyLog.empty(today, 2).addSession(ReadingSession(
        id: 'seed-today',
        dateKey: today,
        ramadanDay: 2,
        pagesRead: 604,
        prayer: 'isha',
        mode: 'manual',
        durationSecs: 7200,
        createdAt: now,
      )),
    });
    await StorageService.saveKhatmas(<Khatma>[
      Khatma(
        id: 'k1',
        startedAt: now.subtract(const Duration(hours: 3)),
        finishedAt: now,
        pagesRead: 604,
        intention: 'ختمة لنفسي',
      ),
      Khatma(id: 'k2', startedAt: now, pagesRead: 0),
    ]);
    await StorageService.saveAwaitingNextKhatma(true);

    state = AppState();
    await state.init();
    await state.updateSettings(state.settings.copyWith(
      planStart: now.subtract(const Duration(days: 1)),
      planDays: 10,
      planName: 'الخطة',
    ));
    // updateSettings مش بيمسح الدعوة، بس بنتأكد إنها لسه شغالة.
    await StorageService.saveAwaitingNextKhatma(true);
  });

  Widget wrap() => ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: HomeScreen(onOpenSettings: () {})),
          ),
        ),
      );

  testWidgets('finishing a khatma mid-plan opens the next one', (tester) async {
    AppColors.palette = AppPalette.light;
    tester.view.physicalSize = const Size(1179, 3200);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    // الكارت ظهر رغم إن الخطة لسه في يومها التاني.
    expect(find.text('الختمة اللي جاية'), findsOneWidget);
    expect(find.text('ابدأ ختمة جديدة'), findsOneWidget);
    // ومفيش سطر جدول بيلومه على خطة خلصت.
    expect(find.textContaining('المفروض تكون خلصت'), findsNothing);

    final before = state.activeKhatma!.startedAt;

    await tester.ensureVisible(find.text('ابدأ ختمة جديدة'));
    await tester.tap(find.text('ابدأ ختمة جديدة'));
    // بدء الختمة بيحفظ على القرص، والحفظ ده مابيكمّلش جوه الـfake async —
    // فـpumpAndSettle بيقف على المؤشر اللي مستنيه. بنسيب وقت حقيقي يعدّي
    // وبعدها بنـpump ثابت بدل ما نستنى «كل حاجة سكنت».
    await tester.pump();
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // بدأت فعلًا: العلم اتشال، والختمة المفتوحة بقت من النهاردة،
    // والشاشة رجعت لليومي.
    expect(state.awaitingNextKhatma, isFalse);
    expect(state.activeKhatma!.startedAt.isAfter(before), isTrue);
    expect(find.text('الختمة اللي جاية'), findsNothing);

    // كارت الخطة بقى بيعدّ صفحات الختمة الجديدة، مش كل الصفحات القديمة:
    // ٠ من ٦٠٤ و٠٪ و٦٠٤ متبقي. ده اللي كان بيخلي الشاشة تقف عند ١٠٠٪.
    expect(find.textContaining('٠ من ٦٠٤ صفحة'), findsOneWidget);
    expect(find.text('٠٪'), findsOneWidget);
    expect(find.text('100٪'), findsNothing);
    expect(find.textContaining('المفروض تكون خلصت'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('the next khatma completes at its own 604 pages', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    await SpiritualAssistantService.init();
    final now = DateTime.now();
    await StorageService.saveKhatmas(<Khatma>[
      Khatma(
        id: 'k1',
        startedAt: now.subtract(const Duration(days: 2)),
        finishedAt: now.subtract(const Duration(days: 1)),
        pagesRead: 604,
      ),
      Khatma(id: 'k2', startedAt: now, pagesRead: 0),
    ]);
    await StorageService.saveAwaitingNextKhatma(false);
    final fresh = AppState();
    await fresh.init();
    await fresh.updateSettings(fresh.settings.copyWith(
      planStart: now,
      planDays: 10,
      planName: 'الخطة',
    ));

    expect(fresh.currentKhatmaPages, 0);
    expect(fresh.remainingPages, 604);

    // ٦٠٤ صفحة في الختمة الجديدة = ختمة كاملة، مش ١٢٠٨ زي الأول.
    final err = await fresh.logManualSession(
        pages: 604, prayer: 'isha', durationSecs: 3600);
    expect(err, isNull);
    expect(fresh.finishedKhatmas.length, 2);
    expect(fresh.awaitingNextKhatma, isTrue);
    expect(fresh.currentKhatmaPages, 0);
  });
}
