import '../../core/utils/arabic_numbers.dart';
import '../../features/prayer/prayer_clock.dart';

// ════════════════════════════════════════════════════════════
//  MODELS — يَسِر
// ════════════════════════════════════════════════════════════

// ── Reminder time ────────────────────────────────────────────
/// موعد تذكير واحد: الساعة والدقيقة، ومفتاح تشغيل لوحده.
///
/// قبل كده كان في وقت واحد بس للتذكير كله. دلوقتي المستخدم بيضيف كذا موعد
/// في اليوم، وكل واحد بيتقفل لوحده من غير ما يمسح الباقي.
class ReminderTime {
  final int  hour;
  final int  minute;
  final bool enabled;

  const ReminderTime({
    required this.hour,
    required this.minute,
    this.enabled = true,
  });

  /// الوقت بصيغة المستخدم. الافتراضي ١٢ ساعة زي باقي التطبيق.
  String label({bool use24 = false}) =>
      formatPrayerClockHm(hour, minute, use24: use24);

  int get minutesOfDay => hour * 60 + minute;

  ReminderTime copyWith({int? hour, int? minute, bool? enabled}) => ReminderTime(
        hour:    hour    ?? this.hour,
        minute:  minute  ?? this.minute,
        enabled: enabled ?? this.enabled,
      );

  Map<String, dynamic> toJson() =>
      {'hour': hour, 'minute': minute, 'enabled': enabled};

  factory ReminderTime.fromJson(Map<String, dynamic> j) => ReminderTime(
        hour:    (j['hour'] as num?)?.toInt()    ?? 5,
        minute:  (j['minute'] as num?)?.toInt()  ?? 30,
        enabled: j['enabled'] as bool?           ?? true,
      );
}

// ── App Settings ─────────────────────────────────────────────
class AppSettings {
  /// تاريخ بداية الخطة (أي يوم يختاره المستخدم).
  final DateTime? planStart;

  /// عدد أيام الخطة: 30، 60، 90 أو أي رقم يختاره.
  final int       planDays;

  /// اسم الخطة زي ما بيظهر في الواجهة ("رمضان"، "شهر"، ...).
  final String    planName;

  /// الحقل القديم — بيتقري للمهاجرة بس، ومش بيتكتب من جديد.
  final DateTime? firstRamadanDay;
  final int       targetKhatm;
  final bool      nightMode;
  final bool      notificationsEnabled;
  final int       notifHour;
  final int       notifMinute;

  /// مواعيد التذكير. null معناها إن المستخدم ما استخدمش النسخة الجديدة
  /// لسه، فبنهاجر من الوقت الواحد القديم؛ [] معناها إنه مسح كل المواعيد.
  final List<ReminderTime>? reminderTimes;
  final String    readingMode; // 'manual' | 'digital'

  /// وضع الألوان: 'system' (يتبع إعداد التليفون) | 'light' | 'dark'.
  final String    themeMode;

  /// تكبير/تصغير خط المصحف: معامل بيتضرب في الحجم المناسب للصفحة.
  /// المدى 0.9 – 1.4 (6 درجات)، والافتراضي 1.0.
  final double    mushafScale;

  /// تكبير/تصغير خط الأذكار: معامل بيتضرب في حجم خط النظام.
  /// 1.0 معناها «زي ما التليفون مضبوط» — بنكبر أو بنصغّر من فوقها.
  final double    adhkarScale;

  /// تكبير/تصغير خط نص الحديث (رياض الصالحين والأربعين النووية).
  /// منفصل عن الأذكار: اللي بيكبّر حديثه مش لازم يتغيّر له الأذكار.
  final double    hadithScale;

  /// طبعة التفسير اللي المستخدم بيفضّلها: 'moyassar' أو 'mokhtasar'.
  /// الافتراضي الميسر، والاختيار بيتحفظ عشان مايتسألش كل مرة.
  final String    tafsirEdition;

  /// طريقة حساب مواقيت الصلاة (مفتاح من PrayerMethods). الافتراضي الهيئة
  /// المصرية، وده نفس الحساب اللي التطبيق كان بيعمله من الأول.
  final String    prayerMethod;

  /// تعديل الدقايق اليدوي لكل صلاة: مفتاح الصلاة → دقايق (سالبة بتخصم).
  /// فاضية معناها مفيش تعديل.
  final Map<String, int> prayerAdjustments;

  /// صيغة عرض الوقت: '12' (افتراضي، بص/م) أو '24'.
  final String    timeFormat;

  /// اختيار طريقة الحساب تلقائيًا حسب دولة الجهاز. أول ما المستخدم يختار
  /// طريقة بنفسه بنقفلها ونحترم اختياره.
  final bool      prayerMethodAuto;

  const AppSettings({
    this.planStart,
    this.planDays           = 30,
    this.planName           = 'الخطة',
    this.firstRamadanDay,
    this.targetKhatm          = 1,
    this.nightMode            = false,
    this.notificationsEnabled = true,
    this.notifHour            = 5,
    this.notifMinute          = 30,
    this.reminderTimes,
    this.readingMode          = 'manual',
    this.mushafScale          = 1.0,
    this.adhkarScale          = 1.0,
    this.hadithScale          = 1.0,
    this.tafsirEdition        = 'moyassar',
    this.themeMode            = 'system',
    this.prayerMethod         = 'egyptian',
    this.prayerAdjustments    = const {},
    this.timeFormat           = '12',
    this.prayerMethodAuto     = true,
  });

  /// أول يوم فعلي للخطة، مع الرجوع للحقل القديم لو المستخدم لسه ما هاجرش.
  DateTime? get effectivePlanStart => planStart ?? firstRamadanDay;

  /// المواعيد اللي بتظهر للمستخدم. لو عمره ما فتح النسخة الجديدة، بنحوّل
  /// الوقت الواحد القديم لموعد واحد بنفس حالته.
  List<ReminderTime> get effectiveReminderTimes => reminderTimes ??
      [ReminderTime(hour: notifHour, minute: notifMinute, enabled: notificationsEnabled)];

  /// المواعيد اللي هتتجدول فعلًا: المفتاح العام شغّال والموعد نفسه شغّال.
  List<ReminderTime> get activeReminderTimes =>
      notificationsEnabled
          ? [for (final t in effectiveReminderTimes) if (t.enabled) t]
          : const [];

  AppSettings copyWith({
    DateTime? planStart,
    int?      planDays,
    String?   planName,
    DateTime? firstRamadanDay,
    int?      targetKhatm,
    bool?     nightMode,
    bool?     notificationsEnabled,
    int?      notifHour,
    int?      notifMinute,
    List<ReminderTime>? reminderTimes,
    String?   readingMode,
    double?   mushafScale,
    double?   adhkarScale,
    double?   hadithScale,
    String?   tafsirEdition,
    String?   themeMode,
    String?   prayerMethod,
    Map<String, int>? prayerAdjustments,
    String?   timeFormat,
    bool?     prayerMethodAuto,
    bool      clearFirstDay = false,
  }) => AppSettings(
    planStart:             planStart             ?? this.planStart,
    planDays:              planDays              ?? this.planDays,
    planName:              planName              ?? this.planName,
    firstRamadanDay:       clearFirstDay ? null : (firstRamadanDay ?? this.firstRamadanDay),
    targetKhatm:           targetKhatm           ?? this.targetKhatm,
    nightMode:             nightMode             ?? this.nightMode,
    notificationsEnabled:  notificationsEnabled  ?? this.notificationsEnabled,
    notifHour:             notifHour             ?? this.notifHour,
    notifMinute:           notifMinute           ?? this.notifMinute,
    reminderTimes:         reminderTimes         ?? this.reminderTimes,
    readingMode:           readingMode           ?? this.readingMode,
    mushafScale:           mushafScale           ?? this.mushafScale,
    adhkarScale:           adhkarScale           ?? this.adhkarScale,
    hadithScale:           hadithScale           ?? this.hadithScale,
    tafsirEdition:         tafsirEdition         ?? this.tafsirEdition,
    themeMode:             themeMode             ?? this.themeMode,
    prayerMethod:          prayerMethod          ?? this.prayerMethod,
    prayerAdjustments:     prayerAdjustments     ?? this.prayerAdjustments,
    timeFormat:            timeFormat            ?? this.timeFormat,
    prayerMethodAuto:      prayerMethodAuto      ?? this.prayerMethodAuto,
  );

  Map<String, dynamic> toJson() => {
    'planStart':            planStart?.toIso8601String(),
    'planDays':             planDays,
    'planName':             planName,
    'targetKhatm':          targetKhatm,
    'nightMode':            nightMode,
    'notificationsEnabled': notificationsEnabled,
    'notifHour':            notifHour,
    'notifMinute':          notifMinute,
    if (reminderTimes != null)
      'reminderTimes': [for (final t in reminderTimes!) t.toJson()],
    'readingMode':          readingMode,
    'mushafScale':          mushafScale,
    'adhkarScale':          adhkarScale,
    'hadithScale':          hadithScale,
    'tafsirEdition':        tafsirEdition,
    'themeMode':            themeMode,
    'prayerMethod':         prayerMethod,
    'prayerAdjustments':    prayerAdjustments,
    'timeFormat':           timeFormat,
    'prayerMethodAuto':     prayerMethodAuto,
  };

  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
    // المهاجرة: أي مستخدم قديم عنده أول يوم رمضان بقى بداية خطته.
    planStart:            j['planStart'] != null
        ? DateTime.tryParse(j['planStart'])
        : (j['firstRamadanDay'] != null
            ? DateTime.tryParse(j['firstRamadanDay'])
            : null),
    planDays:             j['planDays']              ?? 30,
    planName:             j['planName']              ?? 'الخطة',
    targetKhatm:          j['targetKhatm']          ?? 1,
    nightMode:            j['nightMode']            ?? false,
    notificationsEnabled: j['notificationsEnabled'] ?? true,
    notifHour:            j['notifHour']            ?? 5,
    notifMinute:          j['notifMinute']          ?? 30,
    reminderTimes:        (j['reminderTimes'] as List?)?.map((e) =>
                              ReminderTime.fromJson(
                                  Map<String, dynamic>.from(e as Map)))
                          .toList(),
    readingMode:          j['readingMode']           ?? 'manual',
    mushafScale:          (j['mushafScale'] as num?)?.toDouble() ?? 1.0,
    adhkarScale:          (j['adhkarScale'] as num?)?.toDouble() ?? 1.0,
    hadithScale:          (j['hadithScale'] as num?)?.toDouble() ?? 1.0,
    tafsirEdition:        (j['tafsirEdition'] as String?) ?? 'moyassar',
    themeMode:            j['themeMode']           ?? 'system',
    prayerMethod:         (j['prayerMethod'] as String?) ?? 'egyptian',
    prayerAdjustments:    (j['prayerAdjustments'] as Map?)?.map((k, v) =>
                              MapEntry(k.toString(), (v as num).toInt())) ??
                          const {},
    timeFormat:           (j['timeFormat'] as String?) ?? '12',
    // مهاجرة: أي حد عنده إعدادات محفوظة من 1.10.18/1.10.19 اختار طريقة بنفسه
    // (أو فضل على الافتراضي) مابنغيّرش طريقته. اللي مالوش إعدادات أصلًا
    // (تركيب جديد) بيبدأ على التلقائي.
    prayerMethodAuto:     (j['prayerMethodAuto'] as bool?) ??
                              !j.containsKey('prayerMethod'),
  );
}

// ── Reading Session ───────────────────────────────────────────
class ReadingSession {
  final String   id;
  final String   dateKey;       // yyyy-MM-dd
  final int      ramadanDay;
  final int      pagesRead;
  final String   prayer;        // which prayer slot
  final String   mode;          // manual | digital
  final int      durationSecs;
  final DateTime createdAt;
  /// أول وآخر صفحة في الجلسة (اختياري: الجلسات القديمة مش عندها).
  final int?     fromPage;
  final int?     toPage;

  const ReadingSession({
    required this.id,
    required this.dateKey,
    required this.ramadanDay,
    required this.pagesRead,
    required this.prayer,
    required this.mode,
    required this.durationSecs,
    required this.createdAt,
    this.fromPage,
    this.toPage,
  });

  Map<String, dynamic> toJson() => {
    'id':           id,
    'dateKey':      dateKey,
    'ramadanDay':   ramadanDay,
    'pagesRead':    pagesRead,
    'prayer':       prayer,
    'mode':         mode,
    'durationSecs': durationSecs,
    'createdAt':    createdAt.toIso8601String(),
    if (fromPage != null) 'fromPage': fromPage,
    if (toPage   != null) 'toPage':   toPage,
  };

  factory ReadingSession.fromJson(Map<String, dynamic> j) => ReadingSession(
    id:           j['id']           ?? '',
    dateKey:      j['dateKey']      ?? '',
    ramadanDay:   j['ramadanDay']   ?? 0,
    pagesRead:    j['pagesRead']    ?? 0,
    prayer:       j['prayer']       ?? '',
    mode:         j['mode']         ?? 'manual',
    durationSecs: j['durationSecs'] ?? 0,
    createdAt:    DateTime.tryParse(j['createdAt'] ?? '') ?? DateTime.now(),
    fromPage:     (j['fromPage'] as num?)?.toInt(),
    toPage:       (j['toPage']   as num?)?.toInt(),
  );
}

// ── Daily Log ─────────────────────────────────────────────────
class DailyLog {
  final String          dateKey;
  final int             ramadanDay;
  final int             totalPages;
  final int             totalSessions;
  final int             totalDurationSecs;
  final Map<String,int> pagesByPrayer; // prayer -> pages
  final Map<String,bool> habits;       // habitId -> completed
  final String?         mood;          // daily mood
  final List<String>    completedChallenges;

  const DailyLog({
    required this.dateKey,
    required this.ramadanDay,
    required this.totalPages,
    required this.totalSessions,
    required this.totalDurationSecs,
    required this.pagesByPrayer,
    this.habits = const {},
    this.mood,
    this.completedChallenges = const [],
  });

  factory DailyLog.empty(String dateKey, int ramadanDay) => DailyLog(
    dateKey:           dateKey,
    ramadanDay:        ramadanDay,
    totalPages:        0,
    totalSessions:     0,
    totalDurationSecs: 0,
    pagesByPrayer:     {},
    habits:            {},
    mood:              null,
    completedChallenges: [],
  );

  DailyLog addSession(ReadingSession s) {
    final newByPrayer = Map<String,int>.from(pagesByPrayer);
    newByPrayer[s.prayer] = (newByPrayer[s.prayer] ?? 0) + s.pagesRead;
    return copyWith(
      totalPages:        totalPages + s.pagesRead,
      totalSessions:     totalSessions + 1,
      totalDurationSecs: totalDurationSecs + s.durationSecs,
      pagesByPrayer:     newByPrayer,
    );
  }

  DailyLog copyWith({
    int? totalPages,
    int? totalSessions,
    int? totalDurationSecs,
    Map<String,int>? pagesByPrayer,
    Map<String,bool>? habits,
    String? mood,
    bool clearMood = false,
    List<String>? completedChallenges,
  }) => DailyLog(
    dateKey:           dateKey,
    ramadanDay:        ramadanDay,
    totalPages:        totalPages        ?? this.totalPages,
    totalSessions:     totalSessions     ?? this.totalSessions,
    totalDurationSecs: totalDurationSecs ?? this.totalDurationSecs,
    pagesByPrayer:     pagesByPrayer     ?? this.pagesByPrayer,
    habits:            habits            ?? this.habits,
    mood:              clearMood ? null : (mood ?? this.mood),
    completedChallenges: completedChallenges ?? this.completedChallenges,
  );

  Map<String, dynamic> toJson() => {
    'dateKey':           dateKey,
    'ramadanDay':        ramadanDay,
    'totalPages':        totalPages,
    'totalSessions':     totalSessions,
    'totalDurationSecs': totalDurationSecs,
    'pagesByPrayer':     pagesByPrayer,
    'habits':            habits,
    'mood':              mood,
    'completedChallenges': completedChallenges,
  };

  factory DailyLog.fromJson(Map<String, dynamic> j) => DailyLog(
    dateKey:           j['dateKey']           ?? '',
    ramadanDay:        j['ramadanDay']         ?? 0,
    totalPages:        j['totalPages']         ?? 0,
    totalSessions:     j['totalSessions']      ?? 0,
    totalDurationSecs: j['totalDurationSecs']  ?? 0,
    pagesByPrayer:     (j['pagesByPrayer'] as Map<String,dynamic>? ?? {})
        .map((k, v) => MapEntry(k, (v as num).toInt())),
    habits:            (j['habits'] as Map<String,dynamic>? ?? {})
        .map((k, v) => MapEntry(k, v as bool)),
    mood:              j['mood'],
    completedChallenges: List<String>.from(j['completedChallenges'] ?? []),
  );
}

// ── Challenge ─────────────────────────────────────────────────
class Challenge {
  final String id;
  final String title;
  final String description;
  final String type; // 'daily' | 'weekly' | 'monthly'

  const Challenge({
    required this.id,
    required this.title,
    required this.description,
    required this.type,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'type': type,
  };

  factory Challenge.fromJson(Map<String, dynamic> j) => Challenge(
    id: j['id'] ?? '',
    title: j['title'] ?? '',
    description: j['description'] ?? '',
    type: j['type'] ?? 'daily',
  );
}

// ── Bookmark ──────────────────────────────────────────────────
class Bookmark {
  final String   id;
  final int      pageNumber;
  final String   note;
  final DateTime createdAt;

  const Bookmark({
    required this.id,
    required this.pageNumber,
    required this.note,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
    'id':         id,
    'pageNumber': pageNumber,
    'note':       note,
    'createdAt':  createdAt.toIso8601String(),
  };

  factory Bookmark.fromJson(Map<String, dynamic> j) => Bookmark(
    id:         j['id']         ?? '',
    pageNumber: j['pageNumber'] ?? 1,
    note:       j['note']       ?? '',
    createdAt:  DateTime.tryParse(j['createdAt'] ?? '') ?? DateTime.now(),
  );
}

// ── Analytics Summary ─────────────────────────────────────────
class AnalyticsSummary {
  final int    totalPages;
  final int    totalSessions;
  final int    totalDurationSecs;
  final int    khatmatDone;
  final int    savedDays;
  final double avgPagesPerDay;
  final double avgPagesPerSession;
  final double completionPct;
  final int    streakDays;
  final String bestDay;       // dateKey of best reading day
  final int    bestDayPages;
  final Map<String,int> pagesByPrayer;

  const AnalyticsSummary({
    required this.totalPages,
    required this.totalSessions,
    required this.totalDurationSecs,
    required this.khatmatDone,
    required this.savedDays,
    required this.avgPagesPerDay,
    required this.avgPagesPerSession,
    required this.completionPct,
    required this.streakDays,
    required this.bestDay,
    required this.bestDayPages,
    required this.pagesByPrayer,
  });

  factory AnalyticsSummary.empty() => const AnalyticsSummary(
    totalPages: 0, totalSessions: 0, totalDurationSecs: 0,
    khatmatDone: 0, savedDays: 0,
    avgPagesPerDay: 0, avgPagesPerSession: 0, completionPct: 0,
    streakDays: 0, bestDay: '', bestDayPages: 0, pagesByPrayer: {},
  );
}

// ── Khatma ────────────────────────────────────────────────────
/// ختمة واحدة: امتى بدأت، وامتى خلصت، وكام صفحة فيها.
/// السجلات القديمة مالهاش ختمات، فبتتولد واحدة مفتوحة أول مرة.
class Khatma {
  final String    id;
  final DateTime  startedAt;
  final DateTime? finishedAt;
  final int       pagesRead;

  /// نيّة الختمة: نص حر اختياري ("صدقة جارية لوالدي رحمه الله" ...).
  /// بتتحفظ مع الختمة نفسها، فبتفضل معاها في الأرشيف.
  final String?   intention;

  const Khatma({
    required this.id,
    required this.startedAt,
    this.finishedAt,
    this.pagesRead = 0,
    this.intention,
  });

  bool get isFinished => finishedAt != null;

  bool get hasIntention => intention != null && intention!.trim().isNotEmpty;

  Khatma copyWith({
    DateTime? finishedAt,
    int?      pagesRead,
    String?   intention,
    bool      clearIntention = false,
  }) => Khatma(
    id:         id,
    startedAt:  startedAt,
    finishedAt: finishedAt ?? this.finishedAt,
    pagesRead:  pagesRead ?? this.pagesRead,
    intention:  clearIntention ? null : (intention ?? this.intention),
  );

  Map<String, dynamic> toJson() => {
    'id':        id,
    'startedAt': startedAt.toIso8601String(),
    if (finishedAt != null) 'finishedAt': finishedAt!.toIso8601String(),
    'pagesRead': pagesRead,
    if (hasIntention) 'intention': intention!.trim(),
  };

  factory Khatma.fromJson(Map<String, dynamic> j) => Khatma(
    id:         j['id'] ?? '',
    startedAt:  DateTime.tryParse(j['startedAt'] ?? '') ?? DateTime.now(),
    finishedAt: j['finishedAt'] != null
        ? DateTime.tryParse(j['finishedAt']) : null,
    pagesRead:  j['pagesRead'] ?? 0,
    intention:  (j['intention'] is String && (j['intention'] as String).trim().isNotEmpty)
        ? (j['intention'] as String).trim() : null,
  );
}

// ── الخطة الجاية ────────────────────────────────────────────────────────────

/// أقل مدة خطة مسموح بيها في الاقتراح، وأطولها.
///
/// السبب: الاقتراح جاي من قسمة، والقسمة لوحدها ممكن تطلّع خطة في ٣ أيام
/// (مش خطة) أو في سنة (مش واقعية). الحدين دول بيخلّوا الرقم خطة فعلًا.
const int kMinPlanDays = 7;
const int kMaxPlanDays = 90;

/// اقتراح الختمة الجاية: نفس عدد الصفحات، ومدة محسوبة من سرعة المستخدم.
class NextPlanSuggestion {
  /// إجمالي الصفحات اللي الخطة الجديدة بتغطيها.
  final int pages;

  /// مدة الخطة الجاية بالأيام (مقترحة).
  final int days;

  /// كام يوم خدتها الختمة اللي خلصت فعلًا (لو فيه بيانات).
  final int? tookDays;

  /// السرعة اللي بتظهر في الكارت (مقرّبة لصفحة كاملة، والمدة محسوبة منها).
  final double? pace;

  /// السرعة الخام قبل التقريب — للاختبارات والتشخيص بس، مش للعرض.
  final double? measuredPace;

  /// true لو المدة محسوبة من السرعة، وfalse لو رجعنا لخطته القديمة.
  final bool derived;

  /// true لو الرقم اللي طلع من القسمة اتزنق على الحد الأدنى أو الأقصى.
  /// ساعتها المدة مش هي سرعته، فلازم الكلام ميقولش «على سرعتك».
  final bool clamped;

  /// جملة قصيرة تشرح ليه الرقم ده (أو ليه رجعنا لخطته).
  final String? note;

  const NextPlanSuggestion({
    required this.pages,
    required this.days,
    required this.derived,
    this.clamped = false,
    this.tookDays,
    this.pace,
    this.measuredPace,
    this.note,
  });

  /// عنوان السطر الأول في الكارت، وكمان أول سطر في التنبيه.
  ///
  /// القاعدة: كلمة «سرعتك» ماتظهرش إلا لما المدة تكون هي سرعته فعلًا.
  /// لو اتزنقت على حد، بنقول الحد بصراحة بدل ما ننسب له رقم مش رقمه.
  String get headline => clamped
      ? (days <= kMinPlanDays
          ? 'أقصر خطة: $planLabel'
          : 'أطول خطة: $planLabel')
      : derived
          ? 'على سرعتك: $planLabel'
          : 'خطتك: $planLabel';

  /// «٢٤ يوم»
  String get daysLabel => daysCount(days);

  /// «٦٠٤ صفحة في ٢٤ يوم» — السطر اللي بيظهر في الكارت.
  String get planLabel => '${pagesCount(pages)} في ${daysCount(days)}';

  /// «٢٥ صفحة في اليوم»
  String get paceLabel =>
      pace == null ? '' : '${pagesCount(pace!.round())} في اليوم';
}
