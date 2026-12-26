import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'package:khatma_pro/features/adhkar/adhkar_audio_service.dart';
import 'package:khatma_pro/features/adhkar/adhkar_screen.dart';

/// تشغيل الباب كله جانب تشغيل الذكر الواحد: الملف الأصلي زي ما هو،
/// والنسخة اللي التسجيل بيقراها (باب ٢٧ = صباح) مابتتقدمش في غيرها.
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
    tmp = await Directory.systemTemp.createTemp('adhkar_chapter_play');
    PathProviderPlatform.instance = _FakePathProvider(tmp.path);
    AdhkarAudioService.debugReset();
    // ملفات الأبواب هي تسجيل باب الدريهم: بتشتغل في حزمته بس.
    AdhkarAudioService.activePack.value = AdhkarAudioService.packDuraihim;
  });

  tearDown(() async {
    AdhkarAudioService.debugReset();
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  Future<void> writeChapterFile(int num) async {
    final m = await AdhkarAudioService.manifest();
    final c = m.byNumber(num)!;
    final f = await AdhkarAudioService.fileFor(c);
    await f.parent.create(recursive: true);
    await f.writeAsBytes(List<int>.filled(c.bytes, 0));
  }

  test('نسخة التسجيل: باب ٢٧ مختلط، وغيره من غير قيد', () async {
    expect(await AdhkarAudioService.chapterAudioVariant(27), 'mixed');
    expect(await AdhkarAudioService.chapterAudioVariant(28), isNull);
    // الباب اللي مش في المانيفست مالهوش نسخة مسجّلة.
    expect(await AdhkarAudioService.chapterAudioVariant(72), isNull);
  });

  test('الباب كله مابيتشغّلش قبل ما الملف يكون متحمّل', () async {
    expect(await AdhkarAudioService.canPlayChapter(27, 'am'), isFalse);
    expect(await AdhkarAudioService.canPlayChapter(28, null), isFalse);
  });

  test('باب ٢٧: مفيش تشغيل كامل (مختلط)، وباب ٢٨ في أي نسخة', () async {
    await writeChapterFile(27);
    await writeChapterFile(28);
    expect(await AdhkarAudioService.canPlayChapter(27, 'am'), isFalse);
    expect(await AdhkarAudioService.canPlayChapter(27, 'pm'), isFalse);
    // باب عادي من غير نسخ: التشغيل الكامل متاح.
    expect(await AdhkarAudioService.canPlayChapter(28, null), isTrue);
    expect(await AdhkarAudioService.canPlayChapter(28, 'pm'), isTrue);
  });

  Future<void> pumpBar(
    WidgetTester tester, {
    required bool ready,
    String? recordingVariant,
    String? variant,
    bool seqReady = false,
    List<int> plays = const [],
    int seqPlays = 0,
    int chapterNum = 27,
  }) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ChapterAudioBar(
          chapterNum: chapterNum,
          variant: variant,
          itemIds: const ['hisn/h-027/1'],
          onSequenceReady: () async => seqReady,
          onSequencePlay: () async {
            seqPlays++;
            return true;
          },
          onFileReady: () async => ready,
          onRecordingVariant: () async => recordingVariant,
          onPlay: (n) async {
            plays.add(n);
            return true;
          },
          onStop: () async {},
        ),
      ),
    ));
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  testWidgets('الملف متحمّل: زرار «اسمع الباب كامل» بيشغّل الباب مرة واحدة',
      (tester) async {
    final plays = <int>[];
    await pumpBar(tester, ready: true, plays: plays);
    expect(find.text('اسمع الباب كامل'), findsOneWidget);
    await tester.tap(find.text('اسمع الباب كامل'));
    await tester.pump();
    expect(plays, [27]);
  });

  testWidgets('الملف مش متحمّل: الزرار ظاهر وبيقول إن الصوت مش متحمّل',
      (tester) async {
    await pumpBar(tester, ready: false);
    expect(find.text('اسمع الباب كامل'), findsNothing);
    // الزرار مابيختفيش: بيقول الحقيقة وبيودّي على التحميل.
    expect(find.text('شغّل الأذكار كلها مرة واحدة'), findsOneWidget);
    expect(find.text('الصوت مش متحمّل'), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is TextButton), findsOneWidget);
  });

  testWidgets('باب ٢٧ مختلط: الزرار شغّال، والكلام جنبه بيقول إن فيه النسختين',
      (tester) async {
    for (final v in ['am', 'pm']) {
      await pumpBar(tester, ready: true, recordingVariant: 'mixed', variant: v);
      expect(find.text('اسمع الباب كامل'), findsOneWidget);
      expect(find.text('فيه الصبح والمساء'), findsOneWidget);
      expect(find.textContaining('مفيش تشغيل'), findsNothing);
    }
  });

  testWidgets('سلسلة OpenDua متاحة: «اسمع الصباح كامل» بصوت محمد جمعة',
      (tester) async {
    await pumpBar(tester, ready: true, variant: 'am', seqReady: true);
    expect(find.text('اسمع الصباح كامل'), findsOneWidget);
    expect(find.textContaining('محمد جمعة'), findsOneWidget);
    expect(find.textContaining('نسخة الصباح ونسخة المساء'), findsNothing);
    await tester.tap(find.text('اسمع الصباح كامل'));
    await tester.pump();
  });

  testWidgets('سلسلة المساء متاحة: «اسمع المساء كامل»', (tester) async {
    await pumpBar(tester, ready: true, variant: 'pm', seqReady: true);
    expect(find.text('اسمع المساء كامل'), findsOneWidget);
    expect(find.text('اسمع الصباح كامل'), findsNothing);
  });

  testWidgets('باب من غير نسخ: التشغيل الكامل متاح', (tester) async {
    await pumpBar(tester, ready: true, recordingVariant: null, variant: null);
    expect(find.text('اسمع الباب كامل'), findsOneWidget);
    expect(find.textContaining('مفيش تشغيل'), findsNothing);
  });

  testWidgets('وهو شغّال: الزرار بيتحوّل لإيقاف', (tester) async {
    AdhkarAudioService.playingNum.value = 27;
    await pumpBar(tester, ready: true);
    expect(find.text('إيقاف'), findsOneWidget);
    expect(find.text('اسمع الباب كامل'), findsNothing);
    AdhkarAudioService.playingNum.value = null;
  });
}
