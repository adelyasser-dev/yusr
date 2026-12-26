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
import 'package:khatma_pro/features/permissions/first_run_permissions.dart';
import 'package:khatma_pro/features/prayer/prayer_alert_line.dart';
import 'package:khatma_pro/shared/services/device_state.dart';

import 'support/prayer_widget_design.dart';

void main() {
  const outDir = '/tmp/extra_shots';
  final key = GlobalKey();

  setUpAll(() async {
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> shot(WidgetTester tester, String name, {double ratio = 2.0}) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: ratio);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory(outDir).createSync(recursive: true);
      File('$outDir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      image.dispose();
    });
    // ignore: avoid_print
    print('SHOT $outDir/$name.png');
  }

  Future<void> pumpPhone(WidgetTester tester, Widget child,
      {required AppPalette palette}) async {
    AppColors.palette = palette;
    tester.view.physicalSize = const Size(860, 1864);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: palette.isDark ? AppTheme.dark : AppTheme.light,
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
    ));
  }

  // ── الأذونات الأربعة ────────────────────────────────────────────────────────
  for (var step = 0; step < 4; step++) {
    testWidgets('permission step $step', (tester) async {
      await pumpPhone(
        tester,
        FirstRunPermissions(initialStep: step, onDone: () {}),
        palette: AppPalette.dark,
      );
      await shot(tester, 'perm_${step + 1}');
    });
  }

  // ── سطر التنبيه في حالاته ───────────────────────────────────────────────────
  Future<void> lineShot(WidgetTester tester, String name,
      {required Map<String, dynamic> snapshot,
      bool notificationsOn = true}) async {
    DeviceState.debugSnapshot = () async => snapshot;
    PrayerAlertLine.debugNotificationsOn = notificationsOn;
    await pumpPhone(
      tester,
      Scaffold(
        backgroundColor: AppColors.bg,
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: const [PrayerAlertLine()],
          ),
        ),
      ),
      palette: AppPalette.light,
    );
    await shot(tester, name);
    DeviceState.debugSnapshot = null;
    PrayerAlertLine.debugNotificationsOn = null;
  }

  testWidgets('line notifications off', (tester) async {
    await lineShot(tester, 'line_1_notifications_off',
        snapshot: {'sdkInt': 34, 'exactAlarmsAllowed': true,
          'fullScreenAllowed': true, 'batteryOptimized': false,
          'adhanChannelMuted': false},
        notificationsOn: false);
  });

  testWidgets('line channel muted', (tester) async {
    await lineShot(tester, 'line_2_channel_muted',
        snapshot: {'sdkInt': 34, 'exactAlarmsAllowed': true,
          'fullScreenAllowed': true, 'batteryOptimized': false,
          'adhanChannelMuted': true});
  });

  testWidgets('line exact alarms', (tester) async {
    await lineShot(tester, 'line_3_exact_alarms',
        snapshot: {'sdkInt': 34, 'exactAlarmsAllowed': false,
          'fullScreenAllowed': true, 'batteryOptimized': false,
          'adhanChannelMuted': false});
  });

  testWidgets('line full screen', (tester) async {
    await lineShot(tester, 'line_4_full_screen',
        snapshot: {'sdkInt': 34, 'exactAlarmsAllowed': true,
          'fullScreenAllowed': false, 'batteryOptimized': false,
          'adhanChannelMuted': false});
  });

  testWidgets('line battery', (tester) async {
    await lineShot(tester, 'line_5_battery',
        snapshot: {'sdkInt': 34, 'exactAlarmsAllowed': true,
          'fullScreenAllowed': true, 'batteryOptimized': true,
          'adhanChannelMuted': false});
  });

  // ── الودجت الفاتح الجديد جنب الداكن ─────────────────────────────────────────
  testWidgets('widget pair', (tester) async {
    tester.view.physicalSize = const Size(792, 940);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: MediaQuery(
          data: const MediaQueryData(),
          child: ColoredBox(
            color: const Color(0xFFEDEAE3),
            child: Padding(
              padding: const EdgeInsets.all(26),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  PrayerWidgetDesign(dark: false),
                  SizedBox(height: 26),
                  PrayerWidgetDesign(dark: true),
                ],
              ),
            ),
          ),
        ),
      ),
    ));
    await shot(tester, 'widget_light_and_dark');
  });
}

Future<void> _font(String family, String path) async {
  final loader = FontLoader(family);
  final bytes = File(path).readAsBytesSync();
  loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}
