import 'tasmee_haptics.dart';
import 'tasmee_live_words.dart';

/// قرار الشاشة على تقدّم المحرك — منطق نقي عشان يتّست من غير مايك ومحرك.
///
/// القاعدة اللي آدل طلبها: أي غلط = الشاشة تقف مكانها وتسجّل الغلط، ومفيش
/// تقدّم للآية اللي بعدها غير لما الآية كلها تبقى صح.
class TasmeeStep {
  /// كلمات غلط (wrong) لسه مااتسجلتش في دفتر الأخطاء.
  final List<int> newWrong;

  /// كلمات حركة غلط (harakat) لسه مااتسجلتش — غلط برضه، بس أخف.
  final List<int> newHarakat;

  /// مدة الاهتزاز بالمللي ثانية، و٠ معناها مفيش هزّة.
  final int hapticMs;

  /// هل ننتقل للآية اللي بعدها؟
  final bool advance;

  const TasmeeStep({
    this.newWrong = const <int>[],
    this.newHarakat = const <int>[],
    this.hapticMs = 0,
    this.advance = false,
  });

  bool get hasNewError => newWrong.isNotEmpty || newHarakat.isNotEmpty;
}

/// [logged] هي مفاتيح الكلمات اللي اتسجلت قبل كده (زي '1:2:1').
///
/// [missingBuzzed] بيمنع تكرار هزّة «الآية ناقصة» مع كل تحديث بعد ما المحرك
/// يعلن إن الآية خلصت.
TasmeeStep tasmeeStep({
  required String verseKey,
  required List<TasmeeWordState> words,
  required Set<String> logged,
  required bool ayahComplete,
  required bool advancing,
  bool missingBuzzed = false,
}) {
  final freshWrong = <int>[];
  final freshHarakat = <int>[];
  for (var i = 0; i < words.length; i++) {
    final k = '$verseKey:$i';
    if (logged.contains(k)) continue;
    if (words[i].mark == TasmeeWordMark.wrong) {
      freshWrong.add(i);
    } else if (words[i].mark == TasmeeWordMark.harakat) {
      freshHarakat.add(i);
    }
  }

  final allCorrect =
      words.isNotEmpty && words.every((w) => w.mark == TasmeeWordMark.correct);
  // أي كلمة غلط أو حركة غلط أو لسه مسمعناهاش = وقوف.
  final blocked = words.any((w) =>
      w.mark == TasmeeWordMark.wrong ||
      w.mark == TasmeeWordMark.harakat ||
      w.mark == TasmeeWordMark.pending);
  // «complete» من المحرك بتغطي آخر كلمة اللي بتفضل current بعد ما القارئ يخلص،
  // و«allCorrect» شبكة أمان لو العلامة ماجتش.
  final advance = !advancing && !blocked && (allCorrect || ayahComplete);

  final missing = ayahComplete &&
      !missingBuzzed &&
      words.any((w) => w.mark == TasmeeWordMark.pending);

  // الأشدّ الأول: كلمة غلط، وبعدها آية ناقصة، وبعدها حركة غلط.
  final hapticMs = freshWrong.isNotEmpty
      ? TasmeeHaptics.wrongMs
      : missing
          ? TasmeeHaptics.missingMs
          : freshHarakat.isNotEmpty
              ? TasmeeHaptics.minorMs
              : 0;

  return TasmeeStep(
    newWrong: freshWrong,
    newHarakat: freshHarakat,
    hapticMs: hapticMs,
    advance: advance,
  );
}
