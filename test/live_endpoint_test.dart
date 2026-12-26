import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:khatma_pro/core/constants/app_constants.dart';
import 'package:khatma_pro/shared/services/net/net.dart';
import 'package:khatma_pro/shared/services/update_service.dart';

/// عقد الموقع الحقيقي. بيتشغّل بالشبكة، مش محاكاة.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    UpdateService.available.value = null;
    UpdateService.debugRequestCount = 0;
    UpdateService.debugFetch = null;
  });

  test('the live endpoint answers the agreed shape', () async {
    final body = await httpGetText(UpdateService.endpoint,
        timeout: const Duration(seconds: 8));
    expect(body, isNotNull, reason: 'no answer from ${UpdateService.endpoint}');
    print('LIVE PAYLOAD: $body');
    final map = body!;
    expect(map.contains('"latest"'), isTrue);
    expect(map.contains('"url"'), isTrue);
    expect(map.contains('https://'), isTrue);
  });

  test('installed version vs the live file', () async {
    await UpdateService.checkInBackground();
    expect(UpdateService.debugRequestCount, 1);
    final info = UpdateService.available.value;
    print('notice: ${info == null ? "none" : info.latest}');
    if (info != null) {
      expect(UpdateService.isNewer(info.latest, AppConstants.appVersion), isTrue);
    } else {
      expect(info, isNull);
    }
  });

  test('a newer live-shaped payload raises the screen', () async {
    // الرقم بيتحسب من نسخة التطبيق نفسه، مش مكتوب بثبات: الاختبار بيسأل
    // «نسخة أحدث بتظهر؟» ومش المفروض يفشل كل ما نرفع النسخة.
    final parts = AppConstants.appVersion.split('.');
    final newer = '${parts[0]}.${parts[1]}.${int.parse(parts[2]) + 1}';
    UpdateService.debugFetch = (url, {Duration timeout = Duration.zero}) async =>
        '{"latest":"$newer","url":"https://yusr-quran.pages.dev/yusr-$newer.apk","size":"13.9 MB"}';
    await UpdateService.checkInBackground();
    expect(UpdateService.available.value?.latest, newer);
    expect(UpdateService.available.value?.size, '13.9 MB');
  });
}
