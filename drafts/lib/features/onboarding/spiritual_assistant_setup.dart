import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../features/reading/app_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/common_widgets.dart';
import '../../shared/services/spiritual_assistant_service.dart';
import '../../shared/models/spiritual_assistant_models.dart';
import 'package:uuid/uuid.dart';

class SpiritualAssistantSetup extends StatefulWidget {
  const SpiritualAssistantSetup({super.key});

  @override
  State<SpiritualAssistantSetup> createState() => _SpiritualAssistantSetupState();
}

class _SpiritualAssistantSetupState extends State<SpiritualAssistantSetup> {
  int _currentStep = 0;
  int _targetKhatm = 1;
  int _dailyMinutes = 60;
  late int _suggestedPages;

  @override
  void initState() {
    super.initState();
    _suggestedPages = SpiritualAssistantService.calculateSuggestedPages(_dailyMinutes, _targetKhatm);
  }

  void _updateSuggestedPages() {
    setState(() {
      _suggestedPages = SpiritualAssistantService.calculateSuggestedPages(_dailyMinutes, _targetKhatm);
    });
  }

  Future<void> _savePlan() async {
    final plan = PersonalizedPlan(
      id: const Uuid().v4(),
      targetKhatm: _targetKhatm,
      dailyAvailableMinutes: _dailyMinutes,
      suggestedDailyPages: _suggestedPages,
      planType: _getPlanType(),
      createdAt: DateTime.now(),
    );
    await SpiritualAssistantService.savePlan(plan);
    if (mounted) {
      Navigator.pop(context, true);
    }
  }

  String _getPlanType() {
    if (_suggestedPages <= 15) return 'comfortable';
    if (_suggestedPages <= 25) return 'moderate';
    return 'intensive';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('🌙', style: TextStyle(fontSize: 40)),
                  const SizedBox(height: 12),
                  Text('المساعد الروحي الذكي', style: AppTextStyles.headline2),
                  Text('دعني أساعدك في بناء خطة مخصصة', style: AppTextStyles.caption),
                ],
              ),
            ),

            // Progress Indicator
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: List.generate(3, (index) {
                  final isActive = index <= _currentStep;
                  return Expanded(
                    child: Container(
                      height: 4,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: isActive ? AppColors.gold : AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  );
                }),
              ),
            ),

            const SizedBox(height: 32),

            // Content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _buildStep(_currentStep),
              ),
            ),

            // Navigation Buttons
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  if (_currentStep > 0)
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => setState(() => _currentStep--),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          side: const BorderSide(color: AppColors.gold),
                        ),
                        child: const Text('رجوع'),
                      ),
                    ),
                  if (_currentStep > 0) const SizedBox(width: 12),
                  Expanded(
                    child: GoldBtn(
                      label: _currentStep == 2 ? 'ابدأ الآن' : 'التالي',
                      onTap: () {
                        if (_currentStep < 2) {
                          setState(() => _currentStep++);
                        } else {
                          _savePlan();
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep(int step) {
    switch (step) {
      case 0:
        return _buildStep0();
      case 1:
        return _buildStep1();
      case 2:
        return _buildStep2();
      default:
        return const SizedBox();
    }
  }

  Widget _buildStep0() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('كم مرة تريد ختم القرآن؟', style: AppTextStyles.headline3),
        const SizedBox(height: 24),
        ...[1, 2, 3].map((count) {
          final isSelected = _targetKhatm == count;
          return GestureDetector(
            onTap: () {
              setState(() => _targetKhatm = count);
              _updateSuggestedPages();
            },
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.gold.withOpacity(0.1) : AppColors.surface.withOpacity(0.5),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: isSelected ? AppColors.gold : AppColors.border),
              ),
              child: Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.gold : AppColors.border,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        count == 1 ? '📖' : count == 2 ? '📚' : '🌟',
                        style: const TextStyle(fontSize: 24),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          count == 1 ? 'ختمة واحدة' : count == 2 ? 'ختمتان' : 'ثلاث ختمات',
                          style: AppTextStyles.body.copyWith(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          count == 1 ? 'هدف معقول وممتع' : count == 2 ? 'هدف متوازن' : 'هدف متقدم',
                          style: AppTextStyles.caption,
                        ),
                      ],
                    ),
                  ),
                  if (isSelected)
                    const Icon(Icons.check_circle, color: AppColors.gold),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildStep1() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('كم وقت متاح لديك يومياً؟', style: AppTextStyles.headline3),
        const SizedBox(height: 24),
        GlassCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Text(
                '$_dailyMinutes دقيقة',
                style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold, color: AppColors.gold),
              ),
              const SizedBox(height: 24),
              Slider(
                value: _dailyMinutes.toDouble(),
                min: 15,
                max: 180,
                divisions: 33,
                label: '$_dailyMinutes دقيقة',
                onChanged: (value) {
                  setState(() => _dailyMinutes = value.toInt());
                  _updateSuggestedPages();
                },
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('15 دقيقة', style: AppTextStyles.caption),
                  Text('3 ساعات', style: AppTextStyles.caption),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.emerald.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.emerald),
          ),
          child: Row(
            children: [
              const Text('💡', style: TextStyle(fontSize: 24)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('اقتراح ذكي', style: AppTextStyles.body.copyWith(fontWeight: FontWeight.bold)),
                    Text(
                      'بناءً على وقتك، نقترح عليك $_suggestedPages صفحة يومياً',
                      style: AppTextStyles.caption,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStep2() {
    final planType = _getPlanType();
    final planEmoji = planType == 'comfortable' ? '😊' : planType == 'moderate' ? '⚖️' : '💪';
    final planTitle = planType == 'comfortable' ? 'خطة مريحة' : planType == 'moderate' ? 'خطة متوازنة' : 'خطة مكثفة';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('خطتك المخصصة', style: AppTextStyles.headline3),
        const SizedBox(height: 24),
        GlassCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(planEmoji, style: const TextStyle(fontSize: 32)),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(planTitle, style: AppTextStyles.headline3),
                      Text('مناسبة لك تماماً', style: AppTextStyles.caption),
                    ],
                  ),
                ],
              ),
              const Divider(height: 24, color: AppColors.border),
              _StatRow(label: 'عدد الختمات', value: '$_targetKhatm'),
              _StatRow(label: 'الوقت اليومي', value: '$_dailyMinutes دقيقة'),
              _StatRow(label: 'الصفحات اليومية', value: '$_suggestedPages صفحة'),
              _StatRow(label: 'المدة المتوقعة', value: '${(604 / _suggestedPages).ceil()} يوم'),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.gold.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.gold),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('✨ ملاحظة مهمة', style: AppTextStyles.body.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(
                'يمكنك تعديل هذه الخطة في أي وقت من الإعدادات. سنساعدك في تحقيق أهدافك بذكاء وتوازن.',
                style: AppTextStyles.caption,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatRow extends StatelessWidget {
  final String label;
  final String value;

  const _StatRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTextStyles.body),
          Text(value, style: AppTextStyles.body.copyWith(fontWeight: FontWeight.bold, color: AppColors.gold)),
        ],
      ),
    );
  }
}
