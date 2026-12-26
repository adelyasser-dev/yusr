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

/// بطاقة الختمة في الرئيسية لازم تعرض القراءة الفعلية، مش حساب بالتقويم.
/// الخطة هنا ٣٠ يوم بدأت قبل ٣ أيام (يوم ٤)، والسجل ٤ أيام × ١٨ صفحة = ٧٢.
/// الحساب القديم كان بيطلع ٤/٣٠ × ٦٠٤ = ٨١ صفحة و١٣٪ — الاختبار ده بيمنعه يرجع.
void main() {
  late AppState state;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();

    final now = DateTime.now();
    final logs = <String, DailyLog>{};
    var day = 1;
    for (var back = 3; back >= 0; back--) {
      final d = now.subtract(Duration(days: back));
      final key = '${d.year}-${d.month.toString().padLeft(2, '0')}'
          '-${d.day.toString().padLeft(2, '0')}';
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

    state = AppState();
    await state.init();
    await state.updateSettings(state.settings.copyWith(
      planStart: now.subtract(const Duration(days: 3)),
      planDays: 30,
      planName: 'ختمة الشهر',
    ));
  });

  testWidgets('home khatma card shows logged pages, not calendar pace',
      (tester) async {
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

    // القراءة الفعلية = نفس رقم شاشة الإحصائيات
    expect(state.allPages, 72);
    // الكارت بقى سطر واحد فيه رقم الختمة والمتبقي (شكل الموكاب)، والقوس
    // بقى لورد النهاردة بدل الختمة كلها — فنفس الرقمين لسه على الشاشة.
    expect(find.textContaining('٧٢ من ٦٠٤ صفحة'), findsOneWidget);
    // المتبقي = ٦٠٤ − ٧٢
    expect(find.textContaining('المتبقي ٥٣٢'), findsOneWidget);

    // حساب التقويم مسموح في سطر الجدول بس، ومش في أي رقم من التلاتة
    expect(find.text('٨١ من ٦٠٤ صفحة'), findsNothing);
    expect(find.text('13٪'), findsNothing);
    expect(find.text('٥٢٣'), findsNothing);
    // وهو متقدم على الخطة سطر الجدول مبيظهرش أصلاً (مفيش لوم في غير محله)
    expect(find.textContaining('الجدول:'), findsNothing);
  });
}
