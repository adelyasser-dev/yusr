import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/features/adhkar/adhkar_models.dart';
import 'package:khatma_pro/features/adhkar/adhkar_screen.dart';
import 'package:khatma_pro/features/adhkar/adhkar_service.dart';
import 'package:khatma_pro/core/ui/font_scale_pill.dart';
import 'package:khatma_pro/features/adhkar/adhkar_text_scale.dart';
import 'package:khatma_pro/core/utils/arabic_numbers.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/shared/services/day_boundary.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// تكبير خط الأذكار: درجات محدودة، بيتحفظ، بيغيّر حجم النص فعلًا،
/// وأطول ذكر في الكتاب بيفضل داخل الشاشة عند أكبر درجة في الطولي والعرضي.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppState state;

  setUp(() async {
    // حفظ الإعدادات بيمر على مسار التطبيق (الودجت) — في التست بنرد عليه
    // بمجلد مؤقت بدل ما نرمي MissingPluginException.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => Directory.systemTemp.path,
    );
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    DayBoundary.debugReset();
    await AdhkarService.load();
    state = AppState();
    await state.init();
  });

  /// أطول ذكر في الكتاب عنده حاشية — ده اللي بنختبر عليه.
  AdhkarItem longestWithFootnote() {
    AdhkarItem? best;
    for (final c in AdhkarService.collections) {
      for (final g in c.groups) {
        for (final it in g.items) {
          if ((it.footnote ?? '').isEmpty) continue;
          if (best == null || it.text.length > best.text.length) best = it;
        }
      }
    }
    expect(best, isNotNull, reason: 'لازم يبقى فيه ذكر بحاشية في الأصل');
    return best!;
  }

  AdhkarGroup groupOf(AdhkarItem item) {
    for (final c in AdhkarService.collections) {
      for (final g in c.groups) {
        if (g.items.any((i) => i.id == item.id)) return g;
      }
    }
    throw StateError('مفيش مجموعة للذكر ${item.id}');
  }

  AdhkarCollection collectionOf(AdhkarItem item) {
    for (final c in AdhkarService.collections) {
      for (final g in c.groups) {
        if (g.items.any((i) => i.id == item.id)) return c;
      }
    }
    throw StateError('مفيش مجموعة للذكر ${item.id}');
  }

  /// تغيير الدرجة جوه runAsync: حفظ الإعدادات بيمر على قناة المنصة،
  /// والـ fake async بتاع الودجت تست ما بيكملهاش.
  Future<void> setScale(WidgetTester tester, double value) async {
    await tester.runAsync(() async {
      await state.updateSettings(state.settings.copyWith(adhkarScale: value));
    });
    await tester.pump();
  }

  Future<void> pumpReading(WidgetTester tester, AdhkarItem item,
      {Size size = const Size(393, 852)}) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider<AppState>.value(
      value: state,
      child: MaterialApp(
        home: AdhkarItemsScreen(
          collection: collectionOf(item),
          group: groupOf(item),
          focusItemId: item.id,
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  test('الدرجات: أربع درجات، زي المصحف بالحرف', () {
    expect(kFontScaleSteps, <double>[0.85, 1.0, 1.15, 1.3]);
    expect(nextFontScale(1.0, 1), 1.15);
    expect(nextFontScale(1.0, -1), 0.85);
    expect(nextFontScale(1.3, 1), 1.3);
    expect(nextFontScale(0.85, -1), 0.85);
    // قيمة مش من الدرجات: بتتقرب لأقرب درجة وبعدين بتتحرك.
    expect(nextFontScale(1.22, 1), 1.3);
    expect(nextFontScale(1.22, -1), 1.0);
  });

  test('الافتراضي بيتبع خط النظام، والدرجات من فوقه', () {
    expect(state.settings.adhkarScale, 1.0);
    expect(adhkarFontSize(20, 1.0), 20);
    expect(adhkarFontSize(20, kFontScaleSteps.last), 26);
  });

  testWidgets('«أ+» بيكبّر ويكتب الدرجة في الإعدادات وبتتحفظ',
      (tester) async {
    final item = longestWithFootnote();
    await pumpReading(tester, item);

    // اللمسة جوه runAsync: الحفظ بيمر على قناة المنصة، والـfake async بتاع
    // الودجت تست مابيكمّلش كتابة زي دي — فبنخليها تخلص في الوقت الحقيقي.
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('fontScalePlus')));
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    await tester.pump();
    expect(state.settings.adhkarScale, 1.15);
    // بتتحفظ فعلًا: قراءة الإعدادات من التخزين بترجّع نفس الرقم.
    expect(StorageService.loadSettings().adhkarScale, 1.15);

    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('fontScaleMinus')));
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    await tester.pump();
    expect(state.settings.adhkarScale, 1.0);
    expect(StorageService.loadSettings().adhkarScale, 1.0);

    // الشريط اللي فيه المفتاح بيبان دايمًا، ومش طايف على النص: مساحته
    // محجوزة تحت آخر سطر، فمهما زحلقنا ما بيغطي كلمة ولا عدّاد.
    final bar = tester.getRect(find.byType(FontScaleBar));
    final list = tester.getRect(find.byType(Scrollable).first);
    expect(bar.top, greaterThanOrEqualTo(list.bottom - 0.5));
  });

  testWidgets('النص بيكبر فعلًا عند أكبر درجة ويصغر عند أصغر درجة',
      (tester) async {
    final item = longestWithFootnote();

    await setScale(tester, 0.85);
    await pumpReading(tester, item);
    final small = tester.getSize(find.text(item.text));

    await setScale(tester, kFontScaleSteps.last);
    final large = tester.getSize(find.text(item.text));

    // العرض هو اللي بيكبر مع الخط. الطول مش مقياس: النص الأكبر بيلف على
    // عرض أوسع، فبيطلع أقصر من الصغير اللي محشور في عمود ضيّق.
    expect(large.width, greaterThan(small.width));
    expect(tester.takeException(), isNull);
  });

  testWidgets('أكبر درجة على أطول ذكر بحاشية: طولي من غير أي قص',
      (tester) async {
    final item = longestWithFootnote();
    await setScale(tester, kFontScaleSteps.last);
    await pumpReading(tester, item);
    expect(tester.takeException(), isNull);
    // الحاشية نفسها موجودة ومقروءة، مش مقصوصة.
    expect(find.textContaining(item.footnote!.substring(0, 12)), findsWidgets);
  });

  testWidgets('أكبر درجة على أطول ذكر بحاشية: عرضي من غير أي قص',
      (tester) async {
    final item = longestWithFootnote();
    await setScale(tester, kFontScaleSteps.last);
    await pumpReading(tester, item, size: const Size(852, 393));
    expect(tester.takeException(), isNull);
    // الحاشية تحت في الكارت: بنزحلق لحد ما تبان، ومفيش قص.
    final foot = find.textContaining(item.footnote!.substring(0, 12));
    await tester.scrollUntilVisible(foot, 200,
        scrollable: find.byType(Scrollable).last);
    expect(foot, findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('أصغر درجة: الأعداد الصغيرة لسه بالكلام مش برقم',
      (tester) async {
    // ذكر بعدد صغير (٢–١٠): العدّاد بيكتب «باقي من خمسة» مش «باقي من ٥».
    AdhkarItem? small;
    for (final c in AdhkarService.collections) {
      for (final g in c.groups) {
        for (final it in g.items) {
          if ((it.count ?? 0) >= 2 && (it.count ?? 0) <= 10) {
            small = it;
            break;
          }
        }
        if (small != null) break;
      }
      if (small != null) break;
    }
    expect(small, isNotNull, reason: 'لازم يبقى فيه ذكر بعدد صغير');

    await setScale(tester, 0.85);
    await pumpReading(tester, small!);
    expect(find.textContaining('باقي من ${countWord(small.count!)}'),
        findsWidgets);
    expect(find.textContaining('باقي من ${arNum(small.count!)}'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
