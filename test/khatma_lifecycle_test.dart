import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/constants/app_constants.dart';
import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/home/khatma_history_widget.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/spiritual_assistant_service.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// دورة حياة الختمة من أولها لآخرها: ختمة، ختمة تانية، وكل عدّاد في الطريق.
/// أي عدّاد بيقرا من المصدر الغلط (مجموع كل الصفحات بدل الختمة المفتوحة)
/// بيسقط هنا.

Future<AppState> _freshState({
  int planDays = 10,
  DateTime? planStart,
  List<Khatma> khatmas = const <Khatma>[],
  Map<String, DailyLog> logs = const <String, DailyLog>{},
  bool awaiting = false,
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  await StorageService.init();
  await SpiritualAssistantService.init();
  await StorageService.saveAllLogs(logs);
  await StorageService.saveKhatmas(khatmas);
  await StorageService.saveAwaitingNextKhatma(awaiting);
  final s = AppState();
  await s.init();
  await s.updateSettings(s.settings.copyWith(
    planStart: planStart ?? DateTime.now(),
    planDays: planDays,
    planName: 'الخطة',
  ));
  return s;
}

String _dayKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

void main() {
  test('two khatmas in a row: every counter follows the open khatma', () async {
    final now = DateTime.now();
    final s = await _freshState(khatmas: <Khatma>[
      Khatma(id: 'k1', startedAt: now, pagesRead: 0),
    ]);

    // البداية: ختمة واحدة مفتوحة على صفر.
    expect(s.currentKhatmaPages, 0);
    expect(s.remainingPages, 604);
    expect(s.monthlyPct, 0);
    expect(s.khatmasCompleted, 0);
    expect(s.awaitingNextKhatma, isFalse);
    expect(s.allPages, 0);

    // ٣٠٠ صفحة في الختمة الأولى.
    expect(await s.logManualSession(pages: 300, prayer: 'isha', durationSecs: 600),
        isNull);
    expect(s.currentKhatmaPages, 300);
    expect(s.remainingPages, 304);
    expect(s.allPages, 300);
    expect(s.monthlyPct.round(), 50);
    expect(s.khatmasCompleted, 0);

    // ٣٠٤ كمان = ختمة كاملة.
    expect(await s.logManualSession(pages: 304, prayer: 'isha', durationSecs: 600),
        isNull);
    expect(s.khatmasCompleted, 1);
    expect(s.awaitingNextKhatma, isTrue);
    expect(s.finishedKhatmas.single.pagesRead, 604);
    expect(s.currentKhatmaPages, 0, reason: 'الختمة الجديدة بتبدأ من صفر');
    expect(s.remainingPages, 604, reason: 'المتبقي بيعدّ الختمة الجديدة');
    expect(s.monthlyPct, 0, reason: 'النسبة للختمة المفتوحة مش للتاريخ');
    expect(s.allPages, 604, reason: 'المقروء الكلي بيفضل تاريخ');

    // نبدأ اللي بعدها. (في الاختبار الإشعارات مقفولة، فبيرجع تحذير —
    // المهم إن الحالة اتغيّرت.)
    final warn = await s.startNextKhatma();
    expect(warn, anyOf(isNull, contains('الإشعارات')));
    expect(s.awaitingNextKhatma, isFalse);
    expect(s.khatmasCompleted, 1);
    expect(s.currentKhatmaPages, 0);
    expect(s.remainingPages, 604);

    // ونقرا فيها.
    expect(await s.logManualSession(pages: 100, prayer: 'isha', durationSecs: 600),
        isNull);
    expect(s.currentKhatmaPages, 100);
    expect(s.remainingPages, 504);
    expect(s.allPages, 704, reason: 'المقروء الكلي اتزود');
    expect(s.khatmasCompleted, 1, reason: 'لسه ما خلصتش');

    // ونخلصها هي كمان: ٥٠٤ صفحة كفاية، مش ٦٠٤ تانيين.
    expect(await s.logManualSession(pages: 504, prayer: 'isha', durationSecs: 600),
        isNull);
    expect(s.khatmasCompleted, 2);
    expect(s.awaitingNextKhatma, isTrue);
    expect(s.currentKhatmaPages, 0);
    expect(s.allPages, 1208);
  });

  test('the completion fires at 604 of the open khatma, not of lifetime pages',
      () async {
    final now = DateTime.now();
    final s = await _freshState(khatmas: <Khatma>[
      Khatma(
        id: 'k0',
        startedAt: now.subtract(const Duration(days: 3)),
        finishedAt: now.subtract(const Duration(days: 2)),
        pagesRead: 604,
      ),
      Khatma(id: 'k1', startedAt: now, pagesRead: 0),
    ], logs: <String, DailyLog>{
      _dayKey(now.subtract(const Duration(days: 3))): DailyLog.empty(
              _dayKey(now.subtract(const Duration(days: 3))), 1)
          .addSession(ReadingSession(
        id: 'old',
        dateKey: _dayKey(now.subtract(const Duration(days: 3))),
        ramadanDay: 1,
        pagesRead: 604,
        prayer: 'isha',
        mode: 'manual',
        durationSecs: 600,
        createdAt: now.subtract(const Duration(days: 3)),
      )),
    });

    // عندنا ٦٠٤ صفحة في التاريخ، والختمة المفتوحة على صفر.
    expect(s.allPages, 604);
    expect(s.currentKhatmaPages, 0);

    await s.logManualSession(pages: 604, prayer: 'isha', durationSecs: 600);
    expect(s.khatmasCompleted, 2, reason: '٦٠٤ صفحة في الختمة المفتوحة');
    expect(s.awaitingNextKhatma, isTrue);
  });

  test('a plan shorter or longer than the mushaf still counts per khatma',
      () async {
    final short = await _freshState(
      planDays: 3,
      khatmas: <Khatma>[Khatma(id: 'k1', startedAt: DateTime.now())],
    );
    expect(short.dailyTarget, (604 / 3).ceil());
    await short.logManualSession(pages: 604, prayer: 'isha', durationSecs: 600);
    expect(short.khatmasCompleted, 1);

    final long = await _freshState(
      planDays: 60,
      khatmas: <Khatma>[Khatma(id: 'k1', startedAt: DateTime.now())],
    );
    expect(long.dailyTarget, (604 / 60).ceil());
    await long.logManualSession(pages: 604, prayer: 'isha', durationSecs: 600);
    expect(long.khatmasCompleted, 1);
  });

  test('closing and reopening the app keeps the khatma state', () async {
    final now = DateTime.now();
    final s = await _freshState(khatmas: <Khatma>[
      Khatma(id: 'k1', startedAt: now, pagesRead: 0),
    ]);
    await s.logManualSession(pages: 250, prayer: 'isha', durationSecs: 600);

    // إغلاق وفتح من جديد: نفس التخزين، حالة جديدة.
    final reopened = AppState();
    await reopened.init();
    expect(reopened.currentKhatmaPages, 250);
    expect(reopened.remainingPages, 354);
    expect(reopened.khatmasCompleted, 0);
    expect(reopened.awaitingNextKhatma, isFalse);
  });

  test('achievements heal on open when the store was empty', () async {
    final now = DateTime.now();
    final key = _dayKey(now);
    final s = await _freshState(
      khatmas: <Khatma>[
        Khatma(id: 'k1', startedAt: now, finishedAt: now, pagesRead: 604),
        Khatma(id: 'k2', startedAt: now, pagesRead: 0),
      ],
      logs: <String, DailyLog>{
        key: DailyLog.empty(key, 1).addSession(ReadingSession(
          id: 'seed',
          dateKey: key,
          ramadanDay: 1,
          pagesRead: 604,
          prayer: 'isha',
          mode: 'manual',
          durationSecs: 600,
          createdAt: now,
        )),
      },
    );

    // الفحص بيحصل في init، فالمخزن الفاضي بيتصلح لوحده.
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final ids = SpiritualAssistantService.loadAchievements().map((a) => a.id);
    expect(ids, contains('first_khatm'));
    expect(ids, contains('first_50_pages'));
    expect(s.khatmasCompleted, 1);
  });

  testWidgets('the stats screen can start the next khatma', (tester) async {
    AppColors.palette = AppPalette.light;
    final now = DateTime.now();
    late AppState s;
    await tester.runAsync(() async {
      s = await _freshState(
      khatmas: <Khatma>[
        Khatma(id: 'k1', startedAt: now, finishedAt: now, pagesRead: 604),
        Khatma(id: 'k2', startedAt: now, pagesRead: 0),
      ],
      awaiting: true,
      );
    });

    tester.view.physicalSize = const Size(1179, 1600);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: s,
      child: MaterialApp(
        theme: AppTheme.light,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: SingleChildScrollView(child: KhatmaHistoryWidget()),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('الختمة الجديدة'), findsOneWidget);
    expect(find.text('ابدأ الختمة'), findsOneWidget);

    await tester.tap(find.text('ابدأ الختمة'));
    // بدء الختمة بيحفظ على القرص؛ الحفظ ده مابيكمّلش جوه الـfake async،
    // فبنستنى وقت حقيقي قبل ما نتأكد إن الشاشة اتغيّرت.
    await tester.pump();
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)));
    await tester.pump(const Duration(milliseconds: 300));

    expect(s.awaitingNextKhatma, isFalse);
    expect(find.text('الختمة الحالية'), findsOneWidget);
    expect(find.text('ابدأ الختمة'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('history rows plus the open khatma add up to the lifetime total', () async {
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
      Khatma(id: 'k-open', startedAt: now.subtract(const Duration(days: 9)), pagesRead: 603),
    ]);
    final state = AppState();
    await state.init();
    await state.logManualSession(pages: 1, prayer: 'isha', durationSecs: 60);
    await state.startNextKhatma();
    await state.logManualSession(pages: 100, prayer: 'isha', durationSecs: 900);

    final fromKhatmas =
        state.khatmas.fold<int>(0, (sum, k) => sum + k.pagesRead);
    expect(fromKhatmas, state.allPages);
    expect(state.khatmasCompleted, 1);
    expect(state.finishedKhatmas.first.pagesRead, 604);
    expect(state.currentKhatmaPages, 100);
    expect(state.allPages, 704);
  });
}
