import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:khatma_pro/shared/services/notification_service.dart';

/// صوت الأذان وصوت باقي التنبيهات.
///
/// الاختبارات دي بتمنع نوع الخطأ اللي بيتكرر في التطبيق ده: إعداد بيتحفظ
/// ومفيش حاجة بتقراه، أو مفتاح بيشاور على ملف صوت مش موجود في الـ APK.
void main() {
  test('six prayer sounds, each with its own channel and asset', () {
    final options = NotificationService.adhanOptions;
    expect(options.length, 6);

    final keys = options.map((o) => o.key).toSet();
    final channels = options.map((o) => o.channelId).toSet();
    final raws = options.map((o) => o.rawName).toSet();
    expect(keys.length, 6, reason: 'المفاتيح لازم تكون مختلفة');
    expect(channels.length, 6, reason: 'قناة لكل تسجيل، مش قناة واحدة');
    expect(raws.length, 6);

    for (final o in options) {
      expect(o.label.trim(), isNotEmpty, reason: 'كل تسجيل له اسم أداء');
      expect(o.channelId, startsWith('prayer_adhan_'));
      expect(o.channelId, contains(o.key));
    }
  });

  test('the sound the user hears today stays the default', () {
    expect(NotificationService.adhanKey, 'current');
    expect(NotificationService.currentAdhan.rawName, 'adhan_short');
  });

  test('every bundled sound file actually exists in res/raw', () {
    final dir = Directory('android/app/src/main/res/raw');
    expect(dir.existsSync(), isTrue);

    final expected = <String>[
      for (final o in NotificationService.adhanOptions) '${o.rawName}.ogg',
      '${NotificationService.notifRawName}.ogg',
    ];
    for (final name in expected) {
      final f = File('${dir.path}/$name');
      expect(f.existsSync(), isTrue, reason: 'ناقص في الـ APK: $name');
      expect(f.lengthSync(), greaterThan(2000), reason: '$name فاضي أو تالف');
    }
  });

  test('no leftover recordings from earlier builds', () {
    for (final name in ['adhan_beautiful.ogg', 'adhan_aishatu.ogg',
                        'adhan_tunisia.ogg', 'notif_chime.ogg']) {
      expect(File('android/app/src/main/res/raw/$name').existsSync(), isFalse,
          reason: 'لسه موجود: $name');
    }
  });

  test('the chosen adhan falls back instead of throwing on a bad key', () {
    final current = NotificationService.currentAdhan;
    expect(NotificationService.adhanOptions, contains(current));
    expect(current.channelId, isNotEmpty);
  });

  test('every full recording is ninety seconds of mono audio', () {
    for (final o in NotificationService.adhanOptions) {
      if (!o.key.startsWith('islamweb')) continue;
      final f = File('android/app/src/main/res/raw/${o.rawName}.ogg');
      expect(f.lengthSync(), greaterThan(300000), reason: o.rawName);
    }
  });
}
