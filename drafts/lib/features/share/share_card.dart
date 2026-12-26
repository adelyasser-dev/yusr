import 'package:flutter/material.dart';
import '../../models/models.dart';
import '../../services/app_state.dart';

/// بطاقة الإحصائيات الجميلة — تُعرض في ShareSheet وتُصدَّر كصورة
class ShareCard extends StatelessWidget {
  final AppState state;
  const ShareCard({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final info = state.ramadanInfo;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          colors: [Color(0xFF0A1A12), Color(0xFF142D1E)],
          begin: Alignment.topLeft, end: Alignment.bottomRight,
        ),
        border: Border.all(color: AppColors.border, width: 1.5),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [

        // ── Header ──
        Row(children: [
          const Text('🌙', style: TextStyle(fontSize: 22)),
          const SizedBox(width: 8),
          const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('ختمة برو',
              style: TextStyle(fontSize: 17, color: AppColors.goldLight,
                fontWeight: FontWeight.bold)),
            Text('إحصائياتي في رمضان',
              style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
          ])),
          if (info.currentDay > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.gold, borderRadius: BorderRadius.circular(100)),
              child: Text('يوم ${info.currentDay}',
                style: const TextStyle(fontSize: 11, color: AppColors.bg,
                  fontWeight: FontWeight.bold)),
            ),
        ]),
        const SizedBox(height: 16),
        const Divider(color: AppColors.border, thickness: 1),
        const SizedBox(height: 16),

        // ── Big 3 Stats ──
        Row(children: [
          _BigStat('📖', '${state.allPages}',    'صفحة مقروءة'),
          _vDivider(),
          _BigStat('🏆', '${state.khatmatDone}', 'ختمة مكتملة'),
          _vDivider(),
          _BigStat('⚡', '${state.avgPages}',    'صفحة / يوم'),
        ]),
        const SizedBox(height: 18),

        // ── Progress Bar ──
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('تقدّم هدف ${state.settings.targetKhatm} ختمة',
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
            Text('${state.monthlyPct.toStringAsFixed(1)}%',
              style: const TextStyle(fontSize: 12, color: AppColors.gold,
                fontWeight: FontWeight.bold)),
          ]),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: state.monthlyPct / 100,
              minHeight: 9,
              backgroundColor: AppColors.border,
              valueColor: const AlwaysStoppedAnimation<Color>(AppColors.goldLight),
            ),
          ),
        ]),
        const SizedBox(height: 18),

        // ── Small Stats Row ──
        Row(children: [
          _SmallStat('📅', '${state.savedDaysCount}', 'أيام مسجّلة'),
          const SizedBox(width: 8),
          _SmallStat('🎯', '${state.neededPerDay}',   'ص/يوم للإدراك'),
          const SizedBox(width: 8),
          _SmallStat('📊',
            '${(state.allPages / 604 * 100).toStringAsFixed(0)}%',
            'من ختمة كاملة'),
        ]),
        const SizedBox(height: 18),

        const Divider(color: AppColors.border, thickness: 1),
        const SizedBox(height: 10),

        const Text('جعل الله قراءتنا في ميزان الحسنات 🤲',
          style: TextStyle(fontSize: 13, color: AppColors.textMuted)),
        const SizedBox(height: 5),
        const Text('#رمضان  #ختم_القرآن  #ختمة_برو',
          style: TextStyle(fontSize: 10, color: AppColors.border)),
      ]),
    );
  }

  Widget _vDivider() => Container(
    width: 1, height: 60, color: AppColors.border,
    margin: const EdgeInsets.symmetric(horizontal: 8));
}

class _BigStat extends StatelessWidget {
  final String emoji, value, label;
  const _BigStat(this.emoji, this.value, this.label);
  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(children: [
      Text(emoji, style: const TextStyle(fontSize: 20)),
      const SizedBox(height: 5),
      Text(value,
        style: const TextStyle(fontSize: 26, color: AppColors.gold,
          fontWeight: FontWeight.bold, height: 1)),
      const SizedBox(height: 4),
      Text(label,
        style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
        textAlign: TextAlign.center),
    ]),
  );
}

class _SmallStat extends StatelessWidget {
  final String icon, value, label;
  const _SmallStat(this.icon, this.value, this.label);
  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(children: [
        Text(icon, style: const TextStyle(fontSize: 16)),
        const SizedBox(height: 3),
        Text(value,
          style: const TextStyle(fontSize: 15, color: AppColors.gold,
            fontWeight: FontWeight.bold)),
        Text(label,
          style: const TextStyle(fontSize: 9, color: AppColors.textMuted),
          textAlign: TextAlign.center),
      ]),
    ),
  );
}
