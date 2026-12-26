import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/adhkar/adhkar_meaning_sheet.dart';
import 'package:khatma_pro/features/adhkar/adhkar_service.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// شيت «المعنى والفضل» — أول عيّنة من باب أذكار الصباح والمساء.
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

Future<void> _shot(WidgetTester tester, GlobalKey key, String name,
    {double pixelRatio = 2.6}) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: pixelRatio);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('/tmp/meaning_shots')..createSync(recursive: true);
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
        home: Scaffold(backgroundColor: AppColors.bg, body: child),
      ),
    );

void main() {
  setUpAll(() async {
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font(
        'IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    await AdhkarService.load();
  });

  setUp(() => AppColors.palette = AppPalette.dark);

  test('المعنى والدرجة بيركبوا على أذكار الصباح', () {
    final col = AdhkarService.collections.firstWhere((c) => c.id == 'hisn');
    final g = col.groups.firstWhere((g) => g.number == 27);
    final item = g.items.firstWhere((i) => i.id == 'hisn/h-027/1');
    expect(item.meaning, isNotNull);
    expect(item.grade, 'صحيح');
    expect(item.fadl, contains('أُجير من الجن'));
    expect(item.source, contains('الحاكم'));
  });

  testWidgets('رندر شيت المعنى والفضل', (tester) async {
    final col = AdhkarService.collections.firstWhere((c) => c.id == 'hisn');
    final g = col.groups.firstWhere((g) => g.number == 27);
    final item = g.items.firstWhere((i) => i.id == 'hisn/h-027/1');
    final key = GlobalKey();
    tester.view.physicalSize = const Size(393, 780) * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(
        Align(
            alignment: Alignment.bottomCenter,
            child: AdhkarMeaningSheet(item: item)),
        key));
    await _shot(tester, key, 'meaning_sheet_027_1');
    expect(find.text('المعنى والفضل'), findsOneWidget);
    expect(find.text('صحيح'), findsOneWidget);
  });

  testWidgets('رندر شيت من غير فضل — أذكار بعد السلام', (tester) async {
    final col = AdhkarService.collections.firstWhere((c) => c.id == 'hisn');
    final g = col.groups.firstWhere((g) => g.number == 25);
    final item = g.items.firstWhere((i) => i.id == 'hisn/h-025/1');
    expect(item.meaning, isNotNull);
    final key = GlobalKey();
    tester.view.physicalSize = const Size(393, 780) * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(
        Align(
            alignment: Alignment.bottomCenter,
            child: AdhkarMeaningSheet(item: item)),
        key));
    await _shot(tester, key, 'meaning_sheet_025_1');
    expect(find.text('المعنى'), findsOneWidget);
    expect(find.text('الفضل'), findsNothing);
  });

  testWidgets('رندر شيت بفضل — كفاية الهم والدنيا والآخرة', (tester) async {
    final col = AdhkarService.collections.firstWhere((c) => c.id == 'hisn');
    final g = col.groups.firstWhere((g) => g.number == 27);
    final item = g.items.firstWhere((i) => i.id == 'hisn/h-027/9');
    expect(item.meaning, isNotNull);
    expect(item.fadl, contains('كفاه'));
    final key = GlobalKey();
    tester.view.physicalSize = const Size(393, 780) * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(
        Align(
            alignment: Alignment.bottomCenter,
            child: AdhkarMeaningSheet(item: item)),
        key));
    await _shot(tester, key, 'meaning_sheet_027_9');
    expect(find.text('الفضل'), findsOneWidget);
  });
}
