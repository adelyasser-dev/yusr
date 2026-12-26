import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import 'net/net.dart';
import '../../core/utils/arabic_numbers.dart';

/// معلومات النسخة الأحدث اللي جاية من الموقع.
class UpdateInfo {
  final String latest;
  final String url;
  final String size;

  const UpdateInfo({required this.latest, required this.url, required this.size});
}

/// نتيجة فحص بيطلبه المستخدم بنفسه من الإعدادات.
enum UpdateCheckStatus {
  upToDate,
  updateAvailable,
  failed,

  /// المستخدم قفل الفحص — مفيش طلب اتبعت خالص.
  disabled,
}

class UpdateCheckResult {
  final UpdateCheckStatus status;
  final UpdateInfo? info;

  /// النسخة اللي السيرفر قال عليها، حتى لو مش أحدث من اللي عندنا.
  final String latest;

  const UpdateCheckResult({
    required this.status,
    this.info,
    this.latest = '',
  });
}

/// فحص التحديث.
///
/// قواعد ثابتة:
/// - فحص تلقائي واحد ناجح في اليوم بالكثير. اليوم بيتكتب **بعد** ما السيرفر
///   يرد، مش قبله: فتحة من غير إنترنت ما بتاكلش فرصة اليوم.
/// - لو المحاولة فشلت (مفيش نت، السيرفر واقع، الطلب اتقطع) فيه محاولة تانية
///   بعد [retryGap] على الأقل، وبسقف [maxAttemptsPerDay] محاولات في اليوم.
/// - كل فشل صامت: التطبيق بيكمل عادي. الفحص اليدوي هو الوحيد اللي بيقول حاجة.
/// - الطلب مش بيتستنى في أي مكان في دورة بدء التطبيق.
/// - مفيش أي حاجة بتتبعت عن الجهاز: لا معرّف ولا رقم ولا أي بيانات.
class UpdateService {
  UpdateService._();

  /// العقد مع الموقع.
  static const String endpoint = 'https://yusr-quran.pages.dev/api/version';

  /// المضيف الوحيد المسموح يفتح من رد السيرفر.
  static const String allowedHost = 'yusr-quran.pages.dev';

  /// الرابط اللي السيرفر رجّعه، لو آمن نفتحه. https + المضيف بتاعنا بس.
  static Uri? safeLink(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return null;
    if (uri.scheme != 'https') return null;
    if (uri.host != allowedHost) return null;
    return uri;
  }

  /// مفتاح إعدادات الفحص: شغّال ولا مقفول. الافتراضي شغّال.
  ///
  /// ده المفتاح اللي بيخلي «مفيش نت» حقيقي: لما يتقفل، التطبيق مابيعملش
  /// أي طلب شبكة، لا تلقائي ولا يدوي.
  static const String enabledKey = 'update_check_enabled';

  static Future<bool> isEnabled() async {
    try {
      final p = await SharedPreferences.getInstance();
      return p.getBool(enabledKey) ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> setEnabled(bool value) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(enabledKey, value);
      if (!value) available.value = null;
    } catch (_) {}
  }

  /// يوم اتعمل فيه فحص ناجح.
  static const String _dayKey = 'update_check_day';

  /// آخر محاولة (ISO8601) — بيتكتب قبل الطلب عشان مايتكررش ورا بعضه.
  static const String _attemptKey = 'update_check_last_attempt';

  /// عدّاد محاولات اليوم بصيغة `yyyy-MM-dd:n`.
  static const String _attemptsKey = 'update_check_attempts';

  static const String _dismissedKey = 'update_dismissed_version';

  /// أقل مدة بين محاولتين في نفس اليوم لما الفحص يفشل.
  static const Duration retryGap = Duration(minutes: 20);

  /// سقف المحاولات في اليوم — شبكة بتقطع طول اليوم ما تستهلكش البطارية.
  static const int maxAttemptsPerDay = 5;

  /// بيتحط فيه التحديث المتاح، والواجهة بتسمع عليه.
  static final ValueNotifier<UpdateInfo?> available =
      ValueNotifier<UpdateInfo?>(null);

  /// للاختبارات: عدّاد المحاولات وبديل للطلب وساعة ثابتة.
  @visibleForTesting
  static int debugRequestCount = 0;

  @visibleForTesting
  static Future<String?> Function(String url, {Duration timeout})? debugFetch;

  @visibleForTesting
  static DateTime Function()? debugNow;

  static DateTime _now() => (debugNow ?? DateTime.now)();

  /// يوم محلي بصيغة yyyy-MM-dd.
  static String todayKey([DateTime? now]) {
    final n = now ?? _now();
    final m = n.month.toString().padLeft(2, '0');
    final d = n.day.toString().padLeft(2, '0');
    return '${n.year}-$m-$d';
  }

  /// مقارنة نسخ بسيطة: 1.6.10 أحدث من 1.6.9.
  static bool isNewer(String remote, String local) {
    final a = remote.split('.');
    final b = local.split('.');
    for (var i = 0; i < 3; i++) {
      final x = i < a.length ? (int.tryParse(a[i].trim()) ?? 0) : 0;
      final y = i < b.length ? (int.tryParse(b[i].trim()) ?? 0) : 0;
      if (x != y) return x > y;
    }
    return false;
  }

  /// عدّاد محاولات النهاردة.
  static int _attemptsToday(SharedPreferences prefs, String today) {
    final raw = prefs.getString(_attemptsKey) ?? '';
    final parts = raw.split(':');
    if (parts.length != 2 || parts[0] != today) return 0;
    return int.tryParse(parts[1]) ?? 0;
  }

  /// الطلب نفسه. بيرجع نص الرد، أو null لو ماوصلش للسيرفر.
  static Future<String?> _fetch() async {
    debugRequestCount++;
    final body = debugFetch != null
        ? await debugFetch!(endpoint, timeout: const Duration(seconds: 6))
        : await httpGetText(endpoint, timeout: const Duration(seconds: 6));
    return (body == null || body.trim().isEmpty) ? null : body;
  }

  /// قراءة الرد. بيرجع null لو الرد مش بالشكل المتفق عليه.
  static UpdateInfo? _parse(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map) return null;
      final latest = (decoded['latest'] ?? '').toString().trim();
      final url = (decoded['url'] ?? '').toString().trim();
      final size = (decoded['size'] ?? '').toString().trim();
      if (latest.isEmpty || url.isEmpty) return null;
      if (!url.startsWith('https://')) return null;
      return UpdateInfo(latest: latest, url: url, size: size);
    } catch (_) {
      return null;
    }
  }

  /// الفحص التلقائي. مش بياخد وقت من بدء التطبيق: بيتندَه من غير await.
  static Future<void> checkInBackground() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // المستخدم قافل الفحص: مفيش طلب شبكة خالص.
      if (!(prefs.getBool(enabledKey) ?? true)) return;
      final now = _now();
      final today = todayKey(now);

      // اتعمل فحص ناجح النهاردة؟ خلاص.
      if (prefs.getString(_dayKey) == today) return;

      // سقف المحاولات.
      final attempts = _attemptsToday(prefs, today);
      if (attempts >= maxAttemptsPerDay) return;

      // مفيش محاولة تانية قبل ما يعدّي retryGap. (ساعة رجعت لورا ما تقفلش
      // الفحص للأبد.)
      final last = DateTime.tryParse(prefs.getString(_attemptKey) ?? '');
      if (last != null) {
        final since = now.difference(last);
        if (since >= Duration.zero && since < retryGap) return;
      }

      // المحاولة بتتكتب قبل الطلب — عشان التطبيق لو اتقفل وسط الطلب مايعملش
      // محاولة تانية على طول. يوم الفحص الناجح بيتكتب تحت، بعد الرد.
      await prefs.setString(_attemptKey, now.toIso8601String());
      await prefs.setString(_attemptsKey, '$today:${attempts + 1}');

      final body = await _fetch();

      // مفيش رد: لا إنترنت ولا السيرفر. اليوم مايتحرقش.
      if (body == null) return;

      // السيرفر رد، فالفحص اتعمل خلاص النهاردة — حتى لو الرد نفسه بايظ.
      await prefs.setString(_dayKey, today);

      final info = _parse(body);
      if (info == null) return;
      if (!isNewer(info.latest, AppConstants.appVersion)) return;
      if (prefs.getString(_dismissedKey) == info.latest) return;

      available.value = info;
    } catch (_) {
      // صامت تمامًا. مفيش أي إجراء.
    }
  }

  /// فحص بيطلبه المستخدم بنفسه من الإعدادات.
  ///
  /// بيعدّي على الحارس اليومي و على «لاحقًا» — المستخدم طلب الفحص بنفسه.
  /// نجاحه بيسجّل اليوم عشان الفحص التلقائي ما يكررش بعده.
  static Future<UpdateCheckResult> checkNow() async {
    try {
      // الفحص اليدوي كمان بيتقفل مع المفتاح: «مفيش طلب شبكة» معناها مفيش.
      if (!await isEnabled()) {
        return const UpdateCheckResult(status: UpdateCheckStatus.disabled);
      }
      final body = await _fetch();
      if (body == null) {
        return const UpdateCheckResult(status: UpdateCheckStatus.failed);
      }

      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_dayKey, todayKey());
      } catch (_) {}

      final info = _parse(body);
      if (info == null) {
        return const UpdateCheckResult(status: UpdateCheckStatus.failed);
      }
      if (!isNewer(info.latest, AppConstants.appVersion)) {
        return UpdateCheckResult(
            status: UpdateCheckStatus.upToDate, latest: info.latest);
      }
      return UpdateCheckResult(
        status: UpdateCheckStatus.updateAvailable,
        info: info,
        latest: info.latest,
      );
    } catch (_) {
      return const UpdateCheckResult(status: UpdateCheckStatus.failed);
    }
  }

  /// الكلام اللي بيتقال للمستخدم بعد فحص يدوي. كل حالة ليها كلام، حتى
  /// «إنت على أحدث نسخة» — عشان مايفضلش فيه فحص بيسكت.
  static String resultMessage(UpdateCheckResult r,
      {String current = AppConstants.appVersion}) {
    switch (r.status) {
      case UpdateCheckStatus.upToDate:
        return arStr('إنت على أحدث نسخة ($current)');
      case UpdateCheckStatus.updateAvailable:
        return arStr('فيه نسخة أحدث: ${r.latest}');
      case UpdateCheckStatus.failed:
        return 'تعذّر الفحص — اتأكد من الإنترنت وجرّب تاني';
      case UpdateCheckStatus.disabled:
        return 'فحص التحديث مقفول — مفيش أي طلب بيتعمل';
    }
  }

  /// «لاحقًا»: النسخة دي ما تظهرش تاني.
  static Future<void> dismiss(String version) async {
    available.value = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_dismissedKey, version);
    } catch (_) {}
  }
}
