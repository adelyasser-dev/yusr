import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../hifz/hifz_today.dart';

/// «اللي فاضل في خطة الحفظ» فوق صفحة التسميع.
///
/// بيقرا من نفس خطة «الخطة والهدف» (HifzToday)، فالأرقام هنا هي نفس أرقام
/// الخطة مش حساب تاني.
const List<String> _months = <String>[
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];

class TasmeeHifzLine extends StatelessWidget {
  final HifzToday? today;
  final int page;

  const TasmeeHifzLine({super.key, required this.today, required this.page});

  /// «اللي فاضل في خطة الحفظ» — نفس خطة «الخطة والهدف»، مش حساب تاني.
  @override
  Widget build(BuildContext context) {
    final t = today;
    if (t == null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          'مفيش خطة حفظ متظبطة. من «الخطة والهدف» تقدر تحدد الورد، وهنا '
          'هتشوف فاضل عليك إيه.',
          style: AppTextStyles.caption,
        ),
      );
    }
    final onToday = t.todayPages.contains(page);
    final first = t.todayPages.isEmpty ? null : t.todayPages.first;
    final last = t.todayPages.isEmpty ? null : t.todayPages.last;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            t.isRest && t.todayPages.isEmpty
                ? 'النهاردة يوم راحة في خطة الحفظ.'
                : first == null
                    ? 'مفيش جديد النهاردة في الخطة.'
                    : 'ورد النهاردة: ${first == last ? 'صفحة ${arNum(first)}' : 'صفحات ${arNum(first)}–${arNum(last!)}'}'
                        '${onToday ? ' — إنت على ورد النهاردة' : ''}',
            style: AppTextStyles.body
                .copyWith(color: onToday ? AppColors.goldLight : AppColors.textPrimary),
          ),
          const SizedBox(height: 3),
          Text(
            'فاضل ${arNum(t.pagesLeft)} صفحة لحد الختم'
            '${t.finishDate != null ? ' · الختم ${arNum(t.finishDate!.day)} ${_months[t.finishDate!.month - 1]}' : ''}',
            // نفس حجم السطر اللي فوقه: الأرقام العربية-الهندية (٤١) كانت
            // بتتقرا لاتينية وهي صغيرة، فكبّرناها بدل ما نغيّر شكل الأرقام.
            style: AppTextStyles.body.copyWith(color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}
