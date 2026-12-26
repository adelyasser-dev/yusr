import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../features/habits/habit_store.dart';
import '../../features/reading/app_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../../core/ui/app_icons.dart';
import '../../shared/widgets/common_widgets.dart';

class HabitsMoodWidget extends StatefulWidget {
  const HabitsMoodWidget({super.key});

  @override
  State<HabitsMoodWidget> createState() => _HabitsMoodWidgetState();
}

class _HabitsMoodWidgetState extends State<HabitsMoodWidget> {
  List<Habit> _habits = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final h = await HabitStore.load();
    if (!mounted) return;
    setState(() => _habits = h);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final log = state.todayLog;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: GlassCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('تتبع العادات والمزاج', style: AppTextStyles.headline3),
            const SizedBox(height: 16),
            
            // Mood Selection
            Text('كيف حالك اليوم؟', style: AppTextStyles.caption),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _MoodIcon(icon: AppIcons.smile, label: 'سعيد', isSelected: log.mood == 'happy', onTap: () => state.updateMood('happy')),
                _MoodIcon(icon: AppIcons.meh, label: 'عادي', isSelected: log.mood == 'neutral', onTap: () => state.updateMood('neutral')),
                _MoodIcon(icon: AppIcons.frown, label: 'متعب', isSelected: log.mood == 'tired', onTap: () => state.updateMood('tired')),
                _MoodIcon(icon: AppIcons.moon, label: 'روحاني', isSelected: log.mood == 'spiritual', onTap: () => state.updateMood('spiritual')),
              ],
            ),
            
            Divider(height: 32, color: AppColors.border),
            
            // Habits List
            Text('عادات اليوم', style: AppTextStyles.caption),
            const SizedBox(height: 12),
            // العادات اللي المستخدم كتبها بنفسه. الأذكار والسنن الرواتب
            // بقى ليهم تتبّع حقيقي في تبويب «عبادتك»، فمش عادات هنا عشان
            // نفس العمل مايتحسبش مرتين.
            if (_habits.isEmpty)
              Text('مفيش عادات — زوّدها من تبويب عبادتك',
                  style: AppTextStyles.caption)
            else
              for (final h in _habits)
                _HabitTile(
                  id: h.id,
                  title: h.name,
                  icon: AppIcons.sparkles,
                  isDone: log.habits[h.id] ?? false,
                  onToggle: () => state.toggleHabit(h.id),
                ),
          ],
        ),
      ),
    );
  }
}

class _MoodIcon extends StatelessWidget {
  final AppIcons icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _MoodIcon({required this.icon, required this.label, required this.isSelected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isSelected ? AppColors.gold.withOpacity(0.2) : Colors.transparent,
              shape: BoxShape.circle,
              border: Border.all(color: isSelected ? AppColors.gold : Colors.transparent),
            ),
            child: AppIcon(icon,
                size: 24,
                stroke: 1.8,
                color: isSelected ? AppColors.gold : AppColors.textMuted),
          ),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(fontSize: 10, color: isSelected ? AppColors.gold : AppColors.textMuted)),
        ],
      ),
    );
  }
}

class _HabitTile extends StatelessWidget {
  final String id;
  final String title;
  final AppIcons icon;
  final bool isDone;
  final VoidCallback onToggle;

  const _HabitTile({required this.id, required this.title, required this.icon, required this.isDone, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onToggle,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isDone ? AppColors.emerald.withOpacity(0.1) : AppColors.surface.withOpacity(0.5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isDone ? AppColors.emerald : AppColors.border),
        ),
        child: Row(
          children: [
            AppIcon(icon, size: 20, stroke: 1.8,
                color: isDone ? AppColors.emerald : AppColors.gold),
            const SizedBox(width: 12),
            Expanded(child: Text(title, style: AppTextStyles.body)),
            if (isDone)
              AppIcon(AppIcons.check,
                  size: 18, stroke: 2.2, color: AppColors.emerald)
            else
              Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.textMuted, width: 1.2),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
