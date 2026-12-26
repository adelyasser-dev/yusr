import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/ui/app_icons.dart';
import '../../shared/services/notification_service.dart';
import '../../shared/widgets/common_widgets.dart';
import '../tafsir/tafsir_service.dart';
import 'adhkar_models.dart';
import 'adhkar_service.dart';

/// المصادر: كل نص جاي من فين، بأي نسخة، وبأي رخصة، واتفحص إمتى.
///
/// الصفوف بتيجي من ملف المصادر مع المجموعة، وبيتضاف عليها مصادر التطبيق
/// نفسها (الصوت والمصحف والخط) عشان يبقى فيه مكان واحد بيجاوب السؤال ده.
class AdhkarSourcesScreen extends StatefulWidget {
  const AdhkarSourcesScreen({super.key});

  @override
  State<AdhkarSourcesScreen> createState() => _AdhkarSourcesScreenState();
}

class _AdhkarSourcesScreenState extends State<AdhkarSourcesScreen> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    Future.wait([AdhkarService.load(), TafsirService.load()]).then((_) {
      if (mounted) setState(() => _ready = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = AdhkarService.sources;
    final app = <AdhkarSource>[
      AdhkarSource(
        id: 'adhans',
        name: 'تسجيلات الأذان',
        edition: NotificationService.adhanSourceName,
        licence: 'حسب كل تسجيل — التفاصيل في شاشة الحقوق',
        usedFor: 'صوت الأذان والتنبيهات',
        url: NotificationService.adhanSourceUrl,
      ),
      AdhkarSource(
        id: 'mushaf',
        name: 'نص المصحف',
        edition: 'مصحف المدينة — ٦٠٤ صفحة',
        licence: 'نص عثماني مضمّن في التطبيق',
        usedFor: 'المصحف الرقمي، وأدعية القرآن',
      ),
      AdhkarSource(
        id: 'font',
        name: 'الخطوط',
        edition: 'KFGQPC Hafs · Amiri · IBM Plex Sans Arabic',
        licence: 'OFL / Apache — ملفات الرخصة مع الخطوط',
        usedFor: 'نص المصحف والواجهة',
      ),
    ];

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('المصادر'),
        backgroundColor: AppColors.bg,
      ),
      body: !_ready
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                Text('الأذكار', style: AppTextStyles.headline3),
                const SizedBox(height: 8),
                if (data.isEmpty)
                  Text('مفيش مصادر مسجّلة للمجموعة دي.',
                      style: AppTextStyles.bodyMuted)
                else
                  for (final s in data) ...[
                    _SourceCard(s: s),
                    const SizedBox(height: 10),
                  ],
                const SizedBox(height: 10),
                // التفسير: الرخصة بتطلب إن المصدر والناشر والإصدار يبانوا
                // في التطبيق، مش بس جوه الملف.
                Text('التفسير', style: AppTextStyles.headline3),
                const SizedBox(height: 8),
                for (final e in TafsirService.editions) ...[
                  _SourceCard(
                    s: AdhkarSource(
                      id: 'tafsir-${e.id}',
                      name: e.name,
                      edition: '${e.publisher} · إصدار ${e.version}',
                      licence: 'منشور من ${e.source} — النص بينتشر بلا تعديل',
                      usedFor: 'تفسير الآيات في المصحف',
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                const SizedBox(height: 10),
                Text('التطبيق', style: AppTextStyles.headline3),
                const SizedBox(height: 8),
                for (final s in app) ...[
                  _SourceCard(s: s),
                  const SizedBox(height: 10),
                ],
              ],
            ),
    );
  }
}

class _SourceCard extends StatelessWidget {
  final AdhkarSource s;
  const _SourceCard({required this.s});

  @override
  Widget build(BuildContext context) => GlassCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              AppIcon(AppIcons.bookMarked, size: 16, color: AppColors.gold),
              const SizedBox(width: 8),
              Expanded(
                child: Text(s.name,
                    style: AppTextStyles.body
                        .copyWith(fontWeight: FontWeight.bold)),
              ),
            ]),
            const SizedBox(height: 8),
            _row('النسخة', s.edition),
            _row('الرخصة', s.licence),
            _row('شرط الاستخدام', s.terms),
            _row('اتفحصت', s.checkedOn == null ? null : arDate(s.checkedOn!)),
            _row('استُخدمت في', s.usedFor),
            _row('الرابط', s.url),
          ],
        ),
      );

  Widget _row(String label, String? value) {
    if ((value ?? '').trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(label, style: AppTextStyles.caption),
          ),
          Expanded(
            child: Text(value!,
                style: AppTextStyles.caption
                    .copyWith(color: AppColors.textPrimary)),
          ),
        ],
      ),
    );
  }
}
