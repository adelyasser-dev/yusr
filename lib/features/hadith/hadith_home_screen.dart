import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_icons.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/ui/yusr_tile.dart';
import 'hadith_chapter_screen.dart';
import 'hadith_index_screen.dart';
import 'hadith_repository.dart';
import 'hadith_search_screen.dart';

/// مدخل قسم «الحديث»: رياض الصالحين والأربعين النووية.
///
/// الفهرس بيتحمّل هنا عشان الأرقام اللي بتظهر تكون من الملف نفسه مش مكتوبة
/// بالإيد — لو النصوص اتحدّثت الأرقام بتمشي معاها.
class HadithHomeScreen extends StatefulWidget {
  /// جوه تاب الحديث: مفيش Scaffold ولا شريط علوي — التاب نفسه هو الشاشة.
  final bool embedded;

  const HadithHomeScreen({super.key, this.embedded = false});

  @override
  State<HadithHomeScreen> createState() => _HadithHomeScreenState();
}

class _HadithHomeScreenState extends State<HadithHomeScreen> {
  HadithIndex? _index;
  int _nawawiCount = 0;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    HadithIndex? index;
    var nawawi = 0;
    try {
      index = await HadithRepository.riyadIndex();
      nawawi = (await HadithRepository.nawawi40()).length;
    } catch (_) {
      // ملف ناقص = شاشة فاضية بدل شاشة بتضرب.
    }
    if (!mounted) return;
    setState(() {
      _index = index;
      _nawawiCount = nawawi;
      _ready = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final index = _index;
    final body = !_ready
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 40),
              children: [
                if (widget.embedded) ...[
                  Row(children: [
                    Text('الحديث', style: AppTextStyles.headline2),
                    const Spacer(),
                    IconButton(
                      tooltip: 'بحث',
                      onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const HadithSearchScreen())),
                      icon: AppIcon(AppIcons.search,
                          size: 20, color: AppColors.gold),
                    ),
                  ]),
                  const SizedBox(height: 6),
                ],
                _Entry(
                  title: 'الأربعين النووية',
                  line: _nawawiCount == 0
                      ? 'الأربعون حديثًا'
                      : '${hadithsCount(_nawawiCount)} في مجموعة واحدة',
                  note: 'باختصار الإمام النووي',
                  icon: AppIcons.bookMarked,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const HadithChapterScreen()),
                  ),
                ),
                _Entry(
                  title: 'رياض الصالحين',
                  line: index == null
                      ? 'مش متاح'
                      : '${hadithsCount(index.hadiths)} في '
                          '${arNum(index.books.length)} كتابًا '
                          'و${arNum(index.chapters)} بابًا',
                  note: 'انتقاء الإمام النووي، مرتّب على الأبواب',
                  icon: AppIcons.mushaf,
                  onTap: index == null
                      ? null
                      : () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const HadithIndexScreen()),
                          ),
                ),
                _Entry(
                  title: 'بحث في رياض الصالحين',
                  line: 'بالكلمة — أوفلاين',
                  note: 'بيدوّر في نص الأحاديث كلها ويرجّعلك مكان الحديث',
                  icon: AppIcons.search,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const HadithSearchScreen()),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'النصوص من رياض الصالحين والأربعين النووية للإمام يحيى بن '
                  'شرف النووي، منقولة عن نسخة sunnah.com. الترقيم والأبواب '
                  'من النسخة نفسها.',
                  style: AppTextStyles.caption.copyWith(height: 1.7),
                ),
              ],
            );

    if (widget.embedded) return SafeArea(bottom: false, child: body);
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        title: const Text('الحديث'),
        iconTheme: IconThemeData(color: AppColors.textPrimary),
        actions: [
          IconButton(
            tooltip: 'بحث',
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const HadithSearchScreen())),
            icon: AppIcon(AppIcons.search, size: 20, color: AppColors.gold),
          ),
        ],
      ),
      body: body,
    );
  }
}

class _Entry extends StatelessWidget {
  final String title;
  final String line;
  final String note;
  final AppIcons icon;
  final VoidCallback? onTap;

  const _Entry({
    required this.title,
    required this.line,
    required this.note,
    required this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: YusrTile(
          icon: icon,
          title: title,
          subtitle: line,
          framed: true,
          onTap: onTap,
        ),
      );
}
