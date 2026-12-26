import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/features/adhkar/adhkar_card.dart';
import 'package:khatma_pro/features/adhkar/adhkar_meaning_sheet.dart';
import 'package:khatma_pro/features/adhkar/adhkar_models.dart';
import 'package:khatma_pro/features/adhkar/adhkar_service.dart';
import 'package:khatma_pro/shared/services/storage_service.dart';

/// «المعنى والفضل» من كارت الذكر:
///  • كل ذكر في الكتاب عنده معنى، فالشيت بيفتح من كل باب.
///  • ذكر من غير أي محتوى مابيظهرش له الزر، ولو فتح الشيت بيقول إنه فاضي.
///  • الحقل الفاضي مايتعرضش أبدًا (لا فضل فاضي ولا درجة فاضية).
Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

Widget _app(Widget child, {Key? key}) => MaterialApp(
      key: key,
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      builder: (context, c) => Directionality(
        textDirection: TextDirection.rtl,
        child: c ?? const SizedBox.shrink(),
      ),
      home: Scaffold(backgroundColor: AppColors.bg, body: child),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font(
        'IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await StorageService.init();
    await AdhkarService.load();
  });

  setUp(() => AppColors.palette = AppPalette.dark);

  AdhkarCollection hisn() =>
      AdhkarService.collections.firstWhere((c) => c.id == 'hisn');

  List<AdhkarItem> allItems() =>
      hisn().groups.expand((g) => g.items).toList();

  test('كل ذكر في الكتاب عنده معنى، ومفيش حقل فاضي بيتعرض', () {
    final items = allItems();
    expect(items.length, 267);
    final withoutMeaning = items.where((i) => i.meaning == null).toList();
    expect(withoutMeaning.map((i) => i.id).toList(), isEmpty);
    for (final i in items) {
      // القيم الفاضية بتيجي null من الموديل، مش نصوص فاضية.
      for (final pair in {
        'meaning': i.meaning,
        'fadl': i.fadl,
        'source': i.source,
        'grade': i.grade,
        'gradeNote': i.gradeNote,
      }.entries) {
        if (pair.value != null) {
          expect(pair.value!.trim().isEmpty, isFalse,
              reason: '${i.id} فيه ${pair.key} فاضي');
        }
      }
    }
  });

  test('الحقل الفاضي في الملف بيتحول لـ null', () {
    final item = AdhkarItem.fromJson(const {
      'id': 'x/1',
      'text': 'ذكر',
      'meaning': '  ',
      'fadl': '',
      'source': '',
      'grade': '',
    });
    expect(item.meaning, isNull);
    expect(item.fadl, isNull);
    expect(item.source, isNull);
    expect(item.grade, isNull);
  });

  testWidgets('الشيت بيفتح من كارت الذكر في كل باب', (tester) async {
    final col = hisn();
    expect(col.groups.length, 132);
    for (final g in col.groups) {
      final item = g.items.first;
      await tester.pumpWidget(_app(
        SingleChildScrollView(
          child: AdhkarCard(item: item, collection: col),
        ),
        key: UniqueKey(),
      ));
      await tester.pump();
      final button = find.text('المعنى والفضل');
      expect(button, findsOneWidget, reason: 'باب ${g.number} (${item.id})');
      await tester.tap(button);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      // الشيت مفتوح: عنوانه + قسم المعنى.
      expect(find.text('المعنى والفضل'), findsWidgets);
      expect(find.text('المعنى'), findsOneWidget,
          reason: 'باب ${g.number} (${item.id})');
      if (item.fadl == null) {
        expect(find.text('الفضل'), findsNothing,
            reason: 'باب ${g.number} ذكر ${item.id} مالوش فضل');
      }
    }
  });

  testWidgets('ذكر من غير محتوى: مفيش زر، والشيت بيقول إنه فاضي',
      (tester) async {
    final col = hisn();
    const bare = AdhkarItem(id: 'hisn/h-999/1', text: 'ذكر من غير حاشية');
    await tester.pumpWidget(_app(
      SingleChildScrollView(
        child: AdhkarCard(item: bare, collection: col),
      ),
      key: UniqueKey(),
    ));
    await tester.pump();
    expect(find.text('المعنى والفضل'), findsNothing);

    await tester.pumpWidget(_app(AdhkarMeaningSheet(item: bare)));
    await tester.pump();
    expect(find.text('لسه مفيش معنى ولا تخريج للذكر ده.'), findsOneWidget);
    expect(find.text('الفضل'), findsNothing);
    expect(find.text('المعنى'), findsNothing);
    expect(find.text('التخريج'), findsNothing);
  });
}
