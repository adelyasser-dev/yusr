import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/home/home_screen.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// ورد اليوم لازم يتقاس بالختمة المفتوحة، مش بإجمالي عمر المستخدم.
/// الختمة اللي خلصت النهاردة بتسيب صفحاتها في سجل النهاردة، ولو اتقرت
/// كده على ختمة جديدة بيقولها «أتممت ورد اليوم» وهي على صفر.
void main() {
  String keyFor(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<AppState> boot({
    required Map<String, DailyLog> logs,
    required List<Khatma> khatmas,
  }) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    await StorageService.saveAllLogs(logs);
    await StorageService.saveKhatmas(khatmas);
    final state = AppState();
    await state.init();
    await state.updateSettings(state.settings.copyWith(
      planStart: DateTime.now(),
      planDays: 10,
      planName: 'ختمة الأسبوع',
    ));
    return state;
  }

  Future<void> render(WidgetTester tester, AppState state) async {
    AppColors.palette = AppPalette.light;
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(
        theme: AppTheme.light,
        locale: const Locale('ar'),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(body: HomeScreen(onOpenSettings: () {})),
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('a fresh khatma reads 0 of 61 at 0% with no «أتممت»',
      (tester) async {
    final now = DateTime.now();
    final today = keyFor(now);
    // ختمة خلصت النهاردة: ٦٠٤ صفحة مسجلة في سجل النهاردة نفسه
    final logs = <String, DailyLog>{
      today: DailyLog.empty(today, 1).addSession(ReadingSession(
        id: 'seed-done',
        dateKey: today,
        ramadanDay: 1,
        pagesRead: 604,
        prayer: 'isha',
        mode: 'manual',
        durationSecs: 3600,
        createdAt: now,
      )),
    };
    late final AppState state;
    await tester.runAsync(() async {
      state = await boot(logs: logs, khatmas: [
        Khatma(
          id: 'k-old',
          startedAt: now.subtract(const Duration(days: 9)),
          finishedAt: now,
          pagesRead: 604,
        ),
        Khatma(id: 'k-new', startedAt: now, pagesRead: 0),
      ]);
    });

    await render(tester, state);

    expect(state.todayKhatmaPages, 0);
    expect(find.text('٠ من ٦١ صفحة'), findsOneWidget);
    expect(find.text('٠%'), findsOneWidget);
    expect(find.text('أتممت ورد اليوم!'), findsNothing);
    expect(find.text('المتبقي: ٦١ صفحة'), findsOneWidget);
  });

  testWidgets('after logging 100 pages today the bar reads 100 of 61',
      (tester) async {
    final now = DateTime.now();
    final today = keyFor(now);
    final logs = <String, DailyLog>{
      today: DailyLog.empty(today, 1).addSession(ReadingSession(
        id: 'seed-done',
        dateKey: today,
        ramadanDay: 1,
        pagesRead: 604,
        prayer: 'isha',
        mode: 'manual',
        durationSecs: 3600,
        createdAt: now,
      )),
    };
    late final AppState state;
    await tester.runAsync(() async {
      state = await boot(logs: logs, khatmas: [
        Khatma(
          id: 'k-old',
          startedAt: now.subtract(const Duration(days: 9)),
          finishedAt: now,
          pagesRead: 604,
        ),
        Khatma(id: 'k-new', startedAt: now, pagesRead: 0),
      ]);
    });

    // من نفس مسار التطبيق: تسجيل ورد يدوي
    await tester.runAsync(
        () => state.logManualSession(pages: 100, prayer: 'isha', durationSecs: 900));

    await render(tester, state);

    expect(state.todayKhatmaPages, 100);
    expect(find.text('١٠٠ من ٦١ صفحة'), findsOneWidget);
    expect(find.text('أتممت ورد اليوم!'), findsOneWidget);
  });

  testWidgets('the bar resets when the date rolls over', (tester) async {
    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));
    final yKey = keyFor(yesterday);
    final logs = <String, DailyLog>{
      yKey: DailyLog.empty(yKey, 1).addSession(ReadingSession(
        id: 'seed-y',
        dateKey: yKey,
        ramadanDay: 1,
        pagesRead: 61,
        prayer: 'isha',
        mode: 'manual',
        durationSecs: 900,
        createdAt: yesterday,
      )),
    };
    late final AppState state;
    await tester.runAsync(() async {
      state = await boot(logs: logs, khatmas: [
        Khatma(
          id: 'k-open',
          startedAt: yesterday,
          pagesRead: 61,
        ),
      ]);
    });

    await render(tester, state);

    expect(state.todayKhatmaPages, 0);
    expect(find.text('٠ من ٦١ صفحة'), findsOneWidget);
    expect(find.text('المتبقي: ٦١ صفحة'), findsOneWidget);
    expect(find.text('أتممت ورد اليوم!'), findsNothing);
  });
}
