import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/adhkar/adhkar_screen.dart';
import 'package:khatma_pro/features/analytics/analytics_screen.dart';
import 'package:khatma_pro/features/home/home_screen.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/features/reading/digital/mushaf_screen.dart';
import 'package:khatma_pro/features/settings/settings_screen.dart';
import 'package:khatma_pro/main.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// الهيكل الجديد: أربع تابات، والإعدادات شاشة من الترس، والرجوع بيرجع لنفس
/// التاب.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<AppState> boot() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    final s = AppState();
    await s.init();
    return s;
  }

  Widget wrap(AppState state) => ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.dark,
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const MainScaffold(),
        ),
      );

  testWidgets('أربع تابات، كل واحدة بتفتح شاشتها', (tester) async {
    AppColors.palette = AppPalette.dark;
    final state = await boot();
    await tester.pumpWidget(wrap(state));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // التاب الافتراضي
    expect(find.byType(HomeScreen), findsOneWidget);

    // المصحف
    await tester.tap(find.text('المصحف'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(MushafScreen), findsOneWidget);

    // الأذكار
    await tester.tap(find.text('الأذكار'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(AdhkarScreen), findsOneWidget);

    // تقدمي
    await tester.tap(find.text('تقدمي'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(AnalyticsScreen), findsOneWidget);
  });

  testWidgets('الترس بيفتح الإعدادات، والرجوع بيرجع لنفس التاب', (tester) async {
    AppColors.palette = AppPalette.dark;
    final state = await boot();
    await tester.pumpWidget(wrap(state));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // نروح لتاب تقدمي الأول عشان نتأكد إن الرجوع بيرجع لنفس التاب
    await tester.tap(find.text('تقدمي'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(AnalyticsScreen), findsOneWidget);

    await tester.tap(find.byKey(const Key('settings-gear')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(SettingsScreen), findsOneWidget);

    // الرجوع من شريط التطبيق
    await tester.tap(find.byType(BackButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(SettingsScreen), findsNothing);
    expect(find.byType(AnalyticsScreen), findsOneWidget);
  });

  testWidgets('الترس موجود على كل التابات', (tester) async {
    AppColors.palette = AppPalette.dark;
    final state = await boot();
    await tester.pumpWidget(wrap(state));
    await tester.pump();
    for (final tab in <String>['الرئيسية', 'المصحف', 'الأذكار', 'تقدمي']) {
      await tester.tap(find.text(tab));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.byKey(const Key('settings-gear')), findsOneWidget,
          reason: 'الترس مش موجود على تاب $tab');
    }
  });
}
