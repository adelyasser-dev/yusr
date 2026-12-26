import 'dart:async';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:uuid/uuid.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../reading/digital/mushaf_screen.dart'
    show MushafPageText, MushafWordStyle, MushafPaper;
import '../hifz/hifz_today.dart';
import 'tasmee_hifz_line.dart';
import '../reading/digital/quran_repository.dart';
import 'recorder.dart';
import 'tasmee_engine_files.dart';
import 'tasmee_live_service.dart';
import 'tasmee_live_words.dart' show TasmeeWordState, TasmeeWordMark;
import 'tasmee_haptics.dart';
import 'tasmee_session_logic.dart';
import 'tasmee_store.dart';

/// التسميع: تسجيل التلاوة على الجهاز، وتعلّم الغلط بإيدك على الكلمة.
///
/// القرار المتعمد: إحنا **مش** بنحكم على التلاوة. التطبيقات اللي بتقول
/// «غلط» وهو صح بتغضّب الناس (أكبر شكوى في الفئة)، فالنسخة دي بتسجّل وتسمّع،
/// والمستخدم هو اللي بيعلّم الكلمة اللي غلط فيها. مفيش موديل، مفيش نت،
/// ومفيش رفع لأي حاجة.
class TasmeeScreen extends StatefulWidget {
  const TasmeeScreen({super.key, this.initialPage});

  final int? initialPage;

  @override
  State<TasmeeScreen> createState() => _TasmeeScreenState();
}

class _TasmeeScreenState extends State<TasmeeScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this);
  final AudioPlayer _player = AudioPlayer();
  final Uuid _uuid = const Uuid();

  int _page = 1;
  bool _loaded = false;
  bool _micOk = false;
  bool _recording = false;
  bool _playing = false;
  int _recordSeconds = 0;
  Timer? _timer;
  bool _busy = false;


  /// التسميع الحقيقي: المحرك بيسمع وبيحكم، والتحديد اليدوي فضل شغال جنبه.
  bool _liveSupported = false;
  bool _listening = false;
  bool _preparing = false;
  String? _liveError;
  int? _liveAyah;
  final Map<String, List<TasmeeWordState>> _liveWords =
      <String, List<TasmeeWordState>>{};
  final Set<String> _ignoredWords = <String>{};
  StreamSubscription<TasmeeLiveEvent>? _liveSub;

  /// وضع «حفظ»: الصفحة زي المصحف بس الكلمات مستورة وبتتكشف وهي بتتقرا.
  bool _hifz = false;

  /// المحرك بيسمّع آية واحدة في المرة: لما تخلص صح بننتقل للي بعدها،
  /// ولو فيها غلط بنقف عندها — مفيش تقدّم تلقائي بعد خطأ.
  int _liveAyahIdx = 0;
  bool _advancing = false;

  /// اتهزّ للآية الناقصة خلاص؟ (عشان مايفضلش يهزّ مع كل تحديث).
  bool _missingBuzzed = false;

  /// ورد الحفظ بتاع النهاردة (من نفس إعدادات «خطة الحفظ»).
  HifzToday? _hifzToday;
  final Set<String> _loggedWrong = <String>{};
  List<TasmeeMark> _marks = const <TasmeeMark>[];
  List<TasmeeSitting> _sittings = const <TasmeeSitting>[];

  @override
  void initState() {
    super.initState();
    _page = (widget.initialPage ?? 1).clamp(1, QuranRepository.pageCount);
    _boot();
  }

  Future<void> _boot() async {
    await QuranRepository.instance.ensureLoaded();
    final marks = await TasmeeStore.marks();
    final sittings = await TasmeeStore.sittings();
    final mic = await TasmeeRecorder.hasPermission();
    final liveOk = await TasmeeLiveService.supported();
    final today = await HifzToday.load();
    if (!mounted) return;
    setState(() {
      _liveSupported = liveOk;
      _hifzToday = today;
      _marks = marks;
      _sittings = sittings;
      _micOk = mic;
      _loaded = true;
    });
  }

  @override
  void dispose() {
    _liveSub?.cancel();
    TasmeeLiveService.stop();
    _timer?.cancel();
    _player.dispose();
    _tabs.dispose();
    super.dispose();
  }

  QuranPage get _current => QuranRepository.instance.page(_page);

  Future<void> _toggleRecording() async {
    if (_busy) return;
    setState(() => _busy = true);
    if (_recording) {
      _timer?.cancel();
      final out = await TasmeeRecorder.stop();
      if (!mounted) return;
      setState(() {
        _recording = false;
        _recordSeconds = 0;
        _busy = false;
      });
      if (out == null) {
        _snack('التسجيل كان قصير جدًا واتمسح. جرّب تاني.');
        return;
      }
      final sitting = TasmeeSitting(
        id: _uuid.v4(),
        page: _page,
        surah: _current.firstSurah,
        at: DateTime.now(),
        seconds: out.seconds,
        path: out.path,
      );
      final all = <TasmeeSitting>[..._sittings, sitting];
      await TasmeeStore.saveSittings(all);
      if (!mounted) return;
      setState(() => _sittings = all);
      _snack('اتسجّل ${arNum(out.seconds)} ثانية. التسجيل محفوظ على جهازك.');
      return;
    }

    if (!_micOk) {
      final granted = await TasmeeRecorder.requestPermission();
      if (!mounted) return;
      setState(() {
        _micOk = granted;
        _busy = false;
      });
      if (!granted) {
        _snack('من غير إذن الميكروفون مش هقدر أسجّل. العلامات والتقارير شغالة عادي.');
      }
      return;
    }

    final ok = await TasmeeRecorder.start(_uuid.v4());
    if (!mounted) return;
    setState(() {
      _recording = ok;
      _recordSeconds = 0;
      _busy = false;
    });
    if (!ok) {
      _snack('مش قادر أبدأ التسجيل. جرّب تاني.');
      return;
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _recordSeconds++);
    });
  }

  Future<void> _togglePlay(String path) async {
    if (_playing) {
      await _player.pause();
      if (mounted) setState(() => _playing = false);
      return;
    }
    try {
      await _player.setFilePath(path);
      if (!mounted) return;
      setState(() => _playing = true);
      await _player.play();
      if (mounted) setState(() => _playing = false);
    } catch (_) {
      if (!mounted) return;
      setState(() => _playing = false);
      _snack('التسجيل مش موجود على الجهاز — ممكن يكون اتمسح.');
    }
  }

  Future<void> _deleteSitting(TasmeeSitting s) async {
    await TasmeeRecorder.delete(s.path);
    final all = _sittings.where((x) => x.id != s.id).toList();
    await TasmeeStore.saveSittings(all);
    if (!mounted) return;
    setState(() => _sittings = all);
  }

  Future<void> _toggleMark(QuranVerse verse, int wordIndex, String word) async {
    final existing = _marks.where((m) =>
        m.surah == verse.surah &&
        m.ayah == verse.ayah &&
        m.wordIndex == wordIndex);
    if (existing.isNotEmpty) {
      final all = _marks
          .where((m) => !(m.surah == verse.surah &&
              m.ayah == verse.ayah &&
              m.wordIndex == wordIndex))
          .toList();
      await TasmeeStore.saveMarks(all);
      if (!mounted) return;
      setState(() => _marks = all);
      return;
    }
    final note = await _askNote(word);
    final mark = TasmeeMark(
      id: _uuid.v4(),
      surah: verse.surah,
      ayah: verse.ayah,
      wordIndex: wordIndex,
      word: word,
      page: _page,
      note: note,
      at: DateTime.now(),
    );
    final all = <TasmeeMark>[..._marks, mark];
    await TasmeeStore.saveMarks(all);
    if (!mounted) return;
    setState(() => _marks = all);
  }

  Future<String?> _askNote(String word) async {
    final ctrl = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('ملاحظة على «$word»'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'اختياري: إيه اللي بيحصلك في الكلمة دي؟',
          ),
        ),
        actions: <Widget>[
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: const Text('تم')),
        ],
      ),
    );
    ctrl.dispose();
    return (note == null || note.isEmpty) ? null : note;
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.bg,
        appBar: AppBar(
          backgroundColor: AppColors.bg,
          title: Text('التسميع', style: AppTextStyles.headline3),
          bottom: TabBar(
            controller: _tabs,
            indicatorColor: AppColors.gold,
            labelColor: AppColors.gold,
            unselectedLabelColor: AppColors.textMuted,
            tabs: const <Widget>[
              Tab(text: 'الصفحة'),
              Tab(text: 'دفتر الأخطاء'),
              Tab(text: 'التقرير'),
            ],
          ),
        ),
        body: !_loaded
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                controller: _tabs,
                children: <Widget>[
                  _pageTab(),
                  _ledgerTab(),
                  _reportTab(),
                ],
              ),
      ),
    );
  }

  // ── الصفحة ────────────────────────────────────────────────────────────────
  Widget _pageTab() {
    final page = _current;
    final pageMarks = TasmeeLogic.marksForPage(_marks, _page);
    final lastSitting = _sittings.where((s) => s.page == _page).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: <Widget>[
        Row(children: <Widget>[
          IconButton(
            onPressed: _page > 1 ? () => setState(() => _page--) : null,
            icon: const Icon(Icons.chevron_right),
            color: AppColors.gold,
          ),
          Expanded(
            child: Text(
              'صفحة ${arNum(_page)} · ${QuranRepository.surahName(page.firstSurah)}',
              textAlign: TextAlign.center,
              style: AppTextStyles.body,
            ),
          ),
          IconButton(
            onPressed: _page < QuranRepository.pageCount
                ? () => setState(() => _page++)
                : null,
            icon: const Icon(Icons.chevron_left),
            color: AppColors.gold,
          ),
        ]),
        const SizedBox(height: 8),
        _modeToggle(),
        const SizedBox(height: 10),
        _sessionCard(),
        const SizedBox(height: 12),
        TasmeeHifzLine(today: _hifzToday, page: _page),
        _mushafPage(),
        const SizedBox(height: 12),
        if (!_micOk)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              'التسجيل محتاج إذن الميكروفون. من غير الإذن ده، العلامات ودفتر '
              'الأخطاء والتقارير شغالين عادي — التسجيل بس اللي مش هيشتغل.',
              style: AppTextStyles.caption,
            ),
          ),
        if (lastSitting.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          Text('تسجيلات الصفحة', style: AppTextStyles.body),
          const SizedBox(height: 6),
          for (final s in lastSitting.reversed)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(children: <Widget>[
                IconButton(
                  onPressed: () => _togglePlay(s.path),
                  icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                  color: AppColors.gold,
                ),
                Expanded(
                  child: Text(
                    '${_dayLabel(s.at)} · ${arNum(s.seconds)} ث',
                    style: AppTextStyles.caption,
                  ),
                ),
                IconButton(
                  onPressed: () => _deleteSitting(s),
                  icon: const Icon(Icons.delete_outline),
                  color: AppColors.textMuted,
                ),
              ]),
            ),
        ],
        const SizedBox(height: 12),
        Text(
          pageMarks.isEmpty
              ? 'اضغط على أي كلمة علّمتها غلط وهيظهر هنا وفي دفتر الأخطاء.'
              : 'علّمت ${arNum(pageMarks.length)} كلمة في الصفحة دي.',
          style: AppTextStyles.caption,
        ),
      ],
    );
  }

  // ── صفحة المصحف (قراءة / حفظ) ────────────────────────────────────────────

  /// ستايل الكلمة في وضع الحفظ: مستورة، أو ظاهرة بلونها بعد ما تتقال.
  TextStyle? _hifzWordStyle(String verseKey, int wordIndex) {
    final words = _liveWords[verseKey];
    final mark = (words != null && wordIndex < words.length)
        ? words[wordIndex].mark
        : TasmeeWordMark.pending;
    final ignored = _ignoredWords.contains('$verseKey:$wordIndex');
    if (ignored) return TextStyle(color: AppColors.textMuted);
    switch (mark) {
      case TasmeeWordMark.correct:
        // نفس حبر الورقة: الكلمة اللي اتقالت صح بتظهر زي المصحف بالظبط.
        return TextStyle(
            color: AppColors.isDark ? MushafPaper.inkNight : MushafPaper.ink);
      case TasmeeWordMark.harakat:
        return TextStyle(color: AppColors.warning);
      case TasmeeWordMark.wrong:
        return TextStyle(color: AppColors.danger);
      case TasmeeWordMark.current:
        return TextStyle(
          color: Colors.transparent,
          decoration: TextDecoration.underline,
          decorationColor: AppColors.gold,
          decorationThickness: 2.5,
        );
      case TasmeeWordMark.pending:
        return TextStyle(
          color: Colors.transparent,
          decoration: TextDecoration.underline,
          decorationColor: AppColors.textMuted.withValues(alpha: 0.45),
          decorationThickness: 2,
        );
    }
  }

  /// ستايل الكلمة في وضع القراءة: الكلمات اللي علّمتها بإيدك بتتظلل دهبي.
  TextStyle? _readWordStyle(String verseKey, int wordIndex) {
    final marked = _marks.any((m) =>
        '${m.surah}:${m.ayah}' == verseKey && m.wordIndex == wordIndex);
    return marked
        ? TextStyle(backgroundColor: AppColors.gold.withValues(alpha: 0.22))
        : null;
  }

  /// ضغطة على كلمة في وضع القراءة: تعلّمها أو تشيل العلامة (زي الأول بالظبط).
  void _tapReadWord(String verseKey, int wordIndex) {
    final parts = verseKey.split(':');
    if (parts.length != 2) return;
    final sura = int.tryParse(parts[0]);
    final ayah = int.tryParse(parts[1]);
    if (sura == null || ayah == null) return;
    final verse = _current.verses
        .where((v) => v.surah == sura && v.ayah == ayah)
        .toList();
    if (verse.isEmpty) return;
    final words = verse.first.text
        .split(' ')
        .where((w) => w.trim().isNotEmpty)
        .toList();
    if (wordIndex >= words.length) return;
    _toggleMark(verse.first, wordIndex, words[wordIndex]);
  }

  Widget _mushafPage() {
    final page = _current;
    final live = _liveWords.isNotEmpty;
    final MushafWordStyle? style = _hifz
        ? _hifzWordStyle
        : (live || _marks.isNotEmpty ? _readWordStyle : null);
    final night = AppColors.isDark;
    return Container(
      height: 430,
      decoration: BoxDecoration(
        color: night ? MushafPaper.paperNight : MushafPaper.paper,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      padding: const EdgeInsets.all(6),
      child: MushafPageText(
        page: page,
        ink: night ? MushafPaper.inkNight : MushafPaper.ink,
        wordStyle: style,
        onTapWord: _hifz ? null : _tapReadWord,
      ),
    );
  }

  // ── التسميع الحقيقي ────────────────────────────────────────────────────────

  /// المقطع اللي المحرك هيسمعه: آيات الصفحة من نفس السورة، بكلماتها.
  List<QuranVerse> _liveVerses() {
    final verses = _current.verses;
    if (verses.isEmpty) return const <QuranVerse>[];
    final sura = verses.first.surah;
    return verses.where((v) => v.surah == sura).toList();
  }

  Future<void> _toggleLive() async {
    if (_preparing) return;
    if (_listening) {
      await TasmeeLiveService.stop();
      if (!mounted) return;
      setState(() => _listening = false);
      return;
    }
    if (!_micOk) {
      final granted = await TasmeeRecorder.requestPermission();
      if (!mounted) return;
      setState(() => _micOk = granted);
      if (!granted) return;
    }
    setState(() {
      _preparing = true;
      _liveError = null;
    });

    // الموديل وجدول الكلمات: مرة واحدة على الجهاز، بعد كده مفيش نت.
    final files = await TasmeeEngineFiles.ensure();
    if (!mounted) return;
    if (!files.ok) {
      setState(() {
        _preparing = false;
        _liveError = files.error ?? 'الملفات مش جاهزة';
      });
      return;
    }

    final verses = _liveVerses();
    if (verses.isEmpty) {
      setState(() {
        _preparing = false;
        _liveError = 'الصفحة دي مش فيها آيات تتسمّع.';
      });
      return;
    }

    _liveSub?.cancel();
    _liveSub = TasmeeLiveService.events.listen(_onLiveEvent);
    _loggedWrong.clear();
    _liveWords.clear();
    _liveAyahIdx = 0;
    final ok = await _startAyah(0, files.modelPath!, files.spansPath);
    if (!mounted) return;
    setState(() {
      _preparing = false;
      _listening = ok;
      _liveError = ok ? null : 'المحرك ماقدرش يبدأ. جرّب تاني.';
    });
  }

  /// بيشغّل المحرك على آية واحدة بس — عشان مايفوتش للي بعدها لو فيه غلط.
  Future<bool> _startAyah(int idx, String modelPath, String? spansPath) async {
    final verses = _liveVerses();
    if (idx < 0 || idx >= verses.length) return false;
    final v = verses[idx];
    final words =
        v.text.split(' ').where((w) => w.trim().isNotEmpty).toList();
    await TasmeeLiveService.stop();
    final ok = await TasmeeLiveService.start(
      sura: v.surah,
      first: v.ayah,
      ayahs: <List<String>>[words],
      modelPath: modelPath,
      spansPath: spansPath,
    );
    if (ok && mounted) {
      _missingBuzzed = false;
      setState(() {
        _liveAyahIdx = idx;
        _liveAyah = v.ayah;
      });
    }
    return ok;
  }

  /// خطأ المحرك بيتسجل في دفتر الأخطاء بنفس شكل العلامة اليدوية.
  Future<void> _logWrong(QuranVerse verse, int wordIndex, String word,
      {String note = 'المحرك'}) async {
    final key = '${verse.key}:$wordIndex';
    if (_loggedWrong.contains(key)) return;
    if (_marks.any((m) =>
        m.surah == verse.surah &&
        m.ayah == verse.ayah &&
        m.wordIndex == wordIndex)) {
      _loggedWrong.add(key);
      return;
    }
    _loggedWrong.add(key);
    final mark = TasmeeMark(
      id: '${DateTime.now().microsecondsSinceEpoch}',
      surah: verse.surah,
      ayah: verse.ayah,
      wordIndex: wordIndex,
      word: word,
      page: _page,
      note: note,
      at: DateTime.now(),
    );
    final all = <TasmeeMark>[..._marks, mark];
    await TasmeeStore.saveMarks(all);
    if (!mounted) return;
    setState(() => _marks = all);
  }

  /// آية خلصت صح: ننتقل للي بعدها (ده التقدّم الوحيد المسموح).
  Future<void> _advanceAyah() async {
    final verses = _liveVerses();
    final next = _liveAyahIdx + 1;
    if (next >= verses.length) {
      await TasmeeLiveService.stop();
      if (!mounted) return;
      setState(() => _listening = false);
      return;
    }
    final files = await TasmeeEngineFiles.ensure();
    if (!files.ok || !mounted) return;
    await _startAyah(next, files.modelPath!, files.spansPath);
  }

  void _onLiveEvent(TasmeeLiveEvent e) {
    if (!mounted) return;
    if (e is TasmeeLiveProgress) {
      final verses = _liveVerses();
      final idx = _liveAyahIdx;
      if (idx >= verses.length) return;
      final verse = verses[idx];
      final words = e.ayahs.isNotEmpty ? e.ayahs.first : const <TasmeeWordState>[];
      setState(() {
        _liveWords
          ..clear()
          ..[verse.key] = words;
        _liveAyah = verse.ayah;
      });

      // القرار كله في tasmeeStep عشان يتّست لوحده.
      final complete = e.ayahComplete.isNotEmpty && e.ayahComplete.first;
      final step = tasmeeStep(
        verseKey: verse.key,
        words: words,
        logged: _loggedWrong,
        ayahComplete: complete,
        advancing: _advancing,
        missingBuzzed: _missingBuzzed,
      );
      for (final i in step.newWrong) {
        _logWrong(verse, i, words[i].word, note: 'المحرك');
      }
      for (final i in step.newHarakat) {
        _logWrong(verse, i, words[i].word, note: 'المحرك — حركة');
      }
      if (step.hapticMs > 0) {
        if (step.hapticMs >= TasmeeHaptics.missingMs) _missingBuzzed = true;
        TasmeeHaptics.buzz(step.hapticMs);
      }
      // الكلمة اللي بقت صح: بنفكّ قفلها عشان لو غلطت فيها تاني تهزّ تاني.
      for (var i = 0; i < words.length; i++) {
        if (words[i].mark == TasmeeWordMark.correct) {
          _loggedWrong.remove('${verse.key}:$i');
        }
      }
      if (step.advance) {
        _advancing = true;
        _advanceAyah().whenComplete(() => _advancing = false);
      }
    } else if (e is TasmeeLiveListening) {
      setState(() => _listening = true);
    } else if (e is TasmeeLiveComplete) {
      setState(() => _listening = false);
    } else if (e is TasmeeLiveError) {
      setState(() {
        _listening = false;
        _liveError = e.message.isEmpty ? 'المحرك وقف.' : e.message;
      });
    }
  }

  /// التبديل بين «قراءة» (الصفحة ظاهرة والتحديد اليدوي شغال) و«حفظ»
  /// (الصفحة مستورة والكلمات بتتكشف وهي بتتقرا).
  Widget _modeToggle() {
    Widget seg(String label, bool on, VoidCallback tap) => Expanded(
          child: GestureDetector(
            onTap: tap,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: on ? AppColors.gold.withValues(alpha: 0.18) : null,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: on ? AppColors.gold : AppColors.border),
              ),
              child: Text(label,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.caption.copyWith(
                      color: on ? AppColors.gold : AppColors.textMuted,
                      fontWeight: on ? FontWeight.w600 : FontWeight.w400)),
            ),
          ),
        );
    return Row(children: <Widget>[
      seg('قراءة', !_hifz, () => setState(() => _hifz = false)),
      const SizedBox(width: 8),
      seg('حفظ', _hifz, () => setState(() => _hifz = true)),
    ]);
  }

  /// كارت واحد: التسجيل القديم (لأندرويد أقل من ٧ وللحفظ على الجهاز) جنب
  /// التسميع الحقيقي — بدل كارتين منفصلين كان آدل علّم إنهم مكررين.
  Widget _sessionCard() {
    final status = _preparing
        ? 'بجهّز المحرك… أول مرة بينزّل الموديل مرة واحدة وبعدها أوفلاين.'
        : _liveError != null
            ? _liveError!
            : _listening
                ? 'واقف على آية ${arNum(_liveAyah ?? 1)} — اقرأها لآخرها. '
                    'لو غلطت هقف مكاني وأعلّم الكلمة.'
                : _hifz
                    ? 'وضع الحفظ: اضغط «سمّعني» واقرأ من ذاكرتك — الكلمة تظهر '
                        'لما تقولها، والغلط يبقى أحمر لحد ما تصلّحه.'
                    : 'المحرك بيسمعك ويعلّم كل كلمة: صح، حركة غلط، أو كلمة غلط.';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(children: <Widget>[
            if (_liveSupported)
              GestureDetector(
                onTap: _preparing ? null : _toggleLive,
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _listening ? AppColors.danger : AppColors.gold,
                  ),
                  child: Icon(
                    _preparing
                        ? Icons.hourglass_top
                        : _listening
                            ? Icons.stop
                            : Icons.hearing,
                    color: Colors.black87,
                  ),
                ),
              ),
            if (_liveSupported) const SizedBox(width: 12),
            Expanded(
              child: Text(
                _listening
                    ? 'وقف التسميع'
                    : (_liveSupported ? 'سمّعني' : 'التسميع الآلي مش مدعوم هنا'),
                style: AppTextStyles.body,
              ),
            ),
            // التسجيل القديم: بيحفظ تلاوتك على جهازك، وشغال من أندرويد ٥.
            GestureDetector(
              onTap: _toggleRecording,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _recording ? AppColors.danger : AppColors.surface2,
                  border: Border.all(color: AppColors.border),
                ),
                child: Icon(
                  _recording ? Icons.stop : Icons.mic,
                  size: 20,
                  color: _recording ? Colors.black87 : AppColors.gold,
                ),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          Text(
            _recording ? 'بسجّل… ${arNum(_recordSeconds)} ث' : status,
            style: AppTextStyles.caption.copyWith(
                color: _liveError != null ? AppColors.danger : AppColors.textMuted),
          ),
        ],
      ),
    );
  }

  // ── دفتر الأخطاء ──────────────────────────────────────────────────────────
  Widget _ledgerTab() {
    final queue = TasmeeLogic.reviewQueue(_marks, limit: 60);
    if (queue.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'لسه مفيش كلمات متعلّمة. أول ما تعلّم كلمة في صفحة، هتظهر هنا '
            'ومعاها عدد المرات — واللي بيتكرر بييجي الأول.',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMuted,
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      itemCount: queue.length,
      itemBuilder: (ctx, i) {
        final e = queue[i];
        return ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(e.word,
              style: AppTextStyles.quran(size: 20, color: AppColors.textPrimary)),
          subtitle: Text(
            '${QuranRepository.surahName(e.surah)} ${arNum(e.ayah)} · '
            'صفحة ${arNum(e.page)} · اتعلّمت ${arNum(e.count)} مرة'
            '${e.lastNote == null ? '' : ' · ${e.lastNote}'}',
            style: AppTextStyles.caption,
          ),
          trailing: TextButton(
            onPressed: () {
              setState(() => _page = e.page);
              _tabs.animateTo(0);
            },
            child: Text('افتح', style: TextStyle(color: AppColors.gold)),
          ),
        );
      },
    );
  }

  // ── التقرير ───────────────────────────────────────────────────────────────
  Widget _reportTab() {
    final surahs = <int>{
      ..._sittings.map((s) => s.surah ?? 0),
      ..._marks.map((m) => m.surah),
    }.where((s) => s > 0).toList()
      ..sort();
    if (surahs.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'التقرير بيبان بعد أول جلسة تسميع أو أول كلمة تعلّمها.',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMuted,
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: <Widget>[
        for (final s in surahs) _surahCard(s),
      ],
    );
  }

  Widget _surahCard(int surah) {
    final r = TasmeeLogic.reportForSurah(surah,
        sittings: _sittings, marks: _marks);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(QuranRepository.surahName(surah), style: AppTextStyles.body),
          const SizedBox(height: 4),
          Text(
            '${arNum(r.sittings)} جلسة · '
            '${r.lastAt == null ? '—' : _dayLabel(r.lastAt!)} · '
            '${arNum(r.marks)} كلمة متعلّمة',
            style: AppTextStyles.caption,
          ),
          if (r.words.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                for (final w in r.words.take(12))
                  Chip(
                    label: Text('${w.word} ×${arNum(w.count)}',
                        style: AppTextStyles.caption),
                    backgroundColor: AppColors.surface,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _dayLabel(DateTime d) =>
      '${d.day}/${d.month} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}
