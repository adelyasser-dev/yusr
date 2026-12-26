import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/hifz/hifz_screen.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/features/settings/settings_screen.dart';
import 'package:khatma_pro/features/tasmee/tasmee_screen.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// الاختبار ده بيدوس على السطر فعلًا ويتأكد إنه بيفتح الشاشة.
/// اتعمل بعد عطل 1.10.28: شاشات موجودة ومفيش باب يوصلها.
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
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: SettingsScreen()),
          ),
        ),
      );

  /// بيدوس على «افتح» جوه صف «الخطة والهدف» (الصف نفسه مش زرار).
  Future<void> openPlan(WidgetTester tester) async {
    final open = find.descendant(
      of: find.byKey(const Key('settings-plan-row')),
      matching: find.text('افتح'),
    );
    expect(open, findsOneWidget, reason: 'صف «الخطة والهدف» مش فيه «افتح»');
    await tester.tap(open);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
  }

  Future<void> tapRow(WidgetTester tester, String label) async {
    final row = find.text(label).first;
    expect(row, findsOneWidget, reason: 'السطر «$label» مش موجود في الإعدادات');
    await tester.scrollUntilVisible(row, 120,
        scrollable: find.byType(Scrollable).first);
    final open = find.descendant(
      of: find.ancestor(of: row, matching: find.byType(Row)).first,
      matching: find.text('افتح'),
    );
    await tester.tap(open.first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
  }

  // في الهيكل الجديد (1.11.0) التسميع وخطة الحفظ اتنقلوا جوه شاشة
  // «الخطة والهدف»، فالدوس بقى: الإعدادات ← الخطة والهدف ← التسميع.
  testWidgets('الخطة والهدف ← التسميع بيفتح شاشة التسميع', (tester) async {
    AppColors.palette = AppPalette.dark;
    final state = await boot();
    await tester.pumpWidget(wrap(state));
    await tester.pump();
    await openPlan(tester);
    await tapRow(tester, 'التسميع');
    expect(find.byType(TasmeeScreen), findsOneWidget);
  });

  testWidgets('الخطة والهدف ← خطة الحفظ بيفتح شاشة الخطة', (tester) async {
    AppColors.palette = AppPalette.dark;
    final state = await boot();
    await tester.pumpWidget(wrap(state));
    await tester.pump();
    await openPlan(tester);
    await tapRow(tester, 'خطة الحفظ');
    expect(find.byType(HifzScreen), findsOneWidget);
  });
}
