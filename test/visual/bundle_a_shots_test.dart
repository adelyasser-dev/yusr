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
import 'package:khatma_pro/features/analytics/analytics_screen.dart';
import 'package:khatma_pro/features/home/home_screen.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/features/settings/backups_screen.dart';
import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// صور Bundle A — تتعاين بالعين قبل ما تتبعت.
///   flutter test test/visual/bundle_a_shots_test.dart
///   الصور في /tmp/bundleA_shots/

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

late AppState state;

Future<void> _shot(WidgetTester tester, GlobalKey key, String name) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2.0);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('/tmp/bundleA_shots')..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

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

String _backupJson(int days, int pages) => '''
{
  "app": "khatma_pro",
  "schema": 2,
  "exportedAt": "2026-12-09T21:00:00.000",
  "settings": {"planDays": 30, "planName": "ختمة الشهر"},
  "logs": {
    ${List.generate(days, (i) => '"2026-12-${(i + 1).toString().padLeft(2, '0')}": {"dateKey": "2026-12-${(i + 1).toString().padLeft(2, '0')}", "ramadanDay": ${i + 1}, "totalPages": ${pages ~/ days}, "totalSessions": 1, "totalDurationSecs": 600, "pagesByPrayer": {"isha": ${pages ~/ days}}, "habits": {}, "completedChallenges": []}').join(',\n    ')}
  },
  "bookmarks": [],
  "lastPage": 342
}''';

void main() {
  setUpAll(() async {
    final docs = Directory('/tmp/bundleA_docs');
    if (docs.existsSync()) docs.deleteSync(recursive: true);
    final backups = Directory('/tmp/bundleA_docs/backups')..createSync(recursive: true);
    PathProviderPlatform.instance = _FakePathProvider(docs.path);

    // نسخ يومية حقيقية بالشكل اللي التطبيق بيكتبه
    File('${backups.path}/yusr_2026-12-07.json').writeAsStringSync(_backupJson(6, 108));
    File('${backups.path}/yusr_2026-12-08.json').writeAsStringSync(_backupJson(7, 126));
    File('${backups.path}/yusr_2026-12-09.json').writeAsStringSync(_backupJson(8, 145));

    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');

    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();

    final now = DateTime.now();
    final logs = <String, DailyLog>{};
    var day = 1;
    for (var back = 3; back >= 0; back--) {
      final d = now.subtract(Duration(days: back));
      final key =
          '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      logs[key] = DailyLog.empty(key, day).addSession(ReadingSession(
        id: 'seed-$key',
        dateKey: key,
        ramadanDay: day,
        pagesRead: 18,
        prayer: 'isha',
        mode: 'manual',
        durationSecs: 900,
        createdAt: d,
      ));
      day++;
    }
    await StorageService.saveAllLogs(logs);
    await StorageService.saveKhatmas([
      Khatma(
        id: 'k-now',
        startedAt: now.subtract(const Duration(days: 4)),
        pagesRead: 72,
        intention: 'صدقة جارية على روح والدي',
      ),
    ]);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('streak_count', 4);

    state = AppState();
    await state.init();
    state.setCurrentPage(342);
    await state.updateSettings(state.settings.copyWith(
        planStart: now.subtract(const Duration(days: 3)), planDays: 30,
        planName: 'ختمة الشهر'));
  });

  Future<GlobalKey> pump(WidgetTester tester, Widget child, bool dark) async {
    AppColors.palette = dark ? AppPalette.dark : AppPalette.light;
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(child, key, dark: dark));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    return key;
  }

  // ── الرئيسية: كارت الإضافة السريعة + كارت الختمة بالنيّة ──────────────────
  Future<void> home(WidgetTester tester, bool dark) async {
    final suffix = dark ? 'dark' : 'light';
    final key = await pump(tester, HomeScreen(onOpenSettings: () {}), dark);
    await _shot(tester, key, 'home_top_$suffix');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -620));
    await tester.pump(const Duration(milliseconds: 300));
    await _shot(tester, key, 'home_quickadd_$suffix');
    expect(tester.takeException(), isNull);
  }

  testWidgets('home light', (t) => home(t, false));
  testWidgets('home dark', (t) => home(t, true));

  // ── شيت الإضافة السريعة ──────────────────────────────────────────────────
  Future<void> sheet(WidgetTester tester, bool dark) async {
    final suffix = dark ? 'dark' : 'light';
    final key = await pump(tester, HomeScreen(onOpenSettings: () {}), dark);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -620));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('أضفت صفحات ورقية؟'));
    await tester.pumpAndSettle();
    await _shot(tester, key, 'quick_sheet_$suffix');
    expect(tester.takeException(), isNull);
  }

  testWidgets('quick sheet light', (t) => sheet(t, false));
  testWidgets('quick sheet dark', (t) => sheet(t, true));

  // ── بطاقة المشاركة مع سويتش النيّة ───────────────────────────────────────
  Future<void> share(WidgetTester tester, bool dark) async {
    final suffix = dark ? 'dark' : 'light';
    final key = await pump(tester, const AnalyticsScreen(), dark);
    await tester.tap(find.text('شارك عبادتك'));
    await tester.pumpAndSettle();
    await _shot(tester, key, 'share_off_$suffix');
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await _shot(tester, key, 'share_on_$suffix');
    expect(tester.takeException(), isNull);
  }

  testWidgets('share light', (t) => share(t, false));
  testWidgets('share dark', (t) => share(t, true));

  // ── شاشة النسخ والاستعادة ────────────────────────────────────────────────
  Future<void> restore(WidgetTester tester, bool dark) async {
    final suffix = dark ? 'dark' : 'light';
    final key = await pump(tester, const BackupsScreen(), dark);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await _shot(tester, key, 'restore_$suffix');
    expect(tester.takeException(), isNull);
  }

  testWidgets('restore light', (t) => restore(t, false));
  testWidgets('restore dark', (t) => restore(t, true));

  // ── دايلوج تأكيد الاستعادة: اللي جوّه الملف قبل ما أي حاجة تتغيّر ────────
  Future<void> confirm(WidgetTester tester, bool dark) async {
    final suffix = dark ? 'dark' : 'light';
    final key = await pump(tester, const BackupsScreen(), dark);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('استعادة').first);
    await tester.pumpAndSettle();
    await _shot(tester, key, 'restore_confirm_$suffix');
    expect(tester.takeException(), isNull);
  }

  testWidgets('restore confirm light', (t) => confirm(t, false));
  testWidgets('restore confirm dark', (t) => confirm(t, true));

  // ── دايلوج النيّة من كارت الختمة ─────────────────────────────────────────
  Future<void> intention(WidgetTester tester, bool dark) async {
    final suffix = dark ? 'dark' : 'light';
    final key = await pump(tester, HomeScreen(onOpenSettings: () {}), dark);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -620));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('الختمة الحالية'));
    await tester.pumpAndSettle();
    await _shot(tester, key, 'intention_dialog_$suffix');
    expect(tester.takeException(), isNull);
  }

  testWidgets('intention dialog light', (t) => intention(t, false));
  testWidgets('intention dialog dark', (t) => intention(t, true));
}
