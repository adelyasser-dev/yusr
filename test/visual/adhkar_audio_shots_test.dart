import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/adhkar/adhkar_audio_service.dart';
import 'package:khatma_pro/features/adhkar/adhkar_audio_sheet.dart';
import 'package:khatma_pro/features/adhkar/adhkar_screen.dart';
import 'package:khatma_pro/features/adhkar/adhkar_service.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/day_boundary.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

class _FakePathProvider extends PathProviderPlatform {
  final String dir;
  _FakePathProvider(this.dir);
  @override
  Future<String?> getApplicationSupportPath() async => dir;
}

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
    print('SHOT ${dir.path}/$name.png ${img.width}x${img.height}');
  });
}

late AppState state;

Widget _wrap(Widget child, GlobalKey key) => RepaintBoundary(
      key: key,
      child: ChangeNotifierProvider<AppState>.value(
        value: state,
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
      ),
    );

void main() {
  late Directory tmp;

  setUpAll(() async {
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font(
        'IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font(
        'IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    SharedPreferences.setMockInitialValues(<String, Object>{
      'app_settings': jsonEncode(AppSettings().toJson()),
    });
    await StorageService.init();
    DayBoundary.debugReset();
    DayBoundary.setLocation(30.0444, 31.2357);
    await AdhkarService.load();
    state = AppState();
    await state.init();
  });

  setUp(() async {
    AppColors.palette = AppPalette.dark;
    tmp = await Directory.systemTemp.createTemp('adhkar_shots');
    PathProviderPlatform.instance = _FakePathProvider(tmp.path);
    AdhkarAudioService.debugReset();
  });

  Future<void> settle(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 40 && !done(); i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 40));
    }
  }

  Future<void> openSheet(WidgetTester tester, GlobalKey key) async {
    tester.view.physicalSize = const Size(393, 852) * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() => AdhkarAudioService.manifest());
    await tester.pumpWidget(_wrap(
        Builder(
            builder: (ctx) => Scaffold(
                  body: Center(
                    child: TextButton(
                        onPressed: () => showAdhkarAudioSheet(ctx),
                        child: const Text('open')),
                  ),
                )),
        key));
    await tester.pump();
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await settle(tester,
        () => find.byType(CircularProgressIndicator).evaluate().isEmpty);
  }

  testWidgets('sheet switches to Duraihim in place', (tester) async {
    final key = GlobalKey();
    // حالة الصوت بتاعة الأبواب بتتصفّر: الاختبار ده عن التبديل نفسه.
    AdhkarAudioService.state.value = AdhkarAudioState.empty;
    await openSheet(tester, key);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    await tester.tap(find.text('حمد الدريهم'));
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)));
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.textContaining('بصوت حمد الدريهم'), findsOneWidget);
    expect(find.textContaining('تحميل حزمة محمد جمعة'), findsNothing);
    expect(find.text('أذكار الصباح والمساء بصوت محمد جمعة'), findsNothing);
    await _shot(tester, key, 'audio_sheet_duraihim');

    await tester.tap(find.text('محمد جمعة'));
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)));
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.textContaining('بصوت محمد جمعة'), findsOneWidget);
    await _shot(tester, key, 'audio_sheet_back_to_jumah');
  });

  testWidgets('sheet idle', (tester) async {
    final key = GlobalKey();
    await openSheet(tester, key);
    await _shot(tester, key, 'audio_sheet_idle');
  });

  testWidgets('sheet downloading', (tester) async {
    final key = GlobalKey();
    await openSheet(tester, key);
    AdhkarAudioService.state.value = const AdhkarAudioState(
      phase: AdhkarAudioPhase.downloading,
      doneBytes: 22 * 1024 * 1024,
      totalBytes: 57649239,
      doneFiles: 48,
      totalFiles: 131,
      currentTitle: 'أَذْكَارُ الصَّبَاحِ',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await _shot(tester, key, 'audio_sheet_downloading');
  });

  testWidgets('sheet ready', (tester) async {
    final key = GlobalKey();
    await openSheet(tester, key);
    AdhkarAudioService.state.value = const AdhkarAudioState(
      phase: AdhkarAudioPhase.ready,
      doneBytes: 57649239,
      totalBytes: 57649239,
      doneFiles: 131,
      totalFiles: 131,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await _shot(tester, key, 'audio_sheet_ready');
  });

  testWidgets('adhkar chapter with play button', (tester) async {
    final key = GlobalKey();
    await tester.runAsync(() async {
      final m = await AdhkarAudioService.manifest();
      final c = m.byNumber(1)!;
      final f = await AdhkarAudioService.fileFor(c);
      await f.parent.create(recursive: true);
      await f.writeAsBytes(List<int>.filled(c.bytes, 0));
    });
    tester.view.physicalSize = const Size(393, 852) * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final collection = AdhkarService.collections
        .firstWhere((c) => c.groups.any((g) => g.number == 1));
    final group = collection.groups.firstWhere((g) => g.number == 1);
    await tester.pumpWidget(_wrap(
        AdhkarItemsScreen(collection: collection, group: group),
        key));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await settle(tester,
        () => find.byType(CircularProgressIndicator).evaluate().isEmpty);
    await _shot(tester, key, 'adhkar_chapter_play');
  });
}
