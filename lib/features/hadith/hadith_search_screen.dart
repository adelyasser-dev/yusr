import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_icons.dart';
import '../../core/utils/arabic_numbers.dart';
import 'hadith_chapter_screen.dart';
import 'hadith_repository.dart';

/// بحث بسيط بالكلمة في رياض الصالحين — أوفلاين.
///
/// مفيش محرك بحث: بيلف على الأبواب باب باب، وبيقف أول ما يجمع نتيجة كفاية.
/// عشان كده فيه سطر تقدّم بيبان وقت البحث بدل ما الشاشة تفضل ساكتة.
class HadithSearchScreen extends StatefulWidget {
  const HadithSearchScreen({super.key});

  @override
  State<HadithSearchScreen> createState() => _HadithSearchScreenState();
}

class _HadithSearchScreenState extends State<HadithSearchScreen> {
  final TextEditingController _ctrl = TextEditingController();
  List<HadithHit>? _hits;
  bool _busy = false;
  int _done = 0;
  int _total = 0;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _ctrl.text.trim();
    if (q.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _hits = null;
      _done = 0;
      _total = 0;
    });
    List<HadithHit> hits = const [];
    try {
      hits = await HadithRepository.search(q, onProgress: (d, t) {
        if (!mounted) return;
        setState(() {
          _done = d;
          _total = t;
        });
      });
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _hits = hits;
      _busy = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final hits = _hits;
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        title: const Text('بحث في رياض الصالحين'),
        iconTheme: IconThemeData(color: AppColors.textPrimary),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    autofocus: true,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _search(),
                    style: AppTextStyles.body,
                    decoration: InputDecoration(
                      hintText: 'اكتب كلمة من الحديث',
                      hintStyle: AppTextStyles.bodyMuted,
                      filled: true,
                      fillColor: AppColors.card,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: AppColors.divider),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: AppColors.divider),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: _search,
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.divider),
                    ),
                    child: Center(
                      child: AppIcon(AppIcons.search,
                          size: 19, color: AppColors.gold),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_busy)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _total == 0
                          ? 'بيدوّر…'
                          : 'بيدوّر… ${arNum(_done)} من ${arNum(_total)} بابًا',
                      style: AppTextStyles.caption,
                    ),
                  ),
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(AppColors.gold),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: hits == null
                ? Center(
                    child: Text(
                      _busy ? '' : 'اكتب كلمة واضغط البحث',
                      style: AppTextStyles.bodyMuted,
                    ),
                  )
                : hits.isEmpty
                    ? Center(
                        child: Text('مفيش حديث فيه الكلمة دي',
                            style: AppTextStyles.bodyMuted),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
                        itemCount: hits.length,
                        separatorBuilder: (_, __) =>
                            Divider(color: AppColors.divider, height: 1),
                        itemBuilder: (context, i) {
                          final h = hits[i];
                          return InkWell(
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => HadithChapterScreen(
                                  chapter: h.chapter,
                                  chapterTitle: h.chapterTitle,
                                ),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(h.chapterTitle,
                                            style: AppTextStyles.caption
                                                .copyWith(
                                                    color: AppColors.gold)),
                                      ),
                                      Text('حديث ${countOnly(h.number)}',
                                          style: AppTextStyles.caption),
                                    ],
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    h.text,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyles.arabic.copyWith(
                                      fontSize: 15,
                                      height: 1.9,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
