import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/prayer/adhan_voices.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/features/settings/adhan_voice_screen.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _font(
        'IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });
  setUp(() => AppColors.palette = AppPalette.dark);

  Future<AppState> boot() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    final s = AppState();
    await s.init();
    return s;
  }

  Future<void> shot(WidgetTester tester, GlobalKey key, String name) async {
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2.2);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory('/tmp/adhan_shots')..createSync(recursive: true);
      File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      print('SHOT ${dir.path}/$name.png');
    });
  }

  testWidgets('شاشة صوت باقي الصلوات وشاشة الفجر منفصلين', (tester) async {
    final sha = 'a' * 64;
    AdhanVoices.debugCatalog = <AdhanVoice>[
      AdhanVoice(id: 'alafasy_1', label: 'مشاري راشد العفاسي — الكويت',
          kind: AdhanVoiceKind.adhan, seconds: 241, bytes: 1931082,
          sha256: sha, url: 'https://e/a.mp3'),
      AdhanVoice(id: 'abdulbasit_1', label: 'عبد الباسط عبد الصمد — مصر',
          kind: AdhanVoiceKind.adhan, seconds: 245, bytes: 489872,
          sha256: sha, url: 'https://e/b.mp3'),
      AdhanVoice(id: 'fajr_cairo', label: 'أذان الفجر — القاهرة (مصر)',
          kind: AdhanVoiceKind.fajr, seconds: 246, bytes: 495158,
          sha256: sha, url: 'https://e/f.mp3'),
      AdhanVoice(id: 'fajr_makki', label: 'أذان الفجر — الحرم المكي',
          kind: AdhanVoiceKind.fajr, seconds: 223, bytes: 450002,
          sha256: sha, url: 'https://e/g.mp3'),
    ];
    final state = await boot();

    Widget wrap(Widget child, GlobalKey key) =>
        ChangeNotifierProvider<AppState>.value(
          value: state,
          child: MaterialApp(
            theme: AppTheme.dark,
            debugShowCheckedModeBanner: false,
            locale: const Locale('ar'),
            supportedLocales: const <Locale>[Locale('ar')],
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: RepaintBoundary(key: key, child: child),
          ),
        );

    final k1 = GlobalKey();
    await tester.pumpWidget(wrap(const AdhanVoiceScreen(fajr: false), k1));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pump();
    expect(find.text('صوت باقي الصلوات'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, -420));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    // ignore: avoid_print
    print('DIAG normal: alafasy=${find.text('مشاري راشد العفاسي — الكويت').evaluate().length}'
        ' fajr=${find.text('أذان الفجر — القاهرة (مصر)').evaluate().length}');
    await shot(tester, k1, 'adhan_screen_normal');

    final k2 = GlobalKey();
    await tester.pumpWidget(wrap(const AdhanVoiceScreen(fajr: true), k2));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pump();
    expect(find.text('صوت أذان الفجر'), findsOneWidget);
    expect(find.text('نفس صوت باقي الصلوات'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, -420));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    // ignore: avoid_print
    print('DIAG fajr: alafasy=${find.text('مشاري راشد العفاسي — الكويت').evaluate().length}'
        ' fajr=${find.text('أذان الفجر — القاهرة (مصر)').evaluate().length}');
    await shot(tester, k2, 'adhan_screen_fajr');
  });
}
