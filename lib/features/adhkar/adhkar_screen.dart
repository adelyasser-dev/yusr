import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/adaptive.dart';
import '../../core/ui/app_icons.dart';
import '../../core/ui/yusr_tile.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../shared/widgets/common_widgets.dart';
import 'adhkar_card.dart';
import 'adhkar_audio_service.dart';
import 'adhkar_audio_sheet.dart';
import 'adhkar_models.dart';
import 'adhkar_service.dart';
import 'adhkar_text_scale.dart';
import 'adhkar_sources_screen.dart';
import 'adhkar_wird_screen.dart';

/// فصل مع مجموعته — الفئات بتدوّر على الفصول بأرقامها مهما كانت المجموعة.
class AdhkarChapterRef {
  final AdhkarCollection collection;
  final AdhkarGroup group;
  const AdhkarChapterRef(this.collection, this.group);
}

/// «ذكر واحد» / «ذكرين» / «٣ أذكار» / «١١ ذكر».
String _itemsLabel(int n) {
  if (n == 1) return 'ذكر واحد';
  if (n == 2) return 'ذكرين';
  if (n >= 3 && n <= 10) return '${smallCount(n)} أذكار';
  return '${arNum(n)} ذكر';
}

/// «فصل واحد» / «فصلين» / «٥ فصول» / «١١ فصل».
String _chaptersLabel(int n) {
  if (n == 1) return 'فصل واحد';
  if (n == 2) return 'فصلين';
  if (n >= 3 && n <= 10) return '${smallCount(n)} فصول';
  return '${arNum(n)} فصل';
}

/// جذر تبويب الأذكار: بحث فوق، وبعده الفئات الستاشر بالترتيب اللي آدل
/// اختاره، وبعدهم الأدعية المختارة والمصادر.
///
/// مفيش سطر «ورد النهاردة» هنا بالتصميم: القرار لسه عند آدل، ومابنيتش على
/// تخمين.
class AdhkarScreen extends StatefulWidget {
  const AdhkarScreen({super.key});

  @override
  State<AdhkarScreen> createState() => _AdhkarScreenState();
}

class _AdhkarScreenState extends State<AdhkarScreen> {
  final _search = TextEditingController();
  bool _ready = false;
  String? _lastGroupId;
  String? _lastVariant;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await AdhkarService.load();
    final last = await AdhkarService.lastGroupId();
    final lastVariant = await AdhkarService.lastVariant();
    if (!mounted) return;
    setState(() {
      _lastGroupId = last;
      _lastVariant = lastVariant;
      _ready = true;
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<AdhkarCollection> get _cols => AdhkarService.collections;

  List<AdhkarChapterRef> _chaptersOf(AdhkarCategory cat) {
    final out = <AdhkarChapterRef>[];
    for (final c in _cols) {
      for (final g in c.groups) {
        if (g.number != null && cat.chapters.contains(g.number)) {
          out.add(AdhkarChapterRef(c, g));
        }
      }
    }
    out.sort((a, b) => (a.group.number ?? 0).compareTo(b.group.number ?? 0));
    return out;
  }

  AdhkarChapterRef? get _resume {
    final id = _lastGroupId;
    if (id == null) return null;
    for (final c in _cols) {
      for (final g in c.groups) {
        if (g.id == id) return AdhkarChapterRef(c, g);
      }
    }
    return null;
  }

  void _openItems(AdhkarChapterRef ref, {List<String> variants = const [], String? variant}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AdhkarItemsScreen(
          collection: ref.collection,
          group: ref.group,
          variants: variants,
          initialVariant: variant,
        ),
      ),
    );
  }

  void _openCategory(AdhkarCategory cat) {
    final chapters = _chaptersOf(cat);
    if (chapters.length == 1) {
      // فئة فيها فصل واحد (زي الصباح والمساء) بتفتح الفصل على طول.
      _openItems(chapters.first,
          variants: cat.variants, variant: cat.variant);
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            AdhkarCategoryScreen(category: cat, chapters: chapters),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim();
    final hits =
        query.isEmpty ? const <AdhkarHit>[] : AdhkarService.search(query);
    final verbatim = _cols.where((c) => c.verbatim).toList();
    final curated = _cols.where((c) => !c.verbatim).toList();
    final cats = AdhkarService.categories.categories;
    final resume = _resume;

    // سطر فئة. بالعرض بينقسموا عمودين جانب بعض بدل ١٦ سطر ورا بعض.
    List<Widget> catRows(List<AdhkarCategory> list) => [
          for (var i = 0; i < list.length; i++) ...[
            if (i > 0)
              Divider(
                  height: 1,
                  thickness: 1,
                  color: AppColors.border.withOpacity(0.55)),
            _CategoryRow(
              category: list[i],
              chapterCount: _chaptersOf(list[i]).length,
              onTap: () => _openCategory(list[i]),
            ),
          ],
        ];

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Row(children: [
            Text('الأذكار', style: AppTextStyles.headline2),
            const SizedBox(width: 10),
            // السطر كان تحت العنوان لوحده؛ بقى جنبه بخط صغير — نفس
            // المعلومة بارتفاع أقل.
            Expanded(
              child: Text('كلها جوه التطبيق، وتشتغل من غير إنترنت',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 10.5, color: AppColors.textMuted)),
            ),
            if (AdhkarService.usingFixture)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.warning.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                  border:
                      Border.all(color: AppColors.warning.withOpacity(0.4)),
                ),
                child: Text('بيانات تجريبية',
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.warning)),
              ),
          ]),
          const SizedBox(height: 10),
          _SearchField(controller: _search, onChanged: (_) => setState(() {})),
          const SizedBox(height: 16),
          if (!_ready)
            // قبل ما البيانات توصل: هيكل سطور زي اللي جاية، مش سبينر.
            // السبينر بيخلي الشاشة تبان فاضية؛ الهيكل بيوري إن فيه محتوى
            // جاي في نفس الشكل.
            const _AdhkarSkeleton()
          else if (query.isNotEmpty) ...[
            Text(resultsCount(hits.length), style: AppTextStyles.bodyMuted),
            const SizedBox(height: 10),
            for (final h in hits) ...[
              _HitTile(hit: h),
              const SizedBox(height: 10),
            ],
            if (hits.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 30),
                child: Column(children: [
                  AppIcon(AppIcons.list,
                      size: 34, stroke: 1.6, color: AppColors.textDim),
                  const SizedBox(height: 10),
                  Text('مفيش نتيجة للبحث ده', style: AppTextStyles.bodyMuted),
                ]),
              ),
          ] else ...[
            if (resume != null) ...[
              GlassCard(
                onTap: () => _openItems(resume, variant: _lastVariant),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(children: [
                  AppIcon(AppIcons.play,
                      size: 13, stroke: 2, color: AppColors.gold),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                        'كمّل من: ${resume.group.title}'
                        '${_lastVariant == null ? '' : ' · ${AdhkarService.categories.labelOf(_lastVariant!)}'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption
                            .copyWith(color: AppColors.goldLight)),
                  ),
                  AppIcon(AppIcons.chevronLeft,
                      size: 12, color: AppColors.gold),
                ]),
              ),
              const SizedBox(height: 14),
            ],
            if (AdhkarService.categories.wird.isNotEmpty) ...[
              GlassCard(
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const AdhkarWirdScreen())),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(children: [
                  AppIcon(AppIcons.tasbih, size: 22, color: AppColors.gold),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('وردك اليومي',
                              style: AppTextStyles.body.copyWith(
                                  fontWeight: FontWeight.bold, fontSize: 16)),
                          Text(
                              '${arNum(AdhkarService.categories.wird.length)} بند · '
                              '${arNum(AdhkarService.categories.wird.where((w) => w.notify).length)} عليهم تنبيه',
                              style: AppTextStyles.caption),
                        ]),
                  ),
                  AppIcon(AppIcons.chevronLeft,
                      size: 14, color: AppColors.gold),
                ]),
              ),
              const SizedBox(height: 14),
            ],
            if (cats.isNotEmpty) ...[
              GlassCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: !isWideLayout(context)
                    ? Column(children: catRows(cats))
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                                children: catRows(cats.sublist(
                                    0, (cats.length + 1) ~/ 2))),
                          ),
                          Container(
                            width: 1,
                            margin: const EdgeInsets.symmetric(vertical: 6),
                            color: AppColors.border.withOpacity(0.55),
                          ),
                          Expanded(
                            child: Column(
                                children:
                                    catRows(cats.sublist((cats.length + 1) ~/ 2))),
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: 14),
            ],
            for (final c in curated) ...[
              _CuratedEntry(collection: c),
              const SizedBox(height: 14),
            ],
            if (verbatim.isNotEmpty && cats.isEmpty) ...[
              // ملف الفئات ناقص: بنعرض الفصول زي الأول بدل ما الشاشة تفضل فاضية.
              _BookEntry(collection: verbatim.first),
              const SizedBox(height: 14),
            ],
            const SizedBox(height: 2),
            GlassCard(
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const AdhkarSourcesScreen())),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(children: [
                AppIcon(AppIcons.list, size: 20, color: AppColors.gold),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('المصادر',
                            style: AppTextStyles.body
                                .copyWith(fontWeight: FontWeight.bold)),
                        Text('كل نص جاي من فين، وأي نسخة، وأي رخصة',
                            style: AppTextStyles.caption),
                      ]),
                ),
                AppIcon(AppIcons.chevronLeft, size: 14, color: AppColors.gold),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}

/// سطر فئة على الجذر. الفئة اللي فصولها لسه مش في النسخة دي بتظهر باهتة
/// ومكتوب عليها «لسه» — مش بتختفي، عشان آدل يشوف التجميع كامل.
/// أيقونة الفئة من عنوانها — كده كل سطر ليه مربع أيقونة زي باقي التطبيق
/// من غير ما نضيف حقل جديد للبيانات.
AppIcons _iconFor(String title) {
  if (title.contains('صباح')) return AppIcons.sunrise;
  if (title.contains('مساء')) return AppIcons.sunset;
  if (title.contains('نوم')) return AppIcons.moon;
  if (title.contains('صلاة') || title.contains('وضوء')) return AppIcons.bell;
  if (title.contains('قرآن')) return AppIcons.mushaf;
  if (title.contains('استغفار') || title.contains('تسبيح')) return AppIcons.tasbih;
  if (title.contains('دعاء') || title.contains('أدعية')) return AppIcons.messageCircle;
  return AppIcons.bookOpen;
}

class _CategoryRow extends StatelessWidget {
  final AdhkarCategory category;
  final int chapterCount;
  final VoidCallback onTap;

  const _CategoryRow({
    required this.category,
    required this.chapterCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final empty = chapterCount == 0;
    return Opacity(
      opacity: empty ? 0.45 : 1,
      child: YusrTile(
        icon: _iconFor(category.title),
        title: category.title,
        subtitle: empty
            ? 'مش متاح في النسخة دي'
            : _chaptersLabel(chapterCount),
        onTap: onTap,
      ),
    );
  }
}

/// هيكل تحميل الأذكار: تلات سطور بشكل الكارت نفسه.
class _AdhkarSkeleton extends StatelessWidget {
  const _AdhkarSkeleton();

  @override
  Widget build(BuildContext context) {
    Widget line(double w) => Container(
          width: w,
          height: 10,
          decoration: BoxDecoration(
            color: AppColors.textDim.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(4),
          ),
        );
    return Column(
      children: [
        for (var i = 0; i < 3; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.textDim.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      line(120),
                      const SizedBox(height: 8),
                      line(70),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  const _SearchField({required this.controller, required this.onChanged});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: AppColors.surface2.withOpacity(0.55),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(children: [
          AppIcon(AppIcons.search,
              size: 17, stroke: 1.8, color: AppColors.textDim),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              style: AppTextStyles.body,
              textDirection: TextDirection.rtl,
              cursorColor: AppColors.gold,
              decoration: InputDecoration(
                // الإطار والملء بيتشالوا من التلاتة مع بعض: ثيم التطبيق
                // بيحدّد enabledBorder/focusedBorder، ولو سيبنا واحد منهم
                // بيرسم إطار تاني جوه إطار الحقل.
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                isDense: true,
                filled: false,
                contentPadding: EdgeInsets.symmetric(vertical: 14),
                hintText: 'دوّر في الأذكار — من غير تشكيل',
                hintStyle: AppTextStyles.bodyMuted,
              ),
            ),
          ),
          if (controller.text.isNotEmpty)
            GestureDetector(
              onTap: () {
                controller.clear();
                onChanged('');
              },
              child: AppIcon(AppIcons.x, size: 16, color: AppColors.textDim),
            ),
        ]),
      );
}

/// كل فصول الكتاب في قايمة واحدة — بيظهر بس لو ملف الفئات ناقص.
class _BookEntry extends StatelessWidget {
  final AdhkarCollection collection;
  const _BookEntry({required this.collection});

  @override
  Widget build(BuildContext context) => GlassCard(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              AppIcon(AppIcons.bookMarked, size: 22, color: AppColors.gold),
              const SizedBox(width: 10),
              Expanded(
                child: Text(collection.title,
                    style: AppTextStyles.body
                        .copyWith(fontWeight: FontWeight.bold, fontSize: 16)),
              ),
            ]),
            const SizedBox(height: 8),
            for (final g in collection.groups)
              InkWell(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => AdhkarItemsScreen(
                          collection: collection, group: g)),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(children: [
                    Expanded(child: Text(g.title, style: AppTextStyles.body)),
                    Text('${arNum(g.items.length)}',
                        style: AppTextStyles.caption),
                    const SizedBox(width: 8),
                    AppIcon(AppIcons.chevronLeft,
                        size: 13, color: AppColors.gold),
                  ]),
                ),
              ),
          ],
        ),
      );
}

/// مدخل المجموعة المختارة: أقسامها ظاهرة تحته، وكل قسم بيفتح عناصره.
class _CuratedEntry extends StatelessWidget {
  final AdhkarCollection collection;
  const _CuratedEntry({required this.collection});

  @override
  Widget build(BuildContext context) => GlassCard(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              AppIcon(AppIcons.sparkles, size: 22, color: AppColors.gold),
              const SizedBox(width: 10),
              Expanded(
                child: Text(collection.title,
                    style: AppTextStyles.body
                        .copyWith(fontWeight: FontWeight.bold, fontSize: 16)),
              ),
              Text('${arNum(collection.itemCount)} دعاء',
                  style: AppTextStyles.caption),
            ]),
            const SizedBox(height: 8),
            for (final g in collection.groups)
              InkWell(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) =>
                          AdhkarItemsScreen(collection: collection, group: g)),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(children: [
                    Expanded(
                      child: Text(g.title, style: AppTextStyles.body),
                    ),
                    Text('${arNum(g.items.length)}',
                        style: AppTextStyles.caption),
                    const SizedBox(width: 8),
                    AppIcon(AppIcons.chevronLeft,
                        size: 13, color: AppColors.gold),
                  ]),
                ),
              ),
          ],
        ),
      );
}

class _HitTile extends StatelessWidget {
  final AdhkarHit hit;
  const _HitTile({required this.hit});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => AdhkarItemsScreen(
                    collection: hit.collection,
                    group: hit.group,
                    focusItemId: hit.item.id,
                  )),
        ),
        child: GlassCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                hit.item.text,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 16,
                    height: 1.9,
                    color: AppColors.textPrimary),
              ),
              const SizedBox(height: 6),
              Text(hit.origin,
                  style: AppTextStyles.caption
                      .copyWith(color: AppColors.goldLight)),
            ],
          ),
        ),
      );
}

/// فصول فئة واحدة بترتيب الكتاب.
class AdhkarCategoryScreen extends StatelessWidget {
  final AdhkarCategory category;
  final List<AdhkarChapterRef> chapters;

  const AdhkarCategoryScreen({
    super.key,
    required this.category,
    required this.chapters,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.bg,
        appBar: AppBar(
          title: Text(category.title),
          backgroundColor: AppColors.bg,
        ),
        body: chapters.isEmpty
            ? const _MissingContent()
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  for (final r in chapters)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: GlassCard(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => AdhkarItemsScreen(
                                    collection: r.collection,
                                    group: r.group,
                                    variants: category.variants,
                                    initialVariant: category.variant,
                                  )),
                        ),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 14),
                        child: Row(children: [
                          Expanded(
                            child: Text(r.group.title,
                                style: AppTextStyles.body),
                          ),
                          Text(_itemsLabel(r.group.items.length),
                              style: AppTextStyles.caption),
                          const SizedBox(width: 8),
                          AppIcon(AppIcons.chevronLeft,
                              size: 13, color: AppColors.gold),
                        ]),
                      ),
                    ),
                ],
              ),
      );
}

/// فئة فصولها لسه مش في النسخة اللي في الإيد — بتقول كده بوضوح.
class _MissingContent extends StatelessWidget {
  const _MissingContent();

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(AppIcons.list,
                  size: 34, stroke: 1.6, color: AppColors.textDim),
              const SizedBox(height: 12),
              Text(
                'فصول الفئة دي بتوصل مع ملف الأذكار الكامل.\n'
                'النسخة اللي في الإيد تجريبية.',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMuted,
              ),
            ],
          ),
        ),
      );
}

/// عناصر فصل أو قسم: ذكر واحد مفتوح في المرة، والباقي سطور مقفولة.
///
/// اللمسة على الذكر المفتوح بتنزّل الباقي واحد. لما يوصل صفر، الذكر بيقفل
/// (أو بيختفي، حسب [kAdhkarDoneStyle]) واللي بعده بيتفتح لوحده وبينزل في
/// الشاشة عشان يكمّل من غير ما يدوّر.
class AdhkarItemsScreen extends StatefulWidget {
  final AdhkarCollection collection;
  final AdhkarGroup group;
  final String? focusItemId;

  /// سطر صغير فوق العناصر — زي «بعد صلاة العصر» لما يتفتح من الورد.
  final String? note;

  /// نسخ الفصل المشترك (صباح/مساء). فاضية معناها فصل عادي.
  final List<String> variants;
  final String? initialVariant;

  /// شكل الذكر اللي خلص. الافتراضي هو اللي في [kAdhkarDoneStyle]، والپاراميتر
  /// موجود عشان التستات تغطي الحالتين من غير ما نغيّر الثابت.
  final AdhkarDoneStyle doneStyle;

  const AdhkarItemsScreen({
    super.key,
    required this.collection,
    required this.group,
    this.focusItemId,
    this.note,
    this.variants = const [],
    this.initialVariant,
    this.doneStyle = kAdhkarDoneStyle,
  });

  @override
  State<AdhkarItemsScreen> createState() => _AdhkarItemsScreenState();
}

class _AdhkarItemsScreenState extends State<AdhkarItemsScreen> {
  Map<String, int> _counts = const {};

  /// عدّ امبارح لكل عنصر — بيتقارن بيه العدّ المفتوح.
  Map<String, int> _yCounts = const {};

  /// العناصر اللي النهاردة أول يوم ليهم في العدّ المفتوح.
  Set<String> _firstTally = const {};
  bool _loaded = false;
  String? _openId;

  /// المستخدم قفل الكارت بنفسه (بسهم الإغلاق)، فمابنفتحش لوحده تاني.
  bool _closedByUser = false;
  String? _variant;
  final Map<String, GlobalKey> _keys = {};

  @override
  void initState() {
    super.initState();
    _variant = widget.initialVariant ??
        (widget.variants.isEmpty ? null : widget.variants.first);
    // الحزمة المختارة بتتقرأ هنا كمان، مش في الشيت بس: من غير كده التطبيق
    // بيبدأ بالافتراضي (جمعة) كل مرة، والقارئ المختار بيتغيّر أول ما الشيت
    // يتفتح — وده اللي المستخدم سمعه كخليط أصوات.
    AdhkarAudioService.loadPack();
    _load();
  }

  /// العناصر الظاهرة في النسخة الحالية. اللي الكتاب حاطط نسخته المسائية في
  /// الحاشية بيتحوّل هنا، فالكارت بياخد النص الصح من غير ما يعرف النسخة.
  List<AdhkarItem> get _items => widget.group.items
      .where((it) => it.showsIn(_variant))
      .map((it) => it.forVariant(_variant))
      .toList();

  /// رقم الباب اللي العناصر دي جواه (من الـid زي `hisn/h-027/5`). بيرجع
  /// null لو المجموعة فيها أكتر من باب أو عناصر مش من حصن المسلم.
  int? get _chapterNum {
    int? num;
    for (final it in widget.group.items) {
      final parts = it.id.split('/');
      if (parts.length < 2 || !parts[1].startsWith('h-')) return null;
      final n = int.tryParse(parts[1].substring(2));
      if (n == null) return null;
      num ??= n;
      if (n != num) return null;
    }
    return num;
  }

  int _targetOf(AdhkarItem it) => adhkarTarget(it);
  int _countOf(String id) => _counts[id] ?? 0;
  bool _isDone(AdhkarItem it) => !it.tally && _countOf(it.id) >= _targetOf(it);

  List<AdhkarItem> get _visible => widget.doneStyle == AdhkarDoneStyle.hide
      ? _items.where((it) => it.tally || !_isDone(it)).toList()
      : _items;

  /// العدّ المفتوح ما بيخلصش، فمابيدخلش في «خلص الفصل كله».
  bool get _allDone {
    final counted = _items.where((it) => !it.tally).toList();
    return counted.isNotEmpty && counted.every(_isDone);
  }

  Future<void> _load() async {
    final ids = _items.map((e) => e.id);
    final c = await AdhkarService.countsFor(ids, variant: _variant);
    final y = await AdhkarService.yesterdayCountsFor(ids, variant: _variant);
    final first = await AdhkarService.tallyFirstDayItems(ids);
    AdhkarService.rememberGroup(widget.group.id, variant: _variant);
    if (!mounted) return;
    setState(() {
      _counts = c;
      _yCounts = y;
      _firstTally = first;
      _loaded = true;
      _closedByUser = false;
      _openId = _firstOpen(c);
    });
  }

  String? _firstOpen(Map<String, int> counts) {
    final items = _items;
    if (items.isEmpty) return null;
    final focus = widget.focusItemId;
    if (focus != null && items.any((it) => it.id == focus)) return focus;
    for (final it in items) {
      if ((counts[it.id] ?? 0) < _targetOf(it)) return it.id;
    }
    return items.first.id;
  }

  String? get _open {
    final vis = _visible;
    if (vis.isEmpty) return null;
    final id = _openId;
    if (id != null && vis.any((e) => e.id == id)) return id;
    if (_closedByUser) return null;
    final pending = vis.where((e) => !_isDone(e)).toList();
    return (pending.isNotEmpty ? pending.first : vis.first).id;
  }

  /// الذكر اللي خلص لسه دلوقتي: بيقفل ويفتح اللي بعده وينزل عليه.
  void _advanceFrom(String doneId) {
    final vis = _visible;
    String? next;
    final i = vis.indexWhere((e) => e.id == doneId);
    if (i >= 0) {
      for (var j = i + 1; j < vis.length; j++) {
        if (!_isDone(vis[j])) {
          next = vis[j].id;
          break;
        }
      }
      if (next == null) {
        for (var j = i - 1; j >= 0; j--) {
          if (!_isDone(vis[j])) {
            next = vis[j].id;
            break;
          }
        }
      }
    }
    setState(() {
      _closedByUser = false;
      _openId = next;
    });
    if (next != null) _scrollTo(next);
  }

  void _scrollTo(String id) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _keys[id]?.currentContext;
      if (ctx == null) return;
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.02,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _switchVariant(String v) {
    if (v == _variant) return;
    setState(() {
      _variant = v;
      _loaded = false;
      _openId = null;
      _closedByUser = false;
      _counts = const {};
      _yCounts = const {};
      _firstTally = const {};
    });
    _load();
  }

  Future<void> _restartAll() async {
    await AdhkarService.resetAll(_items.map((e) => e.id), variant: _variant);
    if (!mounted) return;
    setState(() {
      _counts = {for (final it in _items) it.id: 0};
      _openId = _items.isEmpty ? null : _items.first.id;
    });
  }

  @override
  Widget build(BuildContext context) {
    final vis = _visible;
    final open = _open;
    final showFooter = _loaded && _allDone;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: Text(widget.group.title),
        backgroundColor: AppColors.bg,
      ),
      // مفتاح حجم الخط في شريط تحت، زي المصحف: باين على طول وقريب من
      // الإبهام، ومساحته محجوزة فمش بيغطي نص ولا عدّاد.
      bottomNavigationBar: AdhkarScaleBar(compact: isWideLayout(context)),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          // بالعرض السطر بيمتد على الشاشة كلها فيبقى طويل ومتعب؛ بنحط
          // الكروت في عمود بعرض مقروء في النص. بالطول مفيش أي فرق.
          : AdhkarTextScope(
              child: ReadableColumn(
              child: Column(
              children: [
                if ((widget.note ?? '').isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: Text(
                      widget.note!,
                      textAlign: TextAlign.right,
                      style: AppTextStyles.caption.copyWith(color: AppColors.goldLight),
                    ),
                  ),
                if (widget.variants.length > 1)
                  _VariantToggle(
                    variants: widget.variants,
                    current: _variant,
                    onChanged: _switchVariant,
                  ),
                if (_loaded && _chapterNum != null)
                  ChapterAudioBar(
                    key: ValueKey('cab-$_variant'),
                    chapterNum: _chapterNum!,
                    variant: _variant,
                    itemIds: _items.map((e) => e.id).toList(),
                  ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                    itemCount: vis.length + (showFooter ? 1 : 0),
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, i) {
                      if (i == vis.length) {
                        return _DoneFooter(onRestart: _restartAll);
                      }
                      final it = vis[i];
                      final key = _keys.putIfAbsent(it.id, () => GlobalKey());
                      return AdhkarCard(
                        key: key,
                        item: it,
                        collection: widget.collection,
                        initialCount: _countOf(it.id),
                        yesterdayCount: _yCounts[it.id] ?? 0,
                        firstTallyDay: _firstTally.contains(it.id),
                        expanded: it.id == open,
                        onExpand: () => setState(() {
                          _closedByUser = false;
                          _openId = it.id;
                        }),
                        onCollapse: () => setState(() {
                          _closedByUser = true;
                          _openId = null;
                        }),
                        onCountChanged: (n) => setState(() {
                          _counts = {..._counts, it.id: n};
                        }),
                        onCompleted: () => _advanceFrom(it.id),
                        audio: it.id == open
                            ? DhikrAudioButton(
                                key: ValueKey('da-${it.id}-$_variant'),
                                itemId: it.id,
                                variant: _variant)
                            : null,
                      );
                    },
                  ),
                ),
              ],
            ),
            ),
            ),
    );
  }
}

/// تبديل النسخة في الفصل المشترك: صباح / مساء.
class _VariantToggle extends StatelessWidget {
  final List<String> variants;
  final String? current;
  final ValueChanged<String> onChanged;

  const _VariantToggle({
    required this.variants,
    required this.current,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: AppColors.surface2.withOpacity(0.55),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              for (final v in variants)
                Expanded(
                  child: GestureDetector(
                    onTap: () => onChanged(v),
                    behavior: HitTestBehavior.opaque,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: v == current
                            ? AppColors.gold.withOpacity(0.18)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: v == current
                              ? AppColors.gold.withOpacity(0.55)
                              : Colors.transparent,
                        ),
                      ),
                      child: Text(
                        AdhkarService.categories.labelOf(v),
                        style: AppTextStyles.body.copyWith(
                          fontSize: 13.5,
                          fontWeight: v == current
                              ? FontWeight.bold
                              : FontWeight.normal,
                          color: v == current
                              ? AppColors.gold
                              : AppColors.textMuted,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
}

/// آخر الفصل لما يخلص: بيقول خلص، وبيدّي طريق يرجع من الأول.
class _DoneFooter extends StatelessWidget {
  final Future<void> Function() onRestart;
  const _DoneFooter({required this.onRestart});

  @override
  Widget build(BuildContext context) => GlassCard(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              AppIcon(AppIcons.check, size: 18, stroke: 2.4, color: AppColors.gold),
              const SizedBox(width: 8),
              Expanded(
                child: Text('خلصت أذكار الفصل ده',
                    style: AppTextStyles.body
                        .copyWith(fontWeight: FontWeight.bold)),
              ),
            ]),
            const SizedBox(height: 4),
            Text('تقدر تفتح أي ذكر من فوق وتشوفه تاني.',
                style: AppTextStyles.caption),
            const SizedBox(height: 12),
            GestureDetector(
              onTap: onRestart,
              behavior: HitTestBehavior.opaque,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.gold.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.gold.withOpacity(0.35)),
                ),
                child: Text('ابدأ من الأول',
                    style: AppTextStyles.caption.copyWith(
                        color: AppColors.gold,
                        fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      );
}

/// شريط التشغيل الكامل: صباح كامل أو مساء كامل من ملفات OpenDua (ملف لكل
/// ذكر، ورا بعض بالترتيب)، أو الباب كله من ملف التسجيل لو الباب مالوش نسخ.
/// مفيش قص ولا مزج، ومابنسمّيش حاجة كاملة لو ملف منها ناقص.
class ChapterAudioBar extends StatefulWidget {
  final int chapterNum;
  final String? variant;

  /// عناصر التبويب الحالي بترتيبها — منها بتتبني سلسلة التشغيل.
  final List<String> itemIds;

  final Future<bool> Function()? onSequenceReady;
  final Future<bool> Function()? onSequencePlay;
  final Future<bool> Function()? onFileReady;
  final Future<String?> Function()? onRecordingVariant;
  final Future<bool> Function(int num)? onPlay;
  final Future<void> Function()? onStop;

  /// للاختبار بس: حالة «فيه ملفات جزئية» لما بنحقن البدائل.
  final bool debugPartialItems;

  const ChapterAudioBar({
    super.key,
    required this.chapterNum,
    required this.itemIds,
    this.variant,
    this.onSequenceReady,
    this.onSequencePlay,
    this.onFileReady,
    this.onRecordingVariant,
    this.onPlay,
    this.onStop,
    this.debugPartialItems = false,
  });

  @override
  State<ChapterAudioBar> createState() => _ChapterAudioBarState();
}

class _ChapterAudioBarState extends State<ChapterAudioBar> {
  bool _seqReady = false;
  bool _fileReady = false;
  bool _partialItems = false;
  String? _recordingVariant;
  bool _checked = false;

  String get _seqKey => 'seq-${widget.chapterNum}-${widget.variant ?? 'x'}';

  @override
  void initState() {
    super.initState();
    _check();
    AdhkarAudioService.playingNum.addListener(_rebuild);
    AdhkarAudioService.playingSequence.addListener(_rebuild);
    AdhkarAudioService.activePack.addListener(_onPackChanged);
  }

  void _onPackChanged() {
    _check();
    _rebuild();
  }

  @override
  void dispose() {
    AdhkarAudioService.playingNum.removeListener(_rebuild);
    AdhkarAudioService.playingSequence.removeListener(_rebuild);
    AdhkarAudioService.activePack.removeListener(_onPackChanged);
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  Future<void> _check() async {
    var seq = false;
    var file = false;
    String? rec;
    if (widget.onSequenceReady != null) {
      seq = await widget.onSequenceReady!();
      _partialItems = widget.debugPartialItems;
      file = widget.onFileReady == null ? false : await widget.onFileReady!();
      rec = widget.onRecordingVariant == null
          ? null
          : await widget.onRecordingVariant!();
    } else {
      seq = AdhkarAudioService.activePack.value == AdhkarAudioService.packJumah &&
          await AdhkarAudioService.sequenceReady(widget.itemIds, widget.variant);
      final im = await AdhkarAudioService.itemAudio();
      // «فيه أذكار محددة بس» معناها إن ملفات فعلًا على الجهاز، مش إن الذكر
      // مذكور في المنيفست. من غير التفرقة دي الشريط كان بيقول «فيه صوت»
      // وفيه ولا ملف متحمّل، ومابيدّيش الزرار ولا بيودّي على التحميل.
      var any = false;
      for (final id in widget.itemIds) {
        final t = im.forItem(id, widget.variant);
        if (t != null && await AdhkarAudioService.isItemReady(t)) {
          any = true;
          break;
        }
      }
      _partialItems = any;
      final m = await AdhkarAudioService.manifest();
      final c = m.byNumber(widget.chapterNum);
      // ملف الباب هو تسجيل الدريهم: مش بيتعرض في حزمة تانية حتى لو متحمّل.
      file = AdhkarAudioService.activePack.value ==
              AdhkarAudioService.packDuraihim &&
          c != null &&
          await AdhkarAudioService.isReady(c);
      rec = file
          ? await AdhkarAudioService.chapterAudioVariant(widget.chapterNum)
          : null;
    }
    if (mounted) {
      setState(() {
        _seqReady = seq;
        _fileReady = file;
        _recordingVariant = rec;
        _checked = true;
      });
    }
  }

  String get _seqLabel {
    if (widget.variant == 'am') return 'اسمع الصباح كامل';
    if (widget.variant == 'pm') return 'اسمع المساء كامل';
    return 'اسمع الباب كامل';
  }

  Widget _row(
      {required bool playing,
      required String label,
      required String credit,
      IconData icon = Icons.play_arrow_rounded,
      required Future<void> Function() onTap}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 2, 12, 2),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            TextButton.icon(
              onPressed: onTap,
              icon: Icon(playing ? Icons.stop_rounded : icon,
                  color: AppColors.gold),
              label: Text(playing ? 'إيقاف' : label,
                  style: AppTextStyles.caption.copyWith(color: AppColors.gold)),
            ),
            const Spacer(),
            Flexible(
              child: Text(credit,
                  textAlign: TextAlign.left,
                  style: AppTextStyles.caption
                      .copyWith(color: AppColors.textDim)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_checked) return const SizedBox.shrink();
    if (_seqReady) {
      final playing = AdhkarAudioService.playingSequence.value == _seqKey;
      return _row(
        playing: playing,
        label: _seqLabel,
        credit: 'بصوت محمد جمعة',
        onTap: () async {
          if (playing) {
            await (widget.onStop ?? AdhkarAudioService.stopChapter)();
          } else {
            final ok = widget.onSequencePlay != null
                ? await widget.onSequencePlay!()
                : await AdhkarAudioService.playSequence(
                    widget.itemIds, widget.variant, _seqKey);
            if (!ok && mounted) await _check();
          }
        },
      );
    }
    if (_partialItems &&
        AdhkarAudioService.activePack.value == AdhkarAudioService.packJumah) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Text(
            'الصوت المتاح في الباب ده أذكار محددة بس. الباقي لسه بيتأكد قبل ما يتاح.',
            textAlign: TextAlign.right,
            style: AppTextStyles.caption.copyWith(color: AppColors.textDim)),
      );
    }
    if (!_fileReady) {
      // الزرار مابيختفيش لو الصوت مش متحمّل: بيقول الحقيقة وبيفتح التحميل،
      // عشان الضغطة ماتطلعش صامتة ولا الزرار يبان كأنه اتشال من التصميم.
      return _row(
        playing: false,
        icon: Icons.download_rounded,
        label: 'شغّل الأذكار كلها مرة واحدة',
        credit: 'الصوت مش متحمّل',
        onTap: () async {
          await showAdhkarAudioSheet(context);
          await _check();
        },
      );
    }
    final rec = _recordingVariant;
    // الملف واحد وفيه النسختين، أو فيه نسخة غير التبويب الحالي: الزرار
    // بيشغّل الملف زي ما هو (مفيش قص)، والكلام جنبه بيقول الحقيقة. الزرار
    // مابيختفيش ومفيش سطر بيقول «مفيش تشغيل هنا».
    final variantNote = rec == 'mixed'
        ? 'فيه الصبح والمساء'
        : rec != null && rec != widget.variant
            ? 'التسجيل المتاح نسخة '
                '${rec == 'am' ? 'الصباح' : (rec == 'pm' ? 'المساء' : 'تانية')} بس'
            : null;
    final playing = AdhkarAudioService.playingNum.value == widget.chapterNum;
    return _row(
      playing: playing,
      label: 'اسمع الباب كامل',
      credit: variantNote ?? 'بصوت حمد الدريهم',
      onTap: () async {
        if (playing) {
          await (widget.onStop ?? AdhkarAudioService.stopChapter)();
        } else {
          await (widget.onPlay ?? AdhkarAudioService.playChapter)(
              widget.chapterNum);
        }
      },
    );
  }
}

/// زر تشغيل ذكر واحد كامل من ملف الباب الأصلي. مش بيظهر غير لو الصوت
/// متحمّل ولو فيه مدى اتأكدنا منه للذكر ده.
class DhikrAudioButton extends StatefulWidget {
  final String itemId;
  final String? variant;

  /// للاختبار بس: بديل التشغيل والإيقاف، عشان نتأكد إن الضغطة بتشغّل مرة
  /// واحدة ومفيش انتقال تلقائي للي بعده. وبديل فحص وجود الملف على القرص،
  /// عشان الاختبار يشتغل من غير ملف صوت حقيقي.
  final Future<bool> Function(String itemId, String? variant)? onPlay;
  final Future<void> Function()? onStop;
  final Future<bool> Function()? onReady;

  const DhikrAudioButton(
      {super.key,
      required this.itemId,
      this.variant,
      this.onPlay,
      this.onStop,
      this.onReady});

  @override
  State<DhikrAudioButton> createState() => _DhikrAudioButtonState();
}

class _DhikrAudioButtonState extends State<DhikrAudioButton> {
  bool _show = false;

  /// الملف الكامل من OpenDua (محمد جمعة) ولا مدى من تسجيل الدريهم؟
  bool _fromItems = false;

  @override
  void initState() {
    super.initState();
    _check();
    AdhkarAudioService.playingItem.addListener(_rebuild);
    AdhkarAudioService.activePack.addListener(_onPackChanged);
  }

  void _onPackChanged() {
    _check();
    _rebuild();
  }

  @override
  void dispose() {
    AdhkarAudioService.playingItem.removeListener(_rebuild);
    AdhkarAudioService.activePack.removeListener(_onPackChanged);
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  Future<void> _check() async {
    // المدى المتحقق منه شرط أول، ومش بيتخطّاه أي بديل في الاختبار.
    // صوت واحد بس: الزرار بيتقرر من الحزمة المختارة، من غير أي استعارة.
    final pack = AdhkarAudioService.activePack.value;
    var ok = false;
    if (widget.onReady != null) {
      final r = await AdhkarAudioService.rangeFor(widget.itemId, widget.variant);
      ok = r != null && await widget.onReady!();
      _fromItems = false;
    } else {
      ok = await AdhkarAudioService.playableInPack(
          widget.itemId, widget.variant, pack);
      _fromItems = ok && pack == AdhkarAudioService.packJumah;
    }
    if (mounted) setState(() => _show = ok);
  }

  @override
  Widget build(BuildContext context) {
    if (!_show) return const SizedBox.shrink();
    final playing = AdhkarAudioService.playingItem.value == widget.itemId;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextButton.icon(
          onPressed: () async {
            if (playing) {
              await (widget.onStop ?? AdhkarAudioService.stopItem)();
            } else {
              await (widget.onPlay ?? AdhkarAudioService.playItem)(
                  widget.itemId, widget.variant);
            }
          },
          icon: Icon(playing ? Icons.stop_rounded : Icons.play_arrow_rounded,
              color: AppColors.gold),
          label: Text(playing ? 'إيقاف' : 'اسمع الذكر',
              style: AppTextStyles.caption.copyWith(color: AppColors.gold)),
        ),
        Flexible(
          child: Text(
              _fromItems
                  ? 'بصوت محمد جمعة'
                  : 'بصوت حمد الدريهم',
              style: AppTextStyles.caption.copyWith(color: AppColors.textDim)),
        ),
      ],
    );
  }
}
