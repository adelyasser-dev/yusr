import 'package:shared_preferences/shared_preferences.dart';

import '../../features/prayer/prayer_times.dart';

/// حدود اليوم في التطبيق — مصدر واحد لكل حاجة بتسأل «النهاردة إمتى؟».
///
/// القاعدة اللي آدل اختارها: اليوم بيبدأ بفجر يومه، وبيقف عند فجر اليوم اللي
/// بعده. يعني الساعة ١٢:٣٠ بالليل لسه «امبارح» لحد ما الفجر يدخل، وصلاة
/// العشاء اللي اتصلت بعد نص الليل بتتحسب على اليوم اللي قبلها.
///
/// كل حاجة بتسأل عن اليوم بتمشي من هنا: سجل الصلاة، والورد، وصفحات الختمة،
/// والستريك، و«النهاردة» في كل شاشة وودجت. مفيش مكان بيحسبها لوحده.
///
/// الحساب من غير إنترنت: بنستخدم نفس حساب المواقيت اللي في التطبيق، بنفس
/// موقع المستخدم المخزّن. لو مفيش موقع، بنرجع لنص الليل زي الأول (وسبب
/// الرجوع متسجّل في [usingFallback] عشان يتقال للمستخدم مش يتخبّى).
class DayBoundary {
  DayBoundary._();

  static const String _latKey = 'prayer_lat';
  static const String _lngKey = 'prayer_lng';

  static double? _lat;
  static double? _lng;
  static bool _loaded = false;

  /// آخر حساب فجر لكل تاريخ. المفتاح تاريخ ميلادي، والقيمة الفجر أو null.
  static final Map<String, DateTime?> _fajrCache = <String, DateTime?>{};

  /// بيتنده مرة عند فتح التطبيق. بعد كده كل الحسابات على الذاكرة.
  static Future<void> loadLocation() async {
    try {
      final p = await SharedPreferences.getInstance();
      _lat = p.getDouble(_latKey);
      _lng = p.getDouble(_lngKey);
    } catch (_) {
      _lat = null;
      _lng = null;
    }
    _loaded = true;
    _fajrCache.clear();
  }

  /// لما الموقع يتغيّر (تفعيل التنبيهات أو تحديث الموقع).
  static void setLocation(double lat, double lng) {
    _lat = lat;
    _lng = lng;
    _loaded = true;
    _fajrCache.clear();
  }

  static bool get hasLocation => _lat != null && _lng != null;

  /// true لو الحساب دلوقتي بيرجع لنص الليل لأن مفيش مواقيت موثوقة.
  static bool get usingFallback => fajrOf(now) == null;

  static String _pad(int n) => n.toString().padLeft(2, '0');

  /// ترجيع يوم بعدد أيام تقويمية، مش ٢٤ ساعة. `subtract(Duration(days: 1))`
  /// بيغلط في يوم تغيير التوقيت الصيفي في مصر (آخر جمعة في أبريل): بيرجع
  /// نفس اليوم أو يوم زيادة. `DateTime(y, m, d - n)` بيتعامل مع التقويم.
  static DateTime shiftDays(DateTime d, int days) =>
      DateTime(d.year, d.month, d.day + days);

  static String keyOfDate(DateTime d) => '${d.year}-${_pad(d.month)}-${_pad(d.day)}';

  static DateTime _midnight(DateTime d) => DateTime(d.year, d.month, d.day);

  /// فجر اليوم الميلادي [day]، أو null لو مفيش موقع أو الحساب مش موثوق.
  ///
  /// «مش موثوق» يعني الفجر طالع قبل نص الليل أو بعد ٨ الصبح — ده بيحصل في
  /// خطوط العرض العالية اللي الفجر فيها مش بيتحدد، وساعتها بنرجع لنص الليل
  /// بدل ما نرمي المستخدم على يوم غلط.
  static DateTime? fajrOf(DateTime day) {
    final m = _midnight(day);
    final k = keyOfDate(m);
    if (_fajrCache.containsKey(k)) return _fajrCache[k];

    DateTime? out;
    if (hasLocation) {
      try {
        final t = computePrayerTimes(
          date: m,
          lat: _lat!,
          lng: _lng!,
          utcOffset: m.timeZoneOffset,
        );
        final f = t.fajr;
        // الفجر لازم يكون جوه اليوم الميلادي (بعد نص الليل وقبل ٨ الصبح).
        // وفوق ٥٥ درجة عرض الفجر في بعض الفصول مش بيحصل أصلاً، والحساب
        // بيرجّع رقم مش وقت حقيقي — فبنعتبره مش متاح ونرجع لنص الليل.
        final ok = _lat!.abs() <= 55 &&
            f.isAfter(m) &&
            f.isBefore(m.add(const Duration(hours: 8)));
        out = ok ? f : null;
      } catch (_) {
        out = null;
      }
    }
    _fajrCache[k] = out;
    return out;
  }

  /// تاريخ اليوم المنطقي اللي اللحظة [at] بتقع فيه (نص ليله).
  ///
  /// قبل الفجر بيرجّع اليوم اللي فات، وبعد الفجر بيرجّع نفس اليوم.
  static DateTime dayDate(DateTime at) {
    final m = _midnight(at);
    final f = fajrOf(m);
    if (f == null) return m;
    return at.isBefore(f) ? DateTime(m.year, m.month, m.day - 1) : m;
  }

  /// مفتاح اليوم المنطقي بصيغة yyyy-MM-dd (نفس صيغة التخزين القديمة).
  static String keyFor(DateTime at) => keyOfDate(dayDate(at));

  static String todayKey() => keyFor(now);

  static DateTime todayDate() => dayDate(now);

  /// بداية اليوم المنطقي: فجره لو فيه مواقيت، وإلا نص ليله.
  static DateTime startOfDay(DateTime at) {
    final d = dayDate(at);
    return fajrOf(d) ?? d;
  }

  /// أول لحظة في اليوم المنطقي اللي بعد [at] — بتتستخدم للعدّادات.
  static DateTime endOfDay(DateTime at) {
    final d = dayDate(at);
    final next = DateTime(d.year, d.month, d.day + 1);
    return fajrOf(next) ?? next;
  }

  /// بيتنادى في الاختبارات عشان نبدأ من حالة معروفة.
  static void debugReset() {
    _lat = null;
    _lng = null;
    _loaded = false;
    _clock = DateTime.now;
    _fajrCache.clear();
  }

  static bool get isLoaded => _loaded;

  /// الساعة اللي بنحسب بيها. الافتراضي ساعة الجهاز، والاختبارات بتثبّتها
  /// عشان تقدر تختبر «الساعة ١٢:٣٠ بالليل» من غير ما تستنى نص الليل.
  static DateTime Function() _clock = DateTime.now;
  static DateTime get now => _clock();
  static void debugSetClock(DateTime Function()? clock) {
    _clock = clock ?? DateTime.now;
    _fajrCache.clear();
  }

  /// المفتاح اللي الودجت (كوتلن) بيقراه: الودجت مش بيحسب فجر، فالتطبيق
  /// بيكتب له اليوم المنطقي. اسمه في التخزين بيتقري `flutter.day_key_today`.
  static const String prefsKey = 'day_key_today';

  /// وقت فجر النهاردة بالمللي ثانية — الودجت بيقارن بيه الساعة بدل ما
  /// يخزّن «يوم» ممكن يقدم لو التطبيق اتقفل أيام.
  static const String prefsFajrMs = 'day_fajr_ms';

  /// بيكتب يوم النهاردة المنطقي وفجر النهاردة في التخزين اللي الودجت بيقرا
  /// منه. بيتنده عند فتح التطبيق وبعد أي تسجيل.
  static Future<void> publish() async {
    try {
      final p = await SharedPreferences.getInstance();
      final k = todayKey();
      if (p.getString(prefsKey) != k) await p.setString(prefsKey, k);
      final f = fajrOf(now);
      if (f == null) {
        await p.remove(prefsFajrMs);
      } else if (p.getInt(prefsFajrMs) != f.millisecondsSinceEpoch) {
        await p.setInt(prefsFajrMs, f.millisecondsSinceEpoch);
      }
    } catch (_) {}
  }
}
