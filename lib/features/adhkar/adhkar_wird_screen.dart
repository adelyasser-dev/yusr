import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/adaptive.dart';
import '../../core/ui/app_icons.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../shared/services/day_boundary.dart';
import '../prayer/prayer_log.dart';
import '../../shared/widgets/common_widgets.dart';
import 'adhkar_models.dart';
import 'adhkar_screen.dart';
import 'adhkar_service.dart';
import 'adhkar_text_scale.dart';
import 'wird_reminders_screen.dart';
import 'wird_summary.dart';

/// ورد اليوم: ١٢ بند — ٦ عليهم تنبيه في وقتهم، و٦ بيتعدّوا من غير تنبيه.
///
/// مفيش كلمة «واجب» هنا ولا في أي مكان في الواجهة: دي سنن مؤكدة، والواجب
/// في الصلاة نفسها. الكلام ده مكتوب كمان في ملف البيانات نفسه.
class AdhkarWirdScreen extends StatefulWidget {
  const AdhkarWirdScreen({super.key});

  @override
  State<AdhkarWirdScreen> createState() => _AdhkarWirdScreenState();
}

/// حالة بند واحد النهاردة: كام خلص من كام، أو كام مرة اتقال.
class _WirdProgress {
  final int done;
  final int total;
  final int ticks;

  /// كام مرة اتعملت المجموعة كاملة (لبنود «بعد كل فرض»).
  final int reps;

  /// عدد امبارح — للعدّ المفتوح بس.
  final int yesterdayTicks;
  const _WirdProgress({
    this.done = 0,
    this.total = 0,
    this.ticks = 0,
    this.reps = 0,
    this.yesterdayTicks = 0,
  });
}

class _AdhkarWirdScreenState extends State<AdhkarWirdScreen> {
  final Map<String, _WirdProgress> _progress = {};
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  List<AdhkarWirdItem> get _items => AdhkarService.categories.wird;

  List<AdhkarChapterRef> _chaptersOf(AdhkarWirdItem w) {
    final out = <AdhkarChapterRef>[];
    for (final c in AdhkarService.collections) {
      for (final g in c.groups) {
        if (g.number != null && w.chapters.contains(g.number)) {
          out.add(AdhkarChapterRef(c, g));
        }
      }
    }
    out.sort((a, b) => (a.group.number ?? 0).compareTo(b.group.number ?? 0));
    return out;
  }

  Future<void> _load() async {
    // نفس الحساب اللي في تبويب العبادة بالحرف: مصدر واحد للأرقام.
    final today = DayBoundary.todayKey();
    final yesterday = DayBoundary.keyFor(
        DayBoundary.shiftDays(DayBoundary.now, -1));
    final days = await WirdSummary.forDays([today, yesterday]);
    final t = days[today];
    final y = days[yesterday];
    if (t == null) return;

    final out = <String, _WirdProgress>{};
    for (final item in t.items) {
      out[item.id] = _WirdProgress(
        done: item.done,
        total: item.total,
        ticks: item.ticks,
        reps: item.reps,
        yesterdayTicks: y?.itemOf(item.id)?.ticks ?? 0,
      );
    }
    if (!mounted) return;
    setState(() {
      _progress
        ..clear()
        ..addAll(out);
      _ready = true;
    });
  }

  Future<void> _open(AdhkarWirdItem w) async {
    final chapters = _chaptersOf(w);
    // «بعد كل فرض» بتتفتح على الصلاة اللي إحنا في وقتها.
    String? note;
    if (w.perPrayer) {
      final now = await PrayerLog.currentPrayerName();
      if (now != null) note = 'بعد صلاة $now';
    }
    if (chapters.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
            duration: Duration(seconds: 3),
            content: Text('فصول البند ده بتوصل مع ملف الأذكار الكامل')));
      return;
    }
    if (chapters.length == 1) {
      final group = chapters.first.group;
      // التبديل بيظهر بس لو العناصر نفسها متصنّفة صباح/مساء. لو مفيش تصنيف
      // على مستوى العنصر، التبديل بيبقى زرار ما بيعملش حاجة وبيعرض نفس
      // الذكر مرتين — فبنشيله بدل ما نطلّعه.
      final hasVariants = group.items.any((it) => it.variant != null);
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => AdhkarItemsScreen(
            collection: chapters.first.collection,
            group: group,
            note: note,
            variants: (w.variant == null || !hasVariants)
                ? const []
                : const ['am', 'pm'],
            initialVariant: hasVariants ? w.variant : null,
          ),
        ),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AdhkarCategoryScreen(
          category: AdhkarCategory(
            id: w.id,
            title: w.title,
            chapters: w.chapters,
            variant: w.variant,
          ),
          chapters: chapters,
        ),
      ),
    );
  }

  static const Map<String, String> _anchors = {
    'fajr': 'بعد الفجر',
    'asr': 'بعد العصر',
    'isha': 'بعد العشاء',
    'prayer': 'بعد كل فرض',
  };

  String _subtitle(AdhkarWirdItem w) {
    if (w.notify) {
      final base = _anchors[w.anchor] ?? 'عليه تنبيه';
      if (w.offsetMinutes == 0) return base;
      final amount = durationWords(w.offsetMinutes);
      return w.offsetMinutes < 0 ? 'قبل $base بـ$amount' : 'بعد $base بـ$amount';
    }
    if (w.perOccurrence) return 'بيتعدّ مع كل مرة، من غير تنبيه';
    if (w.tally) return 'من غير عدد محدد، بيتعدّ مع كل مرة';
    return 'من غير تنبيه';
  }

  @override
  Widget build(BuildContext context) {
    final notified = _items.where((w) => w.notify).toList();
    final countedOnly = _items.where((w) => !w.notify).toList();

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('وردك اليومي'),
        backgroundColor: AppColors.bg,
        actions: [
          IconButton(
            tooltip: 'تنبيهات الورد',
            onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const WirdRemindersScreen())),
            icon: AppIcon(AppIcons.bell,
                size: 20, stroke: 1.9, color: AppColors.gold),
          ),
        ],
      ),
      body: !_ready
          ? const Center(child: CircularProgressIndicator())
          // نفس خط الأذكار اللي في شاشة القراءة: اللي بيكبّر هناك بيكبّر هنا.
          : AdhkarTextScope(
              child: Builder(builder: (context) {
                // بالعرض: المجموعتين جانب بعض، فالورد كله يبان في شاشة
                // واحدة من غير تمرير. بالطول: واحدة تحت التانية زي ما هي.
                final wide = isWideLayout(context);
                // حواف الشاشة: في العرض الأفقي ممكن يبقى فيه نتشة أو شريط
                // تنقّل على الجنب، والشاشة دي مالهاش SafeArea فوقها.
                final safe = MediaQuery.paddingOf(context);
                return ListView(
                  padding: EdgeInsets.fromLTRB(
                    16 + safe.left,
                    wide ? 4 : 8,
                    16 + safe.right,
                    (wide ? 10 : 28) + safe.bottom,
                  ),
                  children: [
                    // السطر ده بيقول اللي عنواني العمودين بيقولوه أصلاً، وفي
                    // العرض الأفقي الطول هو اللي ناقص — فبيتشال هناك. في
                    // الطولي بيفضل زي ما هو.
                    if (!wide) ...[
                      Text(
                        // عدد التنبيهات بالكلام مش برقم: «٥» في الأرقام الهندية
                        // بتتقري «٠» على الحجم ده، والسطر ماينفعش يختلف مع اللي تحته.
                        '${arNum(_items.length)} بند · '
                        '${_countWord(notified.length)} عليهم تنبيه',
                        style: AppTextStyles.caption,
                      ),
                      const SizedBox(height: 12),
                    ],
                    TwoColumns(
                      first: [
                        _Group(
                          title: 'بالمنبّه',
                          items: notified,
                          progress: _progress,
                          subtitle: _subtitle,
                          onTap: _open,
                          compact: wide,
                        ),
                        if (!wide) const SizedBox(height: 14),
                      ],
                      second: [
                        _Group(
                          title: 'بيتعدّ من غير تنبيه',
                          items: countedOnly,
                          progress: _progress,
                          subtitle: _subtitle,
                          onTap: _open,
                          compact: wide,
                        ),
                        if (!wide) const SizedBox(height: 14),
                      ],
                    ),
                    Text(
                      'مفيش حاجة هنا واجبة: دي سنن مؤكدة، والواجب في الصلاة نفسها.',
                      style: AppTextStyles.caption
                          .copyWith(color: AppColors.textDim),
                    ),
                  ],
                );
              }),
            ),
    );
  }
}

/// أعداد صغيرة بالكلام — أوضح من رقم في حجم الخط ده.
String _countWord(int n) {
  const words = <String>[
    'مفيش',
    'واحد',
    'اتنين',
    'تلاتة',
    'أربعة',
    'خمسة',
    'ستة',
    'سبعة',
    'تمانية',
    'تسعة',
    'عشرة',
  ];
  if (n >= 0 && n < words.length) return words[n];
  return arNum(n);
}

class _Group extends StatelessWidget {
  final String title;
  final List<AdhkarWirdItem> items;
  final Map<String, _WirdProgress> progress;
  final String Function(AdhkarWirdItem) subtitle;
  final void Function(AdhkarWirdItem) onTap;

  /// الوضع الأفقي: الورد كله لازم يبان من غير تمرير، فالسطور بتتضغط.
  final bool compact;

  const _Group({
    required this.title,
    required this.items,
    required this.progress,
    required this.subtitle,
    required this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.only(bottom: compact ? 5 : 8, right: 2),
            child: Text(title, style: AppTextStyles.caption),
          ),
          GlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0)
                  Divider(
                      height: 1,
                      thickness: 1,
                      color: AppColors.border.withOpacity(0.55)),
                _WirdRow(
                  item: items[i],
                  progress: progress[items[i].id] ?? const _WirdProgress(),
                  subtitle: subtitle(items[i]),
                  onTap: () => onTap(items[i]),
                  compact: compact,
                ),
              ],
            ]),
          ),
        ],
      );
}

class _WirdRow extends StatelessWidget {
  final AdhkarWirdItem item;
  final _WirdProgress progress;
  final String subtitle;
  final VoidCallback onTap;
  final bool compact;

  const _WirdRow({
    required this.item,
    required this.progress,
    required this.subtitle,
    required this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final done = progress.total > 0 && progress.done >= progress.total;
    return InkWell(
      onTap: onTap,
      child: Padding(
        // ١٢ فوق وتحت في الطولي (السطر بيبقى لوحده)، و٢ في الأفقي عشان
        // الستة سطور في كل عمود يخلصوا قبل آخر الشاشة.
        padding: EdgeInsets.symmetric(vertical: compact ? 2 : 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: item.notify
                  ? AppIcon(AppIcons.bell,
                      size: 17, stroke: 1.8, color: AppColors.gold)
                  : Center(
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: AppColors.textDim,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: AppTextStyles.body.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: AppTextStyles.caption),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _Trailing(
              item: item,
              progress: progress,
              done: done,
            ),
            const SizedBox(width: 6),
            AppIcon(AppIcons.chevronLeft, size: 13, color: AppColors.gold),
          ],
        ),
      ),
    );
  }
}

/// آخر السطر: عدّاد البند. اللي بيتكرر مع كل مرة بيعرض عدد مرات النهاردة،
/// واللي بيتقال مرة بيعرض كام خلص من كام.
class _Trailing extends StatelessWidget {
  final AdhkarWirdItem item;
  final _WirdProgress progress;
  final bool done;

  const _Trailing({
    required this.item,
    required this.progress,
    required this.done,
  });

  @override
  Widget build(BuildContext context) {
    // «بعد كل فرض» بتتقال خمس مرات في اليوم، فالسطر بيعدّ الصلوات مش
    // الذكر مرة واحدة: «٣ من ٥ صلوات».
    if (item.perPrayer) {
      return Text(
        '${countOnly(progress.reps)} من خمس صلوات',
        style: AppTextStyles.caption.copyWith(
          color: progress.reps >= 5 ? AppColors.gold : AppColors.textMuted,
        ),
      );
    }
    if (item.perOccurrence || item.tally) {
      if (progress.ticks == 0) {
        return Text('لسه', style: AppTextStyles.caption);
      }
      final today = Text(timesCount(progress.ticks),
          style: AppTextStyles.caption.copyWith(color: AppColors.goldLight));
      // في العدّ المفتوح، عدد امبارح تحت عدد النهاردة عشان المستخدم يعرف
      // هو بيعدّي إيه.
      if (!item.tally || progress.yesterdayTicks == 0) return today;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          today,
          const SizedBox(height: 1),
          Text('امبارح ${countOnly(progress.yesterdayTicks)}',
              style: AppTextStyles.caption
                  .copyWith(fontSize: 10.5, color: AppColors.textDim)),
        ],
      );
    }
    if (progress.total == 0) {
      return Text('—', style: AppTextStyles.caption);
    }
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (done) ...[
        AppIcon(AppIcons.check, size: 13, stroke: 2.4, color: AppColors.gold),
        const SizedBox(width: 4),
      ],
      Text(
        '${arNum(progress.done)} من ${arNum(progress.total)}',
        style: AppTextStyles.caption.copyWith(
          color: done ? AppColors.gold : AppColors.textMuted,
        ),
      ),
    ]);
  }
}
