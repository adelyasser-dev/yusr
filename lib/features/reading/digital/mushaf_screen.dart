import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/ui/app_icons.dart';
import '../../../core/ui/font_scale_pill.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/common_widgets.dart';
import '../../../shared/services/launch_service.dart';
import '../../tafsir/tafsir_page_sheet.dart';
import '../../tafsir/tafsir_service.dart';
import '../../tafsir/tafsir_sheet.dart';
import '../app_state.dart';
import '../wird_session.dart';
import '../../prayer/prayer_log.dart';
import 'mushaf_index_sheet.dart';
import '../../recitation/alafasy_recitation.dart';
import 'quran_repository.dart';
import '../../../core/utils/arabic_numbers.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  المصحف الرقمي — نص عثماني كامل مضمّن داخل التطبيق.
//
//  لا يوجد أي طلب شبكة: النص في assets/quran/mushaf.dat (1.4 ميجا)
//  والخط في assets/fonts/AmiriQuran-Regular.ttf (137 كيلو).
//  الصفحات 604 بنفس تقسيم مصحف المدينة، ومعاها الجزء/الحزب/الربع لكل صفحة.
// ─────────────────────────────────────────────────────────────────────────────

const List<String> _arabicDigits = [
  '٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩',
];

String arabicNumber(int n) =>
    n.toString().split('').map((c) => _arabicDigits[int.parse(c)]).join();

class MushafScreen extends StatefulWidget {
  final int? startPage;
  const MushafScreen({super.key, this.startPage});

  @override
  State<MushafScreen> createState() => _MushafScreenState();
}

class _MushafScreenState extends State<MushafScreen>
    with WidgetsBindingObserver {
  final QuranRepository _repo = QuranRepository.instance;

  PageController? _pageCtrl;
  int  _currentPage = 1;
  bool _uiVisible   = true;
  bool _ready       = false;
  bool _leaving     = false;
  String? _loadError;

  /// فتحة صفحتين: بتشتغل بس لما يكون فيه عرض وطول يكفوا لصفحتين
  /// مقروءتين (تابلت بالعرض). على تليفون بالعرض العرض كفاية بس الطول لأ،
  /// فالصفحة بتفضل واحدة — صفحتين هناك بيصغّروا الخط لحد ما يبقى مش مقروء.
  bool _spread = false;

  /// الآية اللي اتظللت بعد ما المستخدم يختار نتيجة بحث أو جزء.
  String? _highlightKey;

  /// اختيار نهاية النطاق: الآية اللي «شغّل من هنا» اتداس عليها، مستنية
  /// آية تانية تختار النهاية.
  ({int sura, int ayah})? _rangeStart;

  /// تلاوة العفاسي: الكلمة اللي بتتقال دلوقتي بتنوّر في الصفحة.
  final AlafasyRecitation _recit = AlafasyRecitation.instance;

  Timer? _uiHideTimer;
  Timer? _dwellTimer;
  Timer? _sessionTimer;

  int _sessionPages = 0;
  int _sessionSecs  = 0;

  String _selectedPrayer = 'isha';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    final start = (widget.startPage ?? context.read<AppState>().currentPage)
        .clamp(1, QuranRepository.pageCount);
    _currentPage = start;

    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    // التفسير لازم يكون محمّل قبل أول ضغطة مطوّلة، مش بعد ما المستخدم
    // يعدّي على شاشة المصادر. التحميل هنا مش بيعطّل حاجة (بيقرا ملف صغير).
    unawaited(TafsirService.load());

    _recit.addListener(_onRecit);
    _load();
  }

  void _onRecit() {
    if (mounted) setState(() {});
  }

  /// تشغيل/إيقاف تلاوة الصفحة من أول آية فيها.
  Future<void> _toggleRecitation() async {
    if (_recit.playing || _recit.loading) {
      await _recit.stop();
      return;
    }
    final verses = _repo
        .page(_currentPage)
        .verses
        .map((v) => (sura: v.surah, ayah: v.ayah))
        .toList();
    if (verses.isEmpty) return;
    var start = 0;
    final key = _highlightKey;
    if (key != null) {
      final idx = verses.indexWhere((v) => '${v.sura}:${v.ayah}' == key);
      if (idx >= 0) start = idx;
    }
    await _recit.playPage(verses, index: start);
    final err = _recit.error;
    if (err != null && mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
        content: Text(arStr(err), style: AppTextStyles.body),
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  /// ستايل الكلمة اللي بتتقال دلوقتي — بيتمرر لصفحة المصحف كـwordStyle.
  TextStyle? _recitedWordStyle(String verseKey, int wordIndex) {
    final s = _recit.sura, a = _recit.ayah;
    if (s == null || a == null || !_recit.playing) return null;
    if (verseKey != '$s:$a') return null;
    if (wordIndex != _recit.activeWord) return null;
    return TextStyle(
      backgroundColor: AppColors.gold.withValues(alpha: 0.38),
      color: MushafPaper.ink,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // مقاس الشاشة هو اللي بيحدّد فتحة ولا فتحتين، وبيتغيّر مع الدوران.
    final spread = _canSpread(context);
    if (_pageCtrl == null || spread != _spread) {
      final old = _pageCtrl;
      _spread = spread;
      _pageCtrl = PageController(initialPage: _indexOfPage(_currentPage));
      if (old != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
      }
    }
  }

  /// فتحتين جانب بعض لما العرض والطول يكفوا لصفحتين مقروءتين.
  static bool _canSpread(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return size.width >= 900 && size.height >= 520;
  }

  /// رقم الفتحة اللي فيها الصفحة: الصفحة ١ لوحدها، وبعدها ٢-٣، ٤-٥…
  int _indexOfPage(int page) {
    if (!_spread) return page - 1;
    if (page <= 1) return 0;
    return page ~/ 2;
  }

  /// الصفحات اللي بتتعرض في الفتحة، بترتيب المصحف: الرقم الأصغر على اليمين.
  List<int> _pagesOfIndex(int index) {
    if (!_spread) return <int>[index + 1];
    if (index <= 0) return <int>[1];
    final first = index * 2;
    if (first >= QuranRepository.pageCount) return <int>[QuranRepository.pageCount];
    return <int>[first, first + 1];
  }

  int get _spreadCount => 1 + (QuranRepository.pageCount ~/ 2);

  void _goToPage(int page) {
    final idx = _indexOfPage(page.clamp(1, QuranRepository.pageCount));
    _pageCtrl?.jumpToPage(idx);
  }

  Future<void> _load() async {
    try {
      await _repo.ensureLoaded();
      if (!mounted) return;
      setState(() => _ready = true);
      // أول صفحة بتتحسب كمان — قبل كده ما كانتش بتتحسب خالص.
      _settlePage(_currentPage);
      // التطبيق بيفتح من إشعار أذان؟ الشاشة اللي المفروض تبان هي شاشة
      // الأذان، مش سؤال «متابعة القراءة» فوقها. الشيت بيفضل زي ما هو لما
      // يفتح التطبيق بنفسه.
      if (widget.startPage == null && !LaunchService.launchedFromAlarm) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _maybeOfferResume());
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadError = 'تعذّر تحميل بيانات المصحف.\n$e');
    }
  }

  @override
  void dispose() {
    _recit.removeListener(_onRecit);
    unawaited(_recit.stop());
    WidgetsBinding.instance.removeObserver(this);
    _uiHideTimer?.cancel();
    _dwellTimer?.cancel();
    _sessionTimer?.cancel();
    _pageCtrl?.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // لو التطبيق راح للخلفية أو اتقفل، بنحفظ اللي اتقرأ بدل ما يضيع.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _commitSilently();
    }
  }

  // ── الجلسة ──────────────────────────────────────────────────────────────────

  void _startSessionIfNeeded() {
    if (_sessionTimer != null) return;
    // مفيش ورد مفتوح = مفيش جلسة. فتح المصحف لوحده مابيعدّش صفحات.
    if (!WirdStore.instance.isActive) return;
    context.read<AppState>().startDigitalSession();
    _sessionTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _sessionSecs++);
    });
  }

  Future<void> _commitSilently() async {
    // الورد المفتوح بيفضل مفتوح — بيتقفل بـ«خلّصت» أو «إلغاء» بس.
    if (WirdStore.instance.isActive) return;
    if (_sessionPages == 0) return;
    _sessionTimer?.cancel();
    _sessionTimer = null;
    _dwellTimer?.cancel();
    await context.read<AppState>().endDigitalSession(prayer: _selectedPrayer);
    if (!mounted) return;
    setState(() {
      _sessionPages = 0;
      _sessionSecs  = 0;
    });
  }

  Future<void> _endSession() async {
    _dwellTimer?.cancel();

    // خروج من المصحف مش نهاية الورد: الجلسة بتفضل مفتوحة زي ما هي.
    if (WirdStore.instance.isActive || _sessionPages == 0) {
      await _pop();
      return;
    }

    final prayer = await _showPrayerPicker();
    if (!mounted) return;

    if (prayer == null) {
      // المستخدم لغى الحفظ — بنرجّعه للقراءة بدل ما نقفل ونضيّع الجلسة.
      _startSessionIfNeeded();
      _resetUiTimer();
      return;
    }

    _selectedPrayer = prayer;
    _sessionTimer?.cancel();
    _sessionTimer = null;
    await context.read<AppState>().endDigitalSession(prayer: prayer);

    if (!mounted) return;
    setState(() {
      _sessionPages = 0;
      _sessionSecs  = 0;
    });
    await _pop();
  }

  Future<void> _pop() async {
    if (!mounted) return;
    context.read<AppState>().setCurrentPage(_currentPage);
    setState(() => _leaving = true);
    Navigator.of(context).pop();
  }

  // ── التمرير بين الصفحات ─────────────────────────────────────────────────────

  void _settlePage(int page) {
    setState(() => _currentPage = page);
    _startSessionIfNeeded();
    _restartDwell(page);
    _resetUiTimer();
  }

  /// الصفحة بتتحسب لما تفضل على الشاشة مدة الثبات — بما فيها أول صفحة.
  void _restartDwell(int page) {
    _dwellTimer?.cancel();
    _dwellTimer = Timer(
      const Duration(milliseconds: AppConstants.pageViewDwellMs),
      () {
        if (!mounted) return;
    // العدّاد بيشتغل بس في ورد مفتوح، والصفحة بتتحفظ في الجلسة على طول.
    if (!WirdStore.instance.isActive) return;
    final pages = _pagesOfIndex(_indexOfPage(page));
    final state = context.read<AppState>();
    final before = state.sessionPages;
    // في الفتحة صفحتين، والاتنين مقروءين — بيتحسبوا الاتنين، والـ Set
    // جوه الحالة بيمنع أي عدد مكرر.
    for (final p in pages) {
      state.countDigitalPage(p);
      WirdStore.instance.addPage(p);
    }
    state.setCurrentPage(pages.first);
    if (state.sessionPages != before) {
      setState(() => _sessionPages = state.sessionPages);
    }
      },
    );
  }

  // ── الواجهة ─────────────────────────────────────────────────────────────────

  /// «خلّصت»: بيقفل الورد ويسجّل صفحاته مرة واحدة.
  Future<void> _finishWird() async {
    final state = context.read<AppState>();
    final pages = await WirdStore.instance.finish();
    if (!mounted) return;
    if (pages > 0) {
      final prayer = await PrayerLog.currentPrayerName() ?? 'isha';
      await state.logManualSession(
        pages: pages,
        prayer: prayer,
        durationSecs: 0,
      );
    }
    if (!mounted) return;
    setState(() {
      _sessionPages = 0;
      _sessionSecs = 0;
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(pages == 0
          ? 'الورد اتقفل من غير صفحات'
          : 'اتسجّل ${arabicNumber(pages)} صفحة في ورد النهاردة'),
    ));
  }

  /// «إلغاء»: مفيش تسجيل خالص.
  Future<void> _cancelWird() async {
    await WirdStore.instance.cancel();
    if (!mounted) return;
    setState(() {
      _sessionPages = 0;
      _sessionSecs = 0;
    });
  }

  /// قائمة الآية: تشغيل الآية، تشغيل من هنا، تحديد نهاية، والتفسير.
  Future<void> _openAyahMenu(QuranVerse v) async {
    final key = '${v.surah}:${v.ayah}';
    final surahName = QuranRepository.surahName(v.surah);
    final awaiting = _rangeStart;

    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => AyahMenuSheet(
        surahName: surahName,
        ayah: v.ayah,
        rangeStartAyah: _rangeStart?.ayah,
      ),
    );

    if (!mounted || choice == null) return;
    switch (choice) {
      case 'one':
        setState(() => _rangeStart = null);
        await _recit.playPage([(sura: v.surah, ayah: v.ayah)], index: 0);
        break;
      case 'from':
        // «شغّل من هنا» بيشتغل على طول لآخر السورة، ولو المستخدم عايز
        // يوقف عند آية معيّنة يدوس «حدد نهاية» وهو شغّال.
        setState(() => _rangeStart = (sura: v.surah, ayah: v.ayah));
        await _playFrom((sura: v.surah, ayah: v.ayah));
        break;
      case 'end':
        final start = _rangeStart;
        if (start == null) {
          // مفيش بداية متحددة: نعتبر الآية دي بداية ونستنى النهاية.
          setState(() => _rangeStart = (sura: v.surah, ayah: v.ayah));
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('دلوقتي دوس مطوّل على الآية اللي تقف عندها'),
          ));
        } else {
          setState(() => _rangeStart = null);
          await _playRange(start, (sura: v.surah, ayah: v.ayah));
        }
        break;
      case 'tafsir':
        _openTafsir(v);
        break;
    }
    if (mounted) setState(() {});
    assert(key.isNotEmpty);
  }

  /// آيات السورة من آية معيّنة لآخرها.
  List<({int sura, int ayah})> _versesFrom(({int sura, int ayah}) start) {
    final out = <({int sura, int ayah})>[];
    final total = QuranRepository.instance.surahAyahCount(start.sura);
    for (var a = start.ayah; a <= total; a++) {
      out.add((sura: start.sura, ayah: a));
    }
    return out;
  }

  /// آيات النطاق من البداية للنهاية (بترتيب المصحف، ولو النهاية قبل
  /// البداية بناخد الأقل أولًا).
  List<({int sura, int ayah})> _versesBetween(
      ({int sura, int ayah}) a, ({int sura, int ayah}) b) {
    var from = a;
    var to = b;
    if (to.sura < from.sura ||
        (to.sura == from.sura && to.ayah < from.ayah)) {
      from = b;
      to = a;
    }
    final out = <({int sura, int ayah})>[];
    for (var s = from.sura; s <= to.sura; s++) {
      final first = s == from.sura ? from.ayah : 1;
      final last = s == to.sura
          ? to.ayah
          : QuranRepository.instance.surahAyahCount(s);
      for (var a = first; a <= last; a++) {
        out.add((sura: s, ayah: a));
      }
    }
    return out;
  }

  Future<void> _playFrom(({int sura, int ayah}) start) async {
    final list = _versesFrom(start);
    if (list.isEmpty) return;
    await _recit.playPage(list, index: 0);
    _jumpToVerse(start);
  }

  Future<void> _playRange(
      ({int sura, int ayah}) from, ({int sura, int ayah}) to) async {
    final list = _versesBetween(from, to);
    if (list.isEmpty) return;
    await _recit.playPage(list, index: 0);
    _jumpToVerse(from.sura < to.sura ? from : from);
  }

  /// بيودّي المصحف على صفحة الآية عشان اللي بيتقرا يبان.
  void _jumpToVerse(({int sura, int ayah}) v) {
    try {
      final page = QuranRepository.instance.pageOfAyah('${v.sura}:${v.ayah}');
      if (page != null && page > 0 && page != _currentPage) {
        _pageCtrl?.jumpToPage(_indexOfPage(page));
        setState(() => _currentPage = page);
      }
      setState(() => _highlightKey = '${v.sura}:${v.ayah}');
    } catch (_) {}
  }

  /// ضغطة طويلة على آية: التفسير في شيت.
  void _openTafsir(QuranVerse v) {
    showTafsirSheet(context,
        surah: v.surah, ayah: v.ayah, ayahText: v.text);
  }

  /// تفسير الصفحة كلها من زرار — مش محتاج يعرف مكان إصبعه.
  void _openPageTafsir() {
    final page = _repo.page(_currentPage);
    showPageTafsirSheet(context, page: page.number, verses: page.verses);
  }

  void _toggleUI() {
    setState(() => _uiVisible = !_uiVisible);
    if (_uiVisible) _resetUiTimer();
  }

  void _resetUiTimer() {
    _uiHideTimer?.cancel();
    _uiHideTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _uiVisible = false);
    });
  }

  String get _timerLabel {
    final m = (_sessionSecs ~/ 60).toString().padLeft(2, '0');
    final s = (_sessionSecs % 60).toString().padLeft(2, '0');
    return arStr('$m:$s');
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isNight = state.nightMode;

    return PopScope(
      canPop: _leaving,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _endSession();
      },
      child: Scaffold(
        backgroundColor: isNight ? const Color(0xFF100A00) : Colors.black,
        body: _loadError != null
            ? _LoadError(message: _loadError!)
            : !_ready
                ? Center(
                    child: CircularProgressIndicator(color: AppColors.gold))
                : GestureDetector(
                    onTap: _toggleUI,
                    child: Stack(
                      children: [
                        PageView.builder(
                          controller: _pageCtrl,
                          itemCount: _spread
                              ? _spreadCount
                              : QuranRepository.pageCount,
                          onPageChanged: (idx) =>
                              _settlePage(_pagesOfIndex(idx).first),
                          itemBuilder: (_, idx) {
                            final pages = _pagesOfIndex(idx);
                            if (pages.length == 1) {
                              return _MushafPageBody(
                                page: _repo.page(pages.first),
                                isNight: isNight,
                                scale: state.settings.mushafScale,
                                highlightKey: pages.first == _currentPage
                                    ? _highlightKey
                                    : null,
                                wordStyle: _recitedWordStyle,
                                onHighlightDone: () {
                                  if (mounted && _highlightKey != null) {
                                    setState(() => _highlightKey = null);
                                  }
                                },
                                onLongPressAyah: _openAyahMenu,
                              );
                            }
                            // RTL: أول طفل بيطلع على اليمين — يعني الرقم
                            // الأصغر يمين، زي المصحف المفتوح.
                            return Row(
                              children: [
                                for (final p in pages)
                                  Expanded(
                                    child: _MushafPageBody(
                                      page: _repo.page(p),
                                      isNight: isNight,
                                      scale: state.settings.mushafScale,
                                      highlightKey: _highlightKey,
                                      wordStyle: _recitedWordStyle,
                                      onHighlightDone: () {
                                        if (mounted && _highlightKey != null) {
                                          setState(() => _highlightKey = null);
                                        }
                                      },
                                      onLongPressAyah: _openAyahMenu,
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),

                        AnimatedPositioned(
                          duration: const Duration(milliseconds: 220),
                          top: _uiVisible ? 0 : -140,
                          left: 0,
                          right: 0,
                          child: _TopBar(
                            page: _repo.page(_currentPage),
                            isNight: isNight,
                            onBack: _endSession,
                            onJump: _showJumpSheet,
                            onBookmark: _showBookmarkDialog,
                            onToggleNight: state.toggleNightMode,
                            reciting: _recit.playing || _recit.loading,
                            onRecite: _toggleRecitation,
                          ),
                        ),

                        // «البقرة · آية ٢٥٥»: اللي بيتقرا دلوقتي، مش اسم
                        // السورة بس.
                        AnimatedBuilder(
                          animation: _recit,
                          builder: (context, _) {
                            if (!_recit.playing || _recit.sura == null) {
                              return const SizedBox.shrink();
                            }
                            final extra = WirdStore.instance.isActive ? 46 : 0;
                            return PlayingPill(
                              top: ((_uiVisible ? 58 : 6) + extra).toDouble(),
                              label:
                                  '${QuranRepository.surahName(_recit.sura!)}'
                                  ' · آية ${arabicNumber(_recit.ayah ?? 0)}',
                              onStop: _recit.stop,
                            );
                          },
                        ),

                        // شريط الورد: بيبان طول ما الورد مفتوح، وله زرار
                        // إنهاء وإلغاء. الأرقام دي بس هي اللي بتتسجل.
                        AnimatedBuilder(
                          animation: WirdStore.instance,
                          builder: (context, _) {
                            final w = WirdStore.instance.active;
                            if (w == null) return const SizedBox.shrink();
                            return _WirdStrip(
                              // تحت الشريط العلوي لما يكون ظاهر، وفوق
                              // الصفحة لما يختفي.
                              top: _uiVisible ? 58 : 6,
                              done: w.done,
                              target: w.target,
                              onFinish: _finishWird,
                              onCancel: _cancelWird,
                            );
                          },
                        ),

                        AnimatedPositioned(
                          duration: const Duration(milliseconds: 220),
                          bottom: _uiVisible ? 0 : -140,
                          left: 0,
                          right: 0,
                          child: _BottomBar(
                            timerLabel: _timerLabel,
                            sessionPages: _sessionPages,
                            todayPages: state.todayLog.totalPages,
                            dailyTarget: state.dailyTarget,
                            fontScale: state.settings.mushafScale,
                            onFontMinus: () => _changeFontScale(-1),
                            onFontPlus: () => _changeFontScale(1),
                            onTafsir: _openPageTafsir,
                          ),
                        ),
                      ],
                    ),
                  ),
      ),
    );
  }

  /// درجات تكبير الخط — أربع درجات، من [kFontScaleSteps] المشتركة مع
  /// الأذكار (0.85 / 1.0 / 1.15 / 1.3).
  Future<void> _changeFontScale(int dir) async {
    final st = context.read<AppState>();
    final next = nextFontScale(st.settings.mushafScale, dir);
    if (next == st.settings.mushafScale) return;
    await st.updateSettings(st.settings.copyWith(mushafScale: next));
  }

  // ── نوافذ ───────────────────────────────────────────────────────────────────

  Future<void> _maybeOfferResume() async {
    final lastPage = context.read<AppState>().currentPage;
    if (lastPage <= 1 || !mounted) return;

    final resume = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bg2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('متابعة القراءة',
            style: TextStyle(color: AppColors.gold, fontFamily: 'Amiri')),
        content: Text(
          'تكمل من صفحة ${arabicNumber(lastPage)}؟',
          style: TextStyle(color: AppColors.textPrimary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('لا',
                style: TextStyle(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.gold,
                foregroundColor: AppColors.bg),
            child: const Text('نعم'),
          ),
        ],
      ),
    );

    if ((resume ?? false) && mounted) {
      _goToPage(lastPage);
      _settlePage(lastPage);
    }
  }

  Future<String?> _showPrayerPicker() => showDialog<String>(
        context: context,
        builder: (ctx) {
          String sel = _selectedPrayer;
          return StatefulBuilder(
            builder: (ctx2, setS) => AlertDialog(
              backgroundColor: AppColors.bg2,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              title: Text('قرأت ${arabicNumber(_sessionPages)} صفحة',
                  style: AppTextStyles.headline3),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('نسب قراءتك لصلاة:', style: AppTextStyles.bodyMuted),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: AppConstants.prayers.map((p) {
                      final on = sel == p;
                      return GestureDetector(
                        onTap: () => setS(() => sel = p),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: on ? AppColors.gold : AppColors.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                                color: on ? AppColors.gold : AppColors.border),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                            AppIcon(AppConstants.prayerIcons[p]!, size: 13,
                              color: on ? AppColors.bg : AppColors.textMuted),
                            const SizedBox(width: 5),
                            Text(
                            '${AppConstants.prayerNames[p]}',
                            style: TextStyle(
                              fontSize: 12,
                              color: on ? AppColors.bg : AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                            ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx2),
                  child: Text('إلغاء',
                      style: TextStyle(color: AppColors.textMuted)),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(ctx2, sel),
                  style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.gold,
                      foregroundColor: AppColors.bg),
                  child: const Text('حفظ الجلسة'),
                ),
              ],
            ),
          );
        },
      );

  Future<void> _showJumpSheet() async {
    final target = await showModalBottomSheet<IndexTarget>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) =>
          MushafIndexSheet(repo: _repo, currentPage: _currentPage),
    );
    if (target == null || !mounted) return;
    _jumpTo(target);
  }

  /// بينقل للصفحة، ولو الهدف آية معيّنة بيظللها لحد ما تخف لوحدها.
  void _jumpTo(IndexTarget target) {
    final samePage = target.page == _currentPage;
    if (!samePage) {
      _goToPage(target.page);
      _settlePage(target.page);
    }
    if (target.ayahKey == null) {
      if (_highlightKey != null) setState(() => _highlightKey = null);
      return;
    }
    // لو الصفحة لسه بتتبني، بنستنى فريم قبل ما نظلل.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _highlightKey = target.ayahKey);
    });
  }

  Future<void> _showBookmarkDialog() async {
    final ctrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bg2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('علامة — صفحة ${arabicNumber(_currentPage)}',
            style: TextStyle(color: AppColors.gold)),
        content: TextField(
          controller: ctrl,
          style: TextStyle(color: AppColors.textPrimary),
          decoration: const InputDecoration(hintText: 'ملاحظة (اختياري)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('إلغاء',
                style: TextStyle(color: AppColors.textMuted)),
          ),
          ElevatedButton(
            onPressed: () {
              context
                  .read<AppState>()
                  .addBookmark(_currentPage, ctrl.text.trim());
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('تمت إضافة العلامة')),
              );
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.gold,
                foregroundColor: AppColors.bg),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    ctrl.dispose();
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  جسم الصفحة
// ─────────────────────────────────────────────────────────────────────────────

/// ارتفاع الشريطين — بيتحجز من مساحة الصفحة عشان النص ميتغطاش.
const double _topInset    = 58;
const double _bottomInset = 54;

/// ألوان ورقة المصحف — واحدة في كل الشاشات اللي بتعرض صفحة (المصحف والتسميع).
class MushafPaper {
  MushafPaper._();
  static const Color paper = Color(0xFFFAF3E0);
  static const Color paperNight = Color(0xFF100A00);
  static const Color ink = Color(0xFF1A1206);
  static const Color inkNight = Color(0xFFE8DCC0);
}

class _MushafPageBody extends StatelessWidget {
  final QuranPage page;
  final bool isNight;
  final double scale;
  final String? highlightKey;
  final VoidCallback? onHighlightDone;
  final void Function(QuranVerse verse)? onLongPressAyah;

  /// ستايل الكلمة اللي بتتقال دلوقتي (تلاوة العفاسي).
  final MushafWordStyle? wordStyle;

  const _MushafPageBody({required this.page, required this.isNight,
      this.scale = 1.0, this.highlightKey, this.onHighlightDone,
      this.onLongPressAyah, this.wordStyle});

  static const Color _paper      = MushafPaper.paper;
  static const Color _paperNight = MushafPaper.paperNight;
  static const Color _ink        = MushafPaper.ink;
  static const Color _inkNight   = MushafPaper.inkNight;

  @override
  Widget build(BuildContext context) {
    final paper = isNight ? _paperNight : _paper;
    final ink   = isNight ? _inkNight : _ink;
    final foil  = isNight ? const Color(0xFF8A6A2E) : const Color(0xFFB08A3E);

    // في الوضع الأفقي القطع (notch) بيبقى على الجنب، فبنحترمه.
    final view = MediaQuery.of(context).padding;

    return Container(
      color: isNight ? const Color(0xFF0A0703) : const Color(0xFF231708),
      padding: EdgeInsets.fromLTRB(
          8 + view.left, _topInset, 8 + view.right, 8),
      child: Container(
        decoration: BoxDecoration(
          color: paper,
          border: Border.all(color: foil.withOpacity(0.75), width: 1.4),
        ),
        padding: const EdgeInsets.all(4),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: foil.withOpacity(0.28), width: 0.8),
          ),
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
          child: Column(
            children: [
              _PageHeader(page: page, ink: ink),
              const SizedBox(height: 6),
              Expanded(
                child: MushafPageText(
                  page: page,
                  ink: ink,
                  scale: scale,
                  highlightKey: highlightKey,
                  onHighlightDone: onHighlightDone,
                  onLongPressAyah: onLongPressAyah,
                  wordStyle: wordStyle,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                decoration: BoxDecoration(
                  border: Border.all(color: foil.withOpacity(0.5)),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  arabicNumber(page.number),
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 14,
                    color: isNight ? ink.withOpacity(0.8) : const Color(0xFF6B5320),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PageHeader extends StatelessWidget {
  final QuranPage page;
  final Color ink;

  const _PageHeader({required this.page, required this.ink});

  @override
  Widget build(BuildContext context) {
    final line = Container(height: 1, color: ink.withOpacity(0.18));
    final label = TextStyle(
      fontFamily: AppTheme.uiFont,
      fontSize: 10,
      color: ink.withOpacity(0.65),
    );

    return Column(
      children: [
        line,
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              Text('الجزء ${arabicNumber(page.juz)}', style: label),
              const Spacer(),
              Text('الحزب ${arabicNumber(page.hizb)}', style: label),
              const Spacer(),
              Text('ربع ${arabicNumber(page.rub)}', style: label),
            ],
          ),
        ),
        line,
      ],
    );
  }
}

/// نص الصفحة: عنوان السورة (لو موجود) + الآيات في فقرة مضبوطة الطرفين،
/// وحجم الخط بيتظبط عشان الصفحة تدخل الشاشة من غير تمرير.
///
/// لما المستخدم ييجي من بحث أو من جزء، الآية المطلوبة بتتظلل بلون ذهبي
/// خفيف، الصفحة بتتزحلق عليها عشان تبان من غير تدوير، والتظليل بيخف
/// لوحده بعد ثانيتين ونص عشان الصفحة ترجع مصحف زي ما هي.
class MushafPageText extends StatefulWidget {
  final QuranPage page;
  final Color ink;

  /// معامل تكبير الخط اللي اختاره المستخدم (0.9 – 1.4).
  final double scale;

  /// مفتاح الآية اللي تتظلل ('سورة:آية')، أو null.
  final String? highlightKey;

  /// بيتنادى لما التظليل يخلص — الأب بيشيله عشان مفيش رسم زيادة.
  final VoidCallback? onHighlightDone;

  /// ضغطة طويلة على آية: بيتنادى بالآية نفسها عشان يتفتح التفسير.
  final void Function(QuranVerse verse)? onLongPressAyah;

  /// ستايل لكل كلمة (وضع التسميع/الحفظ). null = الصفحة عادية زي المصحف.
  final MushafWordStyle? wordStyle;

  /// ضغطة على كلمة: (سورة:آية، ترتيب الكلمة).
  final void Function(String verseKey, int wordIndex)? onTapWord;

  const MushafPageText({
    super.key,
    required this.page,
    required this.ink,
    this.scale = 1.0,
    this.highlightKey,
    this.onHighlightDone,
    this.onLongPressAyah,
    this.wordStyle,
    this.onTapWord,
  });

  @override
  State<MushafPageText> createState() => _MushafPageTextState();
}

class _MushafPageTextState extends State<MushafPageText>
    with SingleTickerProviderStateMixin {
  static final Map<String, double> _fitCache = <String, double>{};

  static const Duration _highlightLife = Duration(milliseconds: 2600);

  late final AnimationController _fade;
  final ScrollController _scroll = ScrollController();
  final Map<int, GlobalKey> _segKeys = <int, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    _fade = AnimationController(vsync: this, duration: _highlightLife)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          widget.onHighlightDone?.call();
        }
      });
    if (widget.highlightKey != null) {
      _fade.forward(from: 0);
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
    }
  }

  @override
  void didUpdateWidget(covariant MushafPageText old) {
    super.didUpdateWidget(old);
    if (widget.highlightKey != old.highlightKey) {
      if (widget.highlightKey == null) {
        _fade.stop();
        _fade.value = 1;
      } else {
        _fade.forward(from: 0);
        WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
      }
    }
  }

  @override
  void dispose() {
    _fade.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// نسبة التظليل: كامل في الأول، وبعدين يخف لحد ما يختفي.
  double get _alpha {
    final v = _fade.value;
    if (v <= 0.15) return 1;
    return (1 - (v - 0.15) / 0.85).clamp(0, 1);
  }

  /// بتزحلق الصفحة لحد ما الآية تبان في النص.
  void _reveal() {
    final key = widget.highlightKey;
    if (key == null || !mounted) return;
    final segments = _segmentsFor(widget.page);
    final segIdx = segments.indexWhere(
        (s) => s.verses.any((v) => v.key == key));
    if (segIdx < 0) return;

    final ctx = _segKeys[segIdx]?.currentContext;
    final box = ctx?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || !_scroll.hasClients) return;

    final position = _scroll.position;
    if (position.maxScrollExtent <= 0) return; // الصفحة كلها باينة

    var target = position.pixels;
    try {
      final viewport = RenderAbstractViewport.of(box);
      final base = viewport.getOffsetToReveal(box, 0.0).offset;

      // ارتفاع الآية جوه مقطعها، عشان لو المقطع أطول من الشاشة.
      final seg = segments[segIdx];
      final verseIdx = seg.verses.indexWhere((v) => v.key == key);
      if (verseIdx < 0) return;
      final size = _lastSize;
      final spans = _spansFor(seg.verses, widget.ink, size);
      var chars = 0;
      for (var i = 0; i < verseIdx; i++) {
        chars += (seg.verses[i].text.length + 1 +
            arabicNumber(seg.verses[i].ayah).length + 2);
      }
      final painter = TextPainter(
        text: TextSpan(
          style: AppTextStyles.quran(size: size, color: widget.ink),
          children: spans,
        ),
        textAlign: TextAlign.justify,
        textDirection: TextDirection.rtl,
        textScaler: TextScaler.noScaling,
        strutStyle: StrutStyle(
          fontFamily: 'Amiri',
          fontSize: size,
          height: 2.05,
          forceStrutHeight: true,
        ),
      )..layout(maxWidth: box.size.width);
      final caret = painter.getOffsetForCaret(
          TextPosition(offset: chars.clamp(0, painter.plainText.length)),
          Rect.zero);
      painter.dispose();

      final viewportHeight = position.viewportDimension;
      target = base + caret.dy - viewportHeight * 0.35;
    } catch (_) {
      // لو الحساب فشل لأي سبب، منزحلقش — التظليل لسه باين لو الصفحة قصيرة.
    }

    final clamped = target.clamp(0.0, position.maxScrollExtent);
    if ((clamped - position.pixels).abs() > 4) {
      _scroll.animateTo(clamped,
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeOutCubic);
    }
  }

  double _lastSize = 0;

  /// أي آية تحت الإصبع في الضغطة الطويلة.
  ///
  /// الصفحة مرسومة كنص واحد متصل، فبنحوّل مكان اللمسة لنمرة حرف في النص،
  /// وبعدين بنشوف النمرة دي واقعة في أنهي آية. الأطوال هنا لازم تطابق
  /// اللي `_spansFor` بتبنيه بالحرف: نص الآية + مسافة، وبعدين علامة الآية
  /// ورقمها ومسافة.
  /// رسالة قصيرة بدل الرجوع الصامت: أي فشل لازم يبان للقارئ.
  void _say(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
      content: Text(msg, style: AppTextStyles.body),
      duration: const Duration(seconds: 3),
      behavior: SnackBarBehavior.floating,
    ));
  }

  void _longPressVerse(int segIdx, LongPressStartDetails d,
      List<QuranVerse> verses) {
    final cb = widget.onLongPressAyah;
    if (cb == null) return;
    final box = _segKeys[segIdx]?.currentContext?.findRenderObject();
    if (box is! RenderParagraph) {
      _say('مش عارف أوصل لنص الآية. جرّب تدوس على زرار «تفسير» على جنب الشاشة.');
      return;
    }
    final pos = box.getPositionForOffset(box.globalToLocal(d.globalPosition));
    var start = 0;
    QuranVerse? hit;
    for (final v in verses) {
      final len =
          v.text.length + 1 + arabicNumber(v.ayah).length + 2;
      if (pos.offset >= start && pos.offset < start + len) {
        hit = v;
        break;
      }
      // احتياطي: أقرب آية قبل مكان اللمسة، بدل ما الضغطة تروح هدر لو
      // المكان وقع في الفراغ بين آخر حرف وعلامة الآية.
      hit = v;
      start += len;
    }
    if (hit != null) {
      cb(hit);
    } else {
      _say('مش عارف أحدد الآية اللي تحت إصبعك. جرّب تدوس على نص الآية نفسها أو على زرار «تفسير».');
    }
  }

  @override
  Widget build(BuildContext context) {
    final segments = _segmentsFor(widget.page);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width  = constraints.maxWidth;
        final height = constraints.maxHeight;

        final key =
            '${widget.page.number}:${width.round()}:${height.round()}:${widget.scale.toStringAsFixed(2)}';
        var size = _fitCache[key];
        if (size == null) {
          var computed = _fit(
            width: width,
            height: height,
            segments: segments,
            ink: widget.ink,
          ) * widget.scale;
          // أرضية مقروءة: أصغر حجم خط مسموح، ولو الصفحة محتاجة أصغر
          // منها بتتسكرول بدل ما تتصغّر لحد ما تبقى غير مقروءة.
          if (computed < _minFont) computed = _minFont;
          if (_fitCache.length > 300) _fitCache.clear();
          _fitCache[key] = computed;
          size = computed;
        }
        final double fontSize = size;
        _lastSize = fontSize;

        return AnimatedBuilder(
          animation: _fade,
          builder: (context, _) => SingleChildScrollView(
            controller: _scroll,
            physics: const ClampingScrollPhysics(),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: height),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < segments.length; i++) ...[
                    if (segments[i].surah != null)
                      _SurahHeader(
                          surah: segments[i].surah!,
                          ink: widget.ink,
                          size: fontSize),
                    if (segments[i].verses.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onLongPressStart: widget.onLongPressAyah == null
                                ? null
                                : (d) => _longPressVerse(i, d, segments[i].verses),
                            onDoubleTapDown: widget.onLongPressAyah == null
                                ? null
                                : (d) => _longPressVerse(i,
                                    LongPressStartDetails(
                                        globalPosition: d.globalPosition),
                                    segments[i].verses),
                            onTapUp: widget.onTapWord == null
                                ? null
                                : (d) => _tapWord(i, d, segments[i].verses),
                            child: Text.rich(
                            // المفتاح على النص نفسه: findRenderObject هنا
                            // بيرجّع RenderParagraph، وده اللي بنحسب عليه
                            // مكان اللمسة. لو حطّينا المفتاح فوق الجيست
                            // ديتكتور بيرجّع صندوق الإيماءة ومش بنلاقي حرف.
                            key: _segKeys.putIfAbsent(i, () => GlobalKey()),
                            TextSpan(
                              style: AppTextStyles.quran(
                                  size: fontSize, color: widget.ink),
                              children: _spansFor(
                                segments[i].verses,
                                widget.ink,
                                fontSize,
                                highlightKey: widget.highlightKey,
                                alpha: _alpha,
                                wordStyle: widget.wordStyle,
                                wordRefs: widget.onTapWord == null
                                    ? null
                                    : _wordRefs.putIfAbsent(i, () => <MushafWordRef>[]),
                              ),
                            ),
                            strutStyle: StrutStyle(
                              fontFamily: 'Amiri',
                              fontSize: fontSize,
                              height: 2.05,
                              forceStrutHeight: true,
                            ),
                            textAlign: TextAlign.justify,
                            textDirection: TextDirection.rtl,
                            textScaler: TextScaler.noScaling,
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// خرائط كلمات كل مقطع (لما نضغط على كلمة نعرف هي فين).
  final Map<int, List<MushafWordRef>> _wordRefs = <int, List<MushafWordRef>>{};

  /// ضغطة على كلمة: بنحوّل مكان اللمسة لحرف في النص، وبعدين للكلمة.
  void _tapWord(int segment, TapUpDetails d, List<QuranVerse> verses) {
    final key = _segKeys[segment];
    final obj = key?.currentContext?.findRenderObject();
    if (obj is! RenderParagraph) return;
    final refs = _wordRefs[segment];
    if (refs == null || refs.isEmpty) return;
    final local = obj.globalToLocal(d.globalPosition);
    final pos = obj.getPositionForOffset(local);
    final offset = pos.offset;
    for (final r in refs) {
      if (offset >= r.start && offset < r.end) {
        widget.onTapWord!(r.verseKey, r.wordIndex);
        return;
      }
    }
    // آخر كلمة لو اللمسة على المسافة اللي بعدها.
    final last = refs.last;
    if (offset >= last.end) widget.onTapWord!(last.verseKey, last.wordIndex);
  }

  /// أصغر حجم خط مسموح — تحته الخط مش مقروء على موبايل.
  static const double _minFont = 15.0;

  /// أكبر حجم خط بتدخل بيه الصفحة في المساحة المتاحة.
  double _fit({
    required double width,
    required double height,
    required List<_Segment> segments,
    required Color ink,
  }) {
    const candidates = <double>[
      30, 28, 26, 25, 24, 23, 22, 21, 20, 19, 18, 17, 16, 15, 14, 13,
    ];

    for (final s in candidates) {
      if (_measure(segments, s, width, ink) <= height) return s;
    }
    return 13;
  }

  /// قياس دقيق: كل مقطع (عنوان سورة / فقرة آيات) بيتقاس لوحده،
  /// لأن تقدير الارتفاع تقريبياً كان بيخلّي آخر سطر يتقص.
  double _measure(
      List<_Segment> segments, double s, double width, Color ink) {
    var total = 0.0;
    for (final seg in segments) {
      if (seg.surah != null) {
        total += _headerHeight(seg.surah!, s, width);
      }
      if (seg.verses.isNotEmpty) {
        final painter = TextPainter(
          text: TextSpan(
            style: AppTextStyles.quran(size: s, color: ink),
            children: _spansFor(seg.verses, ink, s),
          ),
          textAlign: TextAlign.justify,
          textDirection: TextDirection.rtl,
          textScaler: TextScaler.noScaling,
        )..layout(maxWidth: width);
        total += painter.height + 6; // Padding أسفل الفقرة
      }
    }
    return total;
  }

  /// نفس مقاسات `_SurahHeader` بالظبط.
  double _headerHeight(int surah, double s, double width) {
    final inner = width - 20; // padding أفقي 10 + 10
    double h = 2 + 10 + 12 + 2; // margin + padding + حدود

    final name = TextPainter(
      text: TextSpan(
        text: arStr('سورة ${QuranRepository.surahName(surah)}'),
        style: TextStyle(
          fontFamily: 'Amiri',
          fontSize: s * 0.92,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.rtl,
      textScaler: TextScaler.noScaling,
    )..layout(maxWidth: inner);
    h += name.height;

    if (surah != 1 && surah != 9) {
      final basmala = TextPainter(
        text: TextSpan(
          text: 'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ',
          style: TextStyle(fontFamily: 'Amiri', fontSize: s * 0.82),
        ),
        textDirection: TextDirection.rtl,
        textScaler: TextScaler.noScaling,
      )..layout(maxWidth: inner);
      h += 2 + basmala.height;
    }
    return h;
  }
}

List<_Segment> _segmentsFor(QuranPage page) {
  final segments = <_Segment>[];
  var current = <QuranVerse>[];

  for (final v in page.verses) {
    if (v.ayah == 1) {
      if (current.isNotEmpty) {
        segments.add(_Segment(null, current));
        current = <QuranVerse>[];
      }
      segments.add(_Segment(v.surah, const <QuranVerse>[]));
    }
    current.add(v);
  }
  if (current.isNotEmpty) segments.add(_Segment(null, current));
  return segments;
}

/// ستايل كلمة واحدة في صفحة المصحف (وضع التسميع/الحفظ).
///
/// بيرجّع null للستايل الافتراضي. [revealed] بيقول للمستدعي إن الكلمة اتقالت
/// صح (أو اتجاهلت) عشان يعرف يرسمها عادي.
typedef MushafWordStyle = TextStyle? Function(
    String verseKey, int wordIndex);

/// كلمة في الصفحة: مكانها في النص المتصل ومفتاحها (سورة:آية + ترتيب الكلمة).
class MushafWordRef {
  final String verseKey;
  final int wordIndex;
  final int start;
  final int end;
  const MushafWordRef(this.verseKey, this.wordIndex, this.start, this.end);
}

List<InlineSpan> _spansFor(
  List<QuranVerse> verses,
  Color ink,
  double size, {
  String? highlightKey,
  double alpha = 0,
  MushafWordStyle? wordStyle,
  List<MushafWordRef>? wordRefs,
}) {
  final spans = <InlineSpan>[];
  var offset = 0;
  for (final v in verses) {
    final on = highlightKey != null && v.key == highlightKey && alpha > 0.01;
    final style = on
        ? TextStyle(
            backgroundColor: AppColors.gold.withOpacity(0.20 * alpha),
          )
        : null;
    if (wordStyle != null) {
      // كلمة كلمة: نفس النص بالحرف، بس كل كلمة ليها ستايلها.
      final words = v.text.split(' ');
      for (var i = 0; i < words.length; i++) {
        final w = words[i];
        final start = offset;
        offset += w.length;
        wordRefs?.add(MushafWordRef(v.key, i, start, offset));
        final ws = wordStyle(v.key, i);
        spans.add(TextSpan(
          text: w,
          style: ws == null ? style : (style ?? const TextStyle()).merge(ws),
        ));
        if (i < words.length - 1) {
          spans.add(TextSpan(text: ' ', style: style));
          offset += 1;
        }
      }
      spans.add(TextSpan(text: ' ', style: style));
      offset += 1;
    } else {
      spans.add(TextSpan(text: '${v.text} ', style: style));
      offset += v.text.length + 1;
    }
    spans.add(TextSpan(
      text: '۝${arabicNumber(v.ayah)} ',
      style: TextStyle(
        fontFamily: 'Amiri',
        fontSize: size * 0.86,
        color: ink.withOpacity(0.8),
        backgroundColor: on
            ? AppColors.gold.withOpacity(0.20 * alpha)
            : null,
      ),
    ));
  }
  return spans;
}

class _Segment {
  final int? surah;
  final List<QuranVerse> verses;
  const _Segment(this.surah, this.verses);
}

class _SurahHeader extends StatelessWidget {
  final int surah;
  final Color ink;
  final double size;

  const _SurahHeader({
    required this.surah,
    required this.ink,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    final showBasmala = surah != 1 && surah != 9;

    return Container(
      margin: const EdgeInsets.only(bottom: 10, top: 2),
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
      decoration: BoxDecoration(
        border: Border.symmetric(
          horizontal: BorderSide(color: ink.withOpacity(0.22)),
        ),
      ),
      child: Column(
        children: [
          Text(
            arStr('سورة ${QuranRepository.surahName(surah)}'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Amiri',
              fontSize: size * 0.92,
              color: ink,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (showBasmala)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: size * 0.82,
                  color: ink.withOpacity(0.85),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  الشريط العلوي
// ─────────────────────────────────────────────────────────────────────────────

class _TopBar extends StatelessWidget {
  final QuranPage page;
  final bool isNight;
  final VoidCallback onBack, onJump, onBookmark, onToggleNight, onRecite;
  final bool reciting;

  const _TopBar({
    required this.page,
    required this.isNight,
    required this.onBack,
    required this.onJump,
    required this.onBookmark,
    required this.onToggleNight,
    required this.onRecite,
    required this.reciting,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.fromLTRB(
            4, MediaQuery.of(context).padding.top + 6, 4, 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              AppColors.mushafChrome.withValues(alpha: 0.95),
              AppColors.mushafChrome.withValues(alpha: 0.85),
              AppColors.mushafChrome.withValues(alpha: 0),
            ],
            stops: [0.0, 0.72, 1.0],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Row(
          children: [
            _BarIcon(
              icon: AppIcons.chevronRight,
              tooltip: 'حفظ وإغلاق',
              onTap: onBack,
            ),
            Expanded(
              child: _PageButton(page: page.number, onTap: onJump),
            ),
            _BarIcon(
              icon: isNight ? AppIcons.sun : AppIcons.moon,
              tooltip: isNight ? 'وضع النهار' : 'وضع الليل',
              onTap: onToggleNight,
            ),
            _BarIcon(
              icon: reciting ? AppIcons.pause : AppIcons.play,
              tooltip: reciting ? 'إيقاف التلاوة' : 'تلاوة العفاسي',
              onTap: onRecite,
            ),
            _BarIcon(
              icon: AppIcons.bookmark,
              tooltip: 'إضافة علامة',
              onTap: onBookmark,
            ),
          ],
        ),
      );
}

/// رقم الصفحة في الشريط العلوي — زرار مفتوح للفهرس، مش نص بيتقرا.
///
/// الشكل بيقول «ده بيتضغط» من غير ما حد يجرّب: مستطيل بحواف مدوّرة، أيقونة
/// قائمة، وسهم لتحت معناه «بيفتح حاجة». مساحة اللمس ٤٤ على الأقل، وفيه
/// حالة ضغط ظاهرة (لون أغمق + تصغير بسيط).
class _PageButton extends StatefulWidget {
  final int page;
  final VoidCallback onTap;

  const _PageButton({required this.page, required this.onTap});

  @override
  State<_PageButton> createState() => _PageButtonState();
}

class _PageButtonState extends State<_PageButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final gold = AppColors.goldLight;
    final label = 'صفحة ${arabicNumber(widget.page)} من '
        '${arabicNumber(QuranRepository.pageCount)}';

    return Center(
      child: Semantics(
        button: true,
        label: arStr('فهرس المصحف — $label'),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: widget.onTap,
              onHighlightChanged: (v) {
                if (v != _pressed) setState(() => _pressed = v);
              },
              // الرشّة بتترسم فوق الـInk، مش تحت اللون — عشان تبان فعلًا.
              splashColor: gold.withValues(alpha: 0.22),
              highlightColor: gold.withValues(alpha: 0.16),
              child: AnimatedScale(
                scale: _pressed ? 0.96 : 1,
                duration: const Duration(milliseconds: 90),
                child: Ink(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: gold.withValues(alpha: _pressed ? 0.34 : 0.10),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: gold.withValues(alpha: _pressed ? 0.85 : 0.30),
                    ),
                  ),
                  // لو الشاشة ضيقة أو حجم الخط كبير، الزرار بيتصغّر بدل ما يفيض.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                    AppIcon(AppIcons.list, size: 15, color: gold, stroke: 1.9),
                    const SizedBox(width: 7),
                    Text(
                      label,
                      style: TextStyle(
                        color: gold,
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 5),
                    AppIcon(AppIcons.chevronDown,
                        size: 13,
                        color: gold.withValues(alpha: 0.65),
                        stroke: 2.2),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BarIcon extends StatelessWidget {
  final AppIcons icon;
  final String tooltip;
  final VoidCallback onTap;

  const _BarIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => IconButton(
        icon: AppIcon(icon, color: AppColors.gold, size: 20),
        tooltip: tooltip,
        onPressed: onTap,
        padding: EdgeInsets.zero,
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
      );
}

// ─────────────────────────────────────────────────────────────────────────────
//  الشريط السفلي
// ─────────────────────────────────────────────────────────────────────────────

class _BottomBar extends StatelessWidget {
  final String timerLabel;
  final int sessionPages;
  final int todayPages;
  final int dailyTarget;
  final double fontScale;
  final VoidCallback onFontMinus;
  final VoidCallback onFontPlus;
  final VoidCallback onTafsir;

  const _BottomBar({
    required this.timerLabel,
    required this.sessionPages,
    required this.todayPages,
    required this.dailyTarget,
    required this.fontScale,
    required this.onFontMinus,
    required this.onFontPlus,
    required this.onTafsir,
  });

  @override
  Widget build(BuildContext context) {
    final pct = dailyTarget > 0
        ? (todayPages / dailyTarget).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      padding: EdgeInsets.fromLTRB(
          12, 8, 12, MediaQuery.of(context).padding.bottom + 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.mushafChrome.withValues(alpha: 0),
            AppColors.mushafChrome.withValues(alpha: 0.85),
            AppColors.mushafChrome.withValues(alpha: 0.95),
          ],
          stops: [0.0, 0.3, 1.0],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Row(
        children: [
          // الشريط اللي على اليمين بيتقلّص بدل ما يفيض على الشاشات الضيقة.
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
              GestureDetector(
                key: const Key('pageTafsirButton'),
                behavior: HitTestBehavior.opaque,
                onTap: onTafsir,
                child: _Pill(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.menu_book_outlined,
                          color: AppColors.gold, size: 13),
                      const SizedBox(width: 4),
                      Text(
                        'تفسير',
                        style: TextStyle(
                          color: AppColors.gold,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              _Pill(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppIcon(AppIcons.timer,
                        color: AppColors.gold, size: 12),
                    const SizedBox(width: 4),
                    Text(
                      timerLabel,
                      style: TextStyle(
                        color: AppColors.gold,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              FontScalePill(
                scale: fontScale,
                onMinus: onFontMinus,
                onPlus: onFontPlus,
                minusLabel: 'تصغير خط المصحف',
                plusLabel: 'تكبير خط المصحف',
              ),
              const SizedBox(width: 6),
              _Pill(
                color: AppColors.emerald.withOpacity(0.85),
                child: Text(
                  '${arabicNumber(sessionPages)} صفحة',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
                  ],
                ),
              ),
            ),
          ),
          // عرض ثابت للبلوك ده عشان مايزقّش الشريط بره الشاشة على الموبايلات الضيقة.
          SizedBox(
            width: 104,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'ورد اليوم ${arabicNumber(todayPages)} من '
                  '${arabicNumber(dailyTarget)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: AppColors.textMuted, fontSize: 10),
                ),
                const SizedBox(height: 3),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: pct,
                    minHeight: 3,
                    backgroundColor: Colors.white12,
                    valueColor:
                        AlwaysStoppedAnimation<Color>(AppColors.gold),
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

class _Pill extends StatelessWidget {
  final Widget child;
  final Color? color;
  const _Pill({required this.child, this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color ?? AppColors.surface.withOpacity(0.88),
          borderRadius: BorderRadius.circular(20),
          border: color == null ? Border.all(color: AppColors.border) : null,
        ),
        child: child,
      );
}

// ─────────────────────────────────────────────────────────────────────────────
//  الانتقال إلى صفحة / جزء / حزب / سورة
// ─────────────────────────────────────────────────────────────────────────────

class _LoadError extends StatelessWidget {
  final String message;
  const _LoadError({required this.message});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(AppIcons.bookOpen,
                  size: 56, color: AppColors.textDim),
              const SizedBox(height: 16),
              Text(
                message,
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMuted,
              ),
              const SizedBox(height: 20),
              GoldBtn(
                label: 'رجوع',
                onTap: () => Navigator.of(context).maybePop(),
              ),
            ],
          ),
        ),
      );
}


/// شريط الورد فوق القارئ: «ورد النهاردة — صفحة ٢ من ٤» + «خلّصت» + «إلغاء».
///
/// بيتعرض بس لما يكون فيه ورد مفتوح بقرار من المستخدم — القراءة العادية
/// مالهاش شريط ولا عدّاد.
class _WirdStrip extends StatelessWidget {
  final double top;
  final int done;
  final int target;
  final VoidCallback onFinish;
  final VoidCallback onCancel;

  const _WirdStrip({
    required this.top,
    required this.done,
    required this.target,
    required this.onFinish,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) => Positioned(
        top: top,
        left: 0,
        right: 0,
        child: SafeArea(
          bottom: false,
          child: Container(
            margin: const EdgeInsets.fromLTRB(10, 6, 10, 0),
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
            decoration: BoxDecoration(
              color: AppColors.bg,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.18),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.gold.withValues(alpha: 0.45)),
            ),
            child: Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Center(
                    child: AppIcon(AppIcons.bookOpen,
                        size: 14, stroke: 1.8, color: AppColors.gold),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    target > 0
                        ? 'ورد النهاردة — صفحة ${arabicNumber(done)} من ${arabicNumber(target)}'
                        : 'ورد النهاردة — ${arabicNumber(done)} صفحة',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption.copyWith(
                      fontSize: 11.5,
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: onFinish,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: Text('خلّصت',
                      style: TextStyle(color: AppColors.gold, fontSize: 12)),
                ),
                TextButton(
                  onPressed: onCancel,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  child: Text('إلغاء',
                      style: TextStyle(
                          color: AppColors.textMuted, fontSize: 12)),
                ),
              ],
            ),
          ),
        ),
      );
}


/// سطر في قائمة الآية.
class _MenuRow extends StatelessWidget {
  final AppIcons icon;
  final String label;
  final VoidCallback onTap;

  const _MenuRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.gold.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: AppColors.gold.withValues(alpha: 0.22)),
                ),
                child: Center(
                  child: AppIcon(icon,
                      size: 16, stroke: 1.8, color: AppColors.gold),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(label,
                    style: AppTextStyles.body
                        .copyWith(fontWeight: FontWeight.w600)),
              ),
              AppIcon(AppIcons.chevronLeft,
                  size: 14, color: AppColors.gold, mirrorInRtl: true),
            ],
          ),
        ),
      );
}


/// قائمة الآية: أربع اختيارات، كل واحدة بتقفل الشيت وترجّع مفتاح.
class AyahMenuSheet extends StatelessWidget {
  final String surahName;
  final int ayah;
  final int? rangeStartAyah;

  const AyahMenuSheet({
    super.key,
    required this.surahName,
    required this.ayah,
    this.rangeStartAyah,
  });

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text('$surahName · آية ${arabicNumber(ayah)}',
                        style: AppTextStyles.body
                            .copyWith(fontWeight: FontWeight.w700)),
                  ),
                  if (rangeStartAyah != null)
                    Text('من ${arabicNumber(rangeStartAyah!)}',
                        style: AppTextStyles.caption),
                ],
              ),
            ),
            _MenuRow(
              icon: AppIcons.play,
              label: 'شغّل الآية دي',
              onTap: () => Navigator.pop(context, 'one'),
            ),
            _MenuRow(
              icon: AppIcons.play,
              label: 'شغّل من هنا',
              onTap: () => Navigator.pop(context, 'from'),
            ),
            _MenuRow(
              icon: AppIcons.list,
              label: rangeStartAyah == null
                  ? 'حدد نهاية'
                  : 'اقرأ من ${arabicNumber(rangeStartAyah!)} لحد هنا',
              onTap: () => Navigator.pop(context, 'end'),
            ),
            _MenuRow(
              icon: AppIcons.bookOpen,
              label: 'التفسير',
              onTap: () => Navigator.pop(context, 'tafsir'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      );
}

/// شارة «بيتقرا دلوقتي» فوق الصفحة.
class PlayingPill extends StatelessWidget {
  final double top;
  final String label;
  final VoidCallback onStop;

  const PlayingPill({
    required this.top,
    required this.label,
    required this.onStop,
  });

  @override
  Widget build(BuildContext context) => Positioned(
        top: top,
        left: 0,
        right: 0,
        child: Center(
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 5, 4, 5),
            decoration: BoxDecoration(
              color: AppColors.bg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color: AppColors.gold.withValues(alpha: 0.45)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.16),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(AppIcons.play, size: 13, stroke: 2,
                    color: AppColors.gold),
                const SizedBox(width: 6),
                Text(label,
                    style: AppTextStyles.caption.copyWith(
                      fontSize: 11.5,
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    )),
                const SizedBox(width: 4),
                GestureDetector(
                  onTap: onStop,
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: AppIcon(AppIcons.x,
                        size: 13, stroke: 2, color: AppColors.textMuted),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
