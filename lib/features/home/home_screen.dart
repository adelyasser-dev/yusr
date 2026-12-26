import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../features/reading/app_state.dart';
import 'quick_log_sheet.dart';
import 'home_today.dart';
import 'prayer_day_card.dart';
import '../prayer/prayer_log.dart';
import '../prayer/qada_screen.dart';
import '../reading/khatma_screen.dart';
import '../reading/wird_session.dart';
import '../reading/digital/quran_repository.dart';
import '../hadith/hadith_repository.dart';
import '../adhkar/wird_summary.dart';
import '../../shared/services/day_boundary.dart';
import '../../core/ui/yusr_tile.dart';
import '../../core/theme/app_colors.dart';
import '../../core/ui/adaptive.dart';
import '../../core/theme/app_theme.dart';
import '../../../core/ui/app_icons.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/utils/date_utils.dart';
import '../../core/constants/app_constants.dart';
import '../../shared/widgets/common_widgets.dart';
import '../analytics/certificate_screen.dart';
import '../analytics/khatma_dua_card.dart';
import '../reading/manual/manual_log_screen.dart';
import '../reading/digital/mushaf_screen.dart';
import 'habits_mood_widget.dart';
import 'challenges_widget.dart';
import 'khatma_history_widget.dart';
import 'achievements_widget.dart';
import 'advanced_streak_widget.dart';

class HomeScreen extends StatelessWidget {
  final VoidCallback onOpenSettings;

  /// التنقل بين التابات من بوكسات الرئيسية (اختياري: في الرندرات مفيش
  /// شريط تابات، فالافتراضي مفيش تنقل).
  final void Function(int index)? onGoToTab;

  /// الرئيسية هي التاب الظاهر دلوقتي؟ شريط الصلاة بيوقف عدّاده لما تبقى
  /// مخفية (الـIndexedStack بيسيب التابات كلها في الشجرة).
  final bool active;
  const HomeScreen({
    super.key,
    required this.onOpenSettings,
    this.active = true,
    this.onGoToTab,
  });

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    // الرئيسية بقت أربع حاجات بس بالترتيب: هيدر، كارت الصلاة الجاية
    // (بشريط الخمس صلوات)، صف كروتين (الفوائت والورد)، ومشغّل صغير.
    // الباقي كله انتقل لتبويب العبادة — الرئيسية مش مكان للتفاصيل.
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Header(state: state, rs: state.planStatus),
          PrayerDayCard(active: active, between: const AyahStrip()),
          KeyedSubtree(
            key: const Key('home-mini-grid'),
            child: _MiniGrid(state: state, onGoToTab: onGoToTab),
          ),
          _MiniPlayerTile(state: state),
        ],
      ),
    );
  }
}

/// أرقام الفوائت بالكلمة لحد عشرة: «خمس» مش «٥» (اللي بتتقري صفر)
/// ومش «خمسة» (اللي مش عربي سليم مع جمع المؤنث).
String _fawaetWord(int n) {
  const words = <int, String>{
    1: 'واحدة',
    2: 'اتنين',
    3: 'تلات',
    4: 'أربع',
    5: 'خمس',
    6: 'ست',
    7: 'سبع',
    8: 'تمن',
    9: 'تسع',
    10: 'عشر',
  };
  return words[n] ?? arNum(n);
}

// ── شبكة البوكسات الصغيرة ───────────────────────────────────────────────────

/// سبع بوكسات صغيرة، ٣ في الصف (٤ لو العرض سامح): أيقونة + كلمة أو كلمتين
/// + القيمة. مفيش سطر شرح — التفاصيل مكانها التابات.
class _MiniGrid extends StatefulWidget {
  final AppState state;
  final void Function(int index)? onGoToTab;
  const _MiniGrid({required this.state, this.onGoToTab});

  @override
  State<_MiniGrid> createState() => _MiniGridState();
}

class _MiniGridState extends State<_MiniGrid> {
  int _fawaet = 0;
  int _wirdDone = 0;
  int _wirdTotal = 0;
  int _hadiths = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    var fawaet = 0;
    var done = 0;
    var total = 0;
    var hadiths = 0;
    try {
      fawaet = PrayerLog.totalFawaet(await PrayerLog.accrue());
    } catch (_) {}
    try {
      final key = DayBoundary.keyOfDate(DayBoundary.dayDate(DateTime.now()));
      final days = await WirdSummary.forDays([key]);
      final d = days[key];
      if (d != null) {
        done = d.doneItems;
        total = d.totalItems;
      }
    } catch (_) {}
    try {
      hadiths = (await HadithRepository.riyadIndex()).hadiths;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _fawaet = fawaet;
      _wirdDone = done;
      _wirdTotal = total;
      _hadiths = hadiths;
    });
  }

  void _go(int index) => widget.onGoToTab?.call(index);

  /// «ابدأ ورد النهاردة»: تأكيد صريح، وبعدها بيتفتح المصحف على آخر صفحة.
  Future<void> _startWird(BuildContext context, AppState state) async {
    if (WirdStore.instance.isActive) {
      await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => MushafScreen(startPage: state.currentPage)),
      );
      if (mounted) setState(() {});
      return;
    }
    final target = state.dailyTarget;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.card,
        title: Text('ابدأ ورد النهاردة', style: AppTextStyles.body),
        content: Text(
          target > 0
              ? 'هيتفتح المصحف من صفحة ${arNum(state.currentPage)}، '
                  'والصفحات اللي هتقراها من دلوقت لحد «خلّصت» هي وردك.'
              : 'هيتفتح المصحف من صفحة ${arNum(state.currentPage)}، '
                  'والصفحات اللي هتقراها لحد «خلّصت» هي وردك.',
          style: AppTextStyles.bodyMuted.copyWith(height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('بعدين',
                style: TextStyle(color: AppColors.textMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('ابدأ', style: TextStyle(color: AppColors.gold)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await WirdStore.instance.start(
        page: state.currentPage, target: target);
    if (!context.mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => MushafScreen(startPage: state.currentPage)),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final target = state.dailyTarget;
    final read = state.todayKhatmaPages;
    final khatmaPct = state.monthlyPct.round();

    final boxes = <Widget>[
      _Box(
        icon: AppIcons.bookOpen,
        label: 'الورد',
        value: WirdStore.instance.isActive
            ? '${countOnly(WirdStore.instance.active!.done)} من ${arNum(WirdStore.instance.active!.target)}'
            : (target == 0
                ? 'مفيش خطة'
                : read == 0
                    ? 'لسه'
                    : '${countOnly(read)} من ${arNum(target)}'),
        // الورد مابيبدأش غير لما هو يقول: زرار صريح، وبعده بيفتح المصحف.
        onTap: () => _startWird(context, state),
      ),
      _Box(
        icon: AppIcons.rotateCcw,
        label: 'الفوائت',
        value: _fawaet == 0 ? 'مفيش' : _fawaetWord(_fawaet),
        onTap: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => const QadaScreen())),
      ),
      _Box(
        icon: AppIcons.khatma,
        label: 'الختمة',
        value: khatmaPct == 0 ? 'لسه' : '${arNum(khatmaPct)}٪',
        onTap: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => const KhatmaScreen())),
      ),
      _Box(
        icon: AppIcons.flame,
        label: 'السلسلة',
        value: state.streak == 0 ? 'لسه' : '${countOnly(state.streak)} أيام',
        onTap: () => _go(4),
      ),
      _Box(
        icon: AppIcons.tasbih,
        label: 'الأذكار',
        value: _wirdTotal == 0
            ? 'افتح'
            : _wirdDone == 0
                ? 'لسه'
                : '${countOnly(_wirdDone)} من ${arNum(_wirdTotal)}',
        onTap: () => _go(2),
      ),
      _Box(
        icon: AppIcons.bookMarked,
        label: 'الحديث',
        value: _hadiths == 0 ? 'افتح' : arNum(_hadiths),
        onTap: () => _go(3),
      ),
      _Box(
        icon: AppIcons.chartColumn,
        label: 'الإحصائيات',
        value: '٣٠ يوم',
        onTap: () => _go(4),
      ),
    ];

    // ٣ في الصف على ٣٦٠، و٤ لو العرض سامح (٤٨٠ وأكبر).
    final width = MediaQuery.sizeOf(context).width;
    final perRow = width >= 480 ? 4 : 3;
    final rows = <Widget>[];
    for (var i = 0; i < boxes.length; i += perRow) {
      final slice = boxes.sublist(i, (i + perRow).clamp(0, boxes.length));
      rows.add(Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            for (final b in slice)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: b,
                ),
              ),
            // لو الصف ناقص، بنكمّل بمساحات فاضية عشان البوكسات ماتتمدّش.
            for (var k = slice.length; k < perRow; k++)
              const Expanded(child: SizedBox.shrink()),
          ],
        ),
      ));
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
      child: Column(children: rows),
    );
  }
}

/// بوكس صغير: أيقونة + كلمة + القيمة.
class _Box extends StatelessWidget {
  final AppIcons icon;
  final String label;
  final String value;
  final VoidCallback? onTap;

  const _Box({
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => GlassCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(icon, size: 18, stroke: 1.8, color: AppColors.gold),
            const SizedBox(height: 6),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.caption
                    .copyWith(fontSize: 10.5, color: AppColors.textMuted)),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value,
                  maxLines: 1,
                  style: AppTextStyles.body.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  )),
            ),
          ],
        ),
      );
}

// ── المشغّل الصغير ───────────────────────────────────────────────────────────

/// مشغّل صغير في آخر الرئيسية. التطبيق مابيشغّلش صوت في الخلفية، فالمشغّل
/// ده بيفتح التلاوة على آخر صفحة بدل ما يدّعي إنه بيشغّل حاجة.
class _MiniPlayerTile extends StatelessWidget {
  final AppState state;
  const _MiniPlayerTile({required this.state});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: YusrTile(
          icon: AppIcons.play,
          title: 'التلاوة',
          subtitle: 'العفاسي — من صفحة ${arNum(state.currentPage)}',
          framed: true,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => MushafScreen(startPage: state.currentPage)),
          ),
        ),
      );
}

// ── القسم اللي انتقل لتبويب العبادة ─────────────────────────────────────────

/// كل الكروت اللي كانت في الرئيسية وانتقلت لتبويب العبادة: حالة الخطة،
/// كارت الورد، الدوسات، آية اليوم، والإحصائيات. الرئيسية بقت للمهم بس.
class HomePlanSection extends StatelessWidget {
  const HomePlanSection({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final rs = state.planStatus;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (rs.isDuring && !state.awaitingNextKhatma) ...[
          if (state.isBehindTarget)
            StatusBanner(
              message:
                  'متأخر ${arNum(state.neededPerDay - state.dailyTarget)} صفحة — حاول تعوّض النهاردة',
              isGood: false,
            ),
          if (state.isAheadOfTarget)
            const StatusBanner(
              message: 'ما شاء الله متقدم في هدفك',
              isGood: true,
            ),
        ],
        if (state.awaitingNextKhatma)
          _CongratsCard(state: state, onOpenSettings: () {})
        else if (rs.isUnset)
          _SetupCard(onOpenSettings: () {})
        else if (rs.isBefore)
          _CountdownCard(rs: rs)
        else if (rs.isAfter)
          _CongratsCard(state: state, onOpenSettings: () {})
        else ...[
          PlanCard(state: state, rs: rs),
          const ActionChips(),
          TwoColumns(
            first: [
              if (state.currentPage > 1) _ContinueCard(page: state.currentPage),
              _QuickStatsRow(state: state),
              const KhatmaHistoryWidget(),
              const ChallengesWidget(),
            ],
            second: [
              _ReadingModeCard(state: state),
              _QuickAddCard(state: state),
              _TodayProgress(state: state),
              const HabitsMoodWidget(),
              AdvancedStreakWidget(streak: state.streak),
              const AchievementsWidget(),
            ],
          ),
        ],
      ],
    );
  }
}

// ── Quick add (paper reading) ────────────────────────────────────────────────
class _QuickAddCard extends StatelessWidget {
  final AppState state;
  const _QuickAddCard({required this.state});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: GlassCard(
          onTap: () => showQuickLogSheet(context, state),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(children: [
            AppIcon(AppIcons.plus, size: 22, stroke: 2, color: AppColors.gold),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('أضفت صفحات ورقية؟',
                      style: AppTextStyles.body
                          .copyWith(fontWeight: FontWeight.bold)),
                  Text('سجّلها في دوسة — بتبدأ بـ ${arNum(state.lastManualPages)} صفحة',
                      style: AppTextStyles.caption),
                ],
              ),
            ),
            AppIcon(AppIcons.chevronRight, color: AppColors.gold, size: 14),
          ]),
        ),
      );
}

// ── Continue Reading ──────────────────────────────────────────────────────────
class _ContinueCard extends StatelessWidget {
  final int page;
  const _ContinueCard({required this.page});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        child: GlassCard(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => MushafScreen(startPage: page)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              AppIcon(AppIcons.bookmark, size: 22, stroke: 1.8, color: AppColors.gold),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('متابعة القراءة',
                        style: AppTextStyles.body
                            .copyWith(fontWeight: FontWeight.bold)),
                    Text('آخر صفحة وقفت عندها: ${arNum(page)}',
                        style: AppTextStyles.caption),
                  ],
                ),
              ),
              AppIcon(AppIcons.chevronRight,
                  color: AppColors.gold, size: 14),
            ],
          ),
        ),
      );
}

// ── Header ────────────────────────────────────────────────────────────────────
class _Header extends StatelessWidget {
  final AppState state;
  final RamadanStatus rs;
  const _Header({required this.state, required this.rs});

  @override
  Widget build(BuildContext context) => Container(
    key: const Key('home-header'),
    // نفس المحتوى بالحرف (بسملة + يَسِر + السطر)، بس الحشو الرأسي اتقلّم
    // والمسافات بينهم اتقرّبت: البلوك بياخد أقل ارتفاع ممكن من غير ما يتشال
    // منه حاجة.
    padding: const EdgeInsets.fromLTRB(20, 30, 20, 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('﷽',
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 13,
                    height: 1.15,
                    color: AppColors.gold,
                  )),
              const SizedBox(height: 3),
              Text('يَسِر',
                  style: AppTextStyles.headline1.copyWith(
                    fontSize: 23,
                    height: 1.15,
                  )),
              const SizedBox(height: 1),
              Text(
                // «خطتك: الخطة» كانت بتطلع مكرّرة لما الخطة لسه باسمها
                // الافتراضي، فبنكتب الكلمة مرة واحدة.
                rs.isDuring
                    ? (state.planName == 'الخطة' || state.planName == 'خطتك'
                        ? 'خطتك'
                        : arStr('خطتك: ${state.planName}'))
                    : 'تابع ختمك في خطتك',
                style: AppTextStyles.bodyMuted.copyWith(
                  fontSize: 11,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
        // Streak badge — اللهب والرقم بنفس اللون، عشان البادج يتقري كسلسلة
        // مش كرقم تايه. القاري بالصوت بيسمع «سلسلة ٤ يوم».
        if (state.streak > 0)
          Semantics(
            label: 'سلسلة ${arNum(state.streak)} يوم',
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                gradient: AppColors.badgeGradient,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppIcon(AppIcons.flame, size: 14, stroke: 1.8,
                      color: AppColors.badgeText),
                  const SizedBox(width: 4),
                  Text('${arNum(state.streak)}',
                    style: TextStyle(
                      color: AppColors.badgeText,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    )),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

// ── Setup Card ────────────────────────────────────────────────────────────────
class _SetupCard extends StatelessWidget {
  final VoidCallback onOpenSettings;
  const _SetupCard({required this.onOpenSettings});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: GlassCard(
      padding: const EdgeInsets.all(28),
      child: Column(children: [
        AppIcon(AppIcons.mushaf, size: 48, stroke: 1.8, color: AppColors.gold),
        const SizedBox(height: 16),
        Text('أهلاً بك في يَسِر',
          style: AppTextStyles.headline2,
          textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(
          'ابدأ بتحديد بداية الخطة وعدد أيامها من الإعدادات\nليتمكن التطبيق من متابعة تقدمك',
          style: AppTextStyles.bodyMuted,
          textAlign: TextAlign.center),
        const SizedBox(height: 24),
        GoldBtn(
          label: 'ابدأ الإعداد',
          iconGlyph: AppIcons.settings,
          onTap: onOpenSettings,
        ),
      ]),
    ),
  );
}

// ── Countdown Card ────────────────────────────────────────────────────────────
class _CountdownCard extends StatelessWidget {
  final RamadanStatus rs;
  const _CountdownCard({required this.rs});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    child: GlassCard(
      padding: const EdgeInsets.all(24),
      child: Column(children: [
        Text('العداد التنازلي للخطة',
          style: AppTextStyles.headline3),
        const SizedBox(height: 4),
        Text('باقي على بداية خطتك', style: AppTextStyles.bodyMuted),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CBox(value: rs.daysLeft,  label: 'يوم'),
            const SizedBox(width: 12),
            CBox(value: rs.hoursLeft, label: 'ساعة'),
            const SizedBox(width: 12),
            CBox(value: rs.minsLeft,  label: 'دقيقة'),
          ],
        ),
      ]),
    ),
  );
}

// ── Congrats ──────────────────────────────────────────────────────────────────
class _CongratsCard extends StatelessWidget {
  final AppState state;
  final VoidCallback onOpenSettings;
  const _CongratsCard({required this.state, required this.onOpenSettings});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: GlassCard(
      padding: const EdgeInsets.all(32),
      child: Column(children: [
        AppIcon(AppIcons.moon, size: 64, stroke: 1.8, color: AppColors.gold),
        const SizedBox(height: 16),
        Text('تقبَّل الله منا ومنكم',
          style: AppTextStyles.headline2, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        Text(
          'خلصت الختمة\nقرأت ${pagesCount(state.allPages)} وأتممت ${khatmasCount(state.khatmasCompleted)}\nجعله الله في ميزان حسناتك',
          style: AppTextStyles.bodyMuted,
          textAlign: TextAlign.center),
        if ((state.lastFinishedIntention ?? '').isNotEmpty) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.gold.withOpacity(0.10),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.gold.withOpacity(0.35)),
            ),
            child: Text(arStr('النيّة: ${state.lastFinishedIntention}'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 15,
                  color: AppColors.goldLight,
                  height: 1.6,
                )),
          ),
        ],
        // الدعوة للختمة اللي جاية: أول حاجة تتلمس في اللحظة دي، قبل الدعاء،
        // عشان مايبقاش واقف عند رقم ولا يدوّر.
        const SizedBox(height: 18),
        _NextKhatmaPanel(state: state, onOpenSettings: onOpenSettings),
        // دعاء الختم: بيتظهر في لحظة ما الختمة تخلص، وبيتبعت صورة لو حب.
        const SizedBox(height: 22),
        const KhatmaDuaCard(),
        const SizedBox(height: 14),
        const DuaShareButton(),
        if (kCertificateEnabled && state.finishedKhatmas.isNotEmpty) ...[
          const SizedBox(height: 12),
          // الشهادة إجراء تاني مش أساسي: نفس عرض زرار المشاركة، بس حيطة،
          // زي التصميم اللي آدل وافق عليه. المشاركة تفضل هي الأساسية.
          SizedBox(
            width: double.infinity,
            child: GoldBtn(
              label: 'شهادة الختمة',
              iconGlyph: AppIcons.award,
              outlined: true,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CertificateScreen(
                    khatma: state.finishedKhatmas.last,
                  ),
                ),
              ),
            ),
          ),
        ],
      ]),
    ),
  );
}


// ── الختمة اللي جاية ──────────────────────────────────────────────────────────
class _NextKhatmaPanel extends StatefulWidget {
  final AppState state;
  final VoidCallback onOpenSettings;
  const _NextKhatmaPanel({required this.state, required this.onOpenSettings});

  @override
  State<_NextKhatmaPanel> createState() => _NextKhatmaPanelState();
}

class _NextKhatmaPanelState extends State<_NextKhatmaPanel> {
  bool _busy = false;

  Future<void> _start() async {
    if (_busy) return;
    setState(() => _busy = true);
    // الاقتراح هو اللي بيتنفّذ — نفس الرقم اللي الكارت بيقوله.
    final s     = widget.state.nextPlanSuggestion;
    final days  = s?.days ?? widget.state.planDays;
    final pages = s?.pages ?? widget.state.targetPages;
    final warning = await widget.state.startNextKhatma();
    if (!mounted) return;
    setState(() => _busy = false);
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      content: Text(warning ??
          'بدأت ختمة جديدة — ${pagesCount(pages)} في ${daysCount(days)}، والتذكيرات على نفس المواعيد'),
      action: warning == null
          ? SnackBarAction(
              label: 'غيّر الخطة', onPressed: widget.onOpenSettings)
          : null,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s     = widget.state.nextPlanSuggestion;
    final days  = s?.days ?? widget.state.planDays;
    final pages = s?.pages ?? widget.state.targetPages;
    final derived = s?.derived ?? false;

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
      decoration: BoxDecoration(
        color: AppColors.gold.withOpacity(0.07),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.gold.withOpacity(0.45)),
      ),
      child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          AppIcon(AppIcons.bookMarked, size: 16, stroke: 1.9, color: AppColors.gold),
          const SizedBox(width: 6),
          Text('الختمة اللي جاية',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: AppColors.gold,
              )),
        ]),
        const SizedBox(height: 8),
        // الرقم مش سحري: بنقول من فين جاله.
        Text(
            s?.headline ?? 'خطتك: ${pagesCount(pages)} في ${daysCount(days)}',
            textAlign: TextAlign.center,
            style: AppTextStyles.body.copyWith(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary)),
        if (derived && s?.pace != null) ...[
          const SizedBox(height: 4),
          Text(
              'سرعتك ${s!.paceLabel} — حسبناها من الختمة اللي خلصت'
              '${s.tookDays == null ? '' : ' في ${daysCount(s.tookDays!)}'}',
              textAlign: TextAlign.center,
              style: AppTextStyles.caption),
        ],
        if ((s?.note ?? '').isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(s!.note!,
              textAlign: TextAlign.center,
              style: AppTextStyles.caption.copyWith(color: AppColors.textDim)),
        ],
        const SizedBox(height: 4),
        Text('تبدأ من النهاردة',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMuted.copyWith(fontSize: 12.5)),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: GoldBtn(
            label: 'ابدأ ختمة جديدة',
            iconGlyph: AppIcons.play,
            loading: _busy,
            onTap: _start,
          ),
        ),
        TextButton(
          onPressed: _busy ? null : widget.onOpenSettings,
          child: Text('غيّر الخطة قبل ما تبدأ',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 12,
                color: AppColors.gold.withOpacity(0.9),
              )),
        ),
      ]),
    );
  }
}

// ── Day Card ──────────────────────────────────────────────────────────────────
// ── Reading Mode Card ─────────────────────────────────────────────────────────
class _ReadingModeCard extends StatelessWidget {
  final AppState state;
  const _ReadingModeCard({required this.state});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
    child: Row(children: [
      // Manual
      Expanded(
        child: GestureDetector(
          onTap: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => const ManualLogScreen())),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 14),
            decoration: BoxDecoration(
              gradient: AppColors.tileEmerald,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(children: [
              AppIcon(AppIcons.bookOpen, size: 32, stroke: 1.8, color: AppColors.gold),
              const SizedBox(height: 8),
              Text('تسجيل يدوي',
                style: AppTextStyles.body.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text('مصحف ورقي', style: AppTextStyles.caption),
            ]),
          ),
        ),
      ),

      const SizedBox(width: 12),

      // Digital
      Expanded(
        child: GestureDetector(
          onTap: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => const MushafScreen())),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 14),
            decoration: BoxDecoration(
              gradient: AppColors.tileGold,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(children: [
              AppIcon(AppIcons.mushaf, size: 32, stroke: 1.8, color: AppColors.gold),
              const SizedBox(height: 8),
              Text('مصحف رقمي',
                style: AppTextStyles.body.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text('عدّ تلقائي', style: AppTextStyles.caption),
            ]),
          ),
        ),
      ),
    ]),
  );
}

// ── Quick Stats Row ───────────────────────────────────────────────────────────
class _QuickStatsRow extends StatelessWidget {
  final AppState state;
  const _QuickStatsRow({required this.state});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
    child: GridView.count(
      crossAxisCount: 2,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 1.4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        StatTile(icon: AppIcons.bookOpen, value: arNum(state.allPages),      label: 'صفحة مقروءة'),
        StatTile(icon: AppIcons.trophy, value: arNum(state.khatmasCompleted), label: 'ختمة مكتملة'),
        StatTile(icon: AppIcons.calendar, value: arNum(state.savedDays),     label: 'أيام مسجّلة'),
        StatTile(icon: AppIcons.zap, value: arStr('${state.avgPages}'),      label: 'معدّل يومي'),
      ],
    ),
  );
}

// ── Today Progress ────────────────────────────────────────────────────────────
class _TodayProgress extends StatelessWidget {
  final AppState state;
  const _TodayProgress({required this.state});

  @override
  Widget build(BuildContext context) {
    final todayPages = state.todayKhatmaPages;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: GlassCard(
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('ورد اليوم',
                    style: AppTextStyles.body.copyWith(fontWeight: FontWeight.bold)),
                Text('في الختمة الحالية', style: AppTextStyles.caption),
              ]),
            ),
            Flexible(
              child: Text('${arNum(todayPages)} من ${arNum(state.dailyTarget)} صفحة',
                  style: AppTextStyles.caption),
            ),
          ]),
          const SizedBox(height: 10),
          GoldBar(value: state.dailyPct / 100),
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('${arStr(state.dailyPct.toStringAsFixed(0))}%',
              style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.bold)),
            Text(
              state.dailyPct >= 100 && todayPages > 0
                  ? 'أتممت ورد اليوم!'
                  : arStr('المتبقي: ${(state.dailyTarget - todayPages).clamp(0, 999)} صفحة'),
              style: AppTextStyles.caption),
          ]),
        ]),
      ),
    );
  }
}


/// آية اليوم كشريط رفيع تحت كارت الصلاة على طول: سطرين كتير، واسم السورة
/// ورقم الآية، والدوسة تفتحها في المصحف على صفحتها. نفس عيلة البوكسات
/// (نفس الحواف والذهبي) عشان مايبقاش عنصر غريب.
class AyahStrip extends StatefulWidget {
  /// للاختبار: آية وصفحة بديلين بدل اللي بيتختاروا باليوم.
  final QuranVerse? debugVerse;
  final int? debugPage;

  const AyahStrip({super.key, this.debugVerse, this.debugPage});

  @override
  State<AyahStrip> createState() => _AyahStripState();
}

class _AyahStripState extends State<AyahStrip> {
  ({QuranVerse verse, int page})? _pick;

  @override
  void initState() {
    super.initState();
    final v = widget.debugVerse;
    if (v != null) {
      _pick = (verse: v, page: widget.debugPage ?? 1);
      return;
    }
    _load();
  }

  Future<void> _load() async {
    final repo = QuranRepository.instance;
    if (!repo.isLoaded) {
      await repo.ensureLoaded();
    }
    if (!mounted) return;
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day)
        .difference(DateTime(now.year, 1, 1))
        .inDays;
    final page = repo.page((day % QuranRepository.pageCount) + 1);
    if (page.verses.isEmpty) return;
    setState(() {
      _pick = (verse: page.verses[day % page.verses.length], page: page.number);
    });
  }

  @override
  Widget build(BuildContext context) {
    final pick = _pick;
    // مكان محجوز بنفس ارتفاع الشريط التقريبي عشان الرئيسية ماتنطّش
    // لحظة ما ملف المصحف يخلص تحميل.
    if (pick == null) return const SizedBox(height: 60);
    final v = pick.verse;
    return GlassCard(
      key: const Key('home-ayah-strip'),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
            builder: (_) => MushafScreen(startPage: pick.page)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: AppColors.gold.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(9),
              border:
                  Border.all(color: AppColors.gold.withValues(alpha: 0.22)),
            ),
            child: Center(
              child: AppIcon(AppIcons.bookMarked,
                  size: 14, stroke: 1.8, color: AppColors.gold),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'آية اليوم · ${QuranRepository.surahName(v.surah)} '
                  '${arNum(v.ayah)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption.copyWith(
                    fontSize: 10,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 2),
                _AyahLines(
                  text: v.text,
                  style: AppTextStyles.quran(
                    size: 14,
                    color: AppColors.textPrimary,
                    height: 1.7,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}


/// نص الآية في ٣ سطور بالكتير. بنقصّ بنفسنا عند آخر كلمة كاملة، وبنحط «…»
/// بخط الواجهة — خط المصحف (KFGQPC) مفيهوش علامة الحذف خالص، فكانت بتطلع
/// مسافة فاضية والآية تبان مقطوعة في نص كلمة من غير أي إشارة.
class _AyahLines extends StatelessWidget {
  final String text;
  final TextStyle style;
  const _AyahLines({required this.text, required this.style});

  static const int maxLines = 3;
  static const String dots = '…';

  /// أكبر جزء من النص بيسيب ٣ سطور، مقصوص عند آخر كلمة كاملة.
  ({String body, bool cut}) _clamp(double width) {
    bool fits(String candidate) {
      final tp = TextPainter(
        text: TextSpan(text: candidate, style: style),
        textDirection: TextDirection.rtl,
        maxLines: maxLines,
      )..layout(maxWidth: width);
      final over = tp.didExceedMaxLines;
      tp.dispose();
      return !over;
    }

    if (fits(text)) return (body: text, cut: false);
    var lo = 0;
    var hi = text.length;
    while (lo < hi) {
      final mid = (lo + hi + 1) ~/ 2;
      if (fits('${text.substring(0, mid)}$dots')) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    var cut = lo;
    // آخر مسافة قبل القطع: ما نقصّش في نص كلمة.
    final space = text.lastIndexOf(' ', cut);
    if (space > 0 && cut - space < 14) cut = space;
    return (body: text.substring(0, cut).trimRight(), cut: true);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final r = width.isFinite ? _clamp(width) : (body: text, cut: false);
          if (!r.cut) {
            return Text(r.body,
                maxLines: maxLines,
                overflow: TextOverflow.clip,
                textDirection: TextDirection.rtl,
                style: style);
          }
          return Text.rich(
            TextSpan(children: [
              TextSpan(text: r.body),
              TextSpan(
                text: dots,
                style: style.copyWith(
                  fontFamily: AppTheme.uiFont,
                  fontFamilyFallback: const <String>['IBMPlexSansArabic'],
                ),
              ),
            ]),
            maxLines: maxLines,
            overflow: TextOverflow.clip,
            textDirection: TextDirection.rtl,
            style: style,
          );
        },
      );
}
