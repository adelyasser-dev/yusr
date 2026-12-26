import 'package:adhan_dart/adhan_dart.dart' as adhan;

/// طرق حساب مواقيت الصلاة اللي بيختار منها المستخدم.
///
/// الطريقة المصرية ليها تنفيذها الخاص في `prayer_times.dart` (نفس اللي التطبيق
/// بيستخدمه من الأول)، والباقي بيتحسب بـadhan_dart. الاختيار نفسه بيتحفظ في
/// إعدادات التطبيق، والشاشة اللي بتختار لسه ما اتبنتش.
class PrayerMethod {
  final String key;
  final String label;

  const PrayerMethod(this.key, this.label);
}

class PrayerMethods {
  PrayerMethods._();

  /// الهيئة المصرية العامة للمساحة — الافتراضي.
  static const String egyptian = 'egyptian';

  /// بالترتيب اللي المستخدم طلبه.
  static const List<PrayerMethod> all = [
    PrayerMethod('muslim_world_league', 'رابطة العالم الإسلامي'),
    PrayerMethod(egyptian, 'الهيئة المصرية العامة للمساحة'),
    PrayerMethod('karachi', 'جامعة العلوم الإسلامية — كراتشي'),
    PrayerMethod('umm_al_qura', 'أم القرى — مكة المكرمة'),
    PrayerMethod('dubai', 'دبي'),
    PrayerMethod('qatar', 'قطر'),
    PrayerMethod('kuwait', 'الكويت'),
    PrayerMethod('moonsighting_committee', 'لجنة تحري الهلال'),
    PrayerMethod('singapore', 'سنغافورة'),
    PrayerMethod('north_america', 'أمريكا الشمالية (ISNA)'),
  ];

  static bool exists(String key) => all.any((m) => m.key == key);

  /// الطريقة اللي الحساب بيمشي بيها دلوقتي في كل التطبيق.
  ///
  /// بتتظبط مرة عند فتح التطبيق وعند أي تغيير في الإعدادات، عشان كل الأماكن
  /// (الجدولة، الودجت، حدود اليوم) تحسب بنفس الطريقة من غير ما كل واحدة
  /// تقرا الإعدادات لوحدها.
  static String _active = egyptian;
  static String get active => _active;

  /// هل الطريقة الفعّالة جاية من دولة معروفة؟ لو false معناها إن المنطقة
  /// الزمنية مش في الجدول، فبنستخدم الطريقة العامة — والشاشة بتقول ده للمستخدم.
  static bool _activeKnown = true;
  static bool get activeKnown => _activeKnown;

  static void setActive(String key, {bool knownCountry = true}) {
    _active = exists(key) ? key : egyptian;
    _activeKnown = knownCountry;
  }

  /// الطريقة النهائية من إعدادات المستخدم.
  ///
  /// [auto] مفتوحة = بنختار حسب دولة الجهاز، وأول ما المستخدم يختار طريقة
  /// بنفسه بنقفل التلقائي ونحترم اختياره.
  static String resolve({
    required bool auto,
    required String chosen,
    String? timezone,
  }) {
    if (!auto && exists(chosen)) return chosen;
    return methodForTimezone(timezone);
  }

  /// الطريقة الشائعة في دولة الجهاز، من المنطقة الزمنية (من غير إنترنت
  /// ومن غير إذن موقع).
  static String methodForTimezone(String? timezone) {
    final country = countryForTimezone(timezone);
    return methodForCountry(country);
  }

  static String methodForCountry(String? iso2) {
    final m = _countryMethods[iso2?.toUpperCase()];
    return m ?? 'muslim_world_league';
  }

  /// اسم الدولة اللي المنطقة الزمنية بتدل عليها، أو null لو مش معروفة.
  static String? countryForTimezone(String? timezone) {
    if (timezone == null || timezone.isEmpty) return null;
    final direct = _zoneCountries[timezone];
    if (direct != null) return direct;
    if (timezone.startsWith('America/')) return 'US';
    if (timezone.startsWith('Europe/London')) return 'GB';
    return null;
  }

  /// الدول اللي طريقتها معروفة ومستخدمة فعلاً فيها. الباقي بيرجع لرابطة
  /// العالم الإسلامي، وهي الطريقة العامة الأشهر، والمستخدم يقدر يغيّرها.
  static const Map<String, String> _countryMethods = {
    'EG': egyptian,
    'SD': egyptian,
    'SA': 'umm_al_qura',
    'AE': 'dubai',
    'QA': 'qatar',
    'KW': 'kuwait',
    'PK': 'karachi',
    'IN': 'karachi',
    'BD': 'karachi',
    'AF': 'karachi',
    'SG': 'singapore',
    'MY': 'singapore',
    'ID': 'singapore',
    'BN': 'singapore',
    'US': 'north_america',
    'CA': 'north_america',
  };

  /// المنطقة الزمنية ← الدولة، للدول اللي فوق بس. اللي مش هنا بيرجع
  /// للطريقة العامة بدل ما نخمّن.
  static const Map<String, String> _zoneCountries = {
    'Africa/Cairo': 'EG',
    'Africa/Khartoum': 'SD',
    'Asia/Riyadh': 'SA',
    'Asia/Mecca': 'SA',
    'Asia/Dubai': 'AE',
    'Asia/Qatar': 'QA',
    'Asia/Kuwait': 'KW',
    'Asia/Karachi': 'PK',
    'Asia/Kolkata': 'IN',
    'Asia/Calcutta': 'IN',
    'Asia/Dhaka': 'BD',
    'Asia/Kabul': 'AF',
    'Asia/Singapore': 'SG',
    'Asia/Kuala_Lumpur': 'MY',
    'Asia/Jakarta': 'ID',
    'Asia/Makassar': 'ID',
    'Asia/Jayapura': 'ID',
    'Asia/Brunei': 'BN',
  };

  /// اسم البلد بالعربي من كود ISO — للبيل الصغير في كارت الصلاة.
  /// اللي مش في الجدول بيرجع null، والبيل ساعتها بيعرض اسم الطريقة.
  static String? countryNameAr(String? code) {
    const names = <String, String>{
      'EG': 'مصر', 'SA': 'السعودية', 'AE': 'الإمارات', 'KW': 'الكويت',
      'QA': 'قطر', 'BH': 'البحرين', 'OM': 'عُمان', 'JO': 'الأردن',
      'PS': 'فلسطين', 'IQ': 'العراق', 'SY': 'سوريا', 'LB': 'لبنان',
      'YE': 'اليمن', 'SD': 'السودان', 'LY': 'ليبيا', 'TN': 'تونس',
      'DZ': 'الجزائر', 'MA': 'المغرب', 'MR': 'موريتانيا', 'SO': 'الصومال',
      'TR': 'تركيا', 'PK': 'باكستان', 'IN': 'الهند', 'ID': 'إندونيسيا',
      'MY': 'ماليزيا', 'NG': 'نيجيريا', 'US': 'أمريكا', 'GB': 'بريطانيا',
      'DE': 'ألمانيا', 'FR': 'فرنسا', 'CA': 'كندا', 'AU': 'أستراليا',
    };
    if (code == null) return null;
    return names[code.toUpperCase()];
  }

  static String labelOf(String key) => all
      .firstWhere((m) => m.key == key,
          orElse: () => all.firstWhere((m) => m.key == egyptian))
      .label;

  /// إعدادات adhan للطريقة، أو null لو دي المصرية (بتتحسب بحساب التطبيق).
  static adhan.CalculationParameters? parametersFor(String key) {
    switch (key) {
      case 'muslim_world_league':
        return adhan.CalculationMethodParameters.muslimWorldLeague();
      case 'karachi':
        return adhan.CalculationMethodParameters.karachi();
      case 'umm_al_qura':
        return adhan.CalculationMethodParameters.ummAlQura();
      case 'dubai':
        return adhan.CalculationMethodParameters.dubai();
      case 'qatar':
        return adhan.CalculationMethodParameters.qatar();
      case 'kuwait':
        return adhan.CalculationMethodParameters.kuwait();
      case 'moonsighting_committee':
        return adhan.CalculationMethodParameters.moonsightingCommittee();
      case 'singapore':
        return adhan.CalculationMethodParameters.singapore();
      case 'north_america':
        return adhan.CalculationMethodParameters.northAmerica();
      default:
        return null;
    }
  }
}
