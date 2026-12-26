import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/adhkar/adhkar_wird_screen.dart';
import 'package:khatma_pro/features/hifz/hifz_screen.dart';
import 'package:khatma_pro/features/home/home_screen.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/features/settings/plan_screen.dart';
import 'package:khatma_pro/features/tasmee/tasmee_screen.dart';
import 'package:khatma_pro/core/utils/arabic_numbers.dart';
import 'package:khatma_pro/shared/widgets/common_widgets.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// الرئيسية الجديدة (موكاب ٠١): شريط صلاة، كارت الورد، تلات دوسات، آية اليوم.
/// الاختبار بيسأل السؤال اللي 1.10.28 فشل فيه: هل الدوسة بتفتح الشاشة
/// الصح فعلًا، ولا الزرار موجود ومش موصّل؟
void main() {
  late AppState state;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      // القاهرة — عشان شريط الصلاة يلاقي موقع ويحسب مواقيت حقيقية.
      'prayer_lat': 30.0444,
      'prayer_lng': 31.2357,
    });
    await StorageService.init();
    final now = DateTime.now();
    state = AppState();
    await state.init();
    await state.updateSettings(state.settings.copyWith(
      planStart: now.subtract(const Duration(days: 2)),
      planDays: 30,
      planName: 'ختمة الشهر',
    ));
  });

  Future<void> pumpHome(WidgetTester tester) async {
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
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('شريط الصلاة وكارت الورد والدوسات وآية اليوم ظاهرين',
      (tester) async {
    await pumpHome(tester);

    // كارت الصلاة الواحد: العدّاد، والخمس صلوات جواه بدل الشيت والدوسات.
    expect(find.text('الصلاة الجاية'), findsOneWidget);
    expect(find.textContaining('باقي'), findsOneWidget);
    for (final label in ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء']) {
      expect(find.text(label), findsWidgets, reason: '$label ناقصة من الشريط');
    }
    // الدوسات القديمة (المواقيت/القبلة/الأذان/التنبيهات) اتشالت عن قصد:
    // المواقيت بقت جوه الكارت، والجرس على كل صلاة.
    expect(find.text('المواقيت'), findsNothing);
    expect(find.text('الأذان'), findsNothing);

    // كارت الورد: رقم النهاردة ورقم الختمة.
    expect(find.textContaining('ورد اليوم:'), findsWidgets);
    expect(find.textContaining('من وردك'), findsOneWidget);
    expect(find.text('سجّل ورد اليوم'), findsOneWidget);

    // أربع دوسات.
    for (final label in ['خطة الورد', 'خطة الحفظ', 'تسميع', 'ورد الأذكار']) {
      expect(find.text(label), findsOneWidget, reason: 'دوسة $label ناقصة');
    }

    // آية اليوم: النص من mushaf.dat نفسه + اسم السورة.
    expect(find.text('آية اليوم'), findsOneWidget);
    expect(find.text('افتح الصفحة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('دوسة خطة الورد بتفتح شاشة الخطة', (tester) async {
    await pumpHome(tester);
    await tester.ensureVisible(find.text('خطة الورد'));
    await tester.tap(find.text('خطة الورد'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(PlanScreen), findsOneWidget);
    expect(find.text('الخطة والهدف'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('دوسة تسميع بتفتح شاشة التسميع', (tester) async {
    await pumpHome(tester);
    await tester.ensureVisible(find.text('تسميع'));
    await tester.tap(find.text('تسميع'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(TasmeeScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('دوسة ورد الأذكار بتفتح شاشة الورد', (tester) async {
    await pumpHome(tester);
    await tester.ensureVisible(find.text('ورد الأذكار'));
    await tester.tap(find.text('ورد الأذكار'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(AdhkarWirdScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('الصفحة بتتسكرول لآخرها، وآخر كارت مش محبوس تحت شريط التابات',
      (tester) async {
    await pumpHome(tester);

    // الرئيسية بتتسكرول فعلًا: أطول من الشاشة بكتير.
    final view = tester.widget<SingleChildScrollView>(
        find.byType(SingleChildScrollView).first);
    expect(view.padding, const EdgeInsets.only(bottom: 32),
        reason: 'الهامش السفلي لازم يعدّي ارتفاع شريط التابات');

    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    expect(position.maxScrollExtent, greaterThan(400));

    // بننزل لآخر الصفحة، وآخر كارت لازم يبقى ظاهر بالكامل فوق الشريط.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -4000));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(position.pixels, closeTo(position.maxScrollExtent, 1));
    expect(find.text('آية اليوم'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('صيغ العدّاد اللي بتظهر في شريط الصلاة', () {
    // نفس الدالة اللي الشريط بيستعملها: «باقي ...» + الناتج ده.
    expect(durationWords(1), 'دقيقة واحدة');
    expect(durationWords(5), 'خمس دقايق');
    expect(durationWords(55), '٥٥ دقيقة');
    expect(durationWords(60), 'ساعة');
    expect(durationWords(62), 'ساعة ودقيقتين');
    expect(durationWords(90), 'ساعة ونص');
    expect(durationWords(120), 'ساعتين');
    expect(durationWords(182), '٣ ساعات ودقيقتين');
  });

  testWidgets('دوسة خطة الحفظ بتفتح شاشة الحفظ', (tester) async {
    await pumpHome(tester);
    await tester.ensureVisible(find.text('خطة الحفظ'));
    await tester.tap(find.text('خطة الحفظ'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(HifzScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('الأربع دوسات بيدخلوا في صف واحد على ٣٦٠ نقطة من غير قص',
      (tester) async {
    // شاشة صغيرة زي أرخص تليفون: ٣٦٠ نقطة عرض.
    AppColors.palette = AppPalette.light;
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    // بنمسك كل الأخطاء ونفلترها: عايزين نعرف إن الدوسات نفسها مش بتطلع
    // بره الكارت. (فيه overflow قديم في StatTile على ٣٦٠ نقطة — مش من
    // الشغل ده، ومتفصل في تقريره.)
    final errors = <FlutterErrorDetails>[];
    final old = FlutterError.onError;
    FlutterError.onError = errors.add;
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
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    FlutterError.onError = old;

    final chipErrors = errors
        .where((e) => e.context?.toString().contains('_Chip') ?? false)
        .toList();
    expect(chipErrors, isEmpty,
        reason: 'دوسة من الأربعة بتطلع بره الكارت على ٣٦٠ نقطة');
    tester.takeException();

    final labels = ['خطة الورد', 'خطة الحفظ', 'تسميع', 'ورد الأذكار'];
    double? firstTop;
    for (final l in labels) {
      final finder = find.text(l);
      expect(finder, findsOneWidget, reason: '$l مش موجود');
      final size = tester.getSize(finder);
      // سطر واحد: ارتفاع النص أقل من مرة ونص من ارتفاع السطر العادي.
      expect(size.height, lessThan(24), reason: '$l اتلف على سطرين');
      // النص مش متقص: عرضه مش أكبر من عرض الكارت اللي جواه.
      final card = find.ancestor(
          of: finder, matching: find.byType(GlassCard)).first;
      expect(size.width, lessThanOrEqualTo(tester.getSize(card).width),
          reason: '$l أوسع من الكارت');
      // كلهم على نفس السطر.
      final top = tester.getTopLeft(finder).dy;
      firstTop ??= top;
      expect(top, closeTo(firstTop, 1), reason: '$l نزل سطر تاني');
    }
  });
}
