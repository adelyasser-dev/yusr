import 'package:flutter_test/flutter_test.dart';
import 'package:khatma_pro/core/utils/arabic_numbers.dart';

void main() {
  test('الأرقام عربية-هندية', () {
    expect(arNum(0), '٠');
    expect(arNum(604), '٦٠٤');
    expect(arNum(2026), '٢٠٢٦');
    expect(arStr('25.2'), '٢٥.٢');
    expect(arStr('2026/12/11'), '٢٠٢٦/١٢/١١');
    expect(arStr('لا أرقام'), 'لا أرقام');
  });

  test('قراءة رقم مكتوب عربي أو لاتيني', () {
    expect(arToInt('٦٠'), 60);
    expect(arToInt('60'), 60);
    expect(arToInt(' ٣٤٢ '), 342);
    expect(arToInt(''), isNull);
    expect(arToInt('ختمة'), isNull);
  });

  test('عدّ الصفحات: واحدة، مثنّى، جمع، مفرد منصوب', () {
    expect(pagesCount(0), '٠ صفحة');
    expect(pagesCount(1), 'صفحة واحدة');
    expect(pagesCount(2), 'صفحتين');
    expect(pagesCount(3), '٣ صفحات');
    expect(pagesCount(10), '١٠ صفحات');
    expect(pagesCount(11), '١١ صفحة');
    expect(pagesCount(604), '٦٠٤ صفحة');
  });

  test('عدّ الختمات: واحدة، مثنّى، جمع، مفرد منصوب', () {
    expect(khatmasCount(0), '٠ ختمة');
    expect(khatmasCount(1), 'ختمة واحدة');
    expect(khatmasCount(2), 'ختمتين');
    expect(khatmasCount(3), '٣ ختمات');
    expect(khatmasCount(10), '١٠ ختمات');
    expect(khatmasCount(11), '١١ ختمة');
    expect(khatmasCount(40), '٤٠ ختمة');
  });

  test('عدّ الأيام', () {
    expect(daysCount(1), 'يوم واحد');
    expect(daysCount(2), 'يومين');
    expect(daysCount(3), '٣ أيام');
    expect(daysCount(10), '١٠ أيام');
    expect(daysCount(11), '١١ يوم');
    expect(daysCount(30), '٣٠ يوم');
  });

  test('الجملة زي ما بتظهر في كارت الختم', () {
    String sentence(int pages, int khatmas) =>
        'خلصت الختمة\nقرأت ${pagesCount(pages)} وأتممت ${khatmasCount(khatmas)}\nجعله الله في ميزان حسناتك';
    expect(sentence(604, 1), contains('قرأت ٦٠٤ صفحة وأتممت ختمة واحدة'));
    expect(sentence(1208, 2), contains('قرأت ١٢٠٨ صفحة وأتممت ختمتين'));
    expect(sentence(1812, 3), contains('قرأت ١٨١٢ صفحة وأتممت ٣ ختمات'));
    expect(sentence(6644, 11), contains('قرأت ٦٦٤٤ صفحة وأتممت ١١ ختمة'));
  });
}
