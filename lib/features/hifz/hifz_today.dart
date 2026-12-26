import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../reading/digital/quran_repository.dart';
import 'hifz_plan.dart';

/// ورد الحفظ بتاع النهاردة — من نفس إعدادات «خطة الحفظ».
///
/// بيقرا نفس المفتاح اللي شاشة الخطة بتكتبه، فمفيش نسخة تانية من الخطة
/// ومفيش إعداد بيتكرر.
class HifzToday {
  /// صفحات النهاردة الجديدة، وكام صفحة فاضلة لحد الختم.
  final List<int> todayPages;
  final bool isRest;
  final int pagesLeft;
  final DateTime? finishDate;

  const HifzToday({
    required this.todayPages,
    required this.isRest,
    required this.pagesLeft,
    required this.finishDate,
  });

  bool get hasPlan => todayPages.isNotEmpty || isRest;

  static const String prefsKey = 'hifz_plan_config_v1';

  static List<int> scopePages(
      String scope, Set<int> chosenJuz) {
    final repo = QuranRepository.instance;
    switch (scope) {
      case 'whole':
        return List<int>.generate(QuranRepository.pageCount, (i) => i + 1);
      case 'chosen':
        final juz = chosenJuz.toList()..sort();
        final pages = <int>{};
        for (final j in juz) {
          final from = repo.pageOfJuz(j);
          final to = j < QuranRepository.juzCount
              ? repo.pageOfJuz(j + 1) - 1
              : QuranRepository.pageCount;
          for (var p = from; p <= to; p++) {
            pages.add(p);
          }
        }
        return pages.toList()..sort();
      case 'juzAmma':
      default:
        final from = repo.pageOfJuz(30);
        return List<int>.generate(
            QuranRepository.pageCount - from + 1, (i) => from + i);
    }
  }

  /// بيرجّع null لو مفيش خطة محفوظة.
  static Future<HifzToday?> load({DateTime? now}) async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(prefsKey);
    if (raw == null) return null;
    Map<String, dynamic> j;
    try {
      j = jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
    final scope = (j['scope'] as String?) ?? 'juzAmma';
    final pagesPerDay = (j['pagesPerDay'] as num?)?.toInt() ?? 1;
    final wd = (j['weekdays'] as List<dynamic>?)?.cast<num>();
    final weekdays = (wd == null || wd.isEmpty)
        ? <int>{1, 2, 3, 4, 5, 6, 7}
        : wd.map((e) => e.toInt()).toSet();
    final cj = (j['chosenJuz'] as List<dynamic>?)?.cast<num>();
    final chosen = (cj == null || cj.isEmpty)
        ? <int>{29, 30}
        : cj.map((e) => e.toInt()).toSet();

    final plan = HifzPlan.build(
      config: HifzPlanConfig(
        scopePages: scopePages(scope, chosen),
        pagesPerDay: pagesPerDay,
        memoriseWeekdays: weekdays,
        startDate: DateTime.now(),
      ),
      verseKeysOfPage: (pg) =>
          QuranRepository.instance.page(pg).verses.map((v) => v.key).toList(),
    );
    if (plan.days.isEmpty) return null;

    final today = now ?? DateTime.now();
    final d = DateTime(today.year, today.month, today.day);
    HifzDay? day;
    for (final x in plan.days) {
      final xd = DateTime(x.date.year, x.date.month, x.date.day);
      if (xd == d) {
        day = x;
        break;
      }
    }
    // لو النهاردة خارج أيام الخطة، بنعرض أقرب يوم جاي.
    day ??= plan.days.firstWhere(
      (x) => DateTime(x.date.year, x.date.month, x.date.day).isAfter(d),
      orElse: () => plan.days.last,
    );

    // فاضل لحد الختم: صفحات الخطة اللي لسه ماجتش بعد النهاردة + بتاعت النهاردة.
    var left = day.newPages.length;
    final dayIdx = plan.days.indexOf(day);
    for (var i = dayIdx + 1; i < plan.days.length; i++) {
      left += plan.days[i].newPages.length;
    }
    return HifzToday(
      todayPages: day.newPages,
      isRest: day.isRest,
      pagesLeft: left,
      finishDate: plan.finishDate,
    );
  }
}
