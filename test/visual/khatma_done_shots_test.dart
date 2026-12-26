import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/ui/app_icons.dart';
import 'package:khatma_pro/features/reading/app_state.dart';
import 'package:khatma_pro/main.dart';
import 'package:khatma_pro/shared/models/models.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

const _plex = 'IBMPlexSansArabic';

/// إشعار أندرويد زي ما بيظهر — مُحاكاة للتصميم، مش لقطة من جهاز.
class _NotifCard extends StatelessWidget {
  final bool dark;
  const _NotifCard({required this.dark});

  @override
  Widget build(BuildContext context) {
    final card   = dark ? const Color(0xFF1E1F23) : const Color(0xFFFFFFFF);
    final title  = dark ? const Color(0xFFECECEF) : const Color(0xFF17171A);
    final muted  = dark ? const Color(0xFFA8A8B2) : const Color(0xFF5E5E67);
    final gold   = const Color(0xFFC9A84C);
    // على الكارت الأبيض الذهبي الفاتح مش مقروء، فبيغمق شوية.
    final ink    = dark ? gold : const Color(0xFF8A6A1F);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        width: 393,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        decoration: BoxDecoration(
          color: card,
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(dark ? 0.55 : 0.18),
              blurRadius: 26,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: ink.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Center(
                    child: AppIcon(AppIcons.moon, size: 16, stroke: 2, color: ink),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Text('يَسِر',
                            style: TextStyle(
                                fontFamily: _plex,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: muted)),
                        const SizedBox(width: 6),
                        Container(
                          width: 3.5,
                          height: 3.5,
                          decoration: BoxDecoration(
                              color: muted, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 6),
                        Text('الآن',
                            style: TextStyle(
                                fontFamily: _plex, fontSize: 12, color: muted)),
                      ]),
                      const SizedBox(height: 3),
                      Text('أحسنت! أتممت الختمة',
                          style: TextStyle(
                              fontFamily: _plex,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: title)),
                      const SizedBox(height: 4),
                      Text(
                        '٦٠٤ صفحة في ٢٤ يوم، تقبَّل الله منك.\n'
                        'ختمة جديدة بنفس خطتك: ٦٠٤ صفحة في ٣٠ يوم.',
                        style: TextStyle(
                            fontFamily: _plex,
                            fontSize: 13,
                            height: 1.65,
                            color: muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                AppIcon(AppIcons.chevronDown,
                    size: 16, stroke: 2, color: muted),
              ],
            ),
            const SizedBox(height: 12),
            Divider(height: 1, thickness: 1, color: ink.withOpacity(0.16)),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                    decoration: BoxDecoration(
                      color: ink.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: ink.withOpacity(0.40)),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      AppIcon(AppIcons.play, size: 14, stroke: 2, color: ink),
                      const SizedBox(width: 7),
                      Text('ابدأ ختمة جديدة',
                          style: TextStyle(
                              fontFamily: _plex,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: ink)),
                    ]),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}

Future<void> _shot(WidgetTester tester, GlobalKey key, String name,
    {double pixelRatio = 3.0}) async {
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: pixelRatio);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('/tmp/done_shots')..createSync(recursive: true);
    final file = File('${dir.path}/$name.png');
    file.writeAsBytesSync(data!.buffer.asUint8List());
    // ignore: avoid_print
    print('SHOT ${file.path} ${img.width}x${img.height}');
  });
}

void main() {
  late AppState state;

  setUpAll(() async {
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font(_plex, 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font(_plex, 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');

    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();

    final now = DateTime.now();

    // ختمة خلصت النهاردة بعد ٢٤ يوم من خطة ٣٠ يوم.
    final started = now.subtract(const Duration(days: 24));
    await StorageService.saveKhatmas([
      Khatma(
        id: 'k0',
        startedAt: started,
        finishedAt: now,
        pagesRead: 604,
        intention: 'صدقة جارية لوالدي رحمه الله',
      ),
    ]);
    await StorageService.saveAwaitingNextKhatma(true);

    // سجل قراءة واقعي: ٦٠٤ صفحة على ٢٤ يوم.
    final logs = <String, DailyLog>{};
    var day = 1;
    var left = 604;
    for (var back = 23; back >= 0; back--) {
      final d = now.subtract(Duration(days: back));
      final key =
          '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      final pages = back == 0 ? left : (left / (back + 1)).round().clamp(1, 40);
      left -= pages;
      logs[key] = DailyLog.empty(key, day).addSession(ReadingSession(
        id: 'seed-$key',
        dateKey: key,
        ramadanDay: day,
        pagesRead: pages,
        prayer: 'isha',
        mode: 'manual',
        durationSecs: pages * 45,
        createdAt: d,
      ));
      day++;
    }
    await StorageService.saveAllLogs(logs);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('streak_count', 24);

    state = AppState();
    await state.init();
    await state.updateSettings(state.settings.copyWith(
      themeMode: 'dark',
      planDays: 30,
      planStart: started,
    ));
    state.setCurrentPage(604);
  });

  testWidgets('notification dark', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: Container(
        width: 393,
        color: const Color(0xFF101014),
        padding: const EdgeInsets.fromLTRB(0, 26, 0, 26),
        child: const Center(child: _NotifCard(dark: true)),
      ),
    ));
    await tester.pump();
    await _shot(tester, key, 'khatma_notif_dark', pixelRatio: 3.0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('notification light', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: Container(
        width: 393,
        color: const Color(0xFFEDE3D0),
        padding: const EdgeInsets.fromLTRB(0, 26, 0, 26),
        child: const Center(child: _NotifCard(dark: false)),
      ),
    ));
    await tester.pump();
    await _shot(tester, key, 'khatma_notif_light', pixelRatio: 3.0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('home after completion (phone)', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556); // 393x852 @3x
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: ChangeNotifierProvider<AppState>.value(
        value: state,
        child: const KhatmaProApp(),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await _shot(tester, key, 'khatma_done_home', pixelRatio: 2.0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('home after completion (whole card)', (tester) async {
    tester.view.physicalSize = const Size(1179, 4500); // 393x1500 @3x
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: ChangeNotifierProvider<AppState>.value(
        value: state,
        child: const KhatmaProApp(),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await _shot(tester, key, 'khatma_done_full', pixelRatio: 2.0);
    expect(tester.takeException(), isNull);
  });

}
