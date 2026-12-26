import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_icons.dart';
import '../../core/utils/arabic_numbers.dart';
import 'adhkar_models.dart';
import 'adhkar_meaning_sheet.dart';
import 'adhkar_service.dart';

/// كارت الذكر الواحد، وفيه حالتين:
///
///  • مفتوح: النص كامل، وتحته الحاشية أو المصدر، والعدّاد جنبه. كل لمسة على
///    الكارت بتنزّل الباقي واحد، واللمسة المطوّلة بتصفّر العدّاد.
///  • مقفول: سطر واحد قصير بحالته — «باقي كام» أو علامة صح لو خلص — وبيتفتح
///    بلمسة، فالذكر اللي خلص بيفضل موجود ومش بيضيع.
class AdhkarCard extends StatefulWidget {
  final AdhkarItem item;
  final AdhkarCollection collection;
  final int initialCount;

  /// عدد امبارح لنفس العنصر — للعدّ المفتوح بس.
  final int yesterdayCount;

  /// النهاردة أول يوم في العدّ المفتوح (مفيش امبارح يتقارن بيه).
  final bool firstTallyDay;

  final bool expanded;
  final VoidCallback? onExpand;
  final VoidCallback? onCollapse;
  final ValueChanged<int>? onCountChanged;
  final VoidCallback? onCompleted;

  /// زر تشغيل الذكر (لو فيه صوت متأكد منه). بيظهر في الكارت المفتوح بس.
  final Widget? audio;

  const AdhkarCard({
    super.key,
    required this.item,
    required this.collection,
    this.initialCount = 0,
    this.yesterdayCount = 0,
    this.firstTallyDay = false,
    this.expanded = true,
    this.onExpand,
    this.onCollapse,
    this.onCountChanged,
    this.onCompleted,
    this.audio,
  });

  @override
  State<AdhkarCard> createState() => _AdhkarCardState();
}

class _AdhkarCardState extends State<AdhkarCard> {
  /// العدّاد بيوصل من الشاشة بعد قراءة التخزين، فالقيمة اللي فوق هي الأصل
  /// و[_override] بيتحط بس لما المستخدم يلمس الكارت.
  int? _override;
  int get _count => _override ?? widget.initialCount;

  /// عدّ مفتوح: بيتعدّ طالع، من غير هدف ومن غير سقف، وما بيخلصش أبدًا.
  bool get _tally => widget.item.tally;
  int get _yesterday => widget.yesterdayCount;
  bool get _passedYesterday => _tally && _yesterday > 0 && _count > _yesterday;

  /// في العدّ المفتوح في حاجة تحت العدّاد أو تحته لازم تتقال؟
  bool get _hasTallyNote =>
      _tally && (widget.firstTallyDay || _yesterday <= 0 || _passedYesterday);

  int get _target => adhkarTarget(widget.item);
  int get _remaining => (_target - _count).clamp(0, _target);
  bool get _done => !_tally && _count >= _target;

  /// ذكر بيتقال عدد: ليه عدّاد بيعدّ نازل. غير كده لمسة واحدة وخلاص.
  bool get _counted => !_tally && _target > 1;

  Future<void> _tap() async {
    if (!widget.expanded) {
      widget.onExpand?.call();
      return;
    }
    if (_done) return;
    HapticFeedback.lightImpact();
    final next = await AdhkarService.bump(widget.item.id,
        cap: _tally ? null : _target, tally: _tally);
    if (!mounted) return;
    setState(() => _override = next);
    widget.onCountChanged?.call(next);
    // العدّ المفتوح ما بيخلصش: مفيش هدف يوصل له ولا انتقال للي بعده.
    if (!_tally && next >= _target) {
      HapticFeedback.mediumImpact();
      widget.onCompleted?.call();
    }
  }

  Future<void> _reset() async {
    if (!widget.expanded || _count == 0) return;
    HapticFeedback.mediumImpact();
    await AdhkarService.reset(widget.item.id);
    if (!mounted) return;
    setState(() => _override = 0);
    widget.onCountChanged?.call(0);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(
          duration: Duration(seconds: 2), content: Text('اتصفّر العدّاد')));
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _tap,
      onLongPress: _reset,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          gradient: AppColors.cardGradient,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: _done ? AppColors.gold.withOpacity(0.75) : AppColors.border,
            width: _done ? 1.4 : 1,
          ),
        ),
        padding: widget.expanded
            ? const EdgeInsets.fromLTRB(16, 16, 16, 12)
            : const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: widget.expanded ? _openCard() : _closedRow(),
      ),
    );
  }

  /// العدّاد جنب النص طول ما فيه مكان. لما الخط يتكبّر، العدّاد بياكل
  /// نص العرض والنص بيتقطع كلمة في سطر — فبنطلّعه فوق النص بدل ما نضيّق عليه.
  bool _counterAbove(BuildContext context) {
    final size = MediaQuery.textScalerOf(context).scale(20);
    return size >= 26;
  }

  // ── مفتوح ─────────────────────────────────────────────────────────────────

  Widget _openCard() {
    final it = widget.item;
    final verbatim = widget.collection.verbatim;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_counterAbove(context)) ...[
          Row(
            children: [
              _pillFor(),
              const Spacer(),
              _collapseButton(),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            it.text,
            textAlign: TextAlign.right,
            style: it.script == 'quran'
                ? AppTextStyles.quran(
                    size: 20,
                    color: AppColors.textPrimary,
                    height: 2.1,
                  )
                : TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 20,
                    height: 2.2,
                    color: AppColors.textPrimary,
                  ),
          ),
        ] else
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                it.text,
                textAlign: TextAlign.right,
                // الآية بخط المصحف نفسه، والذكر بخط أميري
                style: it.script == 'quran'
                    ? AppTextStyles.quran(
                        size: 20,
                        color: AppColors.textPrimary,
                        height: 2.1,
                      )
                    : TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 20,
                        height: 2.2, // الأميري محتاج مساحة للنزول والصعود
                        color: AppColors.textPrimary,
                      ),
              ),
            ),
            const SizedBox(width: 12),
            _pillFor(),
            const SizedBox(width: 4),
            _collapseButton(),
          ],
        ),
        if (widget.audio != null)
          Align(alignment: AlignmentDirectional.centerStart, child: widget.audio!),
        if (_hasTallyNote) ...[
          const SizedBox(height: 10),
          _TallyCompare(
            yesterday: _yesterday,
            passed: _passedYesterday,
            firstDay: widget.firstTallyDay,
          ),
        ],
        if (verbatim && it.displayNotes != null) ...[
          const SizedBox(height: 10),
          _Notes(it.displayNotes!),
        ] else if (verbatim && (it.footnote ?? '').isNotEmpty) ...[
          const SizedBox(height: 10),
          _Footnote(it.footnote!),
        ],
        if (!verbatim) ...[
          if ((it.source ?? '').isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppIcon(AppIcons.bookMarked,
                    size: 13, stroke: 1.9, color: AppColors.gold),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(it.source!,
                      style: AppTextStyles.caption
                          .copyWith(color: AppColors.goldLight)),
                ),
              ],
            ),
          ],
          if ((it.fadl ?? '').isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppIcon(AppIcons.sparkles,
                    size: 13, stroke: 1.9, color: AppColors.textDim),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(it.fadl!,
                      style: AppTextStyles.caption
                          .copyWith(color: AppColors.textMuted)),
                ),
              ],
            ),
          ],
        ],
        // «المعنى والفضل»: بيظهر بس لو فيه محتوى فعلاً للذكر ده.
        if ((it.meaning ?? '').isNotEmpty ||
            (it.fadl ?? '').isNotEmpty ||
            (it.source ?? it.citation ?? '').isNotEmpty) ...[
          const SizedBox(height: 4),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => showAdhkarMeaningSheet(context, it),
              icon: AppIcon(AppIcons.bookMarked,
                  size: 14, stroke: 1.9, color: AppColors.gold),
              label: Text('المعنى والفضل',
                  style: AppTextStyles.caption
                      .copyWith(color: AppColors.gold)),
            ),
          ),
        ],
        if (_counted) ...[
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: (_count / _target).clamp(0.0, 1.0),
              minHeight: 4,
              backgroundColor: AppColors.border,
              valueColor: AlwaysStoppedAnimation<Color>(
                  _done ? AppColors.gold : AppColors.gold.withOpacity(0.55)),
            ),
          ),
        ],
      ],
    );
  }

  /// العدّاد: العدّ المفتوح بيحط عدد امبارح تحته في نفس العمود.
  Widget _pillFor() {
    if (_tally) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _CounterPill(
            remaining: _remaining,
            target: _target,
            done: _done,
            tally: true,
            count: _count,
          ),
          if (_yesterday > 0) ...[
            const SizedBox(height: 3),
            Text(
              'امبارح ${countOnly(_yesterday)}',
              style: TextStyle(
                fontFamily: AppTheme.uiFont,
                fontSize: 10.5,
                height: 1.3,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ],
      );
    }
    return _CounterPill(remaining: _remaining, target: _target, done: _done);
  }

  /// نفس سهم السطر المقفول، بس مقلوب: معناه «اقفلني». لمسة عليه بتقفل
  /// الكارت من غير ما تعدّ، ولمسة على الكارت نفسه بتعدّ.
  Widget _collapseButton() => GestureDetector(
        onTap: widget.onCollapse,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 26,
          height: 26,
          child: Center(
            child: Transform.rotate(
              angle: 3.141592653589793,
              child: AppIcon(AppIcons.chevronDown,
                  size: 14, stroke: 2, color: AppColors.textDim),
            ),
          ),
        ),
      );

  // ── مقفول ─────────────────────────────────────────────────────────────────

  Widget _closedRow() {
    final it = widget.item;
    return Row(children: [
      _MiniStatus(
          done: _done,
          counted: _counted,
          remaining: _remaining,
          tally: _tally,
          count: _count),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          it.text,
          // سطرين مش سطر: القطع بيفضل على حدود الكلمة، والكلمة المقطوعة في
          // نصها بتتقري كأنها غلطة مش كأنها طيّة.
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.right,
          // وبارتفاع كفاية للعلامات: خط المصحف بيفتح فوق الحرف، ولو الارتفاع
          // ضيّق العلامات بتتقص من فوق.
          style: it.script == 'quran'
              ? AppTextStyles.quran(
                  size: 14,
                  color: _done ? AppColors.textMuted : AppColors.textPrimary,
                  height: 1.9,
                )
              : TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 15,
                  height: 1.85,
                  color: _done ? AppColors.textMuted : AppColors.textPrimary,
                ),
        ),
      ),
      const SizedBox(width: 8),
      AppIcon(AppIcons.chevronDown,
          size: 14, stroke: 2, color: AppColors.textDim),
    ]);
  }
}

/// حالة الذكر وهو مقفول: صح لو خلص، «باقي كام» لو ليه عدد، ودايرة فاضية لو
/// بيتقال مرة واحدة.
class _MiniStatus extends StatelessWidget {
  final bool done;
  final bool counted;
  final int remaining;
  final bool tally;
  final int count;
  const _MiniStatus({
    required this.done,
    required this.counted,
    required this.remaining,
    this.tally = false,
    this.count = 0,
  });

  @override
  Widget build(BuildContext context) {
    if (done) {
      return Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.gold.withOpacity(0.16),
          border: Border.all(color: AppColors.gold, width: 1.2),
        ),
        child: Center(
          child: AppIcon(AppIcons.check,
              size: 14, stroke: 2.4, color: AppColors.gold),
        ),
      );
    }
    if (tally) {
      // العدّ المفتوح ما بيتعلّمش بعلامة صح — مفيش «خلص». بيعرض عدد
      // النهاردة بس، والعدد الصغير بيتكتب بالكلام.
      if (count == 0) {
        return Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.border, width: 1.2),
          ),
        );
      }
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.surface2.withOpacity(0.6),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.border),
        ),
        child: Text(
          countOnly(count),
          style: TextStyle(
            fontFamily: AppTheme.uiFont,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppColors.goldLight,
          ),
        ),
      );
    }
    if (!counted) {
      return Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.border, width: 1.2),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surface2.withOpacity(0.6),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        'باقي ${arNum(remaining)}',
        style: TextStyle(
          fontFamily: AppTheme.uiFont,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: AppColors.textMuted,
        ),
      ),
    );
  }
}

/// العدّاد: الرقم الكبير هو الباقي، وتحته «باقي من ١٠٠» عشان مايتقريش غلط
/// على إنه المنجَز. لما يخلص بقى «تمّ» — العدّاد بينزل، فمابيقلبش فجأة لقراءة
/// تانية (المنجَز من المجموع مكانه شريط التقدّم تحته).
class _CounterPill extends StatelessWidget {
  final int remaining;
  final int target;
  final bool done;
  final bool tally;
  final int count;
  const _CounterPill({
    required this.remaining,
    required this.target,
    required this.done,
    this.tally = false,
    this.count = 0,
  });

  @override
  Widget build(BuildContext context) {
    // العدّ المفتوح: الرقم بيطلع لفوق من غير سقف، وتحته «النهاردة» — مش
    // «باقي من»، عشان مفيش هدف أصلًا.
    if (tally) {
      // صفر في عدّاد كبير بيتقري عدّاد باظ، و«لسه» بتقول نفس الحاجة
      // بصدق. بعد أول لمسة الرقم بيظهر لوحده.
      if (count == 0) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: AppColors.surface2.withOpacity(0.6),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: AppColors.border, width: 1),
          ),
          child: Text(
            'لسه',
            style: TextStyle(
              fontFamily: AppTheme.uiFont,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textMuted,
            ),
          ),
        );
      }
      return AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.surface2.withOpacity(0.6),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: AppColors.border, width: 1),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(
            arNum(count),
            style: TextStyle(
              fontFamily: AppTheme.uiFont,
              fontSize: 18,
              fontWeight: FontWeight.bold,
              height: 1.15,
              color: AppColors.textPrimary,
            ),
          ),
          Text(
            'النهاردة',
            style: TextStyle(
              fontFamily: AppTheme.uiFont,
              fontSize: 9.5,
              height: 1.3,
              color: AppColors.textDim,
            ),
          ),
        ]),
      );
    }
    final counted = target > 1;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: EdgeInsets.symmetric(
          horizontal: counted ? 11 : 12, vertical: counted ? 7 : 8),
      decoration: BoxDecoration(
        color: done
            ? AppColors.gold.withOpacity(0.18)
            : AppColors.surface2.withOpacity(0.6),
        borderRadius: BorderRadius.circular(counted ? 15 : 30),
        border: Border.all(
            color: done ? AppColors.gold : AppColors.border, width: 1),
      ),
      child: done
          ? Row(mainAxisSize: MainAxisSize.min, children: [
              AppIcon(AppIcons.check,
                  size: 13, stroke: 2.4, color: AppColors.gold),
              const SizedBox(width: 5),
              Text(
                'تمّ',
                style: TextStyle(
                  fontFamily: AppTheme.uiFont,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: AppColors.gold,
                ),
              ),
            ])
          : counted
              ? Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(
                    arNum(remaining),
                    style: TextStyle(
                      fontFamily: AppTheme.uiFont,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      height: 1.15,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    // الهدف الصغير بالكلام: «٥» في الحجم ده بتتقري «٠»
                    'باقي من ${target <= 10 ? countWord(target) : arNum(target)}',
                    style: TextStyle(
                      fontFamily: AppTheme.uiFont,
                      fontSize: 9.5,
                      height: 1.3,
                      color: AppColors.textDim,
                    ),
                  ),
                ])
              : Text(
                  'مرة واحدة',
                  style: TextStyle(
                    fontFamily: AppTheme.uiFont,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted,
                  ),
                ),
    );
  }
}

/// حاشية الكتاب: خط صغير باهت فوقه خط رفيع — ومفيش أي كلمة من عندنا.
/// الحاشية مقسّمة: ذكر المساء، الفضل، والتخريج — كل واحد بشكل مختلف.
class _Notes extends StatelessWidget {
  final List<AdhkarNote> notes;
  const _Notes(this.notes);

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(height: 1, color: AppColors.border),
          for (final n in notes) ...[
            const SizedBox(height: 8),
            switch (n.kind) {
              AdhkarNoteKind.basis => Text(
                  'صيغة المساء هنا مبسوطة بصياغة تحريرية: مطلع المساء من حاشية الكتاب '
                  '«${AdhkarItem.stripEveningLead(n.text).replaceAll('\n', ' / ')}» '
                  'وباقي الذكر من متن الكتاب كما هو.',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontFamily: AppTheme.uiFont,
                    fontSize: 11.5,
                    height: 1.7,
                    color: AppColors.gold,
                  ),
                ),
              AdhkarNoteKind.fadl => Text(
                  n.text,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontFamily: AppTheme.uiFont,
                    fontSize: 12.5,
                    height: 1.7,
                    color: AppColors.textMuted,
                  ),
                ),
              AdhkarNoteKind.citation => Text(
                  'المصدر: ${n.text}',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontFamily: AppTheme.uiFont,
                    fontSize: 11.5,
                    height: 1.7,
                    color: AppColors.textDim,
                  ),
                ),
            },
          ],
        ],
      );
}

class _Footnote extends StatelessWidget {
  final String text;
  const _Footnote(this.text);

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(height: 1, color: AppColors.border),
          const SizedBox(height: 8),
          Text(
            text,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontFamily: AppTheme.uiFont,
              fontSize: 11.5,
              height: 1.7,
              color: AppColors.textDim,
            ),
          ),
        ],
      );
}

/// سطر تحت العدّاد المفتوح: توضيح أول يوم أو يوم من غير عدّ، وسطر تشجيع
/// بيظهر لما المستخدم يعدّي عدد امبارح وبيفضل مكانه — مرة واحدة، من غير
/// احتفال ومن غير إنه يتكرر مع كل لمسة.
class _TallyCompare extends StatelessWidget {
  final int yesterday;
  final bool passed;
  final bool firstDay;
  const _TallyCompare({
    required this.yesterday,
    required this.passed,
    required this.firstDay,
  });

  @override
  Widget build(BuildContext context) {
    // أول يوم مالوش «امبارح»، ومابنكتبش صفر ومابنخترعش هدف. ولو امبارح
    // كان موجود ومفيش فيه عدّ، بنقولها زي ما هي بدل ما ندّعي إنه أول يوم.
    String? base;
    if (firstDay) {
      base = 'أول يوم، من بكرة تبدأ تقارن بعدد امبارح';
    } else if (yesterday <= 0) {
      base = 'امبارح مكنش فيه عدّ';
    }
    if (base == null && !passed) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (base != null)
          Text(
            base,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontFamily: AppTheme.uiFont,
              fontSize: 11.5,
              height: 1.5,
              color: AppColors.textDim,
            ),
          ),
        if (passed) ...[
          if (base != null) const SizedBox(height: 4),
          Row(
            children: [
              AppIcon(AppIcons.sparkles,
                  size: 12, stroke: 1.9, color: AppColors.gold),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  'عدّيت عدد امبارح، ربنا يزيدك',
                  style: TextStyle(
                    fontFamily: AppTheme.uiFont,
                    fontSize: 11.5,
                    height: 1.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.goldLight,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// سطر الوقف — بيتعرض لوحده، ومفيش حاجة جنبه.
class WaqfLine extends StatelessWidget {
  final String text;
  const WaqfLine(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.gold.withOpacity(0.07),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.gold.withOpacity(0.35)),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontFamily: AppTheme.uiFont,
            fontSize: 12.5,
            fontWeight: FontWeight.bold,
            color: AppColors.gold,
          ),
        ),
      );
}
