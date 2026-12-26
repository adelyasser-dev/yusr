import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// فحص ملفات أسباب النزول نفسها قبل أي رسم: مفيش HTML، مفيش مدخل فاضي،
/// وكل ملف سورته مطابقة لاسمه.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ملفات أسباب النزول نضيفة ومطابقة', () {
    final dir = Directory('assets/tafsir/asbab');
    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json'))
        .where((f) => !f.path.endsWith('index.json'))
        .toList();
    expect(files.length, 82, reason: 'عدد سور أسباب النزول');

    var ayahs = 0;
    for (final f in files) {
      final j = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      final surah = j['surah'] as int;
      final expected = int.parse(f.uri.pathSegments.last.replaceAll('.json', ''));
      expect(surah, expected, reason: 'رقم السورة جوه ${f.path}');
      final ayat = j['ayat'] as Map<String, dynamic>;
      expect(ayat, isNotEmpty, reason: 'سورة ${f.path} فاضية');
      for (final e in ayat.entries) {
        final t = e.value as String;
        ayahs++;
        expect(t.trim(), isNotEmpty, reason: 'مدخل فاضي $surah:${e.key}');
        expect(t.contains('<'), isFalse,
            reason: 'وسم HTML فاضل $surah:${e.key}');
        expect(t.contains('&'), isFalse,
            reason: 'كيان HTML فاضل $surah:${e.key}');
        expect(int.parse(e.key), greaterThan(0));
      }
    }
    expect(ayahs, 564, reason: 'إجمالي الآيات اللي ليها سبب');
  });

  test('الفهرس فيه المصدر والنسخة', () {
    final j = jsonDecode(
            File('assets/tafsir/asbab/index.json').readAsStringSync())
        as Map<String, dynamic>;
    final e = (j['editions'] as List).first as Map<String, dynamic>;
    expect(e['name'], 'أسباب نزول القرآن');
    expect(e['source'], contains('quranpedia.net'));
    expect(e['version'], '2026-12-25');
    expect(e['author'], contains('الواحدي'));
  });
}
