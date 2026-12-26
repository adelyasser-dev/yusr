import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_icons.dart';
import '../../shared/services/update_service.dart';
import '../../shared/widgets/common_widgets.dart';
import '../../core/utils/arabic_numbers.dart';

/// شاشة «في نسخة أحدث». بتظهر لما الموقع يقول إن فيه نسخة أحدث،
/// ومبتظهرش تاني لنفس النسخة بعد «لاحقًا».
class UpdateScreen extends StatelessWidget {
  final UpdateInfo info;

  const UpdateScreen({super.key, required this.info});

  Future<void> _open() async {
    try {
      // الرابط جاي من الشبكة: بنفتح بس المضيف بتاع الموقع نفسه. رابط
      // https لأي مكان تاني (أو http) مش بيتفتح، عشان سيرفر متلاعب بيه
      // مايقدرش يودّي المستخدم لأي صفحة.
      final uri = UpdateService.safeLink(info.url);
      if (uri == null) return;
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // لو المتصفح ما فتحش، مفيش حاجة تكسر الشاشة.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        elevation: 0,
        title: Text('نسخة أحدث', style: AppTextStyles.headline3),
        leading: IconButton(
          icon: AppIcon(AppIcons.chevronRight,
              size: 20, color: AppColors.textPrimary),
          onPressed: () {
            UpdateService.dismiss(info.latest);
            Navigator.pop(context);
          },
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            Center(
              child: AppIcon(AppIcons.download,
                  size: 56, color: AppColors.gold, stroke: 1.4),
            ),
            const SizedBox(height: 20),
            Text('في نسخة أحدث من يَسِر',
                textAlign: TextAlign.center,
                style: AppTextStyles.headline2.copyWith(color: AppColors.gold)),
            const SizedBox(height: 10),
            Text(arStr('النسخة ${info.latest} نزلت'),
                textAlign: TextAlign.center, style: AppTextStyles.body),
            if (info.size.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(info.size,
                  textAlign: TextAlign.center, style: AppTextStyles.caption),
            ],
            const SizedBox(height: 18),
            Text(
              'نزّلها وثبّتها فوق اللي عندك — تقدمك في الختمة وكل إعداداتك بيفضلوا زي ما هما.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMuted,
            ),
            const Spacer(),
            GoldBtn(
              label: 'نزّل النسخة الجديدة',
              iconGlyph: AppIcons.download,
              onTap: _open,
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () {
                UpdateService.dismiss(info.latest);
                Navigator.pop(context);
              },
              child: Text('لاحقًا',
                  style: AppTextStyles.caption
                      .copyWith(color: AppColors.textMuted)),
            ),
          ],
        ),
      ),
    );
  }
}
