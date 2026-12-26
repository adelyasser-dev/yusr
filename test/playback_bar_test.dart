import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/reminders/playback_bar.dart';

/// شريط التشغيل في شاشة التذكير: حالة حقيقية مش شكل ثابت.
void main() {
  setUp(() => AppColors.palette = AppPalette.light);

  Future<void> pump(WidgetTester tester, PlaybackBar bar) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: Center(child: bar)),
      ),
    ));
    await tester.pump();
  }

  testWidgets('في النص: تقدّم حقيقي، ووقت بالعربي، وزرار إيقاف مؤقت',
      (tester) async {
    await pump(
        tester,
        PlaybackBar(
          position: const Duration(milliseconds: 1800),
          duration: const Duration(seconds: 4),
          playing: true,
          completed: false,
          onPlayPause: () {},
          onReplay: () {},
        ));

    final indicator = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator));
    expect(indicator.value, closeTo(0.45, 0.01),
        reason: 'التقدّم لازم يبقى نسبة الموضع للمدة');
    // «٠:٠١ من ٠:٠٤» — «من» مش شرطة، عشان الرقمين مايتقلبوش في RTL.
    expect(find.text('٠:٠١ من ٠:٠٤'), findsOneWidget);
    expect(find.byKey(const Key('reminder-play-pause')), findsOneWidget);
    expect(find.byKey(const Key('reminder-replay')), findsNothing);
  });

  testWidgets('خلص: الشريط على الآخر وزرار «أعد»', (tester) async {
    await pump(
        tester,
        PlaybackBar(
          position: const Duration(seconds: 4),
          duration: const Duration(seconds: 4),
          playing: false,
          completed: true,
          onPlayPause: () {},
          onReplay: () {},
        ));

    final indicator = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator));
    expect(indicator.value, 1.0);
    expect(find.text('٠:٠٤ من ٠:٠٤'), findsOneWidget);
    expect(find.byKey(const Key('reminder-replay')), findsOneWidget);
    expect(find.text('أعد'), findsOneWidget);
    expect(find.byKey(const Key('reminder-play-pause')), findsNothing);
  });

  testWidgets('المشغّل رفض الملف: كلام بالعربي بدل شريط ميت', (tester) async {
    var retried = 0;
    await pump(
        tester,
        PlaybackBar(
          position: Duration.zero,
          duration: Duration.zero,
          playing: false,
          completed: false,
          error: 'مش قادر أشغّل التسجيل على الجهاز ده',
          onRetry: () => retried++,
          onPlayPause: () {},
          onReplay: () {},
        ));

    expect(find.byType(LinearProgressIndicator), findsNothing,
        reason: 'مفيش شريط تقدّم لما الصوت مش شغّال أصلًا');
    expect(find.text('مش قادر أشغّل التسجيل على الجهاز ده'), findsOneWidget);
    await tester.tap(find.text('حاول تاني'));
    expect(retried, 1);
  });

  test('الوقت بيتكتب بأرقام عربية-هندية', () {
    expect(PlaybackBar.clock(const Duration(seconds: 5)), '٠:٠٥');
    expect(PlaybackBar.clock(const Duration(minutes: 1, seconds: 7)), '١:٠٧');
  });
}
