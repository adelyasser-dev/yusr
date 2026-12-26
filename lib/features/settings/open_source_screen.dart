import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// المكوّنات المفتوحة اللي جوه التطبيق وتراخيصها.
///
/// الشرط اللي بنحترمه هنا: محرّك التسميع (Golden-Quran) كوده ملك عام
/// (Unlicense) وموديله CC BY-SA 4.0 — لازم نسبة واضحة للموديل، والنص الكامل
/// في `assets/legal/`. ونص القرآن وأرقام الآيات جايين من مشروع تنزيل (CC BY 3.0).
class OpenSourceScreen extends StatefulWidget {
  const OpenSourceScreen({super.key});

  @override
  State<OpenSourceScreen> createState() => _OpenSourceScreenState();
}

class _OpenSourceScreenState extends State<OpenSourceScreen> {
  String? _notice;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final t = await rootBundle.loadString('assets/legal/tasmee-NOTICE.txt');
      if (!mounted) return;
      setState(() => _notice = t);
    } catch (_) {
      if (!mounted) return;
      setState(() => _notice = '');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        title: const Text('المكوّنات والتراخيص'),
        iconTheme: IconThemeData(color: AppColors.textPrimary),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
        children: <Widget>[
          _card(
            title: 'محرّك التسميع — Tasmee Engine',
            lines: <String>[
              'Golden Quran (https://github.com/Golden-Quran/tasmee-engine)',
              'الكود: Unlicense (ملك عام).',
              'الموديل: CC BY-SA 4.0 — «Tasmee model by Golden Quran, CC BY-SA 4.0».',
              'بيشتغل على الجهاز بالكامل: مفيش خدمة ولا حساب ولا إرسال لأي حاجة.',
            ],
          ),
          const SizedBox(height: 12),
          _card(
            title: 'نص القرآن',
            lines: <String>[
              'Tanzil Quran Text (Uthmani, Version 1.1)',
              'Copyright (C) 2007-2026 Tanzil Project — CC BY 3.0',
              'https://tanzil.net',
            ],
          ),
          const SizedBox(height: 12),
          _card(
            title: 'توقيت كلمات التلاوة — زاد المسلم',
            lines: <String>[
              'توقيت كل كلمة في تلاوة العفاسي من بيانات «زاد المسلم»: '
                  'github.com/Ah-Bassiouny/zad-quran-data',
              'الرخصة: CC BY-NC 4.0 — '
                  'creativecommons.org/licenses/by-nc/4.0',
              'التعديل: بنستخدم ملف توقيتات قارئ واحد (العفاسي) زي ما هو، '
                  'وبنحوّل صيغته لصيغة التطبيق من غير تغيير في الأوقات.',
              'التلاوة نفسها من EveryAyah (everyayah.com) — حقوقها لأصحابها.',
            ],
          ),
          const SizedBox(height: 12),
          _card(
            title: 'أصوات الأذان',
            lines: <String>[
              'تسجيلات الأذان في «مكتبة المؤذنين» جاية من مكتبة '
                  'QuranHolder/athanmp3 على GitHub '
                  '(https://github.com/QuranHolder/athanmp3).',
              'التسجيلات دي مش ملك التطبيق: حقوقها لأصحابها من المؤذنين '
                  'والمساجد والإذاعات، وممكن تتشال من التطبيق لو صاحب الحق '
                  'طلب كده.',
            ],
          ),
          const SizedBox(height: 12),
          _card(
            title: 'مكوّنات تانية',
            lines: <String>[
              'محرك تشغيل نموذج التسميع مبني على أفكار sherpa-onnx وkaldi-native-fbank (Apache 2.0)، '
                  'وجزء من الدوال الرياضية من Cephes (Stephen L. Moshier).',
              'تفاصيل كاملة في النص تحت.',
            ],
          ),
          const SizedBox(height: 16),
          Text('نص الإشعار الكامل', style: AppTextStyles.caption),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: SelectableText(
              (_notice ?? '').isEmpty ? '…' : _notice!,
              style: AppTextStyles.caption.copyWith(height: 1.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card({required String title, required List<String> lines}) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(title,
                style: AppTextStyles.body
                    .copyWith(color: AppColors.goldLight)),
            const SizedBox(height: 6),
            for (final l in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(l, style: AppTextStyles.caption),
              ),
          ],
        ),
      );
}
