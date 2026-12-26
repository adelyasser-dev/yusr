import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/utils/arabic_numbers.dart';
import 'package:khatma_pro/features/adhkar/adhkar_screen.dart';
import 'package:khatma_pro/features/adhkar/adhkar_service.dart';
import 'package:khatma_pro/shared/services/day_boundary.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    DayBoundary.debugReset();
  });

  test('التطبيع بيشيل التشكيل ويوحّد الحروف', () {
    expect(AdhkarService.normalize('الْحَمْدُ لِلَّهِ'), 'الحمد لله');
    expect(AdhkarService.normalize('إِنَّ'), 'ان');
    expect(AdhkarService.normalize('رَحْمَة'), 'رحمه');
    expect(AdhkarService.normalize('مُوسَى'), 'موسي');
    expect(AdhkarService.normalize('سُبْحَانَ'), 'سبحان');
  });

  test('الأرقام العربية-الهندية بتتحول قبل المطابقة', () {
    expect(AdhkarService.normalize('١٠٠'), '100');
    expect(AdhkarService.normalize('٣ مرات'), '3 مرات');
  });

  test('الأعداد الصغيرة بتتكتب بالكلام عشان ٥ ماتتقريش ٠', () {
    expect(countWord(5), 'خمسة');
    expect(countWord(0), 'صفر');
    expect(countWord(12), '١٢');
    expect(smallCount(5), 'خمس');
    expect(smallCount(3), '٣');
    expect(pagesCount(5), 'خمس صفحات');
    expect(timesCount(1), 'مرة واحدة');
    expect(timesCount(2), 'مرتين');
    expect(timesCount(5), 'خمس مرات');
    expect(timesCount(15), '١٥ مرة');
  });

  test('التحميل من النسخة التجريبية والبحث بيلاقي', () async {
    AdhkarService.debugForceFixture();
    await AdhkarService.load();
    expect(AdhkarService.usingFixture, isTrue);
    expect(AdhkarService.collections.length, 2);
    final hisn = AdhkarService.collections.firstWhere((c) => c.verbatim);
    expect(hisn.waqf, 'وقف لله تعالى');
    expect(hisn.groups.first.title, contains('الاستيقاظ'));

    // بحث من غير تشكيل
    final hits = AdhkarService.search('الحمد لله الذي احيانا');
    expect(hits, isNotEmpty);
    expect(hits.first.item.id, 'hisn/h-001/1');

    // بحث بكلمة عادية
    expect(AdhkarService.search('سبحان'), isNotEmpty);
    // بحث بحرف مش موجود
    expect(AdhkarService.search('ززززز'), isEmpty);
  });

  test('العنصر اللي مالوش عدد مابيظهرش ليه عدّاد', () async {
    final curated = AdhkarService.collections.firstWhere((c) => !c.verbatim);
    final quranic = curated.groups.firstWhere((g) => g.id == 'quranic');
    expect(quranic.items.first.count, isNull);
    final hisn = AdhkarService.collections.firstWhere((c) => c.verbatim);
    final sleep = hisn.groups.firstWhere((g) => g.id == 'h-003');
    expect(sleep.items.first.count, isNull);
    final morning = hisn.groups.firstWhere((g) => g.id == 'h-002');
    expect(morning.items.first.count, 100);
  });

  test('العدّاد مفتاحه يوم|عنصر وبيتصفّر مع يوم جديد', () async {
    const id = 'hisn/h-002/2';
    expect(await AdhkarService.countOf(id), 0);
    expect(await AdhkarService.bump(id), 1);
    expect(await AdhkarService.bump(id), 2);
    expect(await AdhkarService.countOf(id), 2);

    // نفس العنصر في يوم تاني = صفر
    DayBoundary.debugSetClock(
        () => DateTime.now().subtract(const Duration(days: 3)));
    expect(await AdhkarService.countOf(id), 0);
    DayBoundary.debugSetClock(null);

    // والتصفير بيرجّعه صفر
    await AdhkarService.reset(id);
    expect(await AdhkarService.countOf(id), 0);
  });

  test('بيحتفظ بيومين بس ومابيكبرش', () async {
    const id = 'hisn/h-001/1';
    final now = DateTime.now();
    final p = await SharedPreferences.getInstance();
    final old = '2026-01-01|$id';
    final yesterday = DayBoundary.keyOfDate(
        now.subtract(const Duration(days: 1)));
    await p.setString(
        'adhkar_counts',
        jsonEncode({
          old: 5,
          '$yesterday|$id': 7,
        }));
    await AdhkarService.bump(id);
    final raw = p.getString('adhkar_counts')!;
    final map = jsonDecode(raw) as Map<String, dynamic>;
    expect(map.containsKey(old), isFalse, reason: 'اليوم القديم لازم يتمسح');
    expect(map['$yesterday|$id'], 7, reason: 'امبارح بيتحفظ');
    expect(map['${DayBoundary.todayKey()}|$id'], 1);
  });

  test('كل مجموعة ليها عدّادها المستقل', () async {
    await AdhkarService.bump('hisn/h-001/1');
    await AdhkarService.bump('hisn/h-001/1');
    await AdhkarService.bump('curated/ruqya/1');
    expect(await AdhkarService.countOf('hisn/h-001/1'), 2);
    expect(await AdhkarService.countOf('curated/ruqya/1'), 1);
    expect(await AdhkarService.countOf('hisn/h-001/2'), 0);
  });

  test('التلات عناصر الحقيقية موجودة ونصوصها زي المصدر', () async {
    final all = AdhkarService.collections
        .expand((c) => c.groups)
        .expand((g) => g.items)
        .toList();
    String norm(String id) =>
        AdhkarService.normalize(all.firstWhere((i) => i.id == id).text);

    // آية الكرسي من مصحف التطبيق نفسه
    expect(norm('curated/quranic/1'), contains('لا اله الا هو الحي القيوم'));
    expect(all.firstWhere((i) => i.id == 'curated/quranic/1').source,
        contains('٢٥٥'));

    // سيد الاستغفار بفضله
    final sayyid = all.firstWhere((i) => i.id == 'curated/sunnah/1');
    expect(norm('curated/sunnah/1'), contains('اللهم انت ربي'));
    expect(sayyid.source, contains('٦٣٠٦'));
    expect(sayyid.fadl, isNotNull);

    // الذكر اللي فيه عدد
    final counted = all.firstWhere((i) => i.id == 'hisn/h-002/1');
    expect(norm('hisn/h-002/1'), 'سبحان الله وبحمده');
    expect(counted.count, 100);
    expect(counted.countEvidence, contains('٦٤٠٥'));
    // الحاشية هي أصل التخريج، والملف بيدي المصدر منها من غير إضافة من عندنا
    expect(counted.footnote, isNotNull);
    expect(counted.source, contains('٤٠٢٣'));
  });

  test('البحث بيلاقي التلاتة من غير تشكيل', () async {
    expect(AdhkarService.search('لا تأخذه سنة').map((h) => h.item.id),
        contains('curated/quranic/1'));
    expect(AdhkarService.search('اللهم أنت ربي').map((h) => h.item.id),
        contains('curated/sunnah/1'));
    expect(AdhkarService.search('سبحان الله وبحمده').map((h) => h.item.id),
        contains('hisn/h-002/1'));
    // البحث بيعدّي على المجموعتين مع بعض
    final ids = AdhkarService.search('الله').map((h) => h.item.id).toSet();
    expect(ids.any((id) => id.startsWith('hisn/')), isTrue);
    expect(ids.any((id) => id.startsWith('curated/')), isTrue);
  });

  testWidgets('العدّاد المخزّن بيظهر أول ما الشاشة تفتح', (tester) async {
    final today = DayBoundary.todayKey();
    SharedPreferences.setMockInitialValues(<String, Object>{
      'adhkar_counts': jsonEncode({'$today|hisn/h-002/1': 40}),
    });
    await StorageService.init();

    final hisn = AdhkarService.collections.firstWhere((c) => c.verbatim);
    final g = hisn.groups.firstWhere((x) => x.id == 'h-002');
    await tester.pumpWidget(MaterialApp(
      home: AdhkarItemsScreen(collection: hisn, group: g),
    ));
    await tester.pumpAndSettle();

    // الكارت بيقفل الرقم الأول وماحدّثوش كان بيبان ٠ — دلوقتي الباقي ٦٠
    expect(find.text('٦٠'), findsOneWidget);
    expect(find.text('باقي من ١٠٠'), findsOneWidget);
  });

  testWidgets('لمسة على الكارت بتزوّد العدّاد وتخزّنه', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();

    final hisn = AdhkarService.collections.firstWhere((c) => c.verbatim);
    final g = hisn.groups.firstWhere((x) => x.id == 'h-002');
    await tester.pumpWidget(MaterialApp(
      home: AdhkarItemsScreen(collection: hisn, group: g),
    ));
    await tester.pumpAndSettle();
    expect(find.text('١٠٠'), findsOneWidget);
    expect(find.text('باقي من ١٠٠'), findsOneWidget);

    await tester.tap(find.text('باقي من ١٠٠'));
    await tester.pumpAndSettle();
    expect(find.text('٩٩'), findsOneWidget);
    final stored = await AdhkarService.countsFor(<String>['hisn/h-002/1']);
    expect(stored['hisn/h-002/1'], 1);
  });
}
