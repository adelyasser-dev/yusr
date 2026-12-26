import '../../core/utils/hijri.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/date_utils.dart';
import '../../shared/models/models.dart';
import '../../shared/services/auto_backup_service.dart';
import '../../shared/services/notification_service.dart';
import 'package:flutter_timezone/flutter_timezone.dart';

import '../prayer/prayer_log.dart';
import 'wird_session.dart';
import '../prayer/prayer_methods.dart';
import '../prayer/prayer_service.dart';
import '../../shared/services/prayer_widget_service.dart';
import '../../shared/services/spiritual_assistant_service.dart';
import '../../shared/services/storage_service.dart';
import '../home_widget/home_widget_service.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../shared/services/day_boundary.dart';

/// الحالة المركزية للتطبيق.
///
/// كل الكتابات بتيجي من الذاكرة مرة واحدة (`saveAllLogs`) — مفيش
/// read-modify-write على التخزين، وده اللي كان بيخلي جلستين ورا بعض
/// واحدة منهم تضيع.
class AppState extends ChangeNotifier {
  /// تنبيهات أوقات الصلاة (اختيارية، ومحتاجة إذن الموقع).
  bool prayerEnabled = false;
  AppSettings           _settings = const AppSettings();
  Map<String, DailyLog> _logs     = {};
  List<ReadingSession>  _sessions = [];
  bool                  _loading  = true;

  // ── جلسة المصحف الرقمي ──────────────────────────────────────────────────────
  int       _currentPage  = 1;
  bool      _nightMode    = false;
  int       _sessionPages = 0;
  DateTime? _sessionStart;
  final Set<int> _countedPages = <int>{};

  // ── Getters ─────────────────────────────────────────────────────────────────

  List<Khatma> _khatmas = <Khatma>[];
  bool _justCompletedKhatma = false;

  /// خلصت ختمة واللي بعدها لسه ما بدأتش. بيتحفظ، عشان لو قفل التطبيق
  /// وفتحه تاني يلاقي نفس الدعوة مستنياه بدل ما يقف عند رقم.
  bool _awaitingNextKhatma = false;
  bool get awaitingNextKhatma => _awaitingNextKhatma;

  List<Khatma> get khatmas        => List<Khatma>.unmodifiable(_khatmas);
  bool         get justCompletedKhatma => _justCompletedKhatma;
  void clearKhatmaCompletion()    => _justCompletedKhatma = false;

  /// الختمة المفتوحة اللي هو شغّال فيها دلوقتي.
  Khatma? get activeKhatma {
    for (final k in _khatmas.reversed) {
      if (!k.isFinished) return k;
    }
    return null;
  }

  List<Khatma> get finishedKhatmas =>
      _khatmas.where((k) => k.isFinished).toList();

  /// صفحات الختمة المفتوحة دلوقتي. كارت الخطة بيتقاس بيها، مش بمجموع
  /// كل الصفحات اللي قعدها في التطبيق — وإلا الختمة الجديدة تبدأ على ١٠٠٪.
  int get currentKhatmaPages =>
      (activeKhatma?.pagesRead ?? 0).clamp(0, AppConstants.quranPages);

  /// عدد الختمات اللي خلصت فعلًا.
  int get khatmasCompleted => finishedKhatmas.length;

  /// نيّة الختمة المفتوحة.
  String? get khatmaIntention => activeKhatma?.intention;

  /// نيّة آخر ختمة خلصت — بتظهر في شاشة الإتمام بعد الختم.
  String? get lastFinishedIntention {
    final f = finishedKhatmas
      ..sort((a, b) => (a.finishedAt ?? a.startedAt)
          .compareTo(b.finishedAt ?? b.startedAt));
    return f.isEmpty ? null : f.last.intention;
  }

  /// آخر عدد صفحات سجّله يدويًا — بيملأ شيت الإضافة السريعة.
  int get lastManualPages {
    for (final s in _sessions.reversed) {
      if (s.mode == AppConstants.modeManual && s.pagesRead > 0) {
        return s.pagesRead;
      }
    }
    return 4;
  }

  /// آخر صلاة سجّل بعدها — نفس الفكرة.
  String get lastManualPrayer {
    for (final s in _sessions.reversed) {
      if (s.mode == AppConstants.modeManual && s.prayer.isNotEmpty) {
        return s.prayer;
      }
    }
    return 'isha';
  }

  /// بتحفظ نيّة الختمة المفتوحة (أو بتمسحها لو النص فاضي).
  Future<void> setKhatmaIntention(String? text) async {
    final idx = _khatmas.indexWhere((k) => !k.isFinished);
    if (idx < 0) return;
    final clean = (text ?? '').trim();
    _khatmas[idx] = _khatmas[idx].copyWith(
      intention:      clean.isEmpty ? null : clean,
      clearIntention: clean.isEmpty,
    );
    notifyListeners();
    await StorageService.saveKhatmas(_khatmas);
    await AutoBackups.write();
  }

  AppSettings           get settings     => _settings;
  Map<String, DailyLog> get logs         => _logs;
  List<ReadingSession>  get sessions     => _sessions;
  bool                  get loading      => _loading;
  int                   get currentPage  => _currentPage;
  bool                  get nightMode    => _nightMode;
  int                   get sessionPages => _sessionPages;

  bool get isSetupDone => _settings.effectivePlanStart != null;

  /// اسم الخطة زي ما بتظهر في الواجهة.
  String get planName => _settings.planName;

  /// عدد أيام الخطة.
  int get planDays => _settings.planDays < 1 ? 1 : _settings.planDays;

  /// تاريخ بداية الخطة.
  DateTime? get planStart => _settings.effectivePlanStart;

  /// مفتاح اليوم المنطقي — بيبدأ بالفجر، ومصدره الوحيد DayBoundary.
  String get todayKey => DayBoundary.todayKey();

  DailyLog get todayLog =>
      _logs[todayKey] ?? DailyLog.empty(todayKey, planStatus.currentDay);

  /// حالة الخطة الحالية — كل الحسابات بتقرأ من هنا، مش من رمضان.
  RamadanStatus get planStatus =>
      RamadanUtils.getStatus(_settings.effectivePlanStart,
          days: planDays, now: DayBoundary.todayDate());

  @Deprecated('استخدم planStatus')
  RamadanStatus get ramadanStatus => planStatus;

  int get targetPages => _settings.targetKhatm * AppConstants.quranPages;

  int get dailyTarget => (targetPages / planDays).ceil();

  int get allPages => _logs.values.fold(0, (s, l) => s + l.totalPages);

  int get khatmatDone => allPages ~/ AppConstants.quranPages;

  int get savedDays => _logs.values.where((l) => l.totalPages > 0).length;

  int get avgPages => savedDays > 0 ? (allPages / savedDays).round() : 0;

  double get monthlyPct =>
      targetPages > 0
          ? (currentKhatmaPages / targetPages * 100).clamp(0, 100)
          : 0;

  /// ورد النهاردة في الختمة المفتوحة بس. لو الختمة بدأت النهاردة، فصفحاتها
  /// هي اللي بتتحسب (مش صفحات ختمة خلصت الصبح). ولو بدأت قبل النهاردة،
  /// فكل اللي اتقرا النهاردة ليها. من غير القاعدة دي، ختمة جديدة بتقرا
  /// «أتممت ورد اليوم» وهي على صفر.
  int get todayKhatmaPages {
    final khatma = activeKhatma;
    if (khatma == null) return 0;
    final today = DateTime.now();
    final startOfToday = DateTime(today.year, today.month, today.day);
    final startOfKhatma = DateTime(
        khatma.startedAt.year, khatma.startedAt.month, khatma.startedAt.day);
    final logged = todayLog.totalPages;
    if (startOfKhatma.isBefore(startOfToday)) return logged;
    return logged < currentKhatmaPages ? logged : currentKhatmaPages;
  }

  double get dailyPct =>
      dailyTarget > 0
          ? (todayKhatmaPages / dailyTarget * 100).clamp(0, 100) : 0;

  /// المتبقي في الختمة المفتوحة — نفس رقم كارت الخطة، عشان التذكير
  /// مايقولش «أتممت» والختمة الجديدة لسه ما بدأتش.
  int get remainingPages =>
      (targetPages - currentKhatmaPages).clamp(0, targetPages);

  int get remainingDays =>
      (planDays - planStatus.currentDay).clamp(1, planDays);

  int get neededPerDay =>
      remainingPages > 0 ? (remainingPages / remainingDays).ceil() : 0;

  bool get isBehindTarget =>
      neededPerDay > dailyTarget * 1.2 && currentKhatmaPages > 0;

  bool get isAheadOfTarget =>
      currentKhatmaPages > 0 && neededPerDay < dailyTarget * 0.8;

  int get streak => StorageService.loadStreak();

  List<Map<String, dynamic>> get chartData {
    final first = _settings.effectivePlanStart;
    final info  = planStatus;
    if (first == null || info.currentDay == 0) return const [];

    final result = <Map<String, dynamic>>[];
    for (int i = 1; i <= info.currentDay.clamp(1, planDays); i++) {
      final key = RamadanUtils.dayKey(first, i);
      result.add({'day': i, 'pages': _logs[key]?.totalPages ?? 0});
    }
    return result.length > 14 ? result.sublist(result.length - 14) : result;
  }

  List<Bookmark> get bookmarks => StorageService.loadBookmarks();

  /// إحصائيات محسوبة من الذاكرة — من غير قراءة من التخزين في كل build.
  AnalyticsSummary get analytics {
    int totalPages = 0;
    int totalDurSecs = 0;
    int bestDayPages = 0;
    String bestDay = '';
    final byPrayer = <String, int>{};

    for (final log in _logs.values) {
      totalPages   += log.totalPages;
      totalDurSecs += log.totalDurationSecs;
      if (log.totalPages > bestDayPages) {
        bestDayPages = log.totalPages;
        bestDay      = log.dateKey;
      }
      log.pagesByPrayer.forEach((p, v) {
        byPrayer[p] = (byPrayer[p] ?? 0) + v;
      });
    }

    final days = savedDays;
    return AnalyticsSummary(
      totalPages:         totalPages,
      totalSessions:      _sessions.length,
      totalDurationSecs:  totalDurSecs,
      khatmatDone:        khatmasCompleted,
      savedDays:          days,
      avgPagesPerDay:     days > 0 ? totalPages / days : 0,
      avgPagesPerSession: _sessions.isNotEmpty
          ? totalPages / _sessions.length
          : 0,
      completionPct:      targetPages > 0
          ? (totalPages / targetPages * 100).clamp(0, 100)
          : 0,
      streakDays:         streak,
      bestDay:            bestDay,
      bestDayPages:       bestDayPages,
      pagesByPrayer:      byPrayer,
    );
  }

  // ── Init ────────────────────────────────────────────────────────────────────

  /// الودجت بيقدر يكتب في السجلات من غير ما التطبيق يتفتح، فلما التطبيق
  /// يرجع للشاشة بيعيد قراءتها من التخزين عشان ما يكتبش فوقها بحالة قديمة.
  Future<void> reloadLogs() async {
    final fresh = StorageService.loadAllLogs();
    if (fresh.length == _logs.length) {
      var same = true;
      for (final e in fresh.entries) {
        final old = _logs[e.key];
        if (old == null || old.totalPages != e.value.totalPages) {
          same = false;
          break;
        }
      }
      if (same) return;
    }
    _logs = fresh;
    notifyListeners();
  }

  /// مرة واحدة: الجلسات القديمة اللي اتسجلت بمجرد فتح المصحف بتتشال،
  /// وورد النهاردة بيرجع من الصفر — من غير تعويض. من هنا ورايح مفيش
  /// صفحة بتتسجل غير في ورد مفتوح بقرار المستخدم.
  Future<void> _cleanupAutoSessionsOnce() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (p.getBool('wird_cleanup_v1') == true) return;
      await p.remove('sessions');
      _sessions = [];
      // ورد النهاردة بيرجع صفر: الصفحات اللي اتعدّت بمجرد الفتح مش قراءة.
      final log = _logs[todayKey];
      if (log != null && log.totalPages > 0) {
        _logs[todayKey] = DailyLog(
          dateKey: todayKey,
          ramadanDay: log.ramadanDay,
          totalPages: 0,
          totalSessions: 0,
          totalDurationSecs: 0,
          pagesByPrayer: const {},
          habits: log.habits,
          mood: log.mood,
          completedChallenges: log.completedChallenges,
        );
        await StorageService.saveAllLogs(_logs);
      }
      await p.setBool('wird_cleanup_v1', true);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> init() async {
    // حدود اليوم محتاجة الموقع المخزّن قبل أي حساب لتاريخ النهاردة.
    await DayBoundary.loadLocation();
    await DayBoundary.publish();
    await loadHijriOffset();
    // الفوائت بتتحسب من غير ما حد يفتح شاشة: الصلاة اللي وقتها خلص ومحصلش
    // تسجيل بتتسجل في العدّاد مرة واحدة.
    await PrayerLog.accrue();
    await WirdStore.instance.load();
    await _cleanupAutoSessionsOnce();
    _settings    = StorageService.loadSettings();
    _logs        = StorageService.loadAllLogs();
    _sessions    = StorageService.loadSessions();
    _nightMode   = _settings.nightMode;
    _currentPage = StorageService.loadLastPage().clamp(1, AppConstants.quranPages);

    _awaitingNextKhatma = StorageService.loadAwaitingNextKhatma();

    _khatmas = StorageService.loadKhatmas();
    if (_khatmas.isEmpty) {
      // أول مرة بعد التحديث: بنفتح ختمة من أول يوم مسجّل، من غير ما نخترع تواريخ.
      final days = _logs.keys.toList()..sort();
      _khatmas = <Khatma>[
        Khatma(
          id: 'k0',
          startedAt: days.isNotEmpty
              ? (DateTime.tryParse(days.first) ?? DateTime.now())
              : DateTime.now(),
          pagesRead: allPages % AppConstants.quranPages,
        ),
      ];
      unawaited(StorageService.saveKhatmas(_khatmas));
    }

    _loading     = false;
    notifyListeners();

    // إصلاح ذاتي: لو فحص الإنجازات فاته حاجة في نسخة قديمة (أو اتقفل قبل
    // ما يحفظ)، بيتعمل هنا كل فتحة — أرخص من إن المستخدم يفضل شايف صفر.
    if (SpiritualAssistantService.isReady) {
      unawaited(SpiritualAssistantService.checkAndUnlockAchievements(
        totalPages:    allPages,
        currentStreak: streak,
        longestStreak: streak,
        khatmatDone:   khatmasCompleted,
      ).then((_) => notifyListeners()).catchError((_) {}));
    }

    // التذكير اليومي بيتراجع كل مرة التطبيق يفتح، عشان لو الوقت اتغيّر
    // (توقيت صيفي/شتوي) الإشعار ميفضلش على الساعة القديمة.
    if (_settings.notificationsEnabled) {
      unawaited(_syncNotifications(times: _settings.activeReminderTimes));
    }

    // تنبيهات الصلاة: بنعيد الجدولة كل فتحة للتطبيق، بنفس منطق التذكير اليومي.
    prayerEnabled = await PrayerService.isEnabled();
    if (prayerEnabled) {
      // ensureReady مش reschedule: بيتأكد من إذن الإشعارات الأول. الإذن
      // ممكن يتسحب من النظام بعد تحديث أندرويد، والتنبيهات بتتشال وساكتة.
      unawaited(PrayerService.ensureReady(wirdText: prayerWirdText));
    }
  }

  /// صوت الأذان المختار، وصوت باقي التنبيهات — بيتقرا من الخدمة عشان
  /// يفضل مصدر واحد للحقيقة.
  String get adhanSoundKey => NotificationService.adhanKey;
  String get notifSoundKey => NotificationService.notifKey;

  /// تغيير صوت الأذان. القناة القديمة بتتمسح، وتنبيهات الصلاة بتتعاد جدولتها
  /// على القناة الجديدة — وإلا هتفضل معلّقة على صوت مش موجود.
  Future<void> setAdhanSound(String key) async {
    await NotificationService.setAdhanSound(key);
    notifyListeners();
    if (prayerEnabled) {
      await PrayerService.reschedule(wirdText: prayerWirdText);
    }
  }

  /// صوت أذان الفجر لوحده ('same' = زي باقي الصلوات).
  String get adhanFajrKey => NotificationService.adhanFajrKey;
  String get adhanFajrLabel => NotificationService.fajrAdhan.label;

  /// اختيار صوت من مكتبة الموقع (منزّل) لباقي الصلوات.
  Future<void> setAdhanLibraryVoice(
      {required String id, required String label, required String path}) async {
    await NotificationService.setAdhanVoice(id: id, label: label, path: path);
    notifyListeners();
    if (prayerEnabled) {
      await PrayerService.reschedule(wirdText: prayerWirdText);
    }
  }

  Future<void> setAdhanFajrLibraryVoice(
      {required String id, required String label, required String path}) async {
    await NotificationService.setAdhanFajrVoice(
        id: id, label: label, path: path);
    notifyListeners();
    if (prayerEnabled) {
      await PrayerService.reschedule(wirdText: prayerWirdText);
    }
  }

  /// حذف صوت منزّل: لو هو المختار، بنرجع للمدمج.
  Future<void> removeAdhanVoice(String id) async {
    final normal = NotificationService.adhanVoice?['id'] == id;
    final fajr = NotificationService.adhanFajrVoice?['id'] == id;
    if (normal) await NotificationService.clearAdhanVoice();
    if (fajr) await NotificationService.clearAdhanFajrVoice();
    notifyListeners();
    if (prayerEnabled && (normal || fajr)) {
      await PrayerService.reschedule(wirdText: prayerWirdText);
    }
  }

  Future<void> setAdhanFajrSound(String key) async {
    await NotificationService.setAdhanFajrSound(key);
    notifyListeners();
    if (prayerEnabled) {
      await PrayerService.reschedule(wirdText: prayerWirdText);
    }
  }

  /// تغيير صوت التنبيهات اللي مش أذان، وإعادة جدولة التذكيرات عليه.
  Future<void> setNotifSound(String key) async {
    await NotificationService.setNotifSound(key);
    notifyListeners();
    if (_settings.notificationsEnabled) {
      await _syncNotifications(times: _settings.activeReminderTimes);
    }
  }

  // ── مواعيد التذكير ─────────────────────────────────────────────────────────

  /// قايمة المواعيد زي ما المستخدم شايفها، ومعاها المهاجرة من الوقت القديم.
  List<ReminderTime> get reminderTimes => _settings.effectiveReminderTimes;

  /// بيحفظ القايمة وبيعيد جدولة كل حاجة عليها. بيرجّع تحذير للمستخدم لو
  /// الإشعارات مقفولة، أو رسالة تشرح ليه الموعد ماتضافش.
  Future<String?> _saveReminderTimes(List<ReminderTime> times) async {
    final sorted = [...times]
      ..sort((a, b) => a.minutesOfDay.compareTo(b.minutesOfDay));
    final first = sorted.isEmpty ? null : sorted.first;
    return updateSettings(_settings.copyWith(
      reminderTimes: sorted,
      // الحقل القديم بيفضل متزامن مع أول موعد، عشان النسخ الاحتياطية
      // والنسخ الأقدم تفهم حاجة معقولة.
      notifHour: first?.hour,
      notifMinute: first?.minute,
      notificationsEnabled: sorted.isEmpty ? false : true,
    ));
  }

  Future<String?> addReminderTime(int hour, int minute) async {
    final times = reminderTimes;
    if (times.any((t) => t.hour == hour && t.minute == minute)) {
      return 'الوقت ده متضاف قبل كده';
    }
    return _saveReminderTimes(
        [...times, ReminderTime(hour: hour, minute: minute)]);
  }

  Future<String?> removeReminderTimeAt(int index) async {
    final times = reminderTimes;
    if (index < 0 || index >= times.length) return 'الموعد ده مش موجود';
    final next = [...times]..removeAt(index);
    return _saveReminderTimes(next);
  }

  Future<String?> setReminderTimeEnabled(int index, bool enabled) async {
    final times = reminderTimes;
    if (index < 0 || index >= times.length) return 'الموعد ده مش موجود';
    final next = [...times];
    next[index] = next[index].copyWith(enabled: enabled);
    return _saveReminderTimes(next);
  }

  Future<String?> changeReminderTime(int index, int hour, int minute) async {
    final times = reminderTimes;
    if (index < 0 || index >= times.length) return 'الموعد ده مش موجود';
    if (times.asMap().entries.any((e) =>
        e.key != index && e.value.hour == hour && e.value.minute == minute)) {
      return 'الوقت ده متضاف قبل كده';
    }
    final next = [...times];
    next[index] = next[index].copyWith(hour: hour, minute: minute);
    return _saveReminderTimes(next);
  }

  /// نص الورد اللي بيروح جوه تنبيه الصلاة.
  ///
  /// تلات حالات، وكل واحدة ليها كلامها: ختمة خلصت (مايتطلبش ورد وهو مش فاضل
  /// حاجة)، وورد باقي، ومفيش خطة أصلاً. والأرقام بتاخد جمعها الصح: صفحة
  /// واحدة، صفحتين، صفحات، وبعد العشرة صفحة.
  String get prayerWirdText {
    if (remainingPages == 0) return 'خلصت ختمتك — تقبّل الله منك';
    if (dailyTarget <= 0) return 'افتح يَسِر واقرأ وردك النهاردة';
    final today = pagesCount(dailyTarget);
    final left = 'فاضل ${pagesCount(remainingPages)}';
    return 'وردك النهاردة $today — $left في $planName';
  }

  /// تشغيل/إيقاف تنبيهات الصلاة. بيرجّع رسالة للمستخدم لو الإذن اترفض.
  Future<({bool ok, String message})> setPrayerEnabled(bool value) async {
    if (!value) {
      await PrayerService.disable();
      prayerEnabled = false;
      notifyListeners();
      return (ok: true, message: '');
    }
    final result = await PrayerService.enable(wirdText: prayerWirdText);
    if (result.ok) {
      prayerEnabled = true;
      notifyListeners();
    }
    return result;
  }

  /// بيظبط الطريقة الفعّالة اللي كل الحساب بيمشي بيها (المواقيت، الودجت،
  /// حدود اليوم، التذكيرات). التلقائي بيتحسب من منطقة الجهاز الزمنية.
  static Future<void> configurePrayerMethod(AppSettings s) async {
    String? zone;
    if (s.prayerMethodAuto) {
      try {
        zone = (await FlutterTimezone.getLocalTimezone()).identifier;
      } catch (_) {
        zone = null;
      }
    }
    PrayerMethods.setActive(
      PrayerMethods.resolve(
        auto: s.prayerMethodAuto,
        chosen: s.prayerMethod,
        timezone: zone,
      ),
      knownCountry: !s.prayerMethodAuto ||
          PrayerMethods.countryForTimezone(zone) != null,
    );
  }

  /// بيتنده كل ما التطبيق يرجع للشاشة: لو المنطقة الزمنية اتغيّرت (سفر، أو
  /// تغيير يدوي) والتلقائي شغّال، بنغيّر الطريقة ونعيد جدولة التنبيهات مرة
  /// واحدة، بدل ما تفضل المواقيت على طريقة البلد القديم لحد ما التطبيق يتقفل.
  Future<void> refreshPrayerMethodIfNeeded() async {
    if (!_settings.prayerMethodAuto) return;
    final before = PrayerMethods.active;
    await configurePrayerMethod(_settings);
    if (PrayerMethods.active == before) return;
    if (prayerEnabled) {
      await PrayerService.reschedule(wirdText: prayerWirdText);
    }
    await PrayerWidgetService.sync(this);
    notifyListeners();
  }

  /// موقع لشاشة القبلة: بيحفظ الإحداثيات، ولو تنبيهات الصلاة شغالة بيعيد
  /// جدولتها على الموقع الجديد. مابيشغّلش التنبيهات لو كانت مقفولة.
  Future<({bool ok, String message})> ensurePrayerLocation() async {
    final r = await PrayerService.ensureLocation();
    if (r.ok && prayerEnabled) {
      await PrayerService.reschedule(wirdText: prayerWirdText);
    }
    await PrayerWidgetService.sync(this);
    return r;
  }

  /// تغيير إعدادات مواقيت الصلاة (الطريقة/التعديلات/صيغة الوقت).
  ///
  /// بتحفظ الإعداد وتعيد جدولة تنبيهات الصلاة والودجت، لأن اللي المستخدم
  /// شايفه في الشاشة لازم يكون هو نفسه اللي في التنبيه، مش وقت قديم.
  Future<void> setPrayerPreferences({
    String? method,
    Map<String, int>? adjustments,
    String? timeFormat,
    bool? auto,
  }) async {
    final next = _settings.copyWith(
      prayerMethod: method,
      prayerAdjustments: adjustments,
      timeFormat: timeFormat,
      // اختيار طريقة بنفسه = إلغاء التلقائي.
      prayerMethodAuto: auto ?? (method == null ? null : false),
    );
    await updateSettings(next);
    if (prayerEnabled) {
      await PrayerService.reschedule(wirdText: prayerWirdText);
    }
    await PrayerWidgetService.sync(this);
    notifyListeners();
  }

  Future<bool> _syncNotifications({
    required List<ReminderTime> times,
  }) async {
    if (times.isEmpty) {
      // مفيش مواعيد شغالة: بنمسح المبرمج بدل ما يفضل تنبيه على موعد اتقفل.
      await NotificationService.cancelPlanReminders();
      return true;
    }
    final granted = await NotificationService.requestPermissions();
    if (!granted) return false;
    // إشعار الخطة بيقول فاضل كام صفحة والنهاردة محتاج كام — بيتحسب من
    // الخطة نفسها (بدايتها ومدتها)، مش من رمضان.
    await NotificationService.schedulePlanReminders(
      times: [for (final t in times) (hour: t.hour, minute: t.minute)],
      remainingPages: remainingPages,
      dailyTarget: dailyTarget,
      remainingDays: remainingDays,
      planName: planName,
      todayPages: todayKhatmaPages,
    );
    return true;
  }

  // ── تسجيل جلسة ──────────────────────────────────────────────────────────────

  /// يرجع رسالة خطأ، أو null لو تم الحفظ.
  Future<String?> logManualSession({
    required int    pages,
    required String prayer,
    required int    durationSecs,
    int?            fromPage,
    int?            toPage,
  }) async {
    if (pages <= 0) return 'عدد الصفحات يجب أن يكون أكبر من صفر';
    if (pages > AppConstants.quranPages) {
      return arStr('عدد الصفحات أكبر من صفحات المصحف (${AppConstants.quranPages})');
    }

    final rs = planStatus;
    final session = ReadingSession(
      id:           const Uuid().v4(),
      dateKey:      todayKey,
      ramadanDay:   rs.currentDay,
      pagesRead:    pages,
      prayer:       prayer,
      mode:         AppConstants.modeManual,
      durationSecs: durationSecs,
      createdAt:    DateTime.now(),
      fromPage:     fromPage,
      toPage:       toPage,
    );

    final existing = _logs[todayKey] ?? DailyLog.empty(todayKey, rs.currentDay);
    _logs[todayKey] = existing.addSession(session);
    _sessions.add(session);

    final openIdx = _khatmas.indexWhere((k) => !k.isFinished);
    if (openIdx >= 0) {
      _khatmas[openIdx] =
          _khatmas[openIdx].copyWith(pagesRead: _khatmas[openIdx].pagesRead + pages);
    }
    if (_awaitingNextKhatma) {
      // سجّل قراءة يعني بدأ فعلًا. مش بنشيل العلم وخلاص: لازم الخطة تبدأ
      // من النهاردة بنفس الاقتراح، وإلا بداية الخطة تفضل من الشهر اللي فات
      // و«يوم كام من كام» يطلع غلط.
      await startNextKhatma();
    }

    notifyListeners();
    await _persist();

    // وقفة القراءة بتتحدّث لآخر صفحة وصلها، عشان "كمّل من هنا" تبقى صح.
    if (toPage != null && toPage >= 1) setCurrentPage(toPage);

    // احتفال بإتمام ختمة: الختمة المفتوحة لما توصل ٦٠٤ صفحة بتاعة نفسها.
    // (كان بيعدّ كل الصفحات في التطبيق، فالختمة التانية كانت مش هتخلص غير
    // عند ١٢٠٨ صفحة.)
    final openNow = _khatmas.indexWhere((k) => !k.isFinished);
    if (openNow >= 0 &&
        _khatmas[openNow].pagesRead >= AppConstants.quranPages) {
      await _completeKhatma();
      // الرقم اللي في التنبيه هو نفسه اللي في الكارت: اقتراح محسوب من سرعته.
      final suggestion = nextPlanSuggestion;
      await NotificationService.sendCompletionCelebration(
        planLabel: suggestion?.planLabel ??
            '${pagesCount(targetPages)} في ${daysCount(planDays)}',
        derived: suggestion?.derived ?? false,
        clamped: suggestion?.clamped ?? false,
        note: suggestion?.note,
      );
      // علامة «قلناله» مربوطة بالختمة نفسها، فإعادة الفتح أو إعادة التسجيل
      // مش هتكرر التنبيه.
      await _markCompletionNotified();
    }
    if (isBehindTarget) {
      final behind = (neededPerDay - dailyTarget).clamp(1, AppConstants.quranPages);
      await NotificationService.sendBehindTargetAlert(behind);
    }

    return null;
  }

  /// آخر ختمة اتقال لها «خلصت». عشان التنبيه مايتكررش لو نفس اللحظة
  /// اتحسبت تاني (إعادة فتح، استرجاع نسخة، أو تسجيل صفحات ورا بعضها).
  Future<void> _markCompletionNotified() async {
    try {
      final done = finishedKhatmas.isEmpty ? null : finishedKhatmas.last;
      if (done == null) return;
      final p = await SharedPreferences.getInstance();
      await p.setString(_prefCompletionNotified,
          '${done.id}|${done.finishedAt?.toIso8601String() ?? ''}');
    } catch (_) {}
  }

  /// اتقالت الختمة دي خلاص؟
  Future<bool> completionAlreadyNotified() async {
    try {
      final done = finishedKhatmas.isEmpty ? null : finishedKhatmas.last;
      if (done == null) return false;
      final p = await SharedPreferences.getInstance();
      final last = p.getString(_prefCompletionNotified);
      return last == '${done.id}|${done.finishedAt?.toIso8601String() ?? ''}';
    } catch (_) {
      return false;
    }
  }

  static const String _prefCompletionNotified = 'khatma_completion_notified';

  /// بتقفل الختمة المفتوحة بتاريخ النهاردة وتفتح واحدة جديدة.
  Future<void> _completeKhatma() async {
    final now = DateTime.now();
    final idx = _khatmas.indexWhere((k) => !k.isFinished);
    if (idx >= 0) {
      _khatmas[idx] = _khatmas[idx].copyWith(
        finishedAt: now,
        pagesRead:  AppConstants.quranPages,
      );
    } else {
      _khatmas.add(Khatma(
        id:         'k${_khatmas.length}',
        startedAt:  now,
        finishedAt: now,
        pagesRead:  AppConstants.quranPages,
      ));
    }
    _khatmas.add(Khatma(id: 'k${_khatmas.length}', startedAt: now));
    _justCompletedKhatma = true;
    _awaitingNextKhatma = true;
    await StorageService.saveKhatmas(_khatmas);
    await StorageService.saveAwaitingNextKhatma(true);
    notifyListeners();
  }

  /// اقتراح الختمة الجاية، محسوب من سرعة المستخدم الحقيقية.
  ///
  /// الفكرة: بعد ما ختمة تخلص، الخطة الجاية بتتقاس على اللي عمله فعلًا:
  /// الصفحات اللي قراها ÷ الأيام اللي خدتها الختمة. يعني اللي ختم في ٢٤ يوم
  /// بيتقترح عليه ٢٤ يوم، مش ٣٠ زي ما كانت الخطة مكتوبة.
  ///
  /// وده لكل مستخدم، مش رقم ثابت: نفس الحساب بيشتغل لأي حد، وأي عدد صفحات.
  NextPlanSuggestion? get nextPlanSuggestion {
    if (!_awaitingNextKhatma) return null;
    final pages = targetPages;
    final fallbackDays = planDays.clamp(1, 365);

    NextPlanSuggestion fallback(String note) => NextPlanSuggestion(
          pages: pages,
          days: fallbackDays,
          tookDays: null,
          pace: null,
          derived: false,
          note: note,
        );

    final finished = finishedKhatmas.isEmpty ? null : finishedKhatmas.last;
    if (finished == null) {
      return fallback('مفيش ختمة خلصت قبل كده — ماشيين على خطتك');
    }

    final startKey = DayBoundary.keyOfDate(finished.startedAt);
    final endKey = DayBoundary.keyOfDate(finished.finishedAt ?? DateTime.now());
    final spanDays = _daysBetweenKeys(startKey, endKey);
    final readingDays = _readingDaysBetween(startKey, endKey);

    // حارس ١: بيانات قليلة جدًا (ختمة خلصت في يوم أو يومين، أو قراءة في يوم
    // أو يومين بس) — مفيش سرعة تتقاس، فبنرجع للخطة اللي هو اختارها ونقولها.
    if (spanDays < 2 || readingDays < 3) {
      return fallback(readingDays < 3
          ? 'سرعتك لسه مش واضحة (قرأت في ${daysCount(readingDays)} بس) — ماشيين على خطتك'
          : 'الختمة خلصت بسرعة جدًا — مفيش سرعة تتقاس، ماشيين على خطتك');
    }

    // حارس ٢: قراية متجمّعة في فترات قصيرة جوه مدة طويلة مش بتوصف عادة.
    // لو أكتر من ٨٠٪ من الصفحات اتعملت في نص المدة أو أقل، الاعتماد على
    // المدة كلها بيطلّع رقم مش حقيقي.
    if (readingDays * 3 < spanDays) {
      return fallback(
          'قراءتك متجمّعة في ${daysCount(readingDays)} من ${daysCount(spanDays)} — ماشيين على خطتك');
    }

    // السرعة بتتقاس، وبتتقرب لصفحة كاملة، والمدة بتتحسب من الرقم اللي
    // هيتكتب على الشاشة — مش من الكسر. عشان اللي يقسم الرقمين اللي شايفهم
    // يطلعله نفس عدد الأيام، مش رقم تالت.
    final pace = finished.pagesRead / spanDays;      // صفحة في اليوم
    final paceShown = pace.round().clamp(1, 2000);    // الرقم اللي بيظهر
    var days = (pages / paceShown).ceil();            // نفس الصفحات على السرعة دي
    String? note;
    var clamped = false;
    // حارس ٣: الخطة تفضل خطة — مش أقل من أسبوع ولا أطول من ٩٠ يوم.
    if (days < kMinPlanDays) {
      clamped = true;
      days = kMinPlanDays;
      note = 'ختمتك كانت سريعة — أقل مدة خطة ${daysCount(kMinPlanDays)}';
    } else if (days > kMaxPlanDays) {
      clamped = true;
      days = kMaxPlanDays;
      note = 'أطول من ${daysCount(kMaxPlanDays)} مش خطة — خدنا ${daysCount(kMaxPlanDays)}';
    }
    return NextPlanSuggestion(
      pages: pages,
      days: days,
      tookDays: spanDays,
      pace: paceShown.toDouble(),
      measuredPace: pace,
      derived: true,
      clamped: clamped,
      note: note,
    );
  }

  /// فرق الأيام بين مفتاحين بالتقويم (مش بمدة ٢٤ ساعة، عشان تغيير الساعة).
  int _daysBetweenKeys(String a, String b) {
    final da = DateTime.tryParse(a);
    final db = DateTime.tryParse(b);
    if (da == null || db == null) return 0;
    var n = 0;
    var cur = DateTime(da.year, da.month, da.day);
    final end = DateTime(db.year, db.month, db.day);
    while (cur.isBefore(end) && n < 4000) {
      cur = DateTime(cur.year, cur.month, cur.day + 1);
      n++;
    }
    return n + 1; // شامل اليومين
  }

  int _readingDaysBetween(String a, String b) {
    final da = DateTime.tryParse(a);
    final db = DateTime.tryParse(b);
    if (da == null || db == null) return 0;
    var n = 0;
    var cur = DateTime(da.year, da.month, da.day);
    final end = DateTime(db.year, db.month, db.day);
    while (!cur.isAfter(end) && n < 4000) {
      final k = DayBoundary.keyOfDate(cur);
      if ((_logs[k]?.totalPages ?? 0) > 0) n++;
      cur = DateTime(cur.year, cur.month, cur.day + 1);
    }
    return n;
  }

  /// يبدأ الختمة اللي بعدها بنفس الخطة (نفس عدد الصفحات ونفس المدة) من
  /// النهاردة، وبيعيد جدولة التذكيرات على أرقام الخطة الجديدة.
  Future<String?> startNextKhatma() async {
    if (!_awaitingNextKhatma) return null;
    // الخطة الجاية = الاقتراح المحسوب من سرعته، مش طول الخطة القديمة.
    final suggestedDays = nextPlanSuggestion?.days ?? planDays;
    final now = DateTime.now();

    final openIdx = _khatmas.indexWhere((k) => !k.isFinished);
    if (openIdx >= 0) {
      // نفس السجل، بس بيبدأ من النهاردة بدل ما يفضل معلّق من يوم الختم.
      _khatmas[openIdx] = Khatma(
        id: _khatmas[openIdx].id,
        startedAt: now,
        pagesRead: _khatmas[openIdx].pagesRead,
      );
    } else {
      _khatmas.add(Khatma(id: 'k${_khatmas.length}', startedAt: now));
    }

    _awaitingNextKhatma = false;
    await StorageService.saveKhatmas(_khatmas);
    await StorageService.saveAwaitingNextKhatma(false);

    // نفس الخطة، بداية جديدة. updateSettings بيعيد جدولة التذكيرات، فالتنبيه
    // بيرجع يقول «فاضل ٦٠٤ صفحة» بدل «أتممت».
    final warning = await updateSettings(
        _settings.copyWith(planStart: now, planDays: suggestedDays));
    notifyListeners();
    return warning;
  }

  Future<void> _persist() async {
    // الودجت بيقرا يوم النهاردة من التخزين، فلازم يتحدّث مع كل تسجيل.
    await DayBoundary.publish();
    await StorageService.saveAllLogs(_logs);
    await StorageService.saveSessions(_sessions);
    await StorageService.saveKhatmas(_khatmas);
    // نسخة تلقائية على الجهاز (بحد أدنى ٥ دقايق بين النسختين).
    unawaited(AutoBackups.write());
    await StorageService.updateStreak(_logs);
    await HomeWidgetService.update();
    // تذكير الورد بيتحسب من اللي اتقرا النهاردة، فلازم يتجدّد مع كل تسجيل؛
    // من غير كده الرقم اللي في الإشعار بيفضل زي ما اتحسب أول ما اتفتح التطبيق.
    if (_settings.notificationsEnabled &&
        _settings.activeReminderTimes.isNotEmpty) {
      unawaited(_syncNotifications(times: _settings.activeReminderTimes));
    }
    await SpiritualAssistantService.checkAndUnlockAchievements(
      totalPages:    allPages,
      currentStreak: streak,
      longestStreak: streak,
      khatmatDone:   khatmasCompleted,
    );
  }

  // ── العادات والمزاج ─────────────────────────────────────────────────────────

  Future<void> toggleHabit(String habitId) async {
    final log = todayLog;
    final newHabits = Map<String, bool>.from(log.habits);
    newHabits[habitId] = !(newHabits[habitId] ?? false);
    _logs[todayKey] = log.copyWith(habits: newHabits);
    notifyListeners();
    await StorageService.saveAllLogs(_logs);
  }

  Future<void> updateMood(String mood) async {
    final log = todayLog;
    // نفس المزاج يتلغى لو اتداس تاني
    final next = log.mood == mood ? null : mood;
    _logs[todayKey] = log.copyWith(mood: next, clearMood: next == null);
    notifyListeners();
    await StorageService.saveAllLogs(_logs);
  }

  // ── التحديات ────────────────────────────────────────────────────────────────

  Future<void> toggleChallenge(String challengeId) async {
    final log = todayLog;
    final list = List<String>.from(log.completedChallenges);
    if (list.contains(challengeId)) {
      list.remove(challengeId);
    } else {
      list.add(challengeId);
    }
    _logs[todayKey] = log.copyWith(completedChallenges: list);
    notifyListeners();
    await StorageService.saveAllLogs(_logs);
  }

  // ── المصحف الرقمي ───────────────────────────────────────────────────────────

  void startDigitalSession() {
    _sessionPages = 0;
    _sessionStart = null;
    _countedPages.clear();
    notifyListeners();
  }

  /// بتتحسب مرة واحدة للصفحة، بعد ما تفضل على الشاشة مدة الثبات.
  void countDigitalPage(int page) {
    if (_countedPages.add(page)) {
      _sessionPages++;
      _sessionStart ??= DateTime.now();
      notifyListeners();
    }
  }

  void setCurrentPage(int page) {
    final p = page.clamp(1, AppConstants.quranPages);
    if (p == _currentPage) return;
    _currentPage = p;
    StorageService.saveLastPage(p);
    notifyListeners();
  }

  /// حفظ الجلسة الحالية. لو مفيش صفحات محسوبة، مفيش حاجة تتحفظ.
  Future<void> endDigitalSession({required String prayer}) async {
    if (_sessionPages == 0) return;

    final durationSecs = _sessionStart == null
        ? 0
        : DateTime.now().difference(_sessionStart!).inSeconds;

    final pages = _sessionPages;
    _sessionPages = 0;
    _sessionStart = null;
    _countedPages.clear();

    await logManualSession(
      pages:        pages,
      prayer:       prayer,
      durationSecs: durationSecs,
    );
    notifyListeners();
  }

  // ── وضع الليل ───────────────────────────────────────────────────────────────

  Future<void> toggleNightMode() async {
    _nightMode = !_nightMode;
    _settings  = _settings.copyWith(nightMode: _nightMode);
    notifyListeners();
    await StorageService.saveSettings(_settings);
  }

  // ── العلامات ────────────────────────────────────────────────────────────────

  Future<void> addBookmark(int pageNum, String note) async {
    await StorageService.addBookmark(Bookmark(
      id:         const Uuid().v4(),
      pageNumber: pageNum,
      note:       note,
      createdAt:  DateTime.now(),
    ));
    notifyListeners();
  }

  Future<void> removeBookmark(String id) async {
    await StorageService.removeBookmark(id);
    notifyListeners();
  }

  // ── الإعدادات ───────────────────────────────────────────────────────────────

  /// بيرجّع رسالة تحذير للمستخدم لو الإشعارات ماشتغلتش، أو null لو تمام.
  Future<String?> updateSettings(AppSettings s) async {
    _settings  = s;
    await configurePrayerMethod(s);
    _nightMode = s.nightMode;
    notifyListeners();
    await StorageService.saveSettings(s);

    String? warning;
    final active = s.activeReminderTimes;
    if (s.notificationsEnabled && active.isNotEmpty) {
      final ok = await _syncNotifications(times: active);
      if (!ok) {
        // السكوت هنا كان بيخلي المشكلة تبان كأنها من التليفون.
        warning = 'الإشعارات مقفولة للتطبيق — افتحها من إعدادات التليفون: '
            'التطبيقات ← يَسِر ← الإشعارات، وبعدها جرّب تاني.';
      }
    } else {
      // مش cancelAll: قناة الصلاة ليها جدولتها، ومينفعش مفتاح التذكير اليومي
      // يمسحها. بنلغي تذكيرات الورد بس.
      await NotificationService.cancelPlanReminders();
    }
    await HomeWidgetService.update();
    return warning;
  }

  // ── إعادة الضبط ─────────────────────────────────────────────────────────────

  Future<void> resetAll() async {
    _logs         = {};
    _sessions     = [];
    _sessionPages = 0;
    _sessionStart = null;
    _countedPages.clear();
    _currentPage  = 1;
    notifyListeners();
    await StorageService.clearReadingData();
    await HomeWidgetService.update();
  }
}
