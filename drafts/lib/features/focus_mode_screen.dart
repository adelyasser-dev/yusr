import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../features/reading/app_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/common_widgets.dart';

class FocusModeScreen extends StatefulWidget {
  const FocusModeScreen({super.key});

  @override
  State<FocusModeScreen> createState() => _FocusModeScreenState();
}

class _FocusModeScreenState extends State<FocusModeScreen> {
  bool _showControls = true;
  late PageController _pageController;
  int _currentPage = 1;
  int _sessionPages = 0;
  DateTime? _sessionStart;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 0);
    _sessionStart = DateTime.now();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
  }

  void _nextPage() {
    if (_currentPage < 604) {
      _pageController.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
    }
  }

  void _previousPage() {
    if (_currentPage > 1) {
      _pageController.previousPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
    }
  }

  Future<void> _endSession() async {
    final state = context.read<AppState>();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('إنهاء الجلسة'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('قرأت $_sessionPages صفحة', style: AppTextStyles.body),
            const SizedBox(height: 8),
            Text('اختر الصلاة:', style: AppTextStyles.caption),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          TextButton(
            onPressed: () {
              state.endDigitalSession(prayer: 'Fajr');
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: const Text('الفجر'),
          ),
          TextButton(
            onPressed: () {
              state.endDigitalSession(prayer: 'Dhuhr');
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: const Text('الظهر'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: GestureDetector(
        onTap: _toggleControls,
        child: Stack(
          children: [
            // Mushaf Pages
            PageView.builder(
              controller: _pageController,
              onPageChanged: (page) {
                setState(() {
                  _currentPage = page + 1;
                  _sessionPages = page + 1;
                });
              },
              itemCount: 604,
              itemBuilder: (context, index) {
                return _MushafPage(pageNumber: index + 1);
              },
            ),

            // Top Controls
            if (_showControls)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [AppColors.background, Colors.transparent],
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 40, 16, 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.close, color: AppColors.gold),
                        onPressed: () => Navigator.pop(context),
                      ),
                      Text(
                        'وضع التركيز',
                        style: AppTextStyles.headline3.copyWith(color: AppColors.gold),
                      ),
                      IconButton(
                        icon: const Icon(Icons.settings, color: AppColors.gold),
                        onPressed: () {},
                      ),
                    ],
                  ),
                ),
              ),

            // Bottom Controls
            if (_showControls)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [AppColors.background, Colors.transparent],
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Page Info
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: AppColors.surface.withOpacity(0.8),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('الصفحة $_currentPage من 604', style: AppTextStyles.body),
                            Text('قرأت $_sessionPages صفحة', style: AppTextStyles.body.copyWith(color: AppColors.gold)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Navigation Buttons
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _previousPage,
                              icon: const Icon(Icons.arrow_back),
                              label: const Text('السابق'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.surface,
                                foregroundColor: AppColors.gold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _nextPage,
                              icon: const Icon(Icons.arrow_forward),
                              label: const Text('التالي'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.gold,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // End Session Button
                      GoldBtn(
                        label: 'إنهاء الجلسة',
                        icon: '✅',
                        onTap: _endSession,
                      ),
                    ],
                  ),
                ),
              ),

            // Center Hint
            if (_showControls)
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppColors.surface.withOpacity(0.9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text('اضغط للإخفاء', style: AppTextStyles.caption),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MushafPage extends StatelessWidget {
  final int pageNumber;

  const _MushafPage({required this.pageNumber});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.background,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'الصفحة $pageNumber',
              style: const TextStyle(fontSize: 24, color: AppColors.gold, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Container(
              width: 200,
              height: 300,
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.border),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('📖', style: TextStyle(fontSize: 48)),
                  const SizedBox(height: 16),
                  Text(
                    'محتوى الصفحة $pageNumber',
                    style: const TextStyle(color: AppColors.textMuted),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '(استبدل بصور المصحف الفعلية)',
                    style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
