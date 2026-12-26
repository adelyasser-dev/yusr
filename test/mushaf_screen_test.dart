import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/shared/services/launch_service.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/features/reading/digital/mushaf_screen.dart';
import 'package:khatma_pro/features/reading/digital/quran_repository.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// اختبار تشغيل شاشة المصحف: بتتأكد إن الصفحة بتترسم من غير أي استثناء
/// (overflow، asset ناقص، خط مش موجود…) على صفحة أولى وقصيرة وزحمة.
void main() {
  setUpAll(() async {
    QuranRepository.instance.loadFromText(
      File('assets/quran/mushaf.dat').readAsStringSync(),
    );
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
  });

  Future<void> pumpMushaf(WidgetTester tester, int page) async {
    final state = AppState();
    await state.init();

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: MushafScreen(startPage: page),
        ),
      ),
    );

    // تحميل الأصول + أول frame
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
  }

  // الفتح من إشعار أذان: الشاشة اللي المفروض تبان هي شاشة الأذان، مش سؤال
  // «متابعة القراءة» فوقها.
  Future<void> pumpNoStartPage(WidgetTester tester) async {
    final state = AppState();
    await state.init();
    state.setCurrentPage(50);
    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const MushafScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('فتح عادي: سؤال متابعة القراءة بيظهر', (tester) async {
    LaunchService.launchedFromAlarm = false;
    await pumpNoStartPage(tester);
    expect(find.text('متابعة القراءة'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('فتح من إشعار أذان: مفيش سؤال متابعة القراءة', (tester) async {
    LaunchService.launchedFromAlarm = true;
    addTearDown(() => LaunchService.launchedFromAlarm = false);
    await pumpNoStartPage(tester);
    expect(find.text('متابعة القراءة'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('صفحة ١ (الفاتحة) بتترسم من غير أخطاء', (tester) async {
    await pumpMushaf(tester, 1);

    expect(tester.takeException(), isNull);
    expect(find.textContaining('سورة الفاتحة'), findsWidgets);

    // تنظيف المؤقتات
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('صفحة ٦٠٤ (الناس) بتترسم من غير أخطاء', (tester) async {
    await pumpMushaf(tester, 604);

    expect(tester.takeException(), isNull);
    expect(find.textContaining('سورة الناس'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('صفحة ٢ (البقرة — زحمة) بتترسم من غير أخطاء', (tester) async {
    await pumpMushaf(tester, 2);

    expect(tester.takeException(), isNull);
    expect(find.textContaining('سورة البقرة'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('مفيش أي طلب شبكة — النص جاي من الأصل المضمّن',
      (tester) async {
    await pumpMushaf(tester, 3);
    expect(tester.takeException(), isNull);

    // لو كان في طلب شبكة كان هيظهر كـ HttpOverrides أو Image.network
    expect(find.byType(Image), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
