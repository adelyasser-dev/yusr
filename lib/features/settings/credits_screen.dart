import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/services/notification_service.dart';
import '../../core/utils/arabic_numbers.dart';

/// مصدر الأصوات اللي جوه التطبيق.
///
/// سطر مصدر وبس: مين اللي جاب التسجيلات، ومنين. مفيش كلام عن رخصة، ومفيش
/// ادعاء إن حد راجعها.
class CreditsScreen extends StatelessWidget {
  const CreditsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        title: const Text('الأذان في تنبيه الصلاة'),
        iconTheme: IconThemeData(color: AppColors.textPrimary),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.divider),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _line('المصدر', NotificationService.adhanSourceName),
                _line('الموقع', NotificationService.adhanSourceUrl),
                const SizedBox(height: 6),
                Text(
                  arStr('تسجيلات الأذان في التطبيق من ${NotificationService.adhanSourceName}:'),
                  style: AppTextStyles.bodyMuted.copyWith(height: 1.6),
                ),
                const SizedBox(height: 6),
                for (final o in NotificationService.adhanOptions)
                  if (o.key != 'current')
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('• ',
                              style: AppTextStyles.bodyMuted
                                  .copyWith(color: AppColors.gold)),
                          Expanded(
                            child: Text(
                              o.key == 'islamweb_3'
                                  ? arStr('${o.label} — أذان المسجد الحرام')
                                  : o.key == 'islamweb_5'
                                      ? arStr('${o.label} — من غير اسم في الملف')
                                      : o.label,
                              style:
                                  AppTextStyles.bodyMuted.copyWith(height: 1.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                const SizedBox(height: 10),
                Text(
                  arStr('صوت التنبيهات غير الصلاة مقتطع من تلاوة، من '
                      '${NotificationService.adhanSourceName} أيضًا.'),
                  style: AppTextStyles.bodyMuted.copyWith(height: 1.6),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.divider),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('تسجيلات التذكير', style: AppTextStyles.headline3),
                const SizedBox(height: 10),
                Text(
                  'تسجيلات تذكير الصلاة على النبي والذكر تسجيلات من صاحب التطبيق.',
                  style: AppTextStyles.bodyMuted.copyWith(height: 1.6),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.divider),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('الصوت الحالي (١٢ ثانية)',
                    style: AppTextStyles.headline3),
                const SizedBox(height: 10),
                _line('العمل', 'Beautiful adhan'),
                _line('الأداء والتسجيل', 'Adam-synagda'),
                _line('الرخصة', 'CC0 1.0 — الملك العام'),
                _line('المصدر',
                    'https://commons.wikimedia.org/wiki/File:Beautiful_adhan.ogg'),
                const SizedBox(height: 6),
                Text(
                  'ده الصوت اللي كان في التطبيق قبل التسجيلات، وسايبه كخيار '
                  'تاني عشان اللي اتعوّد عليه.',
                  style: AppTextStyles.bodyMuted.copyWith(height: 1.6),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _line(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 72,
              child: Text(label,
                  style: AppTextStyles.caption.copyWith(color: AppColors.gold)),
            ),
            Expanded(
              child: Text(value,
                  style: AppTextStyles.bodyMuted.copyWith(height: 1.5)),
            ),
          ],
        ),
      );
}
