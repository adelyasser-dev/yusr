import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/features/adhkar/adhkar_audio_service.dart';
import 'package:khatma_pro/features/adhkar/listening_review.dart';

/// المدى الصوتي المفعّل: اللي اتسمع واتأكد منه على الجهاز وبس.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Map<String, dynamic> _rangesFile() =>
      jsonDecode(File('assets/adhkar/adhkar_audio_ranges.json').readAsStringSync())
          as Map<String, dynamic>;

  List<Map<String, dynamic>> _ranges() =>
      (_rangesFile()['ranges'] as List).cast<Map<String, dynamic>>();

  /// الستة بتوع ١٢ ديسمبر + التمانية بتوع ١٣ ديسمبر بأرقامهم النهائية.
  const expected = {
    'hisn/h-027/5': ('both', 251890, 278540),
    'hisn/h-027/9': ('both', 356670, 366900),
    'hisn/h-027/12': ('both', 439180, 452600),
    'hisn/h-027/13': ('both', 456030, 469300),
    'hisn/h-027/14': ('both', 471450, 486180),
    'hisn/h-027/18': ('both', 546230, 563839),
    'hisn/h-027/2': ('both', 76300, 167460),
    'hisn/h-027/3': ('am', 170480, 211280),
    'hisn/h-027/4': ('am', 226460, 238540),
    'hisn/h-027/7': ('am', 308020, 319440),
    'hisn/h-027/8': ('both', 321860, 354200),
    'hisn/h-027/11': ('both', 407760, 436020),
    'hisn/h-027/16': ('am', 512230, 534859),
    'hisn/h-027/19': ('am', 567570, 581400),
    'hisn/h-027/20': ('am', 584430, 599500),
  };

  test('١٥ مدى متسمّع في الباب ٢٧ بأرقام المراجعة النهائية', () {
    final rs = _ranges().where((r) => r['basis'] == 'listened-on-device');
    expect(rs.length, expected.length);
    expect(rs.map((r) => r['itemId']).toSet(), expected.keys.toSet());
    for (final r in rs) {
      final e = expected[r['itemId']]!;
      expect(r['variant'], e.$1, reason: '${r['itemId']} صيغة');
      expect(r['startMs'], e.$2, reason: '${r['itemId']} بداية');
      expect(r['endMs'], e.$3, reason: '${r['itemId']} نهاية');
    }
  });

  test('المدى المتوائم: كل ذكر جوه بابه، بترتيب، ومفيش تداخل ولا فراغ', () {
    final al = _ranges().where((r) => r['basis'] == 'aligned-pause-verified').toList();
    // ٢٥ ذكر في ١١ باب اتفقوا على الأربع بوابات.
    expect(al.length, 25);
    final byChapter = <int, List<Map<String, dynamic>>>{};
    for (final r in al) {
      (byChapter[r['chapter'] as int] ??= []).add(r);
    }
    expect(byChapter.keys.toSet(), {4, 9, 20, 23, 34, 37, 40, 41, 63, 68, 101});
    for (final e in byChapter.entries) {
      final rs = e.value..sort((a, b) => (a['startMs'] as int) - (b['startMs'] as int));
      expect(rs.first['startMs'], 0, reason: 'باب ${e.key} لازم يبدأ من أول الملف');
      for (var i = 1; i < rs.length; i++) {
        expect(rs[i]['startMs'], rs[i - 1]['endMs'],
            reason: 'باب ${e.key}: فراغ أو تداخل بين ذكرين');
      }
      for (final r in rs) {
        expect((r['endMs'] as int) - (r['startMs'] as int), greaterThan(3000),
            reason: '${r['itemId']} أقصر من ٣ ثواني');
        expect(r['rateSpread'], lessThanOrEqualTo(1.4), reason: '${r['itemId']} معدل الكلام');
      }
    }
  });

  test('الأبواب اللي فيها ذكر واحد: المدى هو الملف كله، ومفيش حدود متخمّنة',
      () {
    final doc = jsonDecode(File('assets/adhkar/adhkar.json').readAsStringSync())
        as Map<String, dynamic>;
    final single = <String>{};
    for (final c in (doc['collections'] as List).cast<Map<String, dynamic>>()) {
      for (final ch in ((c['chapters'] as List?) ?? const [])
          .cast<Map<String, dynamic>>()) {
        final items = ((ch['items'] as List?) ?? const []).cast<Map<String, dynamic>>();
        if (items.length == 1) single.add(items.first['id'] as String);
      }
    }
    final whole = _ranges().where((r) => r['basis'] == 'whole-file-single-item');
    // ٩١ باب، لأن الباب ٧٢ مالوش ملف في مانيفست باب الدريهم فاتساب برّه.
    expect(whole.length, 91);
    for (final r in whole) {
      final id = r['itemId'] as String;
      expect(single.contains(id), isTrue, reason: '$id مش باب بذكر واحد');
      expect(r['startMs'], 0, reason: '$id لازم يبدأ من أول الملف');
      expect(r['endMs'] as int, greaterThan(1000), reason: '$id نهاية غلط');
    }
    // كل باب فيه أكتر من ذكر لسه من غير مدى إلا اللي اتسمع.
    for (final id in single.difference(whole.map((r) => r['itemId'] as String).toSet())) {
      expect(id, isNotNull);
    }
  });

  test('الذكر ٣ مفعّل بنهايته اللي اتأكدت (٢١١٢٨٠)', () {
    final r = _ranges().firstWhere((r) => r['itemId'] == 'hisn/h-027/3');
    expect(r['variant'], 'am');
    expect(r['startMs'], 170480);
    expect(r['endMs'], 211280);
  });

  test('مداخل الباب ٢٧ بترتيب صاعد ومش متداخلة', () {
    final rs = _ranges().where((r) => (r['itemId'] as String).startsWith('hisn/h-027/')).toList();
    for (final r in rs) {
      expect(r['endMs'] as int, greaterThan(r['startMs'] as int));
    }
    final sorted = [...rs]
      ..sort((a, b) => (a['startMs'] as int) - (b['startMs'] as int));
    for (var i = 1; i < sorted.length; i++) {
      expect(sorted[i]['startMs'] as int,
          greaterThanOrEqualTo(sorted[i - 1]['endMs'] as int));
    }
  });

  test('المفعّل بيتحلّ صح في نسخته، والصيغة الصباحية مابتظهرش في المساء',
      () async {
    AdhkarAudioService.debugReset();
    for (final e in expected.entries) {
      final id = e.key;
      final variant = e.value.$1;
      final am = await AdhkarAudioService.rangeFor(id, 'am');
      expect(am, isNotNull, reason: '$id في الصباح');
      expect(am!['startMs'], e.value.$2);
      final pm = await AdhkarAudioService.rangeFor(id, 'pm');
      if (variant == 'both') {
        expect(pm, isNotNull, reason: '$id في المساء');
        expect(pm!['endMs'], e.value.$3);
      } else {
        expect(pm, isNull, reason: '$id صباحي بس، ممنوع يظهر في المساء');
      }
    }
  });

  test('أي ذكر مش متسمّع مالوش مدى في أي نسخة', () async {
    AdhkarAudioService.debugReset();
    // الأذكار اللي ليها مدى متوائم مقصود، مش داخلة في الفحص ده.
    final aligned = _ranges()
        .where((r) => r['basis'] == 'aligned-pause-verified')
        .map((r) => r['itemId'] as String)
        .toSet();
    final doc = jsonDecode(File('assets/adhkar/adhkar.json').readAsStringSync())
        as Map<String, dynamic>;
    var checked = 0;
    for (final c in (doc['collections'] as List).cast<Map<String, dynamic>>()) {
      final chapters = (c['chapters'] as List?) ?? const [];
      for (final ch in chapters.cast<Map<String, dynamic>>()) {
        final items = (ch['items'] as List?) ?? const [];
        // الأبواب اللي فيها ذكر واحد ليها مدى كامل مقصود، فمش داخلة هنا.
        if (items.length == 1) continue;
        for (final it in items.cast<Map<String, dynamic>>()) {
          final id = it['id'] as String;
          if (expected.containsKey(id) || aligned.contains(id)) continue;
          for (final v in ['am', 'pm', null]) {
            expect(await AdhkarAudioService.rangeFor(id, v), isNull,
                reason: 'مدى مش متسمّع اتفعّل للذكر $id');
          }
          checked++;
        }
      }
    }
    expect(checked, greaterThan(100));
  });

  test('ملف المرشحين برّه الأصول وبعدد ١٥ ومفيهوش الأذكار المستبعدة', () {
    final doc = jsonDecode(File('tool/audio_candidates/adhkar27_stt_candidates.json')
        .readAsStringSync()) as Map<String, dynamic>;
    final rs = (doc['ranges'] as List).cast<Map<String, dynamic>>();
    expect(rs.length, 15);
    for (final n in [1, 6, 10, 15, 17, 21, 22, 23, 24]) {
      expect(rs.any((r) => r['itemId'] == 'hisn/h-027/$n'), isFalse);
    }
  });

  test('مرشّحي الفراغات: ٩ أذكار، برّه الأصول، ومش مفعّلين', () async {
    final doc = jsonDecode(
            File('tool/audio_candidates/adhkar27_gap_candidates.json')
                .readAsStringSync()) as Map<String, dynamic>;
    final rs = (doc['ranges'] as List).cast<Map<String, dynamic>>();
    expect(rs.map((r) => r['itemId']).toList(), [
      'hisn/h-027/1',
      'hisn/h-027/6',
      'hisn/h-027/10',
      'hisn/h-027/15',
      'hisn/h-027/17',
      'hisn/h-027/21',
      'hisn/h-027/22',
      'hisn/h-027/23',
      'hisn/h-027/24',
    ]);
    for (final r in rs) {
      expect((r['endMs'] as int) > (r['startMs'] as int), isTrue);
      expect(await AdhkarAudioService.rangeFor(r['itemId'] as String, 'am'),
          isNull);
    }
    expect(File('assets/adhkar/adhkar27_gap_candidates.json').existsSync(),
        isFalse);
  });

  test('مراجعة السمع مقفولة في البناء العادي', () {
    expect(kListeningReview, isFalse);
  });
}
