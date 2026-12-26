import '../prayer/prayer_times.dart';
import 'adhkar_models.dart';

/// تنبيه واحد من تنبيهات الورد.
class WirdFire {
  final String wirdId;

  /// اسم الصلاة اللي التنبيه معلّق عليها، أو null لو الذكر مش مربوط بصلاة.
  final String? prayer;
  final DateTime at;
  final String title;
  final String body;

  const WirdFire({
    required this.wirdId,
    required this.at,
    required this.title,
    required this.body,
    this.prayer,
  });
}

/// إعدادات المستخدم للتنبيهات: كل بند بيتقفل لوحده، وكل بند ليه تقديم أو
/// تأخير بالدقايق لو حب يغيّر الافتراضي اللي في ملف البيانات.
class WirdReminderSettings {
  final Set<String> disabled;
  final Map<String, int> offsets;

  const WirdReminderSettings({
    this.disabled = const {},
    this.offsets = const {},
  });

  int offsetFor(AdhkarWirdItem w) => offsets[w.id] ?? w.offsetMinutes;
  bool isOn(AdhkarWirdItem w) => w.notify && !disabled.contains(w.id);
}

/// تنبيهات ورد اليوم على مواقيت الصلاة بتاعة المستخدم نفسه.
///
/// القاعدة اللي بتحمي من يوم بيوم: أي تنبيه بيطلع بعد فجر بكرة بيتشال، ومش
/// بيتحوّل لفجر بكرة. تنبيه «بعد العشاء» بتأخير كبير كان زمانه بيطلع مع
/// فجر اليوم اللي بعده، وده اللي اتصحّح هنا.
/// أقل مسافة بين وقت الصلاة وتذكير الورد. الأذان نفسه بياخد كام دقيقة،
/// والتذكير كان بيطلع في نفس اللحظة فيتلغبط على اللي بيسمع.
const int kMinAfterPrayerMinutes = 10;

class WirdReminderService {
  WirdReminderService._();

  /// مساحة الأرقام: كل بند ليه [slotsPerItem] أرقام (خمس صلوات + احتياطي).
  static const int idBase = 2000;
  static const int slotsPerItem = 6;
  static int idFor(int index, int slot) => idBase + index * slotsPerItem + slot;

  /// اسم الصلاة في ملف البيانات (إنجليزي) ← اسمها في حساب المواقيت (عربي).
  /// من غير الخريطة دي، `prayers[anchor]` مابيلاقيش حاجة، والتنبيه بيتشال
  /// في السكوت — وده أسوأ نوع غلط.
  static const Map<String, String> anchorPrayer = {
    'fajr': 'الفجر',
    'dhuhr': 'الظهر',
    'asr': 'العصر',
    'maghrib': 'المغرب',
    'isha': 'العشاء',
  };

  /// ترتيب الصلوات زي ما بيتحسب في التطبيق.
  static const List<String> prayerOrder = [
    'الفجر',
    'الظهر',
    'العصر',
    'المغرب',
    'العشاء',
  ];

  /// التنبيهات اللي لسه جاية من دلوقتي لفجر بكرة. دالة نقية عشان تتختبر.
  ///
  /// [dropped] بيرجّع البنود اللي وقتها طلع بعد فجر بكرة — بنقولها للمستخدم
  /// بدل ما تنزل في اليوم الغلط أو تختفي في السكوت.
  static ({List<WirdFire> fires, List<String> dropped}) plan({
    required DateTime now,
    required List<AdhkarWirdItem> items,
    required Map<String, DateTime> prayers,
    required DateTime nextFajr,
    WirdReminderSettings settings = const WirdReminderSettings(),
  }) {
    final fires = <WirdFire>[];
    final dropped = <String>[];

    void add(AdhkarWirdItem w, DateTime at, String? prayer) {
      if (!at.isAfter(now)) return; // فات، مش بنجدوله
      if (!at.isBefore(nextFajr)) {
        if (!dropped.contains(w.id)) dropped.add(w.id);
        return;
      }
      fires.add(WirdFire(
        wirdId: w.id,
        prayer: prayer,
        at: at,
        title: prayer == null ? w.title : '${w.title} · $prayer',
        body: 'وردك اليومي${prayer == null ? '' : ' · بعد $prayer'}',
      ));
    }

    for (final w in items) {
      if (!settings.isOn(w)) continue;
      // أقل مسافة بعد وقت الصلاة: تذكير الورد مايجيش في نفس دقيقة الأذان.
      // الإزاحة اللي المستخدم اختارها بتفضل زي ما هي لو أكبر من كده.
      final chosen = settings.offsetFor(w);
      // الإزاحة السالبة (قبل الصلاة) قرار المستخدم وبتفضل زي ما هي.
      final minutes = chosen >= 0 && chosen < kMinAfterPrayerMinutes
          ? kMinAfterPrayerMinutes
          : chosen;
      final off = Duration(minutes: minutes);
      if (w.perPrayer) {
        for (final name in prayerOrder) {
          final base = prayers[name];
          if (base == null) continue;
          add(w, base.add(off), name);
        }
        continue;
      }
      final anchor = w.anchor;
      if (anchor == null) continue;
      final name = anchorPrayer[anchor] ?? anchor;
      final base = prayers[name];
      if (base == null) continue;
      add(w, base.add(off), name);
    }

    fires.sort((a, b) => a.at.compareTo(b.at));
    return (fires: fires, dropped: dropped);
  }

  /// نفس الحساب، بس من الإحداثيات مباشرة — ده اللي التطبيق بينادي عليه.
  static ({List<WirdFire> fires, List<String> dropped}) planFor({
    required DateTime now,
    required double lat,
    required double lng,
    required List<AdhkarWirdItem> items,
    WirdReminderSettings settings = const WirdReminderSettings(),
    String? method,
    Map<String, int> adjustments = const {},
  }) {
    final offset = now.timeZoneOffset;
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));

    final prayers = <String, DateTime>{};
    for (final p in computePrayerTimes(
            date: today,
            lat: lat,
            lng: lng,
            utcOffset: offset,
            method: method,
            adjustments: adjustments)
        .five) {
      prayers[p.name] = p.at;
    }
    final tomorrowFajr = computePrayerTimes(
            date: tomorrow,
            lat: lat,
            lng: lng,
            utcOffset: offset,
            method: method,
            adjustments: adjustments)
        .five
        .firstWhere((p) => p.name == 'الفجر')
        .at;

    return plan(
      now: now,
      items: items,
      prayers: prayers,
      nextFajr: tomorrowFajr,
      settings: settings,
    );
  }
}
