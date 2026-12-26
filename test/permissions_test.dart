import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/permissions/first_run_permissions.dart';
import 'package:khatma_pro/shared/services/device_state.dart';

/// شاشة الأذونات: بتقرا الحالة الحقيقية من النظام، فمابتعرضش زرار سماح
/// لحاجة متفعّلة، وبتقول «مش محتاجها» على النسخ اللي مالهاش الإذن ده.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpStep(WidgetTester tester, int step) async {
    AppColors.palette = AppPalette.dark;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      // مفتاح مختلف كل مرة: من غيره الـState القديم بيفضل عايش والخطوة
      // اللي في وشه ما بتتغيّرش.
      home: FirstRunPermissions(
          key: ValueKey<int>(step), onDone: () {}, initialStep: step),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    FirstRunPermissions.debugLocation = () async => LocationPermission.whileInUse;
  });

  tearDown(() {
    DeviceState.debugSnapshot = null;
    FirstRunPermissions.debugLocation = null;
  });

  testWidgets('الكل متفعّل: مفيش زرار سماح خالص', (tester) async {
    DeviceState.debugSnapshot = () async => <String, dynamic>{
          'sdkInt': 35,
          'notificationsAllowed': true,
          'exactAlarmsAllowed': true,
          'fullScreenAllowed': true,
          'batteryOptimized': false,
          'interruptionFilter': 0,
        };

    await pumpStep(tester, 1); // الإشعارات
    expect(find.text('متفعّل'), findsOneWidget);
    expect(find.text('اسمح بالإشعارات'), findsNothing);

    await pumpStep(tester, 2); // الشاشة الكاملة
    expect(find.text('متفعّل'), findsOneWidget);
    expect(find.text('اسمح بالشاشة الكاملة'), findsNothing);

    await pumpStep(tester, 4); // عدم الإزعاج: الفلتر ٠ = مفيش
    expect(find.text('متفعّل'), findsOneWidget);
    expect(find.text('افتح إعدادات عدم الإزعاج'), findsNothing);
  });

  testWidgets('الممنوع: بيقول محتاج إذن وبيطلع الزرار الصح', (tester) async {
    DeviceState.debugSnapshot = () async => <String, dynamic>{
          'sdkInt': 35,
          'notificationsAllowed': false,
          'exactAlarmsAllowed': false,
          'fullScreenAllowed': false,
          'batteryOptimized': true,
          'interruptionFilter': 3,
        };

    await pumpStep(tester, 2);
    expect(find.text('محتاج إذن منك'), findsOneWidget);
    expect(find.text('اسمح بالشاشة الكاملة'), findsOneWidget);

    await pumpStep(tester, 3);
    expect(find.text('اسمح بالتنبيه المضبوط'), findsOneWidget);

    await pumpStep(tester, 4);
    expect(find.text('افتح إعدادات عدم الإزعاج'), findsOneWidget);

    await pumpStep(tester, 5);
    expect(find.text('افتح إعدادات البطارية'), findsOneWidget);
  });

  testWidgets('أندرويد ١٣: الشاشة الكاملة مش موجودة أصلاً', (tester) async {
    DeviceState.debugSnapshot = () async => <String, dynamic>{
          'sdkInt': 33,
          'notificationsAllowed': true,
          'exactAlarmsAllowed': true,
          'fullScreenAllowed': false,
          'batteryOptimized': false,
          'interruptionFilter': 0,
        };

    // على أندرويد ١٣ الشاشة الكاملة مش موجودة كإذن، فالخطوة بتتشال خالص:
    // المستخدم مايشوفش أي كلام عن نسخ أندرويد.
    await pumpStep(tester, 0);
    expect(find.text('الموقع'), findsOneWidget);
    // بنمشي لقدام ونلف على كل الخطوات الظاهرة.
    for (var i = 0; i < 8; i++) {
      expect(find.text('مش محتاجها على النسخة دي من أندرويد'), findsNothing);
      expect(find.text('اسمح بالشاشة الكاملة'), findsNothing);
      final next = find.text('اللي بعده');
      if (next.evaluate().isEmpty) break; // آخر خطوة ظاهرة
      await tester.tap(next);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
    }
  });

  testWidgets('الحالة مش معروفة: مابندّعيش إنها متفعّلة', (tester) async {
    // قناة النظام مردّتش (نسخة قديمة أو محاكي).
    DeviceState.debugSnapshot = () async => <String, dynamic>{};

    await pumpStep(tester, 2);
    expect(find.text('مش عارفين نقرا الحالة'), findsOneWidget);
    expect(find.text('اسمح بالشاشة الكاملة'), findsOneWidget);
  });

  testWidgets('«تخطّي» بيقفل ومابيرجعش تاني', (tester) async {
    DeviceState.debugSnapshot = () async => <String, dynamic>{'sdkInt': 35};
    var done = false;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: FirstRunPermissions(onDone: () => done = true),
    ));
    await tester.pump();
    await tester.tap(find.text('تخطّي'));
    await tester.pump();
    expect(done, isTrue);
    expect(await FirstRunPermissions.wasShown(), isTrue);
  });
}
