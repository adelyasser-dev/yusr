import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import 'adhkar_audio_service.dart';
import 'adhkar_models.dart';
import 'adhkar_service.dart';

/// مراجعة سمع خاصة (نسخة المراجعة بس، `--dart-define=LISTEN_REVIEW=true`).
///
/// كل صف بيشغّل جزء من ملف الباب ٢٧ المتحمّل **زي ما هو** في مكانه:
///  • «شغّل الذكر كله» — المدى كامل، لفحص النص.
///  • «البداية» — نافذة قصيرة حوالين أول كلمة (١.٥ث قبل و٢.٥ث بعد).
///  • «النهاية» — نافذة قصيرة حوالين آخر كلمة (٢.٥ث قبل و١.٥ث بعد).
///  • تصحيح ±٠.٥ث لكل طرف، والنافذة بتتعاد بعد كل ضغطة، والنتيجة بتتنسخ
///    بأرقام جاهزة.
///
/// مفيش أي تفعيل من هنا: المراجعة بترجع أرقام، والمدى اللي يعدّي هو اللي
/// بيتفعّل بعد كده في بناء عادي. ونجاح صباح ما بيفعّلش المساء: الصفوف اللي
/// نص مسائها مختلف بتتفعّل `am` بس.
const bool kListeningReview =
    bool.fromEnvironment('LISTEN_REVIEW', defaultValue: false);

class ReviewRow {
  /// رقم الذكر في الباب ٢٧.
  final int item;

  /// الصيغة اللي التسجيل بيقراها: am / pm / both.
  final String variant;
  final int startMs;
  final int endMs;

  /// الصيغة اللي بتتفعّل لو الصف عدّى. لو نص المساء مختلف عن نص الصباح،
  /// التسجيل بيقرا نص الصباح بس، فالمراجعة بتفعّل `am` لوحده.
  final String enable;

  const ReviewRow(this.item, this.variant,
      {required this.startMs, required this.endMs, String? enable})
      : enable = enable ?? variant;

  String get itemId => 'hisn/h-027/$item';
}

/// الستة اللي اتسمعوا واتأكدوا على الجهاز (١٣ ديسمبر ٢٠٢٦) — مرجع بس.
const List<ReviewRow> kReviewRows = [
  ReviewRow(5, 'both', startMs: 251890, endMs: 278540),
  ReviewRow(9, 'both', startMs: 356670, endMs: 366900),
  ReviewRow(12, 'both', startMs: 439180, endMs: 452600),
  ReviewRow(13, 'both', startMs: 456030, endMs: 469300),
  ReviewRow(14, 'both', startMs: 471450, endMs: 486180),
  ReviewRow(18, 'both', startMs: 546230, endMs: 563839),
];

/// اللي لسه بيتسمع: ٩ مرشّحين من التفريغ الآلي، الأوقات مرشّحة مش متحققة.
const List<ReviewRow> kPendingRows = [
  ReviewRow(2, 'both', startMs: 76300, endMs: 167460),
  ReviewRow(3, 'both', startMs: 170480, endMs: 211780, enable: 'am'),
  ReviewRow(4, 'am', startMs: 226460, endMs: 238540, enable: 'am'),
  ReviewRow(7, 'both', startMs: 308020, endMs: 319940, enable: 'am'),
  ReviewRow(8, 'both', startMs: 321860, endMs: 354200),
  ReviewRow(11, 'both', startMs: 407760, endMs: 436020),
  ReviewRow(16, 'both', startMs: 512230, endMs: 534859, enable: 'am'),
  ReviewRow(19, 'am', startMs: 567570, endMs: 581400, enable: 'am'),
  ReviewRow(20, 'am', startMs: 584430, endMs: 599500, enable: 'am'),
];

typedef ReviewPlay = Future<bool> Function(
    int chapter, int startMs, int endMs, String key);

class ListeningReviewScreen extends StatefulWidget {
  final ReviewPlay? onPlay;
  final Future<void> Function()? onStop;
  final List<ReviewRow> rows;

  const ListeningReviewScreen(
      {super.key, this.onPlay, this.onStop, this.rows = kPendingRows});

  @override
  State<ListeningReviewScreen> createState() => _ListeningReviewScreenState();
}

class _RowState {
  int startDelta = 0;
  int endDelta = 0;
  bool? startOk;
  bool? endOk;
  bool? textOk;
  String note = '';
}

class _ListeningReviewScreenState extends State<ListeningReviewScreen> {
  final Map<int, _RowState> _st = {};
  String? _msg;
  String? _playing;

  _RowState _row(int item) => _st.putIfAbsent(item, () => _RowState());

  ReviewPlay get _play => widget.onPlay ?? AdhkarAudioService.playChapterRange;

  AdhkarItem? _item(int n) {
    for (final c in AdhkarService.collections) {
      for (final g in c.groups) {
        if (g.number != 27) continue;
        for (final it in g.items) {
          if (it.id == 'hisn/h-027/$n') return it;
        }
      }
    }
    return null;
  }

  /// نص الصباح (اللي التسجيل بيقراه).
  String _amText(ReviewRow r) => _item(r.item)?.text ?? '';

  /// نص المساء لما يكون مختلف فعلًا عن نص الصباح.
  String? _pmText(ReviewRow r) {
    final it = _item(r.item);
    if (it == null) return null;
    final pm = it.eveningBody;
    if (pm == null || pm == it.text) return null;
    return pm;
  }

  String _ts(int ms) {
    final s = ms / 1000;
    final m = s ~/ 60;
    return '$m:${(s - m * 60).toStringAsFixed(1).padLeft(4, '0')}';
  }

  int get _start => 0;
  int get _end => 0;

  Future<void> _playRange(ReviewRow r, int start, int end, String tag) async {
    final s = start < _start ? _start : start;
    final e = end <= s ? s + 800 : end;
    final key = '${r.itemId}#$tag';
    if (_playing == key) {
      await (widget.onStop ?? AdhkarAudioService.stopItem)();
      setState(() => _playing = null);
      return;
    }
    final ok = await _play(27, s, e, key);
    setState(() {
      _msg = ok ? null : 'الصوت مش متحمّل. نزّله من الإعدادات الأول.';
      _playing = ok ? key : null;
    });
  }

  void _nudge(ReviewRow r, bool isStart, int delta) {
    setState(() {
      final st = _row(r.item);
      if (isStart) {
        st.startDelta += delta;
      } else {
        st.endDelta += delta;
      }
    });
  }

  int _startOf(ReviewRow r) => r.startMs + _row(r.item).startDelta;
  int _endOf(ReviewRow r) => r.endMs + _row(r.item).endDelta;

  String _mark(bool? v) => v == null ? '؟' : (v ? '✓' : '✗');

  String get _summary {
    final out = <String>['مراجعة السمع، الباب ٢٧'];
    for (final r in widget.rows) {
      final st = _row(r.item);
      final s = _startOf(r);
      final e = _endOf(r);
      out.add('ذكر ${r.item} [${r.enable}]: البداية ${_mark(st.startOk)} '
          'النهاية ${_mark(st.endOk)} النص ${_mark(st.textOk)} '
          '$s..$e (${_ts(s)}-${_ts(e)})'
          '${st.note.isEmpty ? '' : ' ملاحظة: ${st.note}'}');
    }
    return out.join('\n');
  }

  Widget _tri(String label, bool? current, void Function(bool?) set) {
    Widget chip(String t, bool v) => ChoiceChip(
          label: Text(t),
          selected: current == v,
          onSelected: (_) => setState(() => set(current == v ? null : v)),
        );
    return Row(
      children: [
        SizedBox(width: 64, child: Text(label, style: AppTextStyles.caption)),
        chip('صح', true),
        const SizedBox(width: 6),
        chip('غلط', false),
      ],
    );
  }

  Widget _button(String label, IconData icon, Key key, VoidCallback onTap) =>
      OutlinedButton.icon(
        key: key,
        onPressed: onTap,
        icon: Icon(icon, size: 18),
        label: Text(label),
      );

  @override
  void dispose() {
    (widget.onStop ?? AdhkarAudioService.stopItem)();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
          title: const Text('مراجعة السمع (خاصة)'),
          backgroundColor: AppColors.bg),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'نسخة مراجعة خاصة، مش للنشر. كل زر بيشغّل جزء من ملف الباب الأصلي '
            'زي ما هو، من غير أي قص، وبيقف لوحده في آخره. الأوقات اللي تحت '
            'مرشّحة آليًا ومش متحققة. اسمع «البداية» و«النهاية» و«شغّل الذكر '
            'كله»، عدّل بـ ±٠.٥ث لو محتاج، وبعدين علّم صح/غلط.',
            style: AppTextStyles.caption,
          ),
          if (_msg != null) ...[
            const SizedBox(height: 8),
            Text(_msg!,
                style: AppTextStyles.body.copyWith(color: AppColors.gold)),
          ],
          for (final r in widget.rows) _card(r),
          const SizedBox(height: 18),
          Text(_summary, style: AppTextStyles.caption),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: _summary));
              if (mounted) {
                setState(() => _msg = 'اتنسخت النتيجة. الصقها في الشات.');
              }
            },
            child: const Text('انسخ النتيجة'),
          ),
        ],
      ),
    );
  }

  Widget _card(ReviewRow r) {
    final st = _row(r.item);
    final start = _startOf(r);
    final end = _endOf(r);
    final pm = _pmText(r);
    final playing = _playing;
    final isPlaying = (tag) => playing == '${r.itemId}#$tag';
    // اللي بيتسمع دايمًا هو اللي التسجيل بيقراه: نص الكتاب (الصباح). لو نص
    // المساء مختلف، بنقولها صريح إن المساء مش داخل المراجعة دي.
    final reviewed = pm != null
        ? 'نص الصباح (المساء مختلف)'
        : (r.variant == 'am'
            ? 'نص الصباح'
            : (r.variant == 'pm'
                ? 'نص المساء'
                : 'نص واحد للصباح والمساء'));
    final enables = r.enable == 'both'
        ? 'لو عدّى بيتفعّل في التبويبين'
        : (r.enable == 'am'
            ? 'لو عدّى بيتفعّل في تبويب الصباح بس'
            : 'لو عدّى بيتفعّل في تبويب المساء بس');
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('ذكر ${r.item} — $reviewed',
              style: AppTextStyles.body.copyWith(color: AppColors.gold)),
          Text(
              'من \u2066${_ts(r.startMs)}\u2069 إلى \u2066${_ts(r.endMs)}\u2069'
              ' · $enables',
              style: AppTextStyles.caption),
          const SizedBox(height: 8),
          Text(_amText(r),
              textAlign: TextAlign.right,
              style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 19,
                  height: 2.0,
                  color: AppColors.textPrimary)),
          if (pm != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                      'نص المساء مختلف، والتسجيل بيقرا نص الصباح، '
                      'فمش بيتفعّل من المراجعة دي',
                      style: AppTextStyles.caption
                          .copyWith(color: AppColors.textDim)),
                  const SizedBox(height: 6),
                  Text(pm,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 17,
                          height: 1.9,
                          color: AppColors.textDim)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _button(
                  isPlaying('span') ? 'إيقاف' : 'شغّل الذكر كله',
                  isPlaying('span')
                      ? Icons.stop_rounded
                      : Icons.play_arrow_rounded,
                  Key('review-play-${r.item}'),
                  () => _playRange(r, start, end, 'span')),
              _button(
                  isPlaying('start') ? 'إيقاف' : 'البداية',
                  Icons.first_page_rounded,
                  Key('review-start-${r.item}'),
                  () => _playRange(r, start - 1500, start + 2500, 'start')),
              _button(
                  isPlaying('end') ? 'إيقاف' : 'النهاية',
                  Icons.last_page_rounded,
                  Key('review-end-${r.item}'),
                  () => _playRange(r, end - 2500, end + 1500, 'end')),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _button('٠.٥', Icons.remove, Key('minus-${r.item}-s'),
                  () => _nudge(r, true, -500)),
              const SizedBox(width: 4),
              _button('٠.٥', Icons.add, Key('plus-${r.item}-s'),
                  () => _nudge(r, true, 500)),
              const SizedBox(width: 10),
              Text('البداية \u2066${_ts(start)}\u2069',
                  style: AppTextStyles.caption),
            ],
          ),
          Row(
            children: [
              _button('٠.٥', Icons.remove, Key('minus-${r.item}-e'),
                  () => _nudge(r, false, -500)),
              const SizedBox(width: 4),
              _button('٠.٥', Icons.add, Key('plus-${r.item}-e'),
                  () => _nudge(r, false, 500)),
              const SizedBox(width: 10),
              Text('النهاية \u2066${_ts(end)}\u2069',
                  style: AppTextStyles.caption),
            ],
          ),
          const SizedBox(height: 4),
          _tri('البداية', st.startOk, (v) => st.startOk = v),
          _tri('النهاية', st.endOk, (v) => st.endOk = v),
          _tri('النص', st.textOk, (v) => st.textOk = v),
          TextField(
            key: Key('review-note-${r.item}'),
            onChanged: (v) => st.note = v,
            decoration: const InputDecoration(
                isDense: true, hintText: 'ملاحظة (اختياري)'),
            style: AppTextStyles.caption,
          ),
        ],
      ),
    );
  }
}
