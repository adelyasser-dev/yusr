import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_icons.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../shared/widgets/common_widgets.dart';
import 'hadith_repository.dart';

/// كارت «الحديث» في تبويب العبادة — مدخل القسم.
///
/// بيقرا عدد الأحاديث من الفهرس المدمج، فمابيكتبش رقم من دمّه.
class HadithCard extends StatelessWidget {
  final VoidCallback onOpen;

  const HadithCard({super.key, required this.onOpen});

  @override
  Widget build(BuildContext context) => FutureBuilder<HadithIndex>(
        future: HadithRepository.riyadIndex(),
        builder: (context, snap) {
          final index = snap.data;
          return GlassCard(
            onTap: onOpen,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('الحديث',
                              style: AppTextStyles.body
                                  .copyWith(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 2),
                          Text(
                            index == null
                                ? 'رياض الصالحين والأربعين النووية'
                                : 'رياض الصالحين والأربعين النووية · '
                                    '${hadithsCount(index.hadiths)}',
                            style: AppTextStyles.caption,
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: onOpen,
                      child: Text('افتح',
                          style: TextStyle(color: AppColors.gold)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    AppIcon(AppIcons.bookMarked,
                        size: 15, stroke: 1.7, color: AppColors.gold),
                    const SizedBox(width: 6),
                    Text('الأربعين النووية',
                        style: AppTextStyles.caption
                            .copyWith(color: AppColors.textPrimary)),
                    const Spacer(),
                    AppIcon(AppIcons.mushaf,
                        size: 15, stroke: 1.7, color: AppColors.gold),
                    const SizedBox(width: 6),
                    Text(
                      index == null
                          ? 'رياض الصالحين'
                          : '${arNum(index.books.length)} كتابًا · '
                              '${arNum(index.chapters)} بابًا',
                      style: AppTextStyles.caption
                          .copyWith(color: AppColors.textPrimary),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      );
}
