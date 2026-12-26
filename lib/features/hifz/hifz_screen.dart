import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../reading/digital/quran_repository.dart';
import 'hifz_plan.dart';

/// خطة الحفظ: تلات أعمدة كل يوم — جديد، ربط، مراجعة.
///
/// الخطة دي **فوق** خطة الختمة مش بدلها: الختمة عدّاد قراءة، والحفظ عدّاد
/// تثبيت. المستخدم بيختار النطاق وكام صفحة في اليوم وأيام الحفظ، والخطة
/// بتتحسب على الجهاز من غير نت.
class HifzScreen extends StatefulWidget {
  const HifzScreen({super.key});

  @override
  State<HifzScreen> createState() => _HifzScreenState();
}

class _HifzScreenState extends State<HifzScreen> {
  static const String _prefsKey = 'hifz_plan_config_v1';

  bool _loaded = false;
  String _scope = 'juzAmma'; // whole | juzAmma | chosen
  final Set<int> _chosenJuz = <int>{29, 30};
  int _pagesPerDay = 1;
  Set<int> _weekdays = <int>{1, 2, 3, 4, 6, 7};
  HifzPlan? _plan;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    await QuranRepository.instance.ensureLoaded();
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_prefsKey);
      if (raw != null) {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        _scope = (j['scope'] as String?) ?? _scope;
        _pagesPerDay = (j['pagesPerDay'] as num?)?.toInt() ?? _pagesPerDay;
        final wd = (j['weekdays'] as List<dynamic>?)?.cast<num>();
        if (wd != null && wd.isNotEmpty) {
          _weekdays = wd.map((e) => e.toInt()).toSet();
        }
        final cj = (j['chosenJuz'] as List<dynamic>?)?.cast<num>();
        if (cj != null && cj.isNotEmpty) {
          _chosenJuz
            ..clear()
            ..addAll(cj.map((e) => e.toInt()));
        }
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() => _loaded = true);
    _rebuild();
  }

  Future<void> _save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(
          _prefsKey,
          jsonEncode(<String, Object?>{
            'scope': _scope,
            'pagesPerDay': _pagesPerDay,
            'weekdays': _weekdays.toList()..sort(),
            'chosenJuz': _chosenJuz.toList()..sort(),
          }));
    } catch (_) {}
  }

  List<int> _scopePages() {
    final repo = QuranRepository.instance;
    switch (_scope) {
      case 'whole':
        return List<int>.generate(QuranRepository.pageCount, (i) => i + 1);
      case 'chosen':
        final juz = _chosenJuz.toList()..sort();
        final pages = <int>{};
        for (final j in juz) {
          final from = repo.pageOfJuz(j);
          final to = j < QuranRepository.juzCount ? repo.pageOfJuz(j + 1) - 1 : 604;
          for (var p = from; p <= to; p++) {
            pages.add(p);
          }
        }
        return pages.toList()..sort();
      case 'juzAmma':
      default:
        final from = repo.pageOfJuz(30);
        return List<int>.generate(605 - from, (i) => from + i);
    }
  }

  void _rebuild() {
    final pages = _scopePages();
    final plan = HifzPlan.build(
      config: HifzPlanConfig(
        scopePages: pages,
        pagesPerDay: _pagesPerDay,
        memoriseWeekdays: _weekdays.isEmpty ? <int>{1, 2, 3, 4, 5, 6, 7} : _weekdays,
        startDate: DateTime.now(),
      ),
      verseKeysOfPage: (p) =>
          QuranRepository.instance.page(p).verses.map((v) => v.key).toList(),
    );
    setState(() => _plan = plan);
    _save();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.bg,
        appBar: AppBar(
          backgroundColor: AppColors.bg,
          title: Text('خطة الحفظ', style: AppTextStyles.headline3),
        ),
        body: !_loaded
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: <Widget>[
                  _scopeCard(),
                  const SizedBox(height: 12),
                  _settingsCard(),
                  const SizedBox(height: 12),
                  _summaryCard(),
                  const SizedBox(height: 12),
                  _daysList(),
                ],
              ),
      ),
    );
  }

  Widget _card({required Widget child}) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: child,
      );

  Widget _scopeCard() {
    Widget choice(String value, String label) => Padding(
          padding: const EdgeInsets.only(left: 6, bottom: 6),
          child: ChoiceChip(
            label: Text(label, style: AppTextStyles.caption),
            selected: _scope == value,
            selectedColor: AppColors.gold.withValues(alpha: 0.25),
            backgroundColor: AppColors.surface,
            onSelected: (_) {
              setState(() => _scope = value);
              _rebuild();
            },
          ),
        );
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('النطاق', style: AppTextStyles.body),
          const SizedBox(height: 8),
          Wrap(children: <Widget>[
            choice('juzAmma', 'جزء عمّ'),
            choice('whole', 'القرآن كامل'),
            choice('chosen', 'أجزاء مختارة'),
          ]),
          if (_scope == 'chosen') ...<Widget>[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (var j = 1; j <= QuranRepository.juzCount; j++)
                  FilterChip(
                    label: Text(arNum(j), style: AppTextStyles.caption),
                    selected: _chosenJuz.contains(j),
                    selectedColor: AppColors.gold.withValues(alpha: 0.25),
                    backgroundColor: AppColors.surface,
                    onSelected: (on) {
                      setState(() {
                        if (on) {
                          _chosenJuz.add(j);
                        } else {
                          _chosenJuz.remove(j);
                        }
                      });
                      _rebuild();
                    },
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _settingsCard() {
    const names = <int, String>{
      DateTime.saturday: 'سبت',
      DateTime.sunday: 'حد',
      DateTime.monday: 'اتنين',
      DateTime.tuesday: 'تلات',
      DateTime.wednesday: 'أربع',
      DateTime.thursday: 'خميس',
      DateTime.friday: 'جمعة',
    };
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(children: <Widget>[
            Expanded(child: Text('صفحات جديدة في اليوم', style: AppTextStyles.body)),
            IconButton(
              onPressed: _pagesPerDay > 1
                  ? () {
                      setState(() => _pagesPerDay--);
                      _rebuild();
                    }
                  : null,
              icon: const Icon(Icons.remove_circle_outline),
              color: AppColors.gold,
            ),
            Text(arNum(_pagesPerDay), style: AppTextStyles.body),
            IconButton(
              onPressed: _pagesPerDay < 20
                  ? () {
                      setState(() => _pagesPerDay++);
                      _rebuild();
                    }
                  : null,
              icon: const Icon(Icons.add_circle_outline),
              color: AppColors.gold,
            ),
          ]),
          const SizedBox(height: 4),
          Text('أيام الحفظ', style: AppTextStyles.caption),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final e in names.entries)
                FilterChip(
                  label: Text(e.value, style: AppTextStyles.caption),
                  selected: _weekdays.contains(e.key),
                  selectedColor: AppColors.gold.withValues(alpha: 0.25),
                  backgroundColor: AppColors.surface,
                  onSelected: (on) {
                    setState(() {
                      if (on) {
                        _weekdays.add(e.key);
                      } else {
                        _weekdays.remove(e.key);
                      }
                    });
                    _rebuild();
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryCard() {
    final plan = _plan;
    if (plan == null) return const SizedBox.shrink();
    final finish = plan.finishDate;
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('خطتك', style: AppTextStyles.body),
          const SizedBox(height: 6),
          Text(
            '${arNum(plan.memoriseDayCount)} يوم حفظ · '
            '${finish == null ? '—' : 'بتخلص ${finish.day}/${finish.month}/${finish.year}'}',
            style: AppTextStyles.caption,
          ),
          const SizedBox(height: 4),
          Text(
            'كل صفحة = ١٥ سطر من مصحف المدينة، والآية ما بتتقسمش على يومين. '
            'يوم الراحة مالوش جديد ومراجعته مضاعفة.',
            style: AppTextStyles.caption,
          ),
        ],
      ),
    );
  }

  Widget _daysList() {
    final plan = _plan;
    if (plan == null || plan.days.isEmpty) {
      return _card(child: Text('اختار نطاق عشان تطلع الخطة.', style: AppTextStyles.caption));
    }
    final days = plan.days.take(45).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('أول ${arNum(days.length)} يوم', style: AppTextStyles.caption),
        const SizedBox(height: 8),
        for (var i = 0; i < days.length; i++) _dayCard(days[i], isToday: i == 0),
      ],
    );
  }

  Widget _dayCard(HifzDay d, {required bool isToday}) {
    const names = <int, String>{
      1: 'اتنين',
      2: 'تلات',
      3: 'أربع',
      4: 'خميس',
      5: 'جمعة',
      6: 'سبت',
      7: 'حد',
    };
    Widget column(String label, List<int> pages) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(
                width: 56,
                child: Text(label, style: AppTextStyles.caption),
              ),
              Expanded(
                child: Text(
                  pages.isEmpty ? '—' : _ranges(pages),
                  style: AppTextStyles.body,
                ),
              ),
            ],
          ),
        );
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isToday ? AppColors.surface : AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: isToday ? AppColors.gold : AppColors.border,
            width: isToday ? 1.4 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(children: <Widget>[
            Text(
              '${names[d.date.weekday] ?? ''} ${d.date.day}/${d.date.month}',
              style: AppTextStyles.body,
            ),
            if (d.isRest) ...<Widget>[
              const SizedBox(width: 6),
              Text('· راحة', style: AppTextStyles.caption),
            ],
          ]),
          if (!d.isRest) column('جديد', d.newPages),
          column('ربط', d.linkPages),
          column('مراجعة', d.reviewPages),
        ],
      ),
    );
  }

  /// "٥–٦، ٩" بدل قائمة أرقام طويلة.
  String _ranges(List<int> pages) {
    final sorted = pages.toSet().toList()..sort();
    final parts = <String>[];
    var start = sorted.first;
    var prev = start;
    for (var i = 1; i < sorted.length; i++) {
      final p = sorted[i];
      if (p == prev + 1) {
        prev = p;
        continue;
      }
      parts.add(start == prev ? arNum(start) : '${arNum(start)}–${arNum(prev)}');
      start = p;
      prev = p;
    }
    parts.add(start == prev ? arNum(start) : '${arNum(start)}–${arNum(prev)}');
    return parts.join('، ');
  }
}
