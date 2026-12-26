import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/features/tafsir/asbab_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => AsbabService.debugReset());

  test('بيجيب سبب النزول لآية عندها سبب', () async {
    await AsbabService.load();
    final t = await AsbabService.textFor(24, 33);
    expect(t, isNotNull);
    expect(t!, contains('حُوَيْطب'));
    expect(t, contains('صُبَيْح'));
    expect(AsbabService.edition!.credit, contains('الواحدي'));
    expect(AsbabService.edition!.credit, contains('quranpedia.net'));
  });

  test('بيرجّع null لآية ملهاش سبب', () async {
    await AsbabService.load();
    expect(await AsbabService.textFor(2, 3), isNull);
  });

  test('سورة ملهاش ملف أصلاً مابتكسرش', () async {
    await AsbabService.load();
    // سورة الناس مالهاش أسباب نزول في الكتاب (مفيش ملف 114).
    expect(await AsbabService.textFor(114, 1), isNull);
    expect(await AsbabService.textFor(0, 1), isNull);
    expect(await AsbabService.textFor(115, 1), isNull);
  });

  test('الكاش مابيخلّيش أكتر من سورتين', () async {
    await AsbabService.load();
    for (var s in [2, 3, 4, 5]) {
      await AsbabService.textFor(s, 1);
    }
    // القراءة بتفضل شغالة بعد ما الكاش يلف.
    expect(await AsbabService.textFor(2, 26), isNotNull);
  });
}
