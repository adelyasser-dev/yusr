import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../features/reading/app_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../shared/widgets/common_widgets.dart';
import '../../../core/ui/app_icons.dart';
import '../digital/mushaf_screen.dart' show arabicNumber;
import '../../../core/utils/arabic_numbers.dart';

class ManualLogScreen extends StatefulWidget {
  const ManualLogScreen({super.key});
  @override State<ManualLogScreen> createState() => _ManualLogScreenState();
}

class _ManualLogScreenState extends State<ManualLogScreen> {
  late final TextEditingController _fromCtrl;
  late final TextEditingController _toCtrl;
  String   _selectedPrayer = 'fajr';
  bool     _timerRunning   = false;
  int      _elapsedSecs    = 0;
  Timer?   _timer;
  bool     _loading        = false;
  int      _fromPage       = 1;
  int      _toPage         = 1;

  @override
  void initState() {
    super.initState();
    // بيفتح على أول صفحة بعد آخر وقفة، عشان مايكتبش رقم من دماغه.
    final last  = context.read<AppState>().currentPage;
    final start = (last + 1).clamp(1, AppConstants.quranPages);
    _fromPage = start;
    _toPage   = start;
    _fromCtrl = TextEditingController(text: arabicNumber(start));
    _toCtrl   = TextEditingController(text: arabicNumber(start));
  }

  int get _pages => (_toPage - _fromPage + 1).clamp(0, AppConstants.quranPages);

  /// بيقرا الأرقام الهندية واللاتينية، عشان الحقل يقبل الاتنين.
  int? _parseDigits(String raw) {
    const ar = '٠١٢٣٤٥٦٧٨٩';
    final buf = StringBuffer();
    for (final ch in raw.split('')) {
      final i = ar.indexOf(ch);
      buf.write(i >= 0 ? '$i' : ch);
    }
    return int.tryParse(buf.toString().trim());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _fromCtrl.dispose();
    _toCtrl.dispose();
    super.dispose();
  }

  void _toggleTimer() {
    if (_timerRunning) {
      _timer?.cancel();
      setState(() => _timerRunning = false);
    } else {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        setState(() => _elapsedSecs++);
      });
      setState(() => _timerRunning = true);
    }
  }

  String get _timerLabel {
    final m = (_elapsedSecs ~/ 60).toString().padLeft(2, '0');
    final s = (_elapsedSecs % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _submit() async {
    if (_fromPage < 1 || _toPage < 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اكتب أول وآخر صفحة')));
      return;
    }
    if (_toPage < _fromPage) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('آخر صفحة لازم تكون بعد أول صفحة')));
      return;
    }
    final pages = _pages;
    if (pages <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أدخل عدد الصفحات أولاً')));
      return;
    }

    _timer?.cancel();
    setState(() => _loading = true);

    final error = await context.read<AppState>().logManualSession(
      pages:        pages,
      prayer:       _selectedPrayer,
      durationSecs: _elapsedSecs,
      fromPage:     _fromPage,
      toPage:       _toPage,
    );

    if (!mounted) return;
    setState(() => _loading = false);

    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error)));
      return;
    }

    // Success!
    _timer?.cancel();
    setState(() {
      _elapsedSecs  = 0;
      _timerRunning = false;
      _fromPage     = (_toPage + 1).clamp(1, AppConstants.quranPages);
      _toPage       = _fromPage;
      _fromCtrl.text = arabicNumber(_fromPage);
      _toCtrl.text   = arabicNumber(_toPage);
    });
    _showSuccessDialog(pages);
  }

  void _showSuccessDialog(int pages) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.bg2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          AppIcon(AppIcons.check, size: 56, stroke: 2.2,
              color: AppColors.emerald),
          const SizedBox(height: 12),
          Text('تم تسجيل الجلسة!',
            style: AppTextStyles.headline3, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text('سجّلت ${pagesCount(pages)} — بارك الله فيك',
            style: AppTextStyles.bodyMuted, textAlign: TextAlign.center),
        ]),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: Text('رائع!',
              style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('تسجيل يدوي'),
        backgroundColor: Colors.transparent,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(children: [

          // Timer
          GlassCard(
            child: Column(children: [
              Text(_timerLabel,
                style: TextStyle(
                  fontFamily: 'Amiri', fontSize: 52,
                  color: AppColors.gold, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                GoldBtn(
                  label: _timerRunning ? 'إيقاف' : 'ابدأ التوقيت',
                  iconGlyph: _timerRunning ? AppIcons.pause : AppIcons.play,
                  onTap: _toggleTimer,
                  outlined: !_timerRunning,
                ),
                if (_elapsedSecs > 0) ...[
                  const SizedBox(width: 12),
                  TextButton(
                    onPressed: () {
                      _timer?.cancel();
                      setState(() { _elapsedSecs = 0; _timerRunning = false; });
                    },
                    child: Text('إعادة',
                      style: TextStyle(color: AppColors.textMuted)),
                  ),
                ],
              ]),
            ]),
          ),

          const SizedBox(height: 16),

          // من صفحة كام لكام
          GlassCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('قريت من صفحة كام لكام؟', style: AppTextStyles.body),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: _pageBox('من صفحة', _fromCtrl, (v) {
                  setState(() => _fromPage = _parseDigits(v) ?? _fromPage);
                })),
                const SizedBox(width: 12),
                Expanded(child: _pageBox('إلى صفحة', _toCtrl, (v) {
                  setState(() => _toPage = _parseDigits(v) ?? _toPage);
                })),
              ]),
              const SizedBox(height: 14),
              Center(
                child: Text(
                  _pages > 0 ? '${arabicNumber(_pages)} صفحة' : '—',
                  style: AppTextStyles.goldBig.copyWith(fontSize: 34),
                ),
              ),
              const SizedBox(height: 6),
              Center(child: Text(
                'آخر وقفة: صفحة ${arabicNumber(state.currentPage)}'
                '  ·  الهدف اليومي ${arabicNumber(state.dailyTarget)} صفحة',
                style: AppTextStyles.caption,
                textAlign: TextAlign.center)),
            ]),
          ),

          const SizedBox(height: 16),

          // Prayer Selector
          GlassCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('بعد صلاة:', style: AppTextStyles.body),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8, runSpacing: 8,
                children: AppConstants.prayers.map((p) {
                  final selected = _selectedPrayer == p;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedPrayer = p),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: selected ? AppColors.gold : AppColors.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: selected ? AppColors.gold : AppColors.border),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        AppIcon(AppConstants.prayerIcons[p]!,
                          size: 15,
                          stroke: 2.0,
                          color: selected ? AppColors.bg : AppColors.gold),
                        const SizedBox(width: 5),
                        Text(AppConstants.prayerNames[p]!,
                          style: TextStyle(
                            fontSize: 13,
                            color: selected ? AppColors.bg : AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          )),
                      ]),
                    ),
                  );
                }).toList(),
              ),
            ]),
          ),

          const SizedBox(height: 24),

          // Submit
          SizedBox(
            width: double.infinity,
            child: GoldBtn(
              label:      'تسجيل الجلسة',
              iconGlyph:  AppIcons.check,
              onTap:   _submit,
              loading: _loading,
            ),
          ),
        ]),
      ),
    );
  }
}

extension on _ManualLogScreenState {
  Widget _pageBox(String label, TextEditingController c, ValueChanged<String> onChanged) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: AppTextStyles.caption),
        const SizedBox(height: 2),
        TextField(
          controller: c,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          textAlignVertical: TextAlignVertical.center,
          style: AppTextStyles.goldBig.copyWith(fontSize: 26),
          // سترت ثابت بارتفاع معروف، فالبيضة بتحافظ على نفس الطول
          // والأرقام بتتوسّطها بدل ما تقع في قاعها.
          strutStyle: StrutStyle(
            fontFamily: AppTheme.uiFont,
            fontSize: 26,
            height: 1.3,
            forceStrutHeight: true,
          ),
          decoration: const InputDecoration(
            border: InputBorder.none,
            isDense: true,
            fillColor: Colors.transparent,
            contentPadding: EdgeInsets.zero,
          ),
          onChanged: onChanged,
        ),
      ]),
    );
  }
}
