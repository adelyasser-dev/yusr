import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_icons.dart';
import '../../core/utils/arabic_numbers.dart';
import 'hadith_chapter_screen.dart';
import 'hadith_repository.dart';

/// فهرس رياض الصالحين: الكتب (٢٠) وفي كل كتاب أبوابه.
///
/// الفهرس ملف صغير بيتحمّل مرة واحدة؛ نصوص الأبواب مابتتحمّلش غير لما تفتح
/// الباب نفسه.
class HadithIndexScreen extends StatefulWidget {
  const HadithIndexScreen({super.key});

  @override
  State<HadithIndexScreen> createState() => _HadithIndexScreenState();
}

class _HadithIndexScreenState extends State<HadithIndexScreen> {
  HadithIndex? _index;
  bool _ready = false;
  final Set<String> _open = <String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    HadithIndex? index;
    try {
      index = await HadithRepository.riyadIndex();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _index = index;
      _ready = true;
      // الكتاب الأول مفتوح عشان الشاشة تبان فيها حاجة من أول نظرة.
      if (index != null && index.books.isNotEmpty) {
        _open.add(index.books.first.number);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final index = _index;
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        title: const Text('رياض الصالحين'),
        iconTheme: IconThemeData(color: AppColors.textPrimary),
      ),
      body: !_ready
          ? const Center(child: CircularProgressIndicator())
          : index == null
              ? Center(
                  child: Text('الفهرس مش موجود في النسخة المدمجة',
                      style: AppTextStyles.bodyMuted))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(2, 4, 2, 12),
                      child: Text(
                        '${hadithsCount(index.hadiths)} · '
                        '${arNum(index.books.length)} كتابًا · '
                        '${arNum(index.chapters)} بابًا',
                        style: AppTextStyles.caption,
                      ),
                    ),
                    for (final b in index.books) _book(b),
                  ],
                ),
    );
  }

  Widget _book(HadithBook b) {
    final open = _open.contains(b.number);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() {
              if (!_open.remove(b.number)) _open.add(b.number);
            }),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(b.title,
                            style: AppTextStyles.body
                                .copyWith(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 3),
                        Text(
                          '${arNum(b.chapters.length)} بابًا · '
                          '${hadithsCount(b.count)}',
                          style: AppTextStyles.caption,
                        ),
                      ],
                    ),
                  ),
                  AppIcon(
                    open ? AppIcons.chevronDown : AppIcons.chevronLeft,
                    size: 18,
                    stroke: 2,
                    color: AppColors.gold,
                    mirrorInRtl: !open,
                  ),
                ],
              ),
            ),
          ),
          if (open)
            Column(
              children: [
                Divider(color: AppColors.divider, height: 1),
                for (final c in b.chapters)
                  InkWell(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => HadithChapterScreen(
                          chapter: c.number,
                          chapterTitle: c.title,
                        ),
                      ),
                    ),
                    child: Padding(
                      padding:
                          const EdgeInsets.fromLTRB(14, 11, 14, 11),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              c.title,
                              style: AppTextStyles.body
                                  .copyWith(color: AppColors.textPrimary),
                            ),
                          ),
                          const SizedBox(width: 8),
                          // countOnly مش arNum: الرقم ٥ في الخط ده بيتقري
                          // صفر، فبنتكتب «خمس» لحد عشرة.
                          Text(countOnly(c.count),
                              style: AppTextStyles.caption),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
