import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/adhkar/adhkar_audio_service.dart';
import 'package:khatma_pro/features/adhkar/adhkar_screen.dart';

/// صور من شريط «اسمع الباب كامل» في حالاته: صباح، مساء، وشغّال.
///   flutter test test/visual/adhkar_chapter_shots_test.dart

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

Future<void> _shot(WidgetTester tester, GlobalKey key, String name) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2.0);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('/tmp/adhkar_shots')..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('صور شريط الباب', (tester) async {
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    await tester.binding.setSurfaceSize(const Size(390, 220));

    Future<void> pump(Widget bar, GlobalKey key) async {
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.dark,
            home: Scaffold(backgroundColor: AppColors.bg, body: Center(child: bar)),
          ),
        ),
      ));
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    final k1 = GlobalKey();
    await pump(
        ChapterAudioBar(
            chapterNum: 28,
            variant: null,
            itemIds: const [],
            onSequenceReady: () async => false,
            onFileReady: () async => true,
            onRecordingVariant: () async => null),
        k1);
    await _shot(tester, k1, 'chapter_bar_normal');

    for (final v in ['am', 'pm']) {
      final k2 = GlobalKey();
      await pump(
          ChapterAudioBar(
              chapterNum: 27,
              variant: v,
              itemIds: const ['hisn/h-027/1'],
              onSequenceReady: () async => false,
              onFileReady: () async => true,
              onRecordingVariant: () async => 'mixed'),
          k2);
      await _shot(tester, k2, 'chapter_bar_ch27_$v');
    }

    // Chapter 27 with the new accurate partial-coverage note.
    for (final v in ['am', 'pm']) {
      final k = GlobalKey();
      await pump(
          ChapterAudioBar(
              chapterNum: 27,
              variant: v,
              itemIds: const ['hisn/h-027/1'],
              debugPartialItems: true,
              onSequenceReady: () async => false,
              onFileReady: () async => true,
              onRecordingVariant: () async => 'mixed'),
          k);
      await _shot(tester, k, 'chapter_partial_' + v);
    }

    // OpenDua sequences: morning and evening tabs with their own label.
    for (final v in ['am', 'pm']) {
      final k = GlobalKey();
      await pump(
          ChapterAudioBar(
              chapterNum: 27,
              variant: v,
              itemIds: const ['hisn/h-027/1'],
              onSequenceReady: () async => true,
              onSequencePlay: () async => true,
              onFileReady: () async => true,
              onRecordingVariant: () async => 'mixed'),
          k);
      await _shot(tester, k, 'chapter_seq_' + v);
    }

    AdhkarAudioService.playingNum.value = 28;
    final k3 = GlobalKey();
    await pump(
        ChapterAudioBar(
            chapterNum: 28,
            variant: null,
            itemIds: const [],
            onSequenceReady: () async => false,
            onFileReady: () async => true,
            onRecordingVariant: () async => null),
        k3);
    await _shot(tester, k3, 'chapter_bar_playing');
    AdhkarAudioService.playingNum.value = null;
  });
}
