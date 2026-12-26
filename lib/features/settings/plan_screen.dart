import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../../core/ui/app_icons.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../shared/widgets/common_widgets.dart';
import '../hifz/hifz_screen.dart';
import '../tasmee/tasmee_screen.dart';
import '../reading/app_state.dart';
import 'intention_dialog.dart';
import 'settings_screen.dart' show ModeChip;
import 'tasmee_engine_screen.dart';

/// الخطة والهدف: نفس الشاشة اللي بتتفتح من صف «الخطة والهدف» في الإعدادات
/// ومن دوسة «الخطة» في الرئيسية. مكان واحد، عشان الرقم ما يختلفش بينهم.
class PlanScreen extends StatelessWidget {
  const PlanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final s = state.settings;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.bg,
        appBar: AppBar(
          backgroundColor: AppColors.bg,
          title: Text('الخطة والهدف', style: AppTextStyles.headline3),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(0, 8, 0, 40),
          children: [
          SettingsGroup(title: 'الخطة والهدف', children: [
                    SettingsRow(
                      icon: AppIcons.calendar, label: 'بداية الخطة', desc: _firstDayDesc(state),
                      trailing: TextButton(
                        onPressed: () => _pickFirstDay(context, state),
                        child: Text('تغيير',
                          style: TextStyle(color: AppColors.gold)))),
                    SettingsRow(
                      icon: AppIcons.timer,
                      label: 'مدة الخطة',
                      // اسم الخطة ممكن يكون هو نفسه عدد الأيام (قوالب زي «60 يوم»)،
                      // فمنكتبهوش مرتين.
                      desc: state.planName.trim() == daysCount(state.planDays)
                          ? daysCount(state.planDays)
                          : '${daysCount(state.planDays)} — ${state.planName}',
                      trailing: TextButton(
                        onPressed: () => _pickPlanDays(context, state),
                        child: Text('تغيير',
                          style: TextStyle(color: AppColors.gold)))),
                    SettingsRow(
                      icon: AppIcons.sparkles, label: 'نيّة الختمة',
                      desc: (state.khatmaIntention ?? '').isEmpty
                          ? 'لم تُحدَّد — اضغط لتكتبها'
                          : state.khatmaIntention!,
                      trailing: TextButton(
                        onPressed: () => showIntentionDialog(context, state),
                        child: Text((state.khatmaIntention ?? '').isEmpty ? 'إضافة' : 'تغيير',
                          style: TextStyle(color: AppColors.gold)))),
                    SettingsRow(
                      icon: AppIcons.target,
                      label: 'هدف الختمات',
                      desc: '${khatmasCount(s.targetKhatm)} = ${pagesCount(state.targetPages)}',
                      trailing: TextButton(
                        onPressed: () => _changeTarget(context, state),
                        child: Text('تغيير',
                          style: TextStyle(color: AppColors.gold)))),
                  ]),
          SettingsGroup(title: 'التسميع والحفظ', children: [
                    SettingsRow(
                      icon: AppIcons.bookOpen,
                      label: 'التسميع',
                      desc: 'سجّل تلاوتك على جهازك، وعلّم الكلمة اللي غلطت فيها بإيدك، '
                          'وشوف دفتر أخطائك وترتيب مراجعتك.',
                      trailing: TextButton(
                        onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const TasmeeScreen())),
                        child: Text('افتح', style: TextStyle(color: AppColors.gold)))),
                    SettingsRow(
                      icon: AppIcons.target,
                      label: 'خطة الحفظ',
                      desc: 'جديد وربط ومراجعة كل يوم، فوق خطة الختمة — نطاق تختاره '
                          'وكام صفحة في اليوم وأيام الحفظ.',
                      trailing: TextButton(
                        onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const HifzScreen())),
                        child: Text('افتح', style: TextStyle(color: AppColors.gold)))),
                    SettingsRow(
                      icon: AppIcons.smartphone,
                      label: 'موديل التسميع',
                      desc: 'ملف ٢٤٫٦ ميجا بيتنزّل مرة واحدة، وبعد كده التسميع '
                          'بيشتغل أوفلاين بالكامل. تقدر تمسحه في أي وقت.',
                      trailing: TextButton(
                        onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const TasmeeEngineScreen())),
                        child: Text('افتح', style: TextStyle(color: AppColors.gold)))),
                  ]),
        ],
        ),
      ),
    );
  }

  String _firstDayDesc(AppState state) {
    final s = state.settings;
    final rs = state.ramadanStatus;
    if (s.effectivePlanStart == null) return 'لم يُحدَّد بعد';
    final d = s.effectivePlanStart!;
    final date =
        '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';
    if (rs.isDuring) {
      return arStr(date) +
          ' · اليوم ${arNum(rs.currentDay)} من ${arNum(rs.totalDays)}';
    }
    if (rs.isBefore) return arStr('$date · لسه ما بدأتش');
    if (rs.isAfter) return arStr('$date · انتهت الخطة');
    return date;
  }


  Future<void> _pickFirstDay(BuildContext ctx, AppState state) async {
    final now     = DateTime.now();
    final initial = state.settings.effectivePlanStart ?? now;
    final picked  = await showDatePicker(
      context: ctx,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate:  DateTime(2030),
      // المنتقي بيتفتح على الروت نافيجيتور، فبياخد الثيم من MaterialApp مش من
      // الشاشة اللي فوقه. بنمرر ثيم التطبيق بالكامل صراحةً (وفيه
      // datePickerTheme) بدل ما نسيب الـ builder يستخدم سكيم ناقص كان بيطلع
      // نص فاتح على ورق فاتح.
      builder: (c, child) => Theme(
        data: Theme.of(c).brightness == Brightness.dark
            ? AppTheme.dark
            : AppTheme.light,
        child: child!),
    );
    if (picked != null) {
      await state.updateSettings(state.settings.copyWith(planStart: picked));
    }
  }


  Future<void> _pickPlanDays(BuildContext ctx, AppState state) async {
    final daysCtrl = TextEditingController(text: arNum(state.planDays));
    final nameCtrl = TextEditingController(text: state.planName);
    await showDialog(
      context: ctx,
      builder: (dctx) => AlertDialog(
        backgroundColor: AppColors.bg2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('مدة الخطة'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final preset in [
              ['رمضان', 30],
              ['شهر', 30],
              [arStr('60 يوم'), 60],
              [arStr('90 يوم'), 90],
            ])
              ModeChip(
                label: preset[0] as String,
                selected: false,
                onTap: () {
                  daysCtrl.text = arNum(preset[1] as int);
                  nameCtrl.text = preset[0] as String;
                },
              ),
          ]),
          const SizedBox(height: 16),
          TextField(
            controller: nameCtrl,
            decoration: const InputDecoration(labelText: 'اسم الخطة'),
            textAlign: TextAlign.right,
          ),
          const SizedBox(height: 10),
          TextField(
            controller: daysCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'عدد الأيام'),
            textAlign: TextAlign.right,
          ),
        ]),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dctx),
            child: const Text('إلغاء')),
          TextButton(
            onPressed: () async {
              final d = arToInt(daysCtrl.text);
              if (d == null || d < 1 || d > 3650) return;
              final name = nameCtrl.text.trim();
              await state.updateSettings(state.settings.copyWith(
                planDays: d,
                planName: name.isEmpty ? 'الخطة' : name,
              ));
              if (dctx.mounted) Navigator.pop(dctx);
            },
            child: const Text('حفظ')),
        ],
      ),
    );
  }


  Future<void> _changeTarget(BuildContext ctx, AppState state) async {
    int temp = state.settings.targetKhatm;
    await showDialog(
      context: ctx,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.bg2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('هدف الختمات',
          style: TextStyle(color: AppColors.gold, fontFamily: 'Amiri')),
        content: StatefulBuilder(
          builder: (_, setS) => Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton(
                onPressed: () => setS(() => temp = (temp-1).clamp(1,10)),
                icon: AppIcon(AppIcons.circleMinus, size: 22, color: AppColors.gold)),
              Text(arStr('$temp'),
                style: TextStyle(fontFamily:'Amiri', fontSize: 48,
                  color: AppColors.gold, fontWeight: FontWeight.bold)),
              IconButton(
                onPressed: () => setS(() => temp = (temp+1).clamp(1,10)),
                icon: AppIcon(AppIcons.circlePlus, size: 22, color: AppColors.gold)),
            ]),
            Text('= ${pagesCount(temp * AppConstants.quranPages)}',
              style: AppTextStyles.bodyMuted),
          ]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('إلغاء', style: TextStyle(color: AppColors.textMuted))),
          ElevatedButton(
            onPressed: () async {
              await state.updateSettings(state.settings.copyWith(targetKhatm: temp));
              if (ctx.mounted) Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.gold, foregroundColor: AppColors.bg),
            child: const Text('حفظ')),
        ],
      ),
    );
  }

}
