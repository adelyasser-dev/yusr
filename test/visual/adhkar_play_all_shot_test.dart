import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/adhkar/adhkar_screen.dart';

/// شريط التشغيل الكامل في حالته التالتة: الصوت مش متحمّل. الزرار بيفضل
/// ظاهر، بيقول الحقيقة، وبيودّي على التحميل — بدل ما يختفي.
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

Future<void> _shot(WidgetTester tester, GlobalKey key, String name,
    {double pixelRatio = 2.75}) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: pixelRatio);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('/tmp/adhkar_audio_shots')..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    // ignore: avoid_print
    print('SHOT ${dir.path}/$name.png ${img.width}x${img.height}');
  });
}

Widget _wrap(Widget child, GlobalKey key) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        theme: AppTheme.dark,
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, c) => Directionality(
          textDirection: TextDirection.rtl,
          child: c ?? const SizedBox.shrink(),
        ),
        home: child,
      ),
    );

void main() {
  setUpAll(() async {
    await _font(
        'IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  setUp(() => AppColors.palette = AppPalette.dark);

  Widget bar({
    required bool seq,
    required bool file,
    String? variant = 'am',
  }) =>
      Scaffold(
        backgroundColor: AppColors.bg,
        body: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(top: 24),
            child: ChapterAudioBar(
              chapterNum: 27,
              variant: variant,
              itemIds: const ['hisn/h-027/1', 'hisn/h-027/2'],
              onSequenceReady: () async => seq,
              onSequencePlay: () async => true,
              onFileReady: () async => file,
              onRecordingVariant: () async => null,
              onPlay: (_) async => true,
              onStop: () async {},
            ),
          ),
        ),
      );

  testWidgets('الصوت مش متحمّل: الزرار بيقول كده وبيودّي على التحميل',
      (tester) async {
    final key = GlobalKey();
    tester.view.physicalSize = const Size(393, 160) * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(bar(seq: false, file: false), key));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('شغّل الأذكار كلها مرة واحدة'), findsOneWidget);
    expect(find.text('الصوت مش متحمّل'), findsOneWidget);
    await _shot(tester, key, 'adhkar_play_all_download');
  });

  testWidgets('الصوت متحمّل: الزرار بيشغّل الأذكار ورا بعض', (tester) async {
    final key = GlobalKey();
    tester.view.physicalSize = const Size(393, 160) * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(bar(seq: true, file: false), key));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('اسمع الصباح كامل'), findsOneWidget);
    expect(find.text('بصوت محمد جمعة'), findsOneWidget);
    await _shot(tester, key, 'adhkar_play_all_ready');
  });

  // باب ٢٧: الملف فيه الصبح والمساء مع بعض. الزرار شغّال، والكلام جنبه
  // بيقول الحقيقة — بدل سطر «مفيش تشغيل هنا».
  testWidgets('ملف فيه النسختين: الزرار شغّال ومكتوب جنبه', (tester) async {
    final key = GlobalKey();
    tester.view.physicalSize = const Size(393, 160) * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(
        Scaffold(
          backgroundColor: AppColors.bg,
          body: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.only(top: 24),
              child: ChapterAudioBar(
                chapterNum: 27,
                variant: 'am',
                itemIds: const ['hisn/h-027/1', 'hisn/h-027/2'],
                onSequenceReady: () async => false,
                onSequencePlay: () async => true,
                onFileReady: () async => true,
                onRecordingVariant: () async => 'mixed',
                onPlay: (_) async => true,
                onStop: () async {},
              ),
            ),
          ),
        ),
        key));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('اسمع الباب كامل'), findsOneWidget);
    expect(find.text('فيه الصبح والمساء'), findsOneWidget);
    await _shot(tester, key, 'adhkar_play_all_mixed');
  });
}
