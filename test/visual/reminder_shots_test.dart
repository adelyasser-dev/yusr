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
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/features/settings/settings_screen.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';
import 'package:khatma_pro/shared/widgets/common_widgets.dart';

/// شيت صوت الأذان بأسماء القرّاء — يتعاين بالعين قبل ما يتبعت.
///   flutter test test/visual/reminder_shots_test.dart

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
    final dir = Directory('/tmp/reminder_shots')..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

late AppState state;

Widget _wrap(Widget child, GlobalKey key, {required bool dark}) => RepaintBoundary(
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
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: child),
          ),
        ),
      ),
    );

void main() {
  setUpAll(() async {
    final docs = Directory('/tmp/reminder_docs');
    if (docs.existsSync()) docs.deleteSync(recursive: true);
    docs.createSync(recursive: true);
    PathProviderPlatform.instance = _FakePathProvider(docs.path);

    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');

    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    state = AppState();
    await state.init();
    await state.addReminderTime(5, 30);
    await state.addReminderTime(13, 0);
    await state.addReminderTime(21, 30);
    await state.setReminderTimeEnabled(2, false);
  });

  Future<GlobalKey> pump(WidgetTester tester, {required bool dark}) async {
    AppColors.palette = dark ? AppPalette.dark : AppPalette.light;
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(const SettingsScreen(), key, dark: dark));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    return key;
  }

  Future<void> shots(WidgetTester tester, bool dark) async {
    final suffix = dark ? 'dark' : 'light';
    final key = await pump(tester, dark: dark);
    final row = find.text('التنبيهات');
    await tester.scrollUntilVisible(row, 250,
        scrollable: find.byType(Scrollable).first);
    await tester.pump(const Duration(milliseconds: 200));
    await _shot(tester, key, 'reminder_list_$suffix');
    await tester.tap(find.text('١:٠٠ م'));
    await tester.pumpAndSettle();
    await _shot(tester, key, 'reminder_sheet_$suffix');
    expect(tester.takeException(), isNull);
  }

  testWidgets('reminders light', (t) => shots(t, false));
  testWidgets('reminders dark', (t) => shots(t, true));
}
