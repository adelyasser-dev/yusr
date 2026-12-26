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
import 'package:khatma_pro/features/adhkar/adhkar_models.dart';
import 'package:khatma_pro/features/adhkar/adhkar_screen.dart';
import 'package:khatma_pro/features/adhkar/adhkar_service.dart';
import 'package:khatma_pro/features/adhkar/adhkar_sources_screen.dart';
import 'package:khatma_pro/features/adhkar/adhkar_wird_screen.dart';
import 'package:khatma_pro/features/adhkar/wird_reminder_store.dart';
import 'package:khatma_pro/features/adhkar/wird_reminders_screen.dart';
import 'package:khatma_pro/shared/services/day_boundary.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// رندرات شاشات الأذكار — على بيانات تجريبية بعناصر حقيقية (آية الكرسي،
/// سيد الاستغفار، وسبحان الله وبحمده ١٠٠ مرة).
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

Future<void> _shot(WidgetTester tester, GlobalKey key, String name) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2.0);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('/tmp/adhkar_shots')..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    // ignore: avoid_print
    print('SHOT ${dir.path}/$name.png ${img.width}x${img.height}');
  });
}

/// بيدفع الشاشة على Navigator حقيقي، عشان سهم الرجوع في الـAppBar يظهر
/// زي ما بيظهر في التطبيق.
class _Pusher extends StatefulWidget {
  final Widget child;
  const _Pusher(this.child);
  @override
  State<_Pusher> createState() => _PusherState();
}

class _PusherState extends State<_Pusher> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => widget.child));
    });
  }

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: SizedBox.shrink());
}

Widget _wrapLight(Widget child, GlobalKey key) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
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
        home: _Pusher(child),
      ),
    );

Widget _wrap(Widget child, GlobalKey key) => RepaintBoundary(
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
        home: _Pusher(child),
      ),
    );

Future<void> _seedCounts(int n,
    {String? lastGroup, String? variant, Map<String, int>? extra}) async {
  final today = DayBoundary.todayKey();
  SharedPreferences.setMockInitialValues(<String, Object>{
    'adhkar_counts': jsonEncode({
      '$today|hisn/h-027/6${variant == null ? '' : '@$variant'}': n,
      for (final e in (extra ?? const <String, int>{}).entries)
        '$today|${e.key}': e.value,
    }),
    if (lastGroup != null) 'adhkar_last_group': lastGroup,
    if (variant != null) 'adhkar_last_variant': variant,
  });
  await StorageService.init();
  await AdhkarService.load();
}

Future<void> _seedTally(int today,
    {int yesterday = 0, bool firstDay = false}) async {
  final tk = DayBoundary.todayKey();
  final yk = DayBoundary.keyFor(DateTime.now().subtract(const Duration(days: 1)));
  SharedPreferences.setMockInitialValues(<String, Object>{
    'adhkar_counts': jsonEncode({
      if (today > 0) '$tk|hisn/h-023/1': today,
      if (yesterday > 0) '$yk|hisn/h-023/1': yesterday,
    }),
    if (firstDay) 'adhkar_tally_first': jsonEncode({'hisn/h-023/1': tk}),
  });
  await StorageService.init();
  await AdhkarService.load();
}

void main() {
  setUpAll(() async {
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    AppColors.palette = AppPalette.dark;
    DayBoundary.debugReset();
    // التحميل هنا (وقت حقيقي) مش جوه تست ودجت: الملف الكامل كبير، وقرايته
    // جوه الـfake async بتعلّق.
    await AdhkarService.load();
  });

  // كل رندر بيبدأ من الوضع الغامق؛ الرندرات الفاتحة بتقلب الپاليت بنفسها،
  // ولو مارجعناهاش الرندرات اللي بعدها بتطلع فاتحة من غير ما حد يقصد.
  setUp(() => AppColors.palette = AppPalette.dark);

  Future<void> size(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
  }

  AdhkarCollection hisn() =>
      AdhkarService.collections.firstWhere((c) => c.verbatim);
  AdhkarCollection curated() =>
      AdhkarService.collections.firstWhere((c) => !c.verbatim);

  testWidgets('root', (tester) async {
    await size(tester);
    await _seedCounts(40, lastGroup: 'h-027');
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(
        Scaffold(backgroundColor: AppColors.bg, body: const AdhkarScreen()),
        key));
    await tester.pump(const Duration(milliseconds: 400));
    await _shot(tester, key, 'adhkar_root');
    expect(tester.takeException(), isNull);
  });

  testWidgets('category chapters', (tester) async {
    await size(tester);
    await _seedCounts(40, lastGroup: 'h-027');
    final cat = AdhkarService.categories.categories
        .firstWhere((c) => c.id == 'sleep_waking');
    final refs = <AdhkarChapterRef>[
      for (final c in AdhkarService.collections)
        for (final g in c.groups)
          if (g.number != null && cat.chapters.contains(g.number))
            AdhkarChapterRef(c, g),
    ]..sort((a, b) => (a.group.number ?? 0).compareTo(b.group.number ?? 0));
    final key = GlobalKey();
    await tester
        .pumpWidget(_wrap(AdhkarCategoryScreen(category: cat, chapters: refs), key));
    await _shot(tester, key, 'adhkar_chapters');
    expect(tester.takeException(), isNull);
  });

  testWidgets('fresh countdown', (tester) async {
    await size(tester);
    await _seedCounts(0);
    final c = hisn();
    final g = c.groups.firstWhere((x) => x.id == 'h-027');
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(
        AdhkarItemsScreen(
            collection: c, group: g, focusItemId: 'hisn/h-027/6'),
        key));
    await _shot(tester, key, 'adhkar_tap_fresh');
    expect(tester.takeException(), isNull);
  });

  testWidgets('morning and evening toggle', (tester) async {
    await size(tester);
    await _seedCounts(40, variant: 'am');
    final c = hisn();
    final g = c.groups.firstWhere((x) => x.id == 'h-027');
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(
        AdhkarItemsScreen(
            collection: c,
            group: g,
            variants: const ['am', 'pm'],
            initialVariant: 'am'),
        key));
    await _shot(tester, key, 'adhkar_morning');
    expect(tester.takeException(), isNull);
  });

  testWidgets('evening variant', (tester) async {
    await size(tester);
    await _seedCounts(0, variant: 'pm');
    final c = hisn();
    final g = c.groups.firstWhere((x) => x.id == 'h-027');
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(
        AdhkarItemsScreen(
            collection: c,
            group: g,
            variants: const ['am', 'pm'],
            initialVariant: 'pm'),
        key));
    await _shot(tester, key, 'adhkar_evening');
    expect(tester.takeException(), isNull);
  });

  testWidgets('counted card mid', (tester) async {
    await size(tester);
    await _seedCounts(40);
    final c = hisn();
    final g = c.groups.firstWhere((x) => x.id == 'h-027');
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(
        AdhkarItemsScreen(
            collection: c, group: g, focusItemId: 'hisn/h-027/6'),
        key));
    await _shot(tester, key, 'adhkar_item_counted');
    expect(tester.takeException(), isNull);
  });

  testWidgets('counted card done', (tester) async {
    await size(tester);
    await _seedCounts(100);
    final c = hisn();
    final g = c.groups.firstWhere((x) => x.id == 'h-027');
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(
        AdhkarItemsScreen(
            collection: c, group: g, focusItemId: 'hisn/h-027/6'),
        key));
    await _shot(tester, key, 'adhkar_tap_done');
    expect(tester.takeException(), isNull);
  });

  testWidgets('sayyid al-istighfar', (tester) async {
    await size(tester);
    await _seedCounts(40);
    final c = curated();
    final g = c.groups.firstWhere((x) => x.id == 'sunnah');
    final key = GlobalKey();
    await tester
        .pumpWidget(_wrap(AdhkarItemsScreen(collection: c, group: g), key));
    await _shot(tester, key, 'adhkar_sayyid');
    expect(tester.takeException(), isNull);
  });

  testWidgets('ayat al-kursi', (tester) async {
    await size(tester);
    await _seedCounts(40);
    final c = curated();
    final g = c.groups.firstWhere((x) => x.id == 'quranic');
    final key = GlobalKey();
    await tester
        .pumpWidget(_wrap(AdhkarItemsScreen(collection: c, group: g), key));
    await _shot(tester, key, 'adhkar_kursi');
    expect(tester.takeException(), isNull);
  });

  testWidgets('daily wird', (tester) async {
    await size(tester);
    await _seedCounts(100, variant: 'am', extra: {
      'hisn/h-027/2@am': 1,
      'hisn/h-001/1': 1,
      'hisn/h-028/1': 1,
    });
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(const AdhkarWirdScreen(), key));
    await _shot(tester, key, 'adhkar_wird');
    expect(tester.takeException(), isNull);
  });

  testWidgets('wird reminders', (tester) async {
    await size(tester);
    await _seedCounts(40);
    // بند واحد مقفول عشان الحالتين يبانوا في نفس الرندر
    await WirdReminderStore.setEnabled('sleep', false);
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(const WirdRemindersScreen(), key));
    await _shot(tester, key, 'adhkar_wird_reminders');
    expect(tester.takeException(), isNull);
  });

  testWidgets('daily wird light', (tester) async {
    await size(tester);
    await _seedCounts(100, variant: 'am', extra: {
      'hisn/h-027/2@am': 1,
      'hisn/h-001/1': 1,
      'hisn/h-028/1': 1,
    });
    AppColors.palette = AppPalette.light;
    final key = GlobalKey();
    await tester.pumpWidget(_wrapLight(const AdhkarWirdScreen(), key));
    await _shot(tester, key, 'adhkar_wird_light');
    expect(tester.takeException(), isNull);
  });

  testWidgets('tally mid count', (tester) async {
    await size(tester);
    await _seedTally(14, yesterday: 21);
    final c = hisn();
    final g = c.groups.firstWhere((x) => x.number == 23);
    final key = GlobalKey();
    await tester
        .pumpWidget(_wrap(AdhkarItemsScreen(collection: c, group: g), key));
    await _shot(tester, key, 'adhkar_tally_before');
    expect(tester.takeException(), isNull);
  });

  testWidgets('tally passed yesterday', (tester) async {
    await size(tester);
    await _seedTally(23, yesterday: 21);
    final c = hisn();
    final g = c.groups.firstWhere((x) => x.number == 23);
    final key = GlobalKey();
    await tester
        .pumpWidget(_wrap(AdhkarItemsScreen(collection: c, group: g), key));
    await _shot(tester, key, 'adhkar_tally_passed');
    expect(tester.takeException(), isNull);
  });

  testWidgets('tally first day', (tester) async {
    await size(tester);
    await _seedTally(0, firstDay: true);
    final c = hisn();
    final g = c.groups.firstWhere((x) => x.number == 23);
    final key = GlobalKey();
    await tester
        .pumpWidget(_wrap(AdhkarItemsScreen(collection: c, group: g), key));
    await _shot(tester, key, 'adhkar_tally_first');
    expect(tester.takeException(), isNull);
  });

  testWidgets('wird after-prayer row counts prayers', (tester) async {
    await size(tester);
    final today = DayBoundary.todayKey();
    SharedPreferences.setMockInitialValues(<String, Object>{
      'adhkar_counts': jsonEncode({
        // أذكار بعد الصلاة اتقالت ٣ مرات كاملة النهاردة
        for (var i = 1; i <= 8; i++) '$today|hisn/h-025/$i': 3,
      }),
    });
    await StorageService.init();
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(const AdhkarWirdScreen(), key));
    await _shot(tester, key, 'adhkar_wird_prayers');
    expect(tester.takeException(), isNull);
  });

  testWidgets('wird tally row', (tester) async {
    await size(tester);
    await _seedTally(23, yesterday: 21);
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(const AdhkarWirdScreen(), key));
    await _shot(tester, key, 'adhkar_wird_tally');
    expect(tester.takeException(), isNull);
  });

  testWidgets('root light', (tester) async {
    await size(tester);
    await _seedCounts(40, lastGroup: 'h-027');
    AppColors.palette = AppPalette.light;
    final key = GlobalKey();
    await tester.pumpWidget(_wrapLight(
        Scaffold(backgroundColor: AppColors.bg, body: const AdhkarScreen()),
        key));
    await tester.pump(const Duration(milliseconds: 400));
    await _shot(tester, key, 'adhkar_root_light');
    expect(tester.takeException(), isNull);
  });

  testWidgets('search', (tester) async {
    await size(tester);
    await _seedCounts(40);
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(
        Scaffold(backgroundColor: AppColors.bg, body: const AdhkarScreen()),
        key));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.enterText(find.byType(TextField).first, 'لا تأخذه سنة');
    await _shot(tester, key, 'adhkar_search');
    expect(tester.takeException(), isNull);
  });

  testWidgets('sources', (tester) async {
    await size(tester);
    await _seedCounts(40);
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(const AdhkarSourcesScreen(), key));
    await _shot(tester, key, 'adhkar_sources');
    expect(tester.takeException(), isNull);
  });
}
