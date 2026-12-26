import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/core/utils/arabic_numbers.dart';
import 'package:khatma_pro/features/prayer/prayer_clock.dart';
import 'package:khatma_pro/features/prayer/prayer_methods.dart';
import 'package:khatma_pro/features/prayer/prayer_times.dart';
import 'package:khatma_pro/features/sky/sky_scene.dart';
import 'package:khatma_pro/features/sky/sky_state.dart';

/// رندرات مشهد السماء — بتتعاين بالعين قبل ما تتبعت.
///   flutter test test/visual/sky_shots_test.dart
///
/// الأوقات دي محسوبة بمواقيت التطبيق نفسها لكل مدينة، واللحظة اللي بترسم
/// هي وقت الصلاة بالظبط، فالارتفاع والسمت اللي في السطر تحت الكارت أرقام
/// حقيقية مش مزاج.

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
    final dir = Directory('/tmp/sky_shots')..createSync(recursive: true);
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

class _Place {
  final String name;
  final double lat;
  final double lng;
  final Duration offset;
  final DateTime date;
  const _Place(this.name, this.lat, this.lng, this.offset, this.date);
}

/// لحظة الصلاة بـUTC من وقت محلي.
DateTime _utcOf(DateTime local, Duration offset) => DateTime.utc(
      local.year,
      local.month,
      local.day,
      local.hour,
      local.minute,
    ).subtract(offset);

void main() {
  setUpAll(() async {
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  Future<GlobalKey> pump(WidgetTester tester, Widget child) async {
    AppColors.palette = AppPalette.dark;
    tester.view.physicalSize = const Size(1179, 1400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(child, key));
    await tester.pump();
    return key;
  }

  /// كارت مشهد + سطر أرقام حقيقية تحته (بيبان في الرندر بس).
  Widget preview({
    required String title,
    required _Place place,
    required String prayer,
    required DateTime localTime,
  }) {
    final at = _utcOf(localTime, place.offset);
    final s = SkyState.at(at: at, lat: place.lat, lng: place.lng);
    final note = 'الشمس ${s.sun.altitude >= 0 ? '+' : '−'}'
        '${arNum(s.sun.altitude.abs().round())}° · '
        'سمت ${arNum(s.sun.azimuth.round())}° · '
        'قمر ${s.moon.altitude >= 0 ? '+' : '−'}${arNum(s.moon.altitude.abs().round())}° '
        '(${arNum((s.moonIlluminated * 100).round())}%)';
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Material(
        color: const Color(0xFF0B0F0E),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 28, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 13,
                  color: Color(0xFF8A9A93),
                ),
              ),
              const SizedBox(height: 10),
              SkyScene(
                at: at,
                lat: place.lat,
                lng: place.lng,
                label: prayer,
                timeText: formatPrayerClock(localTime, use24: false),
                caption: place.name,
                height: 250,
              ),
              const SizedBox(height: 10),
              Text(
                note,
                style: const TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 11,
                  color: Color(0xFF6E7E78),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  final cairo = _Place('القاهرة', 30.0444, 31.2357, Duration(hours: 2),
      DateTime(2026, 12, 17));
  final mecca = _Place('مكة المكرمة', 21.4225, 39.8262, Duration(hours: 3),
      DateTime(2026, 12, 17));
  final istanbul = _Place('إستانبول', 41.0082, 28.9784, Duration(hours: 3),
      DateTime(2026, 12, 17));
  final jakarta = _Place('جاكرتا', -6.2088, 106.8456, Duration(hours: 7),
      DateTime(2026, 6, 21));
  final tromso = _Place('ترومسو', 69.6492, 18.9553, Duration(hours: 1),
      DateTime(2026, 12, 21));

  PrayerTimes timesFor(_Place p) => computePrayerTimes(
        date: p.date,
        lat: p.lat,
        lng: p.lng,
        utcOffset: p.offset,
        method: PrayerMethods.egyptian,
      );

  Future<void> shot(WidgetTester tester, String name, String title, _Place place,
      String prayer, DateTime local) async {
    final key = await pump(
        tester, preview(title: title, place: place, prayer: prayer, localTime: local));
    await _shot(tester, key, name);
    expect(tester.takeException(), isNull);
  }

  testWidgets('القاهرة فجر', (tester) async {
    final t = timesFor(cairo);
    await shot(tester, 'sky_cairo_fajr', 'القاهرة — الفجر', cairo, 'الفجر', t.fajr);
  });

  testWidgets('القاهرة شروق', (tester) async {
    final t = timesFor(cairo);
    await shot(
        tester, 'sky_cairo_sunrise', 'القاهرة — الشروق', cairo, 'الشروق', t.sunrise);
  });

  testWidgets('القاهرة ظهر', (tester) async {
    final t = timesFor(cairo);
    await shot(tester, 'sky_cairo_dhuhr', 'القاهرة — الظهر', cairo, 'الظهر', t.dhuhr);
  });

  testWidgets('القاهرة عصر', (tester) async {
    final t = timesFor(cairo);
    await shot(tester, 'sky_cairo_asr', 'القاهرة — العصر', cairo, 'العصر', t.asr);
  });

  testWidgets('القاهرة مغرب', (tester) async {
    final t = timesFor(cairo);
    await shot(
        tester, 'sky_cairo_maghrib', 'القاهرة — المغرب', cairo, 'المغرب', t.maghrib);
  });

  testWidgets('القاهرة عشاء', (tester) async {
    final t = timesFor(cairo);
    await shot(tester, 'sky_cairo_isha', 'القاهرة — العشاء', cairo, 'العشاء', t.isha);
  });

  testWidgets('القاهرة بعد العشاء بساعتين (قمر)', (tester) async {
    final t = timesFor(cairo);
    await shot(tester, 'sky_cairo_night', 'القاهرة — بعد العشاء بساعتين', cairo,
        'العشاء', t.isha.add(const Duration(hours: 2)));
  });

  testWidgets('مكة مغرب', (tester) async {
    final t = timesFor(mecca);
    await shot(tester, 'sky_mecca_maghrib', 'مكة المكرمة — المغرب', mecca, 'المغرب',
        t.maghrib);
  });

  testWidgets('إستانبول عصر', (tester) async {
    final t = timesFor(istanbul);
    await shot(tester, 'sky_istanbul_asr', 'إستانبول — العصر', istanbul, 'العصر',
        t.asr);
  });

  testWidgets('جاكرتا ظهر (نصف الكرة الجنوبي)', (tester) async {
    final t = timesFor(jakarta);
    await shot(tester, 'sky_jakarta_dhuhr', 'جاكرتا — الظهر', jakarta, 'الظهر',
        t.dhuhr);
  });

  testWidgets('شريط مختصر للودجت', (tester) async {
    final t = timesFor(cairo);
    final at = _utcOf(t.maghrib, cairo.offset);
    final key = await pump(
      tester,
      Directionality(
        textDirection: TextDirection.rtl,
        child: Material(
          color: const Color(0xFF0B0F0E),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'نسخة مختصرة (للودجت لاحقًا)',
                  style: TextStyle(
                      fontFamily: 'IBMPlexSansArabic',
                      fontSize: 13,
                      color: Color(0xFF8A9A93)),
                ),
                const SizedBox(height: 8),
                SkyScene(
                  at: at,
                  lat: cairo.lat,
                  lng: cairo.lng,
                  label: 'المغرب',
                  bare: true,
                  height: 96,
                  radius: const BorderRadius.all(Radius.circular(14)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await _shot(tester, key, 'sky_widget_strip');
    expect(tester.takeException(), isNull);
  });

  testWidgets('ترومسو ظهر ديسمبر (ظلام قطبي)', (tester) async {
    final t = timesFor(tromso);
    await shot(tester, 'sky_tromso_dhuhr', 'ترومسو — الظهر (ظلام قطبي)', tromso,
        'الظهر', t.dhuhr);
  });
}
