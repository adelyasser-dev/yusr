import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/features/prayer/adhan_voices.dart';
import 'package:khatma_pro/shared/services/notification_service.dart';

void main() {
  test('الفجر بيتعرف من اسم الصلاة', () {
    expect(NotificationService.isFajr('الفجر'), isTrue);
    expect(NotificationService.isFajr('fajr'), isTrue);
    expect(NotificationService.isFajr('الظهر'), isFalse);
    expect(NotificationService.isFajr('المغرب'), isFalse);
  });

  test('من غير اختيار مخصوص: الفجر بياخد نفس صوت باقي الصلوات', () {
    expect(NotificationService.adhanFajrKey, NotificationService.fajrSameKey);
    expect(NotificationService.fajrAdhan.key,
        NotificationService.currentAdhan.key);
    expect(NotificationService.soundFor('الفجر').key,
        NotificationService.soundFor('العصر').key);
  });

  test('كل خيار أذان له قناة إشعار لوحده', () {
    final ids = NotificationService.adhanOptions.map((o) => o.channelId).toSet();
    expect(ids.length, NotificationService.adhanOptions.length);
    for (final o in NotificationService.adhanOptions) {
      expect(o.kind, AdhanKind.adhan);
    }
  });

  test('مفيش تسجيل إقامة في التطبيق لحد دلوقتي — والبنية موجودة', () {
    expect(NotificationService.iqamaOptions, isEmpty);
  });

  test('الصوت المدمج مالوش ملف، والمكتبة ليها مسار ملف', () {
    for (final o in NotificationService.adhanOptions) {
      expect(o.filePath, isNull);
      expect(o.libraryId, isNull);
    }
    const lib = AdhanOption(
        key: 'lib_x',
        label: 'من المكتبة',
        rawName: 'adhan_short',
        filePath: '/data/app/adhan_voices/x.mp3',
        libraryId: 'x');
    expect(lib.filePath, isNotNull);
    expect(lib.channelId, isNot(contains('current')));
  });

  test('الفهرس بقايمة إقامة فاضية مايكسرش', () {
    final list = AdhanVoices.parseCatalog('{"version":1,"voices":[]}');
    expect(list, isEmpty);
    expect(list.where((v) => v.kind == AdhanVoiceKind.iqama), isEmpty);
  });
}
