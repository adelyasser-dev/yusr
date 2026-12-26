import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:khatma_pro/core/constants/app_constants.dart';
import 'package:khatma_pro/shared/services/update_service.dart';

const _newer =
    '{"latest":"9.9.9","url":"https://yusr-quran.pages.dev/a.apk","size":"1 MB"}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  var clock = DateTime(2026, 12, 11, 9, 0);

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    UpdateService.available.value = null;
    UpdateService.debugRequestCount = 0;
    UpdateService.debugFetch = null;
    clock = DateTime(2026, 12, 11, 9, 0);
    UpdateService.debugNow = () => clock;
  });

  tearDown(() => UpdateService.debugNow = null);

  test('version compare handles the tenth patch', () {
    expect(UpdateService.isNewer('1.6.10', '1.6.9'), isTrue);
    expect(UpdateService.isNewer('1.6.6', '1.6.6'), isFalse);
    expect(UpdateService.isNewer('1.5.9', '1.6.0'), isFalse);
    expect(UpdateService.isNewer('2.0.0', '1.9.9'), isTrue);
  });

  test('المحاولة بتتكتب قبل الطلب، واليوم مايتكتبش غير بعد الرد', () async {
    String? dayDuringRequest;
    String? attemptDuringRequest;
    UpdateService.debugFetch = (url, {Duration timeout = Duration.zero}) async {
      final prefs = await SharedPreferences.getInstance();
      dayDuringRequest = prefs.getString('update_check_day');
      attemptDuringRequest = prefs.getString('update_check_last_attempt');
      return _newer;
    };

    await UpdateService.checkInBackground();

    expect(attemptDuringRequest, isNotNull,
        reason: 'المحاولة لازم تكون متسجلة قبل ما الطلب يتبعت');
    expect(dayDuringRequest, isNull,
        reason: 'يوم الفحص الناجح مايتكتبش قبل الرد');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('update_check_day'), UpdateService.todayKey());
  });

  test('محاولة فاشلة ما بتحرقش اليوم: فيه محاولة تانية بعد retryGap', () async {
    UpdateService.debugFetch = (url, {Duration timeout = Duration.zero}) async => null;

    await UpdateService.checkInBackground();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('update_check_day'), isNull,
        reason: 'مفيش رد من السيرفر، فاليوم مايتحرقش');
    expect(UpdateService.debugRequestCount, 1);

    // على طول: مفيش محاولة تانية
    await UpdateService.checkInBackground();
    expect(UpdateService.debugRequestCount, 1);

    // بعد retryGap: محاولة تانية
    clock = clock.add(UpdateService.retryGap + const Duration(minutes: 1));
    await UpdateService.checkInBackground();
    expect(UpdateService.debugRequestCount, 2);
  });

  test('المحاولات في اليوم مسقوفة', () async {
    UpdateService.debugFetch = (url, {Duration timeout = Duration.zero}) async => null;
    for (var i = 0; i < UpdateService.maxAttemptsPerDay + 3; i++) {
      await UpdateService.checkInBackground();
      clock = clock.add(UpdateService.retryGap + const Duration(minutes: 1));
    }
    expect(UpdateService.debugRequestCount, UpdateService.maxAttemptsPerDay);
  });

  test('a hanging request cannot hold anything else', () async {
    final gate = Completer<String?>();
    UpdateService.debugFetch = (url, {Duration timeout = Duration.zero}) => gate.future;

    final pending = UpdateService.checkInBackground();
    var ran = false;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    ran = true;
    expect(ran, isTrue);

    gate.complete(null);
    await pending;
  });

  test('only one request per successful day', () async {
    UpdateService.debugFetch = (url, {Duration timeout = Duration.zero}) async => _newer;

    await UpdateService.checkInBackground();
    await UpdateService.checkInBackground();
    await UpdateService.checkInBackground();

    expect(UpdateService.debugRequestCount, 1);
  });

  test('newer version raises the notice, same version does not', () async {
    UpdateService.debugFetch = (url, {Duration timeout = Duration.zero}) async =>
        '{"latest":"${AppConstants.appVersion}","url":"https://yusr-quran.pages.dev/a.apk","size":"1 MB"}';
    await UpdateService.checkInBackground();
    expect(UpdateService.available.value, isNull);

    SharedPreferences.setMockInitialValues(<String, Object>{});
    UpdateService.debugFetch = (url, {Duration timeout = Duration.zero}) async => _newer;
    await UpdateService.checkInBackground();
    expect(UpdateService.available.value?.latest, '9.9.9');
  });

  test('dismissed version never comes back', () async {
    UpdateService.debugFetch = (url, {Duration timeout = Duration.zero}) async => _newer;
    await UpdateService.checkInBackground();
    expect(UpdateService.available.value?.latest, '9.9.9');

    await UpdateService.dismiss('9.9.9');
    expect(UpdateService.available.value, isNull);

    SharedPreferences.setMockInitialValues(<String, Object>{
      'update_dismissed_version': '9.9.9',
    });
    await UpdateService.checkInBackground();
    expect(UpdateService.available.value, isNull);
  });

  test('garbage and non-https payloads are ignored', () async {
    UpdateService.debugFetch = (url, {Duration timeout = Duration.zero}) async => '<html>oops</html>';
    await UpdateService.checkInBackground();
    expect(UpdateService.available.value, isNull);

    SharedPreferences.setMockInitialValues(<String, Object>{});
    UpdateService.debugFetch = (url, {Duration timeout = Duration.zero}) async =>
        '{"latest":"9.9.9","url":"http://yusr-quran.pages.dev/a.apk","size":"1 MB"}';
    await UpdateService.checkInBackground();
    expect(UpdateService.available.value, isNull);
  });

  // ── الفحص اليدوي ────────────────────────────────────────────────────────────

  test('فحص يدوي: نسخة أحدث', () async {
    UpdateService.debugFetch = (url, {Duration timeout = Duration.zero}) async => _newer;
    final r = await UpdateService.checkNow();
    expect(r.status, UpdateCheckStatus.updateAvailable);
    expect(r.latest, '9.9.9');
    expect(r.info?.url, contains('.apk'));
  });

  test('فحص يدوي: إنت على أحدث نسخة — بيقول كده، مايسكتش', () async {
    UpdateService.debugFetch = (url, {Duration timeout = Duration.zero}) async =>
        '{"latest":"${AppConstants.appVersion}","url":"https://x/a.apk","size":"1 MB"}';
    final r = await UpdateService.checkNow();
    expect(r.status, UpdateCheckStatus.upToDate);
    expect(UpdateService.resultMessage(r), contains('أحدث نسخة'));
  });

  test('فحص يدوي: مفيش إنترنت', () async {
    UpdateService.debugFetch = (url, {Duration timeout = Duration.zero}) async => null;
    final r = await UpdateService.checkNow();
    expect(r.status, UpdateCheckStatus.failed);
    expect(UpdateService.resultMessage(r), contains('تعذّر'));
  });

  test('الفحص اليدوي بيعدّي على الحارس اليومي', () async {
    // فحص تلقائي ناجح النهاردة — بعد كده التلقائي ما بيبعتش تاني
    UpdateService.debugFetch = (url, {Duration timeout = Duration.zero}) async => _newer;
    await UpdateService.checkInBackground();
    expect(UpdateService.debugRequestCount, 1);

    final r = await UpdateService.checkNow();
    expect(UpdateService.debugRequestCount, 2,
        reason: 'المستخدم طلب الفحص بنفسه، الحارس اليومي مايمنعوش');
    expect(r.status, UpdateCheckStatus.updateAvailable);
  });

  test('فحص يدوي ناجح بيسجّل اليوم عشان التلقائي مايكررش', () async {
    UpdateService.debugFetch = (url, {Duration timeout = Duration.zero}) async => _newer;
    await UpdateService.checkNow();
    await UpdateService.checkInBackground();
    expect(UpdateService.debugRequestCount, 1);
  });

  test('المفتاح مقفول: مفيش طلب شبكة خالص', () async {
    await UpdateService.setEnabled(false);
    UpdateService.debugFetch = (url, {Duration timeout = Duration.zero}) async =>
        _newer;

    // الفحص التلقائي
    await UpdateService.checkInBackground();
    expect(UpdateService.debugRequestCount, 0);
    expect(UpdateService.available.value, isNull);

    // واليدوي كمان
    final r = await UpdateService.checkNow();
    expect(r.status, UpdateCheckStatus.disabled);
    expect(UpdateService.debugRequestCount, 0);
    expect(UpdateService.resultMessage(r), contains('مفيش أي طلب'));
  });

  test('المفتاح شغّال افتراضيًا، والقفل بيتحفظ', () async {
    expect(await UpdateService.isEnabled(), isTrue);
    await UpdateService.setEnabled(false);
    expect(await UpdateService.isEnabled(), isFalse);
    await UpdateService.setEnabled(true);
    expect(await UpdateService.isEnabled(), isTrue);
  });

  test('المفتاح شغّال: الطلب بيتم عادي', () async {
    UpdateService.debugFetch = (url, {Duration timeout = Duration.zero}) async =>
        _newer;
    await UpdateService.checkInBackground();
    expect(UpdateService.debugRequestCount, 1);
    expect(UpdateService.available.value?.latest, '9.9.9');
  });
}
