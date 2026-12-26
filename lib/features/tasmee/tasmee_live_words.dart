import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// حالة الكلمة اللي محرّك التسميع رجّعها.
///
/// [pending] لسه مااتقريتش، [current] هي اللي بتتقرا دلوقتي، والتلاتة التانية
/// هي الحكم: صح، أو صح بحركة غلط، أو كلمة تانية خالص.
enum TasmeeWordMark { pending, current, correct, harakat, wrong }

/// كلمة واحدة بحالتها وسببها (لو فيه سبب) واللي المحرّك سمعه فعلًا.
class TasmeeWordState {
  final String word;
  final TasmeeWordMark mark;

  /// VOWEL / MADD / GHUNNAH / QALQALAH — بتيجي من المحرّك مع «حركة غلط».
  final String? reason;

  /// الكلمة اللي المحرّك سمعها بدل الصح (لو سمع كلمة تانية).
  final String? heard;

  const TasmeeWordState(this.word,
      {this.mark = TasmeeWordMark.pending, this.reason, this.heard});
}

/// اسم السبب بالعربي اللي بيتعرض للمستخدم.
String tasmeeReasonLabel(String? reason) {
  switch ((reason ?? '').toUpperCase()) {
    case 'VOWEL':
      return 'حركة غلط';
    case 'MADD':
      return 'المدّ';
    case 'GHUNNAH':
      return 'الغنّة';
    case 'QALQALAH':
      return 'القلقلة';
    default:
      return 'السبب مش معروف';
  }
}

/// شرح قصير للسبب: يعني إيه، من غير كلام فقهي كتير.
String tasmeeReasonHelp(String? reason) {
  switch ((reason ?? '').toUpperCase()) {
    case 'VOWEL':
      return 'الكلمة صح بس الحركة اللي عليها اتقرأت غلط.';
    case 'MADD':
      return 'المدّ اتقرأ أقصر أو أطول من مقداره.';
    case 'GHUNNAH':
      return 'النون أو الميم المشدّدة اتقرأت من غير غنّة.';
    case 'QALQALAH':
      return 'حرف القلقلة اتقرأ من غير قلقلة عند الوقف.';
    default:
      return '';
  }
}

/// صف كلمات الآية وهي بتتسمّع: كل كلمة بلونها وعلامتها، والسبب بيبان بالضغط.
///
/// الألوان: أخضر = صح، برتقالي = حركة غلط، أحمر = كلمة غلط، وإطار دهبي =
/// الكلمة اللي بتتقرا دلوقتي. مفيش علامة على الكلمات اللي لسه ماقراهاش.
class TasmeeLiveWords extends StatelessWidget {
  final List<TasmeeWordState> words;

  /// كلمات المستخدم تجاهل علامتها (المحرّك ممكن يغلط على قارئ صح).
  final Set<int> ignored;

  /// بيتنده لما المستخدم يدوس على كلمة معلّمة، بيفتح شيت السبب.
  final ValueChanged<int>? onTapWord;

  const TasmeeLiveWords({
    super.key,
    required this.words,
    this.ignored = const <int>{},
    this.onTapWord,
  });

  Color _color(TasmeeWordMark m) {
    switch (m) {
      case TasmeeWordMark.correct:
        return AppColors.emerald;
      case TasmeeWordMark.harakat:
        return AppColors.warning;
      case TasmeeWordMark.wrong:
        return AppColors.danger;
      case TasmeeWordMark.current:
        return AppColors.gold;
      case TasmeeWordMark.pending:
        return AppColors.textMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 8,
      children: <Widget>[
        for (var i = 0; i < words.length; i++) _chip(context, i),
      ],
    );
  }

  Widget _chip(BuildContext context, int i) {
    final w = words[i];
    final muted = ignored.contains(i);
    final marked = w.mark == TasmeeWordMark.correct ||
        w.mark == TasmeeWordMark.harakat ||
        w.mark == TasmeeWordMark.wrong;
    final color = muted ? AppColors.textMuted : _color(w.mark);
    return GestureDetector(
      onTap: marked && onTapWord != null ? () => onTapWord!(i) : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(7),
          color: w.mark == TasmeeWordMark.pending
              ? null
              : color.withValues(alpha: muted ? 0.06 : 0.16),
          border: Border.all(
            color: w.mark == TasmeeWordMark.current
                ? color
                : Colors.transparent,
            width: 1.2,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              w.word,
              style: AppTextStyles.quran(
                  size: 22,
                  color: w.mark == TasmeeWordMark.pending
                      ? AppColors.textPrimary
                      : color),
            ),
            if (marked)
              Container(
                margin: const EdgeInsets.only(top: 2),
                height: 2,
                width: 18,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// شيت الكلمة: اللي المحرّك سمعه، والسبب، وزرار «تجاهل العلامة».
Future<void> showTasmeeWordSheet(
  BuildContext context, {
  required TasmeeWordState word,
  required bool ignored,
  VoidCallback? onIgnore,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.bg2,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(word.word,
                style: AppTextStyles.quran(size: 30, color: AppColors.goldLight)),
            const SizedBox(height: 10),
            Text(
              word.mark == TasmeeWordMark.wrong
                  ? 'المحرّك سمع كلمة تانية'
                  : 'الكلمة صح بحركة غلط',
              style: AppTextStyles.body
                  .copyWith(color: AppColors.textPrimary),
            ),
            if (word.mark == TasmeeWordMark.harakat) ...[
              const SizedBox(height: 6),
              Text(
                '${tasmeeReasonLabel(word.reason)} — ${tasmeeReasonHelp(word.reason)}',
                style: AppTextStyles.bodyMuted,
              ),
            ],
            if ((word.heard ?? '').isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('اللي اتسمع: «${word.heard}»',
                  style: AppTextStyles.bodyMuted),
            ],
            const SizedBox(height: 16),
            if (!ignored)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    onIgnore?.call();
                    Navigator.of(context).pop();
                  },
                  icon: const Icon(Icons.check, size: 18),
                  label: const Text('العلامة دي غلط — تجاهلها'),
                ),
              )
            else
              Text('العلامة دي متجاهلة.', style: AppTextStyles.bodyMuted),
          ],
        ),
      ),
    ),
  );
}

/// وضع الحفظ: الآية مستورة، والكلمة بتظهر بنصها لما تتقال.
///
/// الكلمة اللي لسه ماقراهاش المستخدم بتتعرض كشريط بعرض نصها (مش نقط عشوائية)،
/// واللي بيقراها دلوقتي عليها إطار دهبي. الكلمة الصح بتظهر بنصها أخضر، واللي
/// فيها حركة غلط ببرتقالي، والكلمة الغلط بتبان حمراء بنصها — عشان المستخدم
/// يشوف اللي قاله ويصلّحه — وبتتحول زي الباقي أول ما يقولها صح.
class TasmeeHiddenWords extends StatelessWidget {
  final List<TasmeeWordState> words;
  final Set<int> ignored;
  final ValueChanged<int>? onTapWord;

  const TasmeeHiddenWords({
    super.key,
    required this.words,
    this.ignored = const <int>{},
    this.onTapWord,
  });

  Color _color(TasmeeWordMark m) {
    switch (m) {
      case TasmeeWordMark.correct:
        return AppColors.emerald;
      case TasmeeWordMark.harakat:
        return AppColors.warning;
      case TasmeeWordMark.wrong:
        return AppColors.danger;
      case TasmeeWordMark.current:
        return AppColors.gold;
      case TasmeeWordMark.pending:
        return AppColors.textMuted;
    }
  }

  bool _revealed(TasmeeWordMark m) =>
      m == TasmeeWordMark.correct ||
      m == TasmeeWordMark.harakat ||
      m == TasmeeWordMark.wrong;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 10,
        children: <Widget>[
          for (var i = 0; i < words.length; i++) _word(context, i),
        ],
      );

  Widget _word(BuildContext context, int i) {
    final w = words[i];
    final muted = ignored.contains(i);
    final color = muted ? AppColors.textMuted : _color(w.mark);
    final revealed = _revealed(w.mark) || muted;
    return GestureDetector(
      onTap: revealed && onTapWord != null ? () => onTapWord!(i) : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(7),
          color: w.mark == TasmeeWordMark.current
              ? AppColors.gold.withValues(alpha: 0.12)
              : null,
          border: Border.all(
            color: w.mark == TasmeeWordMark.current
                ? color
                : Colors.transparent,
            width: 1.2,
          ),
        ),
        child: revealed
            ? Text(w.word,
                style: AppTextStyles.quran(size: 22, color: color))
            : Container(
                // شريط بعرض نص الكلمة نفسها — المستخدم يعرف طولها من غير ما يشوفها.
                width: (w.word.runes.length * 7.0).clamp(20.0, 70.0),
                height: 6,
                margin: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
      ),
    );
  }
}
