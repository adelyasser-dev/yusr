import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/prayer/prayer_clock.dart';
import 'package:khatma_pro/features/prayer/prayer_settings_screen.dart';
import 'package:khatma_pro/features/prayer/prayer_times.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/shared/models/models.dart';

/// رندرات شاشة مواقيت الصلاة وشاشة الأذونات — بتتعاين بالعين قبل ما تتبعت.
///   flutter test test/visual/prayer_settings_shots_test.dart

class _FakePathProvider extends PathProviderPlatform {
  final String root;
  _FakePathProvider(this.root);
  @override
  Future<String?> getApplicationDocumentsPath() async => root;
  @override
  Future<String?> getTemporaryPath() async => root;
}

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
  await tester.pump(const Duration(milliseconds: 350));
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2.0);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('/tmp/prayer_settings_shots')
      ..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

/// حالة وهمية: الشاشة بتقرا الإعدادات بس، ومفيش داعي لتهيئة التطبيق كلها
/// (تهيئة AppState الحقيقية بتقرا المصحف والأذكار وبتاخد دقيقة في الاختبار).
class _FakeState extends AppState {
  _FakeState(this._s);
  AppSettings _s;

  @override
  AppSettings get settings => _s;

  @override
  Future<void> setPrayerPreferences({
    String? method,
    Map<String, int>? adjustments,
    String? timeFormat,
    bool? auto,
  }) async {
    _s = _s.copyWith(
      prayerMethod: method,
      prayerAdjustments: adjustments,
      timeFormat: timeFormat,
      prayerMethodAuto: auto ?? (method == null ? null : false),
    );
    notifyListeners();
  }
}

late _FakeState state;

Widget _wrap(Widget child, GlobalKey key, {required bool dark}) =>
    RepaintBoundary(
      key: key,
      child: ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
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
      ),
    );

void main() {
  setUpAll(() async {
    final docs = Directory('/tmp/prayer_settings_docs');
    if (docs.existsSync()) docs.deleteSync(recursive: true);
    docs.createSync(recursive: true);
    PathProviderPlatform.instance = _FakePathProvider(docs.path);

    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');

    SharedPreferences.setMockInitialValues(<String, Object>{
      'prayer_lat': 30.0444,
      'prayer_lng': 31.2357,
    });
    state = _FakeState(const AppSettings());
  });

  Future<GlobalKey> pump(WidgetTester tester, Widget screen,
      {required bool dark}) async {
    AppColors.palette = dark ? AppPalette.dark : AppPalette.light;
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(screen, key, dark: dark));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    return key;
  }

  testWidgets('prayer settings 12h light', (tester) async {
    await state.setPrayerPreferences(timeFormat: '12', adjustments: const {});
    final key = await pump(tester, const PrayerSettingsScreen(), dark: false);
    await _shot(tester, key, 'prayer_settings_12_light');
    await tester.scrollUntilVisible(find.text('النهاردة'), 250,
        scrollable: find.byType(Scrollable).first);
    await tester.pump(const Duration(milliseconds: 200));
    await _shot(tester, key, 'prayer_settings_12_light_bottom');
    expect(tester.takeException(), isNull);
  });

  testWidgets('prayer settings 24h dark', (tester) async {
    await state.setPrayerPreferences(
      timeFormat: '24',
      method: 'umm_al_qura',
      adjustments: const {'fajr': 3, 'isha': -4},
    );
    final key = await pump(tester, const PrayerSettingsScreen(), dark: true);
    await _shot(tester, key, 'prayer_settings_24_dark');
    await tester.scrollUntilVisible(find.text('النهاردة'), 250,
        scrollable: find.byType(Scrollable).first);
    await tester.pump(const Duration(milliseconds: 200));
    await _shot(tester, key, 'prayer_settings_24_dark_bottom');
    expect(tester.takeException(), isNull);
    // رجّع الافتراضي لباقي الاختبارات.
    await state.setPrayerPreferences(
        timeFormat: '12', method: 'egyptian', adjustments: const {});
  });


  testWidgets('اختيار طريقة بيحدّث المعاينة في نفس الشاشة', (tester) async {
    await state.setPrayerPreferences(
        method: 'egyptian', timeFormat: '12', adjustments: const {});
    await pump(tester, const PrayerSettingsScreen(), dark: false);
    await tester.scrollUntilVisible(find.text('النهاردة'), 250,
        scrollable: find.byType(Scrollable).first);
    await tester.pump(const Duration(milliseconds: 300));
    // أوقات المصرية قبل التغيير.
    final before = state.settings.prayerMethod;
    expect(before, 'egyptian');

    await tester.scrollUntilVisible(find.text('أم القرى — مكة المكرمة'), -250,
        scrollable: find.byType(Scrollable).first);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('أم القرى — مكة المكرمة'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(state.settings.prayerMethod, 'umm_al_qura');
    await state.setPrayerPreferences(
        method: 'egyptian', timeFormat: '12', adjustments: const {});
    expect(tester.takeException(), isNull);
  });

  // مقارنة نظيفة: نفس الثيم ونفس الصيغة (١٢ ساعة) ومن غير تعديلات،
  // الفرق الوحيد هو الطريقة المختارة.
  testWidgets('method comparison egyptian vs kuwait', (tester) async {
    await state.setPrayerPreferences(
        method: 'egyptian', timeFormat: '12', adjustments: const {});
    var key = await pump(tester, const PrayerSettingsScreen(), dark: false);
    await _shot(tester, key, 'method_egyptian_light');

    await state.setPrayerPreferences(method: 'kuwait');
    key = await pump(tester, const PrayerSettingsScreen(), dark: false);
    await tester.scrollUntilVisible(find.text('النهاردة'), 250,
        scrollable: find.byType(Scrollable).first);
    await tester.pump(const Duration(milliseconds: 250));
    await _shot(tester, key, 'method_kuwait_light_bottom');
    expect(state.settings.prayerMethod, 'kuwait');

    await state.setPrayerPreferences(
        method: 'egyptian', timeFormat: '12', adjustments: const {});
    expect(tester.takeException(), isNull);
  });

  testWidgets('minute adjustments with values', (tester) async {
    await state.setPrayerPreferences(
      method: 'egyptian',
      timeFormat: '12',
      adjustments: const {'fajr': 3, 'dhuhr': -2, 'isha': 5},
    );
    final key = await pump(tester, const PrayerSettingsScreen(), dark: false);
    await tester.scrollUntilVisible(find.text('تعديل الدقايق لكل صلاة'), 250,
        scrollable: find.byType(Scrollable).first);
    await tester.pump(const Duration(milliseconds: 250));
    await _shot(tester, key, 'adjustments_light');
    await state.setPrayerPreferences(adjustments: const {});
    expect(tester.takeException(), isNull);
  });

  testWidgets('معاينة النهاردة: كل وقت كامل بلاحقته ص أو م', (tester) async {
    await state.setPrayerPreferences(
        method: 'egyptian', timeFormat: '12', adjustments: const {});
    await pump(tester, const PrayerSettingsScreen(), dark: false);
    await tester.scrollUntilVisible(find.text('النهاردة'), 250,
        scrollable: find.byType(Scrollable).first);
    await tester.pump(const Duration(milliseconds: 400));

    // نفس الحساب اللي الشاشة بتستخدمه، بنفس الموقع المحفوظ في الإعدادات الوهمية.
    final now = DateTime.now();
    final times = computePrayerTimes(
      date: now,
      lat: 30.0444,
      lng: 31.2357,
      utcOffset: now.timeZoneOffset,
    );
    for (final p in times.five) {
      final expected = formatPrayerClock(p.at, use24: false);
      expect(expected.endsWith('ص') || expected.endsWith('م'), isTrue,
          reason: 'الصيغة نفسها: $expected');
      expect(find.text(expected), findsOneWidget,
          reason: 'مفيش نص مطابق لـ«$expected» في المعاينة');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('auto method on, no manual pick', (tester) async {
    await state.setPrayerPreferences(auto: true);
    final key = await pump(tester, const PrayerSettingsScreen(), dark: false);
    await _shot(tester, key, 'method_auto_light');
    expect(tester.takeException(), isNull);
  });
}
