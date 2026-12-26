import 'package:flutter/material.dart';

import '../../core/utils/arabic_numbers.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/services/prayer_widget_service.dart';

/// «صلوات اليوم» جوه التطبيق: الخمس صلوات، والدوس بيعلّم أو يشيل العلامة.
///
/// الودجت بيكتب في نفس السجل، والسطر ده موجود عشان غلطة في الودجت تتصلّح
/// من غير ما حد يحتاج يفتح أي شاشة تانية.
class PrayerTodayRow extends StatefulWidget {
  const PrayerTodayRow({super.key});

  @override
  State<PrayerTodayRow> createState() => _PrayerTodayRowState();
}

class _PrayerTodayRowState extends State<PrayerTodayRow> {
  List<int> _done = const [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final done = await PrayerWidgetService.prayedToday();
    if (!mounted) return;
    setState(() => _done = done);
  }

  Future<void> _toggle(int i) async {
    if (_busy) return;
    setState(() => _busy = true);
    final done = await PrayerWidgetService.togglePrayer(i);
    if (!mounted) return;
    setState(() {
      _done = done;
      _busy = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('صلوات اليوم',
                  style: AppTextStyles.body.copyWith(
                      fontWeight: FontWeight.w700, color: AppColors.gold)),
              const Spacer(),
              Text(
                  '${PrayerWidgetService.ar(_done.length)} من ${countWord(5)}',
                  style: AppTextStyles.bodyMuted),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: List.generate(5, (i) {
              final done = _done.contains(i);
              return Expanded(
                child: GestureDetector(
                  onTap: () => _toggle(i),
                  behavior: HitTestBehavior.opaque,
                  child: Column(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: done ? AppColors.gold : Colors.transparent,
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: done
                                  ? AppColors.gold
                                  : AppColors.borderLight,
                              width: 1.2),
                        ),
                        child: done
                            ? Icon(Icons.check,
                                size: 17, color: AppColors.bg)
                            : null,
                      ),
                      const SizedBox(height: 4),
                      Text(PrayerWidgetService.prayerNames[i],
                          style: AppTextStyles.caption.copyWith(
                              fontSize: 10,
                              color: done
                                  ? AppColors.gold
                                  : AppColors.textMuted)),
                    ],
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
