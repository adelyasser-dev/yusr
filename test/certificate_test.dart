import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/core/utils/hijri.dart';
import 'package:khatma_pro/features/analytics/khatma_certificate.dart';

/// شهادة الختمة: التاريخ الهجري (أم القرى)، والكلمات اللي بتتغيّر بالجنس،
/// والنيّة اللي لازم تفضل مخفية لحد ما المستخدم يفعّلها بنفسه.
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

void main() {
  // الخطوط الحقيقية، عشان الاختبار يقيس نفس اللي بيطلع على الجهاز.
  setUpAll(() async {
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font(
        'IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('ArefRuqaa', 'assets/fonts/ArefRuqaa-Regular.ttf');
    await _font('ArefRuqaa', 'assets/fonts/ArefRuqaa-Bold.ttf');
  });

  group('التاريخ الهجري', () {
    test('مطابق لأم القرى في تواريخ معروفة', () {
      final a = toHijri(DateTime(2026, 3, 3));
      expect(a.toString(), '1447-9-14');
      expect(a!.label, '١٤ رمضان ١٤٤٧');

      final b = toHijri(DateTime(2026, 12, 10));
      expect(b.toString(), '1448-7-1');

      final c = toHijri(DateTime(2025, 3, 1));
      expect(c.toString(), '1446-9-1');
    });

    test('التاريخ الميلادي بيتكتب بالعربي', () {
      expect(gregorianLabel(DateTime(2026, 4, 10)), '١٠ أبريل ٢٠٢٦');
    });

    test('بره جدول أم القرى بيرجّع null بدل تاريخ غلط', () {
      expect(toHijri(DateTime(1990, 1, 1)), isNull);
      expect(toHijri(DateTime(2100, 1, 1)), isNull);
    });
  });

  group('شهادة الختمة', () {
    Future<void> pump(WidgetTester tester, Widget child) async {
      AppColors.palette = AppPalette.light;
      tester.view.physicalSize = const Size(1080, 1527);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        locale: const Locale('ar'),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Center(
            child: SizedBox(
              width: KhatmaCertificate.width,
              height: KhatmaCertificate.height,
              child: child,
            ),
          ),
        ),
      ));
      await tester.pump();
    }

    KhatmaCertificate cert({
      bool showIntention = false,
      String? intention,
    }) =>
        KhatmaCertificate(
          name: 'محمد أحمد',
          startedAt: DateTime(2026, 3, 1),
          finishedAt: DateTime(2026, 4, 10),
          showIntention: showIntention,
          intention: intention,
        );

    testWidgets('الاسم والصيغة الشخصية والتواريخ', (tester) async {
      await pump(tester, cert());
      expect(find.text('محمد أحمد'), findsOneWidget);
      expect(find.text('تمّت بحمد الله'), findsOneWidget);
      expect(find.text('أتممتُ ختم القرآن الكريم قراءةً'), findsOneWidget);
      expect(find.text('٦٠٤ صفحة · من ١ مارس ٢٠٢٦ إلى ١٠ أبريل ٢٠٢٦'),
          findsOneWidget);
      expect(
          find.text('الموافق ١٢ رمضان ١٤٤٧ إلى ٢٢ شوال ١٤٤٧'), findsOneWidget);
      // مفيش جهة ولا صيغة «الطالب» ولا «تشهد»
      expect(find.textContaining('دار السلام'), findsNothing);
      expect(find.textContaining('تشهد'), findsNothing);
      expect(find.text('الطالب'), findsNothing);
    });

    testWidgets('النيّة مخفية افتراضيًا', (tester) async {
      await pump(tester, cert(intention: 'صدقة جارية لوالدي رحمه الله'));
      expect(find.textContaining('النيّة'), findsNothing);
      expect(find.textContaining('صدقة جارية'), findsNothing);
    });

    testWidgets('النيّة بتظهر لما المستخدم يفعّلها', (tester) async {
      await pump(tester,
          cert(showIntention: true, intention: 'صدقة جارية لوالدي رحمه الله'));
      expect(
          find.textContaining('صدقة جارية لوالدي رحمه الله'), findsOneWidget);
    });
  });
}
