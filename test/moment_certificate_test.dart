import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/features/analytics/khatma_dua_card.dart';
import 'package:khatma_pro/shared/widgets/common_widgets.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/home/home_screen.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// لحظة الختم: كارت الدعاء، وزرار «شارك الدعاء»، وتحته زرار «شهادة الختمة».
/// الاختبار ده بيمنع أي حاجة منهم تختفي أو تتقدّم أو يتغيّر شكلها بالغلط.
void main() {
  late AppState state;

  setUpAll(() async {
    // خطوط التطبيق نفسها: من غيرها مقاسات النص مختلفة والكارت بيبان مزنوق.
    for (final f in <List<String>>[
      ['Amiri', 'assets/fonts/AmiriQuran-Regular.ttf'],
      ['ArefRuqaa', 'assets/fonts/ArefRuqaa-Regular.ttf'],
      ['IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf'],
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

    final now = DateTime.now();
    final logs = <String, DailyLog>{};
    var day = 1;
    for (var back = 39; back >= 1; back--) {
      final d = now.subtract(Duration(days: back));
      final k = '${d.year}-${d.month.toString().padLeft(2, '0')}'
          '-${d.day.toString().padLeft(2, '0')}';
      logs[k] = DailyLog.empty(k, day).addSession(ReadingSession(
        id: 'seed-$k',
        dateKey: k,
        ramadanDay: day,
        pagesRead: 15,
        prayer: 'isha',
        mode: 'manual',
        durationSecs: 900,
        createdAt: d,
      ));
      day++;
    }
    await StorageService.saveAllLogs(logs);

    await StorageService.saveKhatmas(<Khatma>[
      Khatma(
        id: 'k1',
        startedAt: now.subtract(const Duration(days: 40)),
        finishedAt: now.subtract(const Duration(days: 1)),
        pagesRead: 604,
        intention: 'صدقة جارية لوالدي رحمه الله',
      ),
    ]);

    state = AppState();
    await state.init();
    await state.updateSettings(state.settings.copyWith(
      planStart: now.subtract(const Duration(days: 40)),
      planDays: 30,
      planName: 'ختمة الشهر',
    ));
  });

  Widget wrap() => ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: ThemeMode.light,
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

  testWidgets('completion moment keeps the certificate under the dua share',
      (tester) async {
    AppColors.palette = AppPalette.light;
    tester.view.physicalSize = const Size(1179, 2950);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    // الاتنين موجودين، والشهادة تحت المشاركة.
    expect(find.text('شارك الدعاء'), findsOneWidget);
    expect(find.text('شهادة الختمة'), findsOneWidget);
    final shareY = tester.getTopLeft(find.text('شارك الدعاء')).dy;
    final certY = tester.getTopLeft(find.text('شهادة الختمة')).dy;
    expect(certY, greaterThan(shareY));

    // نفس العرض: الاتنين على عرض الكارت، فمفيش زرار مزنوق تحت واحد عريض.
    final shareW = tester.getSize(find.byType(DuaShareButton)).width;
    final certW = tester
        .getSize(find.ancestor(
            of: find.text('شهادة الختمة'), matching: find.byType(GoldBtn)))
        .width;
    expect(certW, closeTo(shareW, 1.0));

    // وبيفتح شاشة الشهادة، والتصدير موجود فيها.
    await tester.ensureVisible(find.text('شهادة الختمة'));
    await tester.tap(find.text('شهادة الختمة'));
    await tester.pumpAndSettle();
    expect(find.text('حفظ ومشاركة الصورة'), findsOneWidget);
    expect(find.text('إظهار النيّة على الشهادة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
