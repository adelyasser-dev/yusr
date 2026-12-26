import 'dart:convert';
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
import 'package:khatma_pro/features/prayer/prayer_log.dart';
import 'package:khatma_pro/features/prayer/qada_card.dart';
import 'package:khatma_pro/features/prayer/qada_screen.dart';
import 'package:khatma_pro/shared/services/day_boundary.dart';

/// رندر شاشة قضاء الفوائت وكارت التبويب على عرض ضيق (٣٦٠) وواسع (٤١١).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const outDir = '/tmp/qada_shots';

  Future<void> font(String family, String path) async {
    final f = File(path);
    if (!f.existsSync()) return;
    final bytes = f.readAsBytesSync();
    final loader = FontLoader(family)
      ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }

  setUpAll(() async {
    await font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  setUp(() {
    AppColors.palette = AppPalette.light;
    final today = DayBoundary.keyOfDate(DayBoundary.dayDate(DateTime.now()));
    final yesterday = DayBoundary.keyOfDate(
        DayBoundary.shiftDays(DayBoundary.dayDate(DateTime.now()), -1));
    SharedPreferences.setMockInitialValues(<String, Object>{
      // الحسبة مقفولة في الرندر: اليوم وامبارح متحسبين خلاص، فالعدّاد
      // بيبان بالأرقام اللي اتزرعت بالظبط.
      PrayerLog.keyAccrued: jsonEncode({
        today: [0, 1, 2, 3, 4],
        yesterday: [0, 1, 2, 3, 4],
      }),
      PrayerLog.keyFawaet: jsonEncode({'0': 3, '1': 1, '2': 0, '3': 2, '4': 0}),
      PrayerLog.keyLastQada: '2026-12-19T21:10:00.000',
    });
  });

  Future<void> shot(WidgetTester tester, GlobalKey key, String name) async {
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3.0);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      final dir = Directory(outDir)..createSync(recursive: true);
      File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
      img.dispose();
      // ignore: avoid_print
      print('SHOT ${dir.path}/$name.png ${img.width}x${img.height}');
    });
  }

  Widget wrap(Widget child, GlobalKey key) => MaterialApp(
        theme: AppTheme.light,
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const <Locale>[Locale('ar')],
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: RepaintBoundary(key: key, child: child),
      );

  for (final width in <double>[360, 411]) {
    testWidgets('شاشة قضاء الفوائت على عرض $width', (tester) async {
      tester.view.physicalSize = Size(width * 3, 2280);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      final key = GlobalKey();
      await tester.pumpWidget(wrap(const QadaScreen(), key));
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(tester.takeException(), isNull, reason: 'مفيش overflow');
      expect(find.text('قضاء الفوائت'), findsOneWidget);
      for (final n in PrayerLog.names) {
        expect(find.text(n), findsOneWidget, reason: 'اسم $n ظاهر');
      }
      expect(find.text('٦'), findsWidgets, reason: 'الإجمالي ٣+١+٢');
      expect(find.text('آخر قضاء: ١٩ ديسمبر ٢٠٢٦'), findsOneWidget);

      await shot(tester, key, 'qada-screen-$width');
    });
  }

  testWidgets('كارت قضاء الفوائت في التبويب على ٣٦٠', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 1400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final key = GlobalKey();
    await tester.pumpWidget(wrap(
      // Scaffold عشان النص ياخد ستايل Material؛ من غيره الحروف بتطلع
      // بخط تحتها (علامة نقص Material في وضع الـ debug) وده مش شكل التطبيق.
      Scaffold(
        backgroundColor: AppColors.bg,
        body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: RepaintBoundary(
          key: key,
          child: QadaCard(
            fawaet: const [3, 1, 0, 2, 0],
            lastQada: DateTime(2026, 12, 19, 21, 10),
            onStep: (_, __) {},
            onOpen: () {},
          ),
        ),
      ),
      ),
      GlobalKey(),
    ));
    await tester.pump();
    expect(tester.takeException(), isNull, reason: 'مفيش overflow في الكارت');
    expect(find.text('الإجمالي'), findsOneWidget);
    expect(find.text('٦ فائتة'), findsOneWidget);
    await shot(tester, key, 'qada-card-360');
  });
}
