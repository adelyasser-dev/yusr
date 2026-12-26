import 'package:flutter_test/flutter_test.dart';
import 'package:khatma_pro/features/tasmee/tasmee_store.dart';

/// دفتر الأخطاء وطابور المراجعة وتقرير السورة.
void main() {
  TasmeeMark mark(int surah, int ayah, int wordIndex, String word,
          {String? note, int page = 2, DateTime? at}) =>
      TasmeeMark(
        id: '$surah-$ayah-$wordIndex-${at?.millisecondsSinceEpoch ?? 0}',
        surah: surah,
        ayah: ayah,
        wordIndex: wordIndex,
        word: word,
        page: page,
        note: note,
        at: at ?? DateTime(2026, 12, 17, 10),
      );

  test('دفتر الأخطاء بيجمع الكلمة المتكررة ويحطها الأول', () {
    final marks = <TasmeeMark>[
      mark(2, 3, 1, 'الكتاب', at: DateTime(2026, 12, 15)),
      mark(2, 3, 1, 'الكتاب', at: DateTime(2026, 12, 17)),
      mark(2, 3, 1, 'الكتاب', at: DateTime(2026, 12, 16)),
      mark(2, 5, 2, 'يهدون', note: 'مد طويل', at: DateTime(2026, 12, 17)),
    ];
    final ledger = TasmeeLogic.ledger(marks);
    expect(ledger.length, 2);
    expect(ledger.first.word, 'الكتاب');
    expect(ledger.first.count, 3);
    expect(ledger.first.lastAt, DateTime(2026, 12, 17));
    expect(ledger.last.lastNote, 'مد طويل');
  });

  test('طابور المراجعة بيحترم الحد', () {
    final marks = <TasmeeMark>[
      for (var i = 0; i < 30; i++) mark(1, 1, i, 'كلمة$i'),
    ];
    expect(TasmeeLogic.reviewQueue(marks, limit: 20).length, 20);
    expect(TasmeeLogic.reviewQueue(marks).length, 20);
  });

  test('تقرير السورة: عدد الجلسات وآخر ميعاد والكلمات', () {
    final sittings = <TasmeeSitting>[
      TasmeeSitting(
          id: 'a', page: 2, surah: 2, at: DateTime(2026, 12, 15), seconds: 60, path: '/x/a.m4a'),
      TasmeeSitting(
          id: 'b', page: 3, surah: 2, at: DateTime(2026, 12, 17), seconds: 90, path: '/x/b.m4a'),
      TasmeeSitting(
          id: 'c', page: 582, surah: 78, at: DateTime(2026, 12, 16), seconds: 30, path: '/x/c.m4a'),
    ];
    final marks = <TasmeeMark>[
      mark(2, 3, 1, 'الكتاب'),
      mark(2, 3, 1, 'الكتاب', at: DateTime(2026, 12, 17)),
    ];
    final r = TasmeeLogic.reportForSurah(2, sittings: sittings, marks: marks);
    expect(r.sittings, 2);
    expect(r.lastAt, DateTime(2026, 12, 17));
    expect(r.marks, 2);
    expect(r.words.single.count, 2);
    expect(TasmeeLogic.reportForSurah(78, sittings: sittings, marks: marks).sittings, 1);
  });

  test('علامات الصفحة بترجع بترتيب الوقت', () {
    final marks = <TasmeeMark>[
      mark(2, 4, 0, 'ب', page: 2, at: DateTime(2026, 12, 17, 11)),
      mark(2, 3, 0, 'أ', page: 2, at: DateTime(2026, 12, 17, 10)),
      mark(3, 1, 0, 'ج', page: 3),
    ];
    final page = TasmeeLogic.marksForPage(marks, 2);
    expect(page.map((m) => m.word).toList(), <String>['أ', 'ب']);
  });

  test('التخزين بيرجع زي ما كتب (وملف تالف مابيكسرش)', () {
    final marks = <TasmeeMark>[mark(2, 3, 1, 'الكتاب', note: 'ملاحظة')];
    final decoded = TasmeeLogic.decodeMarks(TasmeeLogic.encodeMarks(marks));
    expect(decoded.length, 1);
    expect(decoded.single.word, 'الكتاب');
    expect(decoded.single.note, 'ملاحظة');
    expect(TasmeeLogic.decodeMarks('not json'), isEmpty);
    expect(TasmeeLogic.decodeMarks(null), isEmpty);
  });
}
