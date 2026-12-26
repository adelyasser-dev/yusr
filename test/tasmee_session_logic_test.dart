import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/features/tasmee/tasmee_haptics.dart';
import 'package:khatma_pro/features/tasmee/tasmee_live_words.dart';
import 'package:khatma_pro/features/tasmee/tasmee_live_service.dart';
import 'package:khatma_pro/features/tasmee/tasmee_session_logic.dart';

TasmeeWordState w(String t, TasmeeWordMark m) => TasmeeWordState(t, mark: m);

void main() {
  const key = '1:2';

  test('كلمة غلط: بتتسجل، بتهزّ، ومفيش تقدّم', () {
    final step = tasmeeStep(
      verseKey: key,
      words: <TasmeeWordState>[
        w('الحَمدُ', TasmeeWordMark.correct),
        w('لِلَّاهِ', TasmeeWordMark.wrong),
        w('رَبِّ', TasmeeWordMark.current),
        w('لعَالَمِين', TasmeeWordMark.pending),
      ],
      logged: <String>{},
      ayahComplete: false,
      advancing: false,
    );
    expect(step.newWrong, <int>[1]);
    expect(step.hapticMs, TasmeeHaptics.wrongMs);
    expect(step.advance, isFalse);
  });

  test('نفس الكلمة الغلط تاني: مفيش تسجيل مكرر ومفيش هزّة تانية', () {
    final step = tasmeeStep(
      verseKey: key,
      words: <TasmeeWordState>[
        w('الحَمدُ', TasmeeWordMark.correct),
        w('لِلَّاهِ', TasmeeWordMark.wrong),
      ],
      logged: <String>{'$key:1'},
      ayahComplete: false,
      advancing: false,
    );
    expect(step.newWrong, isEmpty);
    expect(step.newHarakat, isEmpty);
    expect(step.hapticMs, 0);
    expect(step.advance, isFalse);
  });

  test('حركة غلط: بتتسجل بهزّة خفيفة ومفيش تقدّم', () {
    final step = tasmeeStep(
      verseKey: key,
      words: <TasmeeWordState>[
        w('الحَمدُ', TasmeeWordMark.correct),
        w('لِلَّاهِ', TasmeeWordMark.harakat),
      ],
      logged: <String>{},
      ayahComplete: true,
      advancing: false,
    );
    expect(step.newHarakat, <int>[1]);
    expect(step.newWrong, isEmpty);
    expect(step.hapticMs, TasmeeHaptics.minorMs);
    expect(step.advance, isFalse);
  });

  test('آية ناقصة: هزّة أطول من الغلط العادي', () {
    final step = tasmeeStep(
      verseKey: key,
      words: <TasmeeWordState>[
        w('الحَمدُ', TasmeeWordMark.correct),
        w('لِلَّاهِ', TasmeeWordMark.pending),
      ],
      logged: <String>{},
      ayahComplete: true,
      advancing: false,
    );
    expect(step.hapticMs, TasmeeHaptics.missingMs);
    expect(step.hapticMs, greaterThan(TasmeeHaptics.wrongMs));
  });

  test('هزّة «آية ناقصة» مرة واحدة بس', () {
    final step = tasmeeStep(
      verseKey: key,
      words: <TasmeeWordState>[w('لِلَّاهِ', TasmeeWordMark.pending)],
      logged: <String>{},
      ayahComplete: true,
      advancing: false,
      missingBuzzed: true,
    );
    expect(step.hapticMs, 0);
  });

  test('آية ناقصة (كلمة pending): مفيش تقدّم', () {
    final step = tasmeeStep(
      verseKey: key,
      words: <TasmeeWordState>[
        w('الحَمدُ', TasmeeWordMark.correct),
        w('لِلَّاهِ', TasmeeWordMark.pending),
      ],
      logged: <String>{},
      ayahComplete: true,
      advancing: false,
    );
    expect(step.advance, isFalse);
  });

  test('الآية كلها صح: بننتقل', () {
    final step = tasmeeStep(
      verseKey: key,
      words: <TasmeeWordState>[
        w('الحَمدُ', TasmeeWordMark.correct),
        w('لِلَّاهِ', TasmeeWordMark.correct),
      ],
      logged: <String>{},
      ayahComplete: true,
      advancing: false,
    );
    expect(step.advance, isTrue);
  });

  test('آخر كلمة لسه current والمحرك قال complete: بننتقل (مش بنقف للأبد)', () {
    final step = tasmeeStep(
      verseKey: key,
      words: <TasmeeWordState>[
        w('الحَمدُ', TasmeeWordMark.correct),
        w('لِلَّاهِ', TasmeeWordMark.current),
      ],
      logged: <String>{},
      ayahComplete: true,
      advancing: false,
    );
    expect(step.advance, isTrue);
  });

  test('وإحنا بننتقل بالفعل: مفيش انتقال تاني', () {
    final step = tasmeeStep(
      verseKey: key,
      words: <TasmeeWordState>[w('الحَمدُ', TasmeeWordMark.correct)],
      logged: <String>{},
      ayahComplete: true,
      advancing: true,
    );
    expect(step.advance, isFalse);
  });

  test('event من المحرك بيقرا علامة complete لكل آية', () {
    final e = TasmeeLiveProgress.fromMap(<dynamic, dynamic>{
      'type': 'progress',
      'current': 0,
      'ayahs': <dynamic>[
        <dynamic, dynamic>{
          'n': 2,
          'complete': true,
          'words': <dynamic>[
            <dynamic, dynamic>{'t': 'الحَمدُ', 's': 'correct', 'h': ''},
          ],
        },
      ],
    });
    expect(e.ayahComplete, <bool>[true]);
  });
}
