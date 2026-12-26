import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/features/settings/settings_screen.dart';
import 'package:khatma_pro/shared/services/device_state.dart';

/// سطر الودجت: بيظهر على الأجهزة اللي بتستضيف ودجت شاشة القفل، وبيختفي على
/// غيرها. ومهم: أندرويد ١٤ ما بيرضاش ودجت من تطبيق خارجي، فالسطر بيختفي عليه.
void main() {
  Future<void> pump(WidgetTester tester, String support) async {
    DeviceState.debugLockWidgetSupport = () async => support;
    await tester.pumpWidget(const MaterialApp(
      locale: Locale('ar'),
      supportedLocales: [Locale('ar')],
      localizationsDelegates: [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(body: LockWidgetRow()),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  tearDown(() => DeviceState.debugLockWidgetSupport = null);

  testWidgets('بيكسل: بيظهر بكلام شاشة القفل', (tester) async {
    await pump(tester, 'native');
    expect(find.text('ودجت على شاشة القفل'), findsOneWidget);
    expect(find.textContaining('ودجتات'), findsOneWidget);
  });

  testWidgets('سامسونج: بيظهر بكلام Good Lock', (tester) async {
    await pump(tester, 'goodlock');
    expect(find.textContaining('Good Lock'), findsOneWidget);
  });

  testWidgets('أندرويد ١٤ / شاومي: بيختفي', (tester) async {
    await pump(tester, 'none');
    expect(find.text('ودجت على شاشة القفل'), findsNothing);
  });
}
