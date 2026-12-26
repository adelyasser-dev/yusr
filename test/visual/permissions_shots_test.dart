import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/permissions/first_run_permissions.dart';
import 'package:khatma_pro/shared/services/device_state.dart';

/// رندرات شاشة الأذونات — بتتعاين بالعين قبل ما تتبعت.
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void main() {
  setUpAll(() async {
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<void> shot(WidgetTester tester, int step, String name,
      Map<String, dynamic> snap, {bool dark = true}) async {
    AppColors.palette = dark ? AppPalette.dark : AppPalette.light;
    DeviceState.debugSnapshot = () async => snap;
    FirstRunPermissions.debugLocation = () async => LocationPermission.whileInUse;
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: FirstRunPermissions(
            key: ValueKey<int>(step), onDone: () {}, initialStep: step),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2.0);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      Directory('/tmp/perm_shots').createSync(recursive: true);
      File('/tmp/perm_shots/$name.png')
          .writeAsBytesSync(data!.buffer.asUint8List());
    });
  }

  testWidgets('full screen missing', (tester) async {
    await shot(tester, 2, 'perm_fullscreen_missing', {
      'sdkInt': 35,
      'notificationsAllowed': true,
      'exactAlarmsAllowed': true,
      'fullScreenAllowed': false,
      'batteryOptimized': false,
      'interruptionFilter': 0,
    });
  });

  testWidgets('notifications granted', (tester) async {
    await shot(tester, 1, 'perm_notifications_granted', {
      'sdkInt': 35,
      'notificationsAllowed': true,
      'exactAlarmsAllowed': true,
      'fullScreenAllowed': true,
      'batteryOptimized': false,
      'interruptionFilter': 0,
    });
  });

  testWidgets('dnd missing', (tester) async {
    await shot(tester, 4, 'perm_dnd_missing', {
      'sdkInt': 35,
      'notificationsAllowed': true,
      'exactAlarmsAllowed': false,
      'fullScreenAllowed': false,
      'batteryOptimized': true,
      'interruptionFilter': 2,
    });
  });

  testWidgets('android 13 not applicable', (tester) async {
    await shot(tester, 2, 'perm_fullscreen_na', {
      'sdkInt': 33,
      'notificationsAllowed': true,
      'exactAlarmsAllowed': true,
      'fullScreenAllowed': false,
      'batteryOptimized': false,
      'interruptionFilter': 0,
    }, dark: false);
  });
}
