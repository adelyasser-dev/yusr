import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/features/prayer/adhan_voices.dart';

final _sha = 'a' * 64;

void main() {
  test('فهرس الأصوات بيتقرا: اسم ونوع ومدة وحجم وبصمة', () {
    final list = AdhanVoices.parseCatalog('''
    {"voices":[
      {"id":"alafasy_1","label":"مشاري راشد العفاسي","kind":"adhan","seconds":241,
       "bytes":1931082,"sha256":"$_sha","url":"https://example.com/a.mp3"},
      {"id":"fajr_cairo","label":"أذان الفجر — القاهرة","kind":"fajr","seconds":246,
       "bytes":495158,"sha256":"$_sha","url":"https://example.com/f.mp3"},
      {"id":"iqama_1","label":"إقامة","kind":"iqama","seconds":70,
       "bytes":300000,"sha256":"$_sha","url":"https://example.com/i.mp3"}
    ]}''');
    expect(list, hasLength(3));
    expect(list[0].kind, AdhanVoiceKind.adhan);
    expect(list[1].kind, AdhanVoiceKind.fajr);
    expect(list[2].kind, AdhanVoiceKind.iqama);
    expect(list[0].seconds, 241);
    expect(list[1].bytes, 495158);
  });

  test('سطر ناقص أو بصمة غلط بيتشال من الفهرس', () {
    final list = AdhanVoices.parseCatalog('''
    {"voices":[
      {"id":"x","label":"بدون بصمة","kind":"adhan","seconds":10,"bytes":1000,
       "url":"https://example.com/x.mp3"},
      {"id":"y","label":"بدون رابط","kind":"adhan","seconds":10,"bytes":1000,
       "sha256":"$_sha"},
      {"id":"z","label":"سليم","kind":"adhan","seconds":10,"bytes":1000,
       "sha256":"$_sha","url":"https://example.com/z.mp3"}
    ]}''');
    expect(list.map((v) => v.id), <String>['z']);
  });

  test('فهرس تالف مابيكسرش الشاشة', () {
    expect(AdhanVoices.parseCatalog('not json'), isEmpty);
    expect(AdhanVoices.parseCatalog('{}'), isEmpty);
    expect(AdhanVoices.parseCatalog('{"voices":"x"}'), isEmpty);
  });

  test('نوع غير معروف بيتعامل كأذان عادي، ومفيش تسجيل بيتحسب إقامة بالغلط', () {
    final list = AdhanVoices.parseCatalog('''
    {"voices":[{"id":"m","label":"مسجد","kind":"weird","seconds":10,"bytes":10,
      "sha256":"$_sha","url":"https://example.com/m.mp3"}]}''');
    expect(list.single.kind, AdhanVoiceKind.adhan);
  });
}
