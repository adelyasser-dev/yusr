import '../ui/app_icons.dart';
import '../utils/arabic_numbers.dart';
class AppConstants {
  // Quran
  static const int quranPages    = 604;
  static const int ramadanDays   = 30;
  static const int juzsCount     = 30;
  static const int hizbs         = 60;

  // Prayers
  static const List<String> prayers = [
    'fajr', 'duhr', 'asr', 'maghrib', 'isha'
  ];
  static const Map<String, String> prayerNames = {
    'fajr':    'الفجر',
    'duhr':    'الظهر',
    'asr':     'العصر',
    'maghrib': 'المغرب',
    'isha':    'العشاء',
  };
  static const Map<String, AppIcons> prayerIcons = {
    'fajr':    AppIcons.sunrise,
    'duhr':    AppIcons.sun,
    'asr':     AppIcons.cloudSun,
    'maghrib': AppIcons.sunset,
    'isha':    AppIcons.star,
  };
  /// نسخة التطبيق زي ما بتظهر في الإعدادات.
  static const String appVersion = '1.13.39';

  /// الحقوق والإهداء — في «عن التطبيق» وفي تذييل بطاقة المشاركة.
  static final  String copyright  = arStr('© 2026 عادل ياسر أبوسعد');
  static const String createdBy  = 'تم إنشاؤه بواسطة عادل ياسر أبوسعد';
  static const String dedication = 'صدقة جارية لوالدي رحمه الله';

  /// اختيارات جاهزة لنيّة الختمة، وأولها إهداء التطبيق نفسه.
  static const List<String> intentionPresets = [
    dedication,
    'ختمة لنفسي',
    'صدقة جارية على روح مسلم',
    'بنية الشفاء',
  ];

  // Reading modes
  static const String modeManual  = 'manual';
  static const String modeDigital = 'digital';

  // Hive box names
  static const String hiveSettings     = 'settings';
  static const String hiveDailyLogs    = 'daily_logs';
  static const String hiveSessions     = 'sessions';
  static const String hiveBookmarks    = 'bookmarks';
  static const String hiveLastPage     = 'last_page';

  // SharedPrefs keys
  static const String prefFirstDay     = 'first_ramadan_day';
  static const String prefTargetKhatm  = 'target_khatm';
  static const String prefNightMode    = 'night_mode';
  static const String prefNotifEnabled = 'notif_enabled';
  static const String prefNotifHour    = 'notif_hour';
  static const String prefNotifMin     = 'notif_minute';
  static const String prefLastPage     = 'last_page_index';
  static const String prefReadingMode  = 'reading_mode';
  static const String prefStreak       = 'streak_count';
  static const String prefLastReadDate = 'last_read_date';

  // Notification IDs
  static const int notifDailyReminder = 1;
  static const int notifBehindTarget  = 2;
  static const int notifMaghribAlert  = 3;
  static const int notifCompletion    = 4;

  // Timing
  static const int pageViewDwellMs    = 2000; // 2s before counting page
  static const int sessionSyncDelayMs = 5000;

  // Streak
  static const List<int> streakMilestones = [3, 7, 14, 21, 30];
  static const List<String> badges = [
    'مبتدئ', 'مداوم', 'متميز',
    'متفوق', 'حافظ', 'خاتم'
  ];
}

/// اسم تبويب العبادة في شريط التنقل وفي عنوان الشاشة — مكان واحد بس.
/// آدل اختار «عبادتك»، وتغييره من هنا بيمشي على الاتنين.
const String kStatsTabLabel = 'عبادتك';

/// شاشة الشهادة جاهزة لكن التصميم لسه عند آدل للموافقة، فمخفية من الواجهة
/// في 1.6.3. بتتفتح بتحويلها لـ true في الإصدار اللي بعده.
const bool kCertificateEnabled = true;
