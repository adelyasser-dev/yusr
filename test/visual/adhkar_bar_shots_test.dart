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
import 'package:khatma_pro/core/ui/app_icons.dart';
import 'package:khatma_pro/main.dart';

/// شريط التبويبات بالأيقونة الجديدة (المسبحة)، فاتح وغامق، وورقة مقارنة
/// الأيقونات الأربعة بحجم كبير.
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

Future<void> _shot(WidgetTester tester, GlobalKey key, String name,
    {double pixelRatio = 3.0}) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: pixelRatio);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('/tmp/bar_shots')..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    // ignore: avoid_print
    print('SHOT ${dir.path}/$name.png ${img.width}x${img.height}');
  });
}

Widget _bar(GlobalKey key, bool dark, int active) {
  AppColors.palette = dark ? AppPalette.dark : AppPalette.light;
  return RepaintBoundary(
    key: key,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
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
      home: Scaffold(
        backgroundColor: AppColors.bg,
        body: const SizedBox.expand(),
        bottomNavigationBar:
            AppBottomNav(currentIndex: active, onTap: (_) {}),
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
    await _font('ArefRuqaa', 'assets/fonts/ArefRuqaa-Regular.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<void> pumpBar(WidgetTester tester, GlobalKey key, bool dark,
      {int active = 1}) async {
    tester.view.physicalSize = const Size(1179, 420);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_bar(key, dark, active));
  }

  testWidgets('bottom bar light', (tester) async {
    final key = GlobalKey();
    await pumpBar(tester, key, false);
    await _shot(tester, key, 'bar_light');
    expect(tester.takeException(), isNull);
  });

  testWidgets('bottom bar dark', (tester) async {
    final key = GlobalKey();
    await pumpBar(tester, key, true);
    await _shot(tester, key, 'bar_dark');
    expect(tester.takeException(), isNull);
  });

  testWidgets('bottom bar with home active', (tester) async {
    final key = GlobalKey();
    await pumpBar(tester, key, false, active: 0);
    await _shot(tester, key, 'bar_light_home');
    expect(tester.takeException(), isNull);
  });

  testWidgets('icon sheet', (tester) async {
    final key = GlobalKey();
    const icons = <(AppIcons, String)>[
      (AppIcons.mushaf, 'الرئيسية'),
      (AppIcons.tasbih, 'الأذكار'),
      (AppIcons.chartColumn, 'عبادتك'),
      (AppIcons.settings, 'الإعدادات'),
    ];

    Widget row(Color fg, Color bg, String tag) => Container(
          color: bg,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tag,
                  style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: fg)),
              const SizedBox(height: 6),
              Row(
                children: [
                  for (final i in icons)
                    Padding(
                      padding: const EdgeInsets.only(left: 22),
                      child: Column(children: [
                        AppIcon(i.$1, size: 84, stroke: 1.8, color: fg),
                        const SizedBox(height: 6),
                        AppIcon(i.$1, size: 23, stroke: 1.8, color: fg),
                      ]),
                    ),
                ],
              ),
            ],
          ),
        );

    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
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
        home: Scaffold(
          backgroundColor: AppColors.bg,
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                row(const Color(0xFF8A6A2F), const Color(0xFFF7F1E3), 'فاتح'),
                row(const Color(0xFFD8B45A), const Color(0xFF0B120E), 'غامق'),
              ],
            ),
          ),
        ),
      ),
    ));
    await _shot(tester, key, 'icon_sheet', pixelRatio: 3.0);
    expect(tester.takeException(), isNull);
  });
}
