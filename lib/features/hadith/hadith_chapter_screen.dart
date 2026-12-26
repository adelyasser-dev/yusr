import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/font_scale_pill.dart';
import '../../core/utils/arabic_numbers.dart';
import '../reading/app_state.dart';
import 'hadith_repository.dart';

/// قراية باب واحد (أو الأربعين النووية كلها).
///
/// الباب بيتحمّل لوحده من ملفه وقت فتح الشاشة، ففتح التطبيق مش بيتأثر بحجم
/// الكتاب. حجم النص بيتكبّر بدرجات التطبيق نفسها، ومحفوظ لوحده عن الأذكار.
class HadithChapterScreen extends StatefulWidget {
  /// رقم الباب في رياض الصالحين. null معناها الأربعين النووية.
  final int? chapter;
  final String? chapterTitle;

  const HadithChapterScreen({super.key, this.chapter, this.chapterTitle});

  @override
  State<HadithChapterScreen> createState() => _HadithChapterScreenState();
}

class _HadithChapterScreenState extends State<HadithChapterScreen> {
  List<HadithItem> _items = const [];
  String _title = '';
  String _book = '';
  bool _ready = false;

  bool get _isNawawi => widget.chapter == null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    var items = const <HadithItem>[];
    var title = widget.chapterTitle ?? '';
    var book = '';
    try {
      if (_isNawawi) {
        items = await HadithRepository.nawawi40();
        // العنوان في الشريط فوق خلاص — السطر هنا بيبقى للمؤلف والعدد.
        title = '';
        book = 'الإمام يحيى بن شرف النووي';
      } else {
        items = await HadithRepository.riyadChapter(widget.chapter!);
        final index = await HadithRepository.riyadIndex();
        for (final b in index.books) {
          for (final c in b.chapters) {
            if (c.number == widget.chapter) {
              title = title.isEmpty ? c.title : title;
              book = b.title;
            }
          }
        }
      }
    } catch (_) {
      // ملف مش موجود: الشاشة بتقول كده بدل ما تفضل تحمّل.
    }
    if (!mounted) return;
    setState(() {
      _items = items;
      _title = title;
      _book = book;
      _ready = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState?>();
    final scale = state?.settings.hadithScale ?? 1.0;
    // ١٨ أساس: نص الحديث بالتشكيل محتاج سطر أوسع من نص عادي عشان يبقى مقروء.
    final size = 18 * scale;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        title: Text(_isNawawi ? 'الأربعين النووية' : 'رياض الصالحين'),
        iconTheme: IconThemeData(color: AppColors.textPrimary),
      ),
      body: !_ready
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: _items.isEmpty
                      ? Center(
                          child: Text('النص مش موجود في النسخة المدمجة',
                              style: AppTextStyles.bodyMuted),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
                          itemCount: _items.length + 1,
                          itemBuilder: (context, i) {
                            if (i == 0) return _header();
                            final h = _items[i - 1];
                            return _HadithBlock(item: h, size: size);
                          },
                        ),
                ),
                if (state != null)
                  FontScaleBar(
                    scale: scale,
                    label: 'حجم خط الحديث',
                    minusLabel: 'تصغير خط الحديث',
                    plusLabel: 'تكبير خط الحديث',
                    onMinus: () => _apply(state, -1),
                    onPlus: () => _apply(state, 1),
                  ),
              ],
            ),
    );
  }

  Future<void> _apply(AppState state, int dir) async {
    final next = nextFontScale(state.settings.hadithScale, dir);
    if (next == state.settings.hadithScale) return;
    await state.updateSettings(state.settings.copyWith(hadithScale: next));
  }

  Widget _header() => Padding(
        padding: const EdgeInsets.fromLTRB(0, 8, 0, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_title.isNotEmpty)
              Text(_title,
                  style: AppTextStyles.headline3.copyWith(height: 1.5)),
            const SizedBox(height: 6),
            Row(
              children: [
                if (_book.isNotEmpty)
                  Expanded(
                    child: Text(_book, style: AppTextStyles.caption),
                  )
                else
                  const Spacer(),
                Text(hadithsCount(_items.length),
                    style: AppTextStyles.caption),
              ],
            ),
            const SizedBox(height: 10),
            Divider(color: AppColors.divider, height: 1),
          ],
        ),
      );
}

/// حديث واحد: رقمه في هامش السطر، ونصه بخط المصحف.
class _HadithBlock extends StatelessWidget {
  final HadithItem item;
  final double size;

  const _HadithBlock({required this.item, required this.size});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.gold.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.gold.withOpacity(0.30)),
                  ),
                  child: Text(
                    arNum(item.number),
                    style: AppTextStyles.caption.copyWith(
                      fontSize: 12,
                      color: AppColors.gold,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              item.text,
              // محاذاة طبيعية مش justify: التساوي في السطر بيسيب فراغات
              // كبيرة بين الكلمات في خط النسخ.
              textAlign: TextAlign.start,
              style: AppTextStyles.hadith(size: size),
            ),
          ],
        ),
      );
}
