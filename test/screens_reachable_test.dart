import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/features/hifz/hifz_screen.dart';
import 'package:khatma_pro/features/settings/settings_screen.dart';
import 'package:khatma_pro/features/tasmee/tasmee_screen.dart';

/// حارس ضد العطل اللي حصل في 1.10.28: شاشتين موجودتين ومفيش حاجة بتفتحهم.
///
/// الاختبار الأول بيدور في الكود نفسه: أي شاشة معرّفة لازم يكون فيه ملف
/// **تاني** بينشئها. الاختبار التاني بيتأكد إن كل واحدة بتبني من غير استثناء.
void main() {
  final screens = <String, String>{
    'TasmeeScreen': 'lib/features/tasmee/tasmee_screen.dart',
    'HifzScreen': 'lib/features/hifz/hifz_screen.dart',
    'TasmeeEngineScreen': 'lib/features/settings/tasmee_engine_screen.dart',
  };

  test('كل شاشة معرّفة ليها حاجة بتنشئها من بره ملفها', () {
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();
    final sources = <String, String>{
      for (final f in files) f.path: f.readAsStringSync(),
    };

    for (final entry in screens.entries) {
      final name = entry.key;
      final owner = entry.value.replaceAll('\\', '/');
      final constructedSomewhere = sources.entries.any((e) {
        final path = e.key.replaceAll('\\', '/');
        var text = e.value;
        if (path.endsWith(owner)) {
          // في ملف التعريف نفسه بنشيل سطر «class Name» وبنسيب أي إنشاء.
          text = text.replaceAll(RegExp('class $name\\b'), '');
        }
        return RegExp('$name\\(').hasMatch(text);
      });
      expect(constructedSomewhere, isTrue,
          reason: '$name معرّفة ومحدش بينشئها — يعني المستخدم مش هيقدر يفتحها');
    }
  });

  test('الإعدادات بتوصل لكل شاشة من صفوفها', () {
    // الصفوف دي انتقلت في 1.11.0 من شاشة الإعدادات لجوه «الخطة والهدف»
    // (ملف plan_screen.dart)، والوصول من الإعدادات بقى: صف «الخطة والهدف»
    // ← PlanScreen ← الصف نفسه. الحارس بيتأكد من السلسلة كاملة، مش من
    // مكان الصف بس.
    final settings =
        File('lib/features/settings/settings_screen.dart').readAsStringSync();
    final plan = File('lib/features/settings/plan_screen.dart').readAsStringSync();
    expect(settings.contains('const PlanScreen()'), isTrue,
        reason: 'صف «الخطة والهدف» مش بيفتح شاشة الخطة');
    expect(settings.contains("label: 'الخطة والهدف'"), isTrue);
    expect(plan.contains('const TasmeeScreen()'), isTrue);
    expect(plan.contains('const HifzScreen()'), isTrue);
    expect(plan.contains('const TasmeeEngineScreen()'), isTrue);
    expect(plan.contains("label: 'التسميع'"), isTrue);
    expect(plan.contains("label: 'خطة الحفظ'"), isTrue);
  });

  testWidgets('شاشة التسميع بتبني من غير استثناء', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(const MaterialApp(home: TasmeeScreen()));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    expect(find.text('التسميع'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('شاشة خطة الحفظ بتبني من غير استثناء', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(const MaterialApp(home: HifzScreen()));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    expect(find.text('خطة الحفظ'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
