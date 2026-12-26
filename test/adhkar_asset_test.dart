import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/features/adhkar/adhkar_models.dart';
import 'package:khatma_pro/features/adhkar/adhkar_service.dart';
import 'package:khatma_pro/features/adhkar/wird_summary.dart';
import 'package:khatma_pro/shared/services/day_boundary.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// الملف الكامل (ADHKAR-ASSET): الأرقام اللي المفروض تكون في التطبيق بعد
/// ما يتقرا، مش في الرندر. كل رقم هنا من الملف نفسه.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    AdhkarService.debugReset();
    await AdhkarService.load();
  });

  test('الملف الكامل هو اللي بيتحمّل، مش النسخة التجريبية', () {
    expect(AdhkarService.usingFixture, isFalse);
  });

  test('١٣٢ فصل و٢٦٧ ذكر في الكتاب', () {
    final hisn = AdhkarService.collections.firstWhere((c) => c.verbatim);
    expect(hisn.groups.length, 132);
    expect(hisn.groups.fold<int>(0, (s, g) => s + g.items.length), 267);
    // أرقام الفصول ١..١٣٢ كلها موجودة مرة واحدة
    final nums = hisn.groups.map((g) => g.number).whereType<int>().toList()
      ..sort();
    expect(nums.length, 132);
    expect(nums.first, 1);
    expect(nums.last, 132);
  });

  test('ستاشر فئة بتغطي الفصول من غير ما تسيب حاجة', () {
    final cats = AdhkarService.categories.categories;
    expect(cats.length, 16);
    final seen = <int>{};
    for (final c in cats) {
      seen.addAll(c.chapters);
    }
    expect(seen.length, 132);
  });

  test('الشايب بس اللي بيتعرض: ١١٦ من ١٢٥', () {
    final curated = AdhkarService.collections.firstWhere((c) => !c.verbatim);
    final n = curated.groups.fold<int>(0, (s, g) => s + g.items.length);
    expect(n, 116);
  });

  test('العدد بيتعرض بس لما يكون متأكد منه', () {
    final curated = AdhkarService.collections.firstWhere((c) => !c.verbatim);
    final withCount = [
      for (final g in curated.groups)
        for (final it in g.items)
          if ((it.count ?? 0) > 0) it.id,
    ];
    // في الملف أربع عناصر ليها عدد، وواحد منهم عليه خلاف فما بيتعرضش
    expect(withCount.length, 3);
    final hisn = AdhkarService.collections.firstWhere((c) => c.verbatim);
    expect(
      hisn.groups.fold<int>(
          0, (s, g) => s + g.items.where((it) => (it.count ?? 0) > 0).length),
      32,
    );
  });

  test('الصباح ٢٣ والمساء ٢١ من نفس الفصل', () {
    final hisn = AdhkarService.collections.firstWhere((c) => c.verbatim);
    final ch27 = hisn.groups.firstWhere((g) => g.number == 27);
    expect(ch27.items.where((it) => it.showsIn('am')).length, 23);
    expect(ch27.items.where((it) => it.showsIn('pm')).length, 21);
    final evening = ch27.items.where((it) => it.eveningNote != null).toList();
    expect(evening.length, 6);
    for (final it in evening) {
      // المتن ما فيهوش أي حاجة من الحاشية ولا من التخريج
      expect(it.text.contains('وإذا أمسى'), isFalse, reason: it.id);
      expect(RegExp(r'برقم|أخرجه').hasMatch(it.text), isFalse, reason: it.id);
      final pm = it.forVariant('pm');
      final am = it.forVariant('am');
      // التخريج بيفضل في النسختين، والنص المسائي في المساء بس
      expect(pm.displayNotes!.any((n) => n.kind == AdhkarNoteKind.citation),
          isTrue, reason: it.id);
      expect(am.displayNotes!.any((n) => n.kind == AdhkarNoteKind.basis),
          isFalse, reason: it.id);
      expect(am.text, it.text);
      // الحاشية الأصلية سليمة ومفيش كلمة اتغيّرت
      final joined = [it.eveningNote, it.fadlNote, it.citation]
          .whereType<String>()
          .join(' ');
      final f = it.footnote ?? '';
      if (it.id != 'hisn/h-027/3') {
        expect(joined.split(RegExp(r'\s+')).join(' '),
            f.split(RegExp(r'\s+')).join(' '),
            reason: it.id);
      }
    }
    Map<String, AdhkarItem> by = {for (final it in ch27.items) it.id: it};
    AdhkarItem pmOf(int n) => by['hisn/h-027/$n']!.forVariant('pm');
    // الذكر ٣: المتن متصل، وفي المساء بديلين من حاشية الكتاب حرفيًا
    final third = by['hisn/h-027/3']!;
    expect(third.text.contains('عَذَابٍ فِي الْقَبْرِ'), isTrue);
    final t3 = pmOf(3).text;
    expect(t3.contains('أمسينا وأمسى الملك للَّه'), isTrue);
    expect(t3.contains('رب أسألك خير ما في هذه الليلة، وخير ما بعدها، وأعوذ بك من شر ما في هذه الليلة، وشر ما بعدها'),
        isTrue);
    for (final bad in ['أَصْبَحْنَا', 'هَذَا الْيَوْمِ', 'مَا بَعْدَهُ', 'وإذا أمسى']) {
      expect(t3.contains(bad), isFalse, reason: bad);
    }
    expect(t3.endsWith('وَعَذَابٍ فِي الْقَبْرِ))'), isTrue);
    // ٤: الكتاب كاتبها كاملة. ٦: مطلع «أمسيت» وعدد أربع مرات باقي
    expect(pmOf(4).text, startsWith('اللَّهم بك أمسينا'));
    expect(pmOf(4).displayNotes!.any((n) => n.kind == AdhkarNoteKind.basis), isFalse);
    expect(pmOf(6).text.contains('إِنِّي أمسيت أُشْهِدُكَ'), isTrue);
    expect(pmOf(6).text.contains('أَصْبَحْتُ'), isFalse);
    expect(pmOf(6).text.contains('أربعَ مَرَّاتٍ'), isTrue);
    expect(pmOf(6).count, 4);
    expect(pmOf(7).text.contains('مَا أمسى بي'), isTrue);
    expect(pmOf(15).text.contains('أمسينا وأمسى الملك للَّه ربّ العالمين'), isTrue);
    expect(pmOf(15).text.contains('خير هذه الليلة'), isTrue);
    expect(pmOf(16).text.contains('أمسينا عَلَى فِطْرَةِ'), isTrue);
    expect(pmOf(16).text.contains('أَصْبَحْ'), isFalse);
    // كل صيغة مسائية متعلّمة تحريرية ما عدا ٤، والتخريج ما اتلمسش
    for (final n in [3, 6, 7, 15, 16]) {
      expect(pmOf(n).displayNotes!.first.kind, AdhkarNoteKind.basis);
      expect(pmOf(n).displayNotes!.last.kind, AdhkarNoteKind.citation);
    }
    // العدّادات: العدد على الذكر نفسه وماتأثرش بالنسختين
    final sixth = ch27.items.firstWhere((it) => it.id == 'hisn/h-027/6');
    expect(sixth.forVariant('pm').count, 4);
  });

  test('الورد ١٢ بند، ٦ عليهم تنبيه، والعدّ المفتوح على بندين', () {
    final wird = AdhkarService.categories.wird;
    expect(wird.length, 12);
    expect(wird.where((w) => w.notify).length, 6);
    expect(wird.where((w) => w.tally).length, 2);
    // بعد الصلاة بتضرب خمس مرات
    expect(wird.firstWhere((w) => w.notify && w.anchor == 'prayer').kind,
        'per-prayer');
    // الاستيقاظ بيتنبّه قبل الفجر بنص ساعة — الإزاحة السالبة مقبولة
    final waking = wird.firstWhere((w) => w.id == 'wird-waking');
    expect(waking.anchor, 'fajr');
    expect(waking.offsetMinutes, -30);
  });

  test('بنود الورد بتشاور على أرقام فصول حقيقية', () {
    final hisn = AdhkarService.collections.firstWhere((c) => c.verbatim);
    final nums = hisn.groups.map((g) => g.number).whereType<int>().toSet();
    for (final w in AdhkarService.categories.wird) {
      expect(w.chapters, isNotEmpty, reason: w.id);
      for (final n in w.chapters) {
        expect(nums.contains(n), isTrue, reason: '${w.id} → $n');
      }
    }
  });

  test('العدّ المفتوح متوزّع على عناصر البند', () {
    final hisn = AdhkarService.collections.firstWhere((c) => c.verbatim);
    // ورد الصلاة على النبي بيشاور على فصل ٢٣ (صيغ الصلاة نفسها)، مش على
    // فصل ١٠٧ اللي فيه أحاديث الفضل.
    final salawat = hisn.groups.firstWhere((g) => g.number == 23);
    expect(salawat.items.length, 2);
    expect(salawat.items.every((it) => it.tally), isTrue);
    final virtue = hisn.groups.firstWhere((g) => g.number == 107);
    expect(virtue.items.any((it) => it.tally), isFalse);
    final morning = hisn.groups.firstWhere((g) => g.number == 27);
    expect(morning.items.any((it) => it.tally), isFalse);
  });

  test('المصادر الستة موجودة لشاشة المصادر', () {
    expect(AdhkarService.sources.length, 6);
    expect(AdhkarService.sources.every((s) => s.name.isNotEmpty), isTrue);
  });

  test('النص القرآني بيتعرض بخط المصحف', () {
    final curated = AdhkarService.collections.firstWhere((c) => !c.verbatim);
    final quranic = curated.groups.firstWhere((g) => g.id == 'quranic');
    expect(quranic.items.every((it) => it.script == 'quran'), isTrue);
  });

  test('عداد الملف الكامل: الهدف من العدد اللي في الكتاب', () {
    final hisn = AdhkarService.collections.firstWhere((c) => c.verbatim);
    final ch27 = hisn.groups.firstWhere((g) => g.number == 27);
    final counted = ch27.items.where((it) => (it.count ?? 0) > 1).toList();
    expect(counted, isNotEmpty);
    for (final it in counted) {
      expect(adhkarTarget(it), it.count);
    }
    // اللي مالوش عدد بيتقال مرة واحدة
    final once = ch27.items.firstWhere((it) => it.count == null);
    expect(adhkarTarget(once), 1);
  });

  test('بند بعد الصلاة بيعدّ الصلوات مش الذكر مرة واحدة', () async {
    final w = AdhkarService.categories.wird.firstWhere((x) => x.perPrayer);
    final items = WirdSummary.itemsOf(w);
    expect(items.length, 8);
    final today = DayBoundary.todayKey();
    SharedPreferences.setMockInitialValues(<String, Object>{
      'adhkar_counts': jsonEncode({
        for (final it in items)
          AdhkarService.countKey(today, it.id, w.variant): 3,
      }),
    });
    await StorageService.init();
    final day = (await WirdSummary.forDays([today]))[today]!;
    expect(day.itemOf(w.id)!.reps, 3);
    // ولو عنصر واحد اتقال مرتين بس، المجموعة اتكملت مرتين
    SharedPreferences.setMockInitialValues(<String, Object>{
      'adhkar_counts': jsonEncode({
        for (var i = 0; i < items.length; i++)
          AdhkarService.countKey(today, items[i].id, w.variant): i == 0 ? 2 : 4,
      }),
    });
    await StorageService.init();
    final day2 = (await WirdSummary.forDays([today]))[today]!;
    expect(day2.itemOf(w.id)!.reps, 2);
  });
}
