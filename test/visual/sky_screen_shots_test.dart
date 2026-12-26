import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/prayer/prayer_alarm_screen.dart';
import 'package:khatma_pro/features/sky/sky_screen.dart';
import 'package:khatma_pro/shared/services/prayer_alarm.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// رندرات الشاشة الكاملة وشاشة الأذان — بتتعاين بالعين قبل ما تتبعت.
///   flutter test test/visual/sky_screen_shots_test.dart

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
  await tester.pump(const Duration(milliseconds: 400));
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2.0);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('/tmp/sky_screen_shots')..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

Widget _wrap(Widget child, GlobalKey key) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: ThemeMode.dark,
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: child,
      ),
    );

void main() {
  setUpAll(() async {
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    // القاهرة، زي المستخدم الحقيقي: الموقع محفوظ من أول تفعيل.
    SharedPreferences.setMockInitialValues(<String, Object>{
      'prayer_lat': 30.0444,
      'prayer_lng': 31.2357,
      'prayer_notif_enabled': true,
    });
    await StorageService.init();
  });

  Future<GlobalKey> pump(WidgetTester tester, Widget child) async {
    AppColors.palette = AppPalette.dark;
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(child, key));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    return key;
  }

  testWidgets('الشاشة الكاملة — الصلاة الجاية', (tester) async {
    final key = await pump(tester, const SkyScreen());
    await _shot(tester, key, 'sky_full_next');
    expect(tester.takeException(), isNull);
  });

  testWidgets('الشاشة الكاملة — تنقّل على الظهر', (tester) async {
    final key = await pump(tester, const SkyScreen());
    await tester.pump(const Duration(milliseconds: 300));
    // الشريط تحت: نختار الظهر (التالت).
    final chips = find.text('الظهر');
    if (chips.evaluate().isNotEmpty) {
      await tester.tap(chips.last);
      await tester.pump();
    }
    await _shot(tester, key, 'sky_full_dhuhr');
    expect(tester.takeException(), isNull);
  });

  testWidgets('شاشة الأذان فوق القفل', (tester) async {
    final now = DateTime.now();
    final alarm = PrayerAlarm(
      name: 'المغرب',
      timeLabel: '٤:٥٧ م',
      wirdLine: 'وردك النهاردة: ٤ صفحات',
      at: DateTime(now.year, now.month, now.day, 16, 57),
    );
    final key = await pump(
      tester,
      PrayerAlarmScreen(alarm: alarm, onStop: () {}, onSnooze: () {}),
    );
    await _shot(tester, key, 'alarm_sky_maghrib');
    expect(tester.takeException(), isNull);
  });

  testWidgets('شاشة الأذان — الفجر', (tester) async {
    final now = DateTime.now();
    final fajr = DateTime(now.year, now.month, now.day, 5, 12);
    final alarm = PrayerAlarm(
      name: 'الفجر',
      timeLabel: '٥:١٢ ص',
      wirdLine: '',
      at: fajr,
    );
    final key = await pump(
      tester,
      PrayerAlarmScreen(alarm: alarm, onStop: () {}, onSnooze: () {}),
    );
    await _shot(tester, key, 'alarm_sky_fajr');
    expect(tester.takeException(), isNull);
  });
}
