import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'package:khatma_pro/features/adhkar/adhkar_audio_service.dart';
import 'package:khatma_pro/features/adhkar/adhkar_screen.dart';

/// صوت الأذكار: المانيفست، ومطابقة الأبواب، والحالة من على القرص.
class _FakePathProvider extends PathProviderPlatform {
  final String dir;
  _FakePathProvider(this.dir);

  @override
  Future<String?> getApplicationSupportPath() async => dir;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('adhkar_audio_test');
    PathProviderPlatform.instance = _FakePathProvider(tmp.path);
    AdhkarAudioService.debugReset();
  });

  tearDown(() async {
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  test('المانيفست: ١٣١ باب، ومجموع الأحجام مطابق', () async {
    final m = await AdhkarAudioService.manifest();
    expect(m.chapters.length, 131);
    expect(m.reciter, contains('حمد الدريهم'));
    expect(m.publisher, 'IslamHouse.com');
    expect(m.itemUrl, contains('islamhouse.com/ar/audios/263352'));
    expect(m.licence, contains('بدون تعديل'));
    expect(m.totalBytes, greaterThan(50 * 1024 * 1024));
    expect(m.totalBytes, lessThan(60 * 1024 * 1024));
    expect(m.chapters.fold<int>(0, (a, c) => a + c.bytes), m.totalBytes);
    // كل رابط https على سيرفر IslamHouse نفسه، ومفيش تكرار.
    final urls = <String>{};
    final nums = <int>{};
    for (final c in m.chapters) {
      expect(c.url, startsWith('https://d1.islamhouse.com/'));
      expect(c.url, endsWith('.mp3'));
      expect(c.bytes, greaterThan(50000));
      expect(urls.add(c.url), isTrue, reason: 'رابط مكرر ${c.url}');
      expect(nums.add(c.num), isTrue, reason: 'باب مكرر ${c.num}');
    }
  });

  test('الأبواب اللي مش متأكدين من مطابقتها مش موجودة (مش مخمّنة)', () async {
    final m = await AdhkarAudioService.manifest();
    // الباب ٧٢ عنوانه في الكتاب مختلف عن عنوان التسجيل، فمااتحطّش.
    expect(m.byNumber(72), isNull);
    // وأول باب في الكتاب (الاستيقاظ) متطابق.
    final first = m.byNumber(1);
    expect(first, isNotNull);
    expect(first!.chapterId, 'h-001');
    expect(m.byNumber(999), isNull);
    expect(m.byNumber(null), isNull);
  });

  test('الحالة: مفيش ملفات = مش متحمّل، وملف بالحجم الصح = متاح', () async {
    final m = await AdhkarAudioService.manifest();
    final c = m.chapters.first;
    expect(await AdhkarAudioService.isReady(c), isFalse);
    final st = await AdhkarAudioService.refresh();
    expect(st.phase, AdhkarAudioPhase.idle);
    expect(st.doneFiles, 0);
    expect(st.totalFiles, 131);

    // ملف بالحجم اللي في المانيفست بالظبط = متاح.
    final f = await AdhkarAudioService.fileFor(c);
    await f.parent.create(recursive: true);
    await f.writeAsBytes(List<int>.filled(c.bytes, 0));
    expect(await AdhkarAudioService.isReady(c), isTrue);

    // ملف ناقص = مش متاح (هيتحمّل تاني).
    await f.writeAsBytes(List<int>.filled(c.bytes ~/ 2, 0));
    expect(await AdhkarAudioService.isReady(c), isFalse);
  });

  testWidgets('زرار الذكر في حزمة الدريهم للذكر المتأكد منه بس',
      (tester) async {
    AdhkarAudioService.activePack.value = AdhkarAudioService.packDuraihim;
    await tester.runAsync(() async {
      final m = await AdhkarAudioService.manifest();
      final c = m.byNumber(27)!;
      final f = await AdhkarAudioService.fileFor(c);
      await f.parent.create(recursive: true);
      await f.writeAsBytes(List<int>.filled(c.bytes, 0));
    });
    Future<void> pumpButton(String itemId) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: KeyedSubtree(
                key: UniqueKey(), child: DhikrAudioButton(itemId: itemId))),
      ));
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 40));
      }
    }

    // الملف موجود والمدى متأكد منه (الذكر ٥): الزر ظاهر
    await pumpButton('hisn/h-027/5');
    expect(find.text('اسمع الذكر'), findsOneWidget);
    // وذكر تاني مداه مش متأكد منه: مفيش أي زرار
    await pumpButton('hisn/h-027/1');
    expect(find.text('اسمع الذكر'), findsNothing);
    expect(find.byKey(const Key('adhkarAudioPlay')), findsNothing);
    AdhkarAudioService.activePack.value = AdhkarAudioService.packJumah;
  });
}
