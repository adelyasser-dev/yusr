import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/ui/font_scale_pill.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/adhkar/adhkar_models.dart';
import 'package:khatma_pro/features/adhkar/adhkar_screen.dart';
import 'package:khatma_pro/features/adhkar/adhkar_service.dart';
import 'package:khatma_pro/features/adhkar/adhkar_wird_screen.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/day_boundary.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// رندرات خط الأذكار: أصغر درجة وأكبر درجة، على أطول ذكر في الكتاب
/// اللي عليه حاشية — طولي وعرضي.
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

Future<void> _shot(WidgetTester tester, GlobalKey key, String name,
    {double pixelRatio = 2.0}) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: pixelRatio);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('/tmp/scale_shots')..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    // ignore: avoid_print
    print('SHOT ${dir.path}/$name.png ${img.width}x${img.height}');
  });
}

late AppState state;

Widget _wrap(Widget child, GlobalKey key) => RepaintBoundary(
      key: key,
      child: ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          theme: AppTheme.dark,
          debugShowCheckedModeBanner: false,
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
      ),
    );

AdhkarItem _longestWithFootnote() {
  AdhkarItem? best;
  for (final c in AdhkarService.collections) {
    for (final g in c.groups) {
      for (final it in g.items) {
        if ((it.footnote ?? '').isEmpty) continue;
        if (best == null || it.text.length > best.text.length) best = it;
      }
    }
  }
  return best!;
}

AdhkarGroup _groupOf(AdhkarItem item) {
  for (final c in AdhkarService.collections) {
    for (final g in c.groups) {
      if (g.items.any((i) => i.id == item.id)) return g;
    }
  }
  throw StateError('مفيش مجموعة');
}

AdhkarCollection _collectionOf(AdhkarItem item) {
  for (final c in AdhkarService.collections) {
    for (final g in c.groups) {
      if (g.items.any((i) => i.id == item.id)) return c;
    }
  }
  throw StateError('مفيش مجموعة');
}

void main() {
  setUpAll(() async {
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font(
        'IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('KFGQPC', 'assets/fonts/KFGQPC-Hafs-Uthmanic.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    await AdhkarService.load();
  });

  setUp(() => AppColors.palette = AppPalette.dark);

  Future<void> boot(double scale) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'app_settings': jsonEncode(AppSettings(adhkarScale: scale).toJson()),
    });
    await StorageService.init();
    DayBoundary.debugReset();
    state = AppState();
    await state.init();
  }

  Future<void> pumpReading(WidgetTester tester, GlobalKey key,
      {required Size size}) async {
    final item = _longestWithFootnote();
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(
      AdhkarItemsScreen(
        collection: _collectionOf(item),
        group: _groupOf(item),
        focusItemId: item.id,
      ),
      key,
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  const portrait = Size(393, 852);
  const landscape = Size(852, 393);

  // أربع درجات — نفس درجات المصحف بالحرف — وكل واحدة بصورة في الطولي،
  // وواحدة عرضي بتورّي الشريط وهو مضغوط.
  for (var i = 0; i < kFontScaleSteps.length; i++) {
    final step = kFontScaleSteps[i];
    testWidgets('الدرجة ${i + 1} طولي ($step)', (tester) async {
      await boot(step);
      final key = GlobalKey();
      await pumpReading(tester, key, size: portrait);
      await _shot(tester, key, 'level${i + 1}_portrait');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('أكبر درجة طولي: الحاشية', (tester) async {
    await boot(kFontScaleSteps.last);
    final key = GlobalKey();
    await pumpReading(tester, key, size: portrait);
    final item = _longestWithFootnote();
    final foot = find.textContaining(item.footnote!.substring(0, 10));
    await tester.scrollUntilVisible(foot, 300,
        scrollable: find.byType(Scrollable).last);
    await tester.pump();
    await _shot(tester, key, 'level4_portrait_foot');
    expect(tester.takeException(), isNull);
  });

  testWidgets('أصغر درجة عرضي', (tester) async {
    await boot(kFontScaleSteps.first);
    final key = GlobalKey();
    await pumpReading(tester, key, size: landscape);
    await _shot(tester, key, 'level1_landscape');
    expect(tester.takeException(), isNull);
  });

  testWidgets('أكبر درجة عرضي', (tester) async {
    await boot(kFontScaleSteps.last);
    final key = GlobalKey();
    await pumpReading(tester, key, size: landscape);
    await _shot(tester, key, 'level4_landscape');
    final item = _longestWithFootnote();
    final foot = find.textContaining(item.footnote!.substring(0, 10));
    await tester.scrollUntilVisible(foot, 300,
        scrollable: find.byType(Scrollable).last);
    await tester.pump();
    await _shot(tester, key, 'level4_landscape_foot');
    expect(tester.takeException(), isNull);
  });

  testWidgets('الورد بأكبر درجة عرضي', (tester) async {
    await boot(kFontScaleSteps.last);
    final key = GlobalKey();
    tester.view.physicalSize = landscape * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(const AdhkarWirdScreen(), key));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _shot(tester, key, 'scale_large_wird_landscape');
    expect(tester.takeException(), isNull);
  });
}
