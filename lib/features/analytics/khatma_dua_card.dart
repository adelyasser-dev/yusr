import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_icons.dart';

/// دعاء الختم — النصّان زي ما وصلوا بالحرف، بكل حركاتهما.
///
/// ممنوع يتغيّر أي حرف أو حركة هنا. الفاصل بين السطرين بيتحسب وقت العرض في
/// [khatmaDuaLines] و[khatmaDuaAtharLines]، فالنص المخزّن نفسه هو اللي كتبه
/// المستخدم من غير أي إضافة.
const String khatmaDuaText = 'إنَّ عندَ كُلِّ خَتمةٍ القرآنَ دعوةً مُستجابةً.';
const String khatmaDuaAthar =
    'عن قَتادةَ: أنَّ أنسًا كان إذا ختَم القرآنَ جمَع أهلَه ودعا';

/// نفس الكلمات بفاصل سطر بعد «القرآنَ» وقبل «جمَع»، عشان آخر كلمة ماتنزلش
/// لوحدها في سطر. الفاصل ده عرض بس، ومفيش أي حرف بيتغيّر.
String get khatmaDuaLines => khatmaDuaText.replaceFirst(' دعوةً', '\nدعوةً');
String get khatmaDuaAtharLines =>
    khatmaDuaAthar.replaceFirst(' جمَع', '\nجمَع');

// ── ورق المشاركة: نفس ألوان شهادة الختمة ────────────────────────────────────
const Color _paper = Color(0xFFFFFCF4);
const Color _ink = Color(0xFF0D3D28);
const Color _gold = Color(0xFF9C7622);
const Color _muted = Color(0xFF6E6552);
const Color _edge = Color(0xFFE7DCC2);

Widget _diamond(double size, Color color) => Transform.rotate(
      angle: 0.785398,
      child: Container(width: size, height: size, color: color),
    );

Widget _rule(Color color) => Expanded(
      child: Container(height: 1, color: color.withOpacity(0.45)),
    );

Widget _ornament(Color color) => Row(children: [
      _rule(color),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: _diamond(5, color),
      ),
      _rule(color),
    ]);

/// الكارت اللي بيظهر في التطبيق: نفس الترتيب بألوان الواجهة الحالية.
class KhatmaDuaCard extends StatelessWidget {
  const KhatmaDuaCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        _ornament(AppColors.gold),
        const SizedBox(height: 16),
        Text(
          khatmaDuaLines,
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: TextStyle(
            fontFamily: 'Amiri',
            fontSize: 26,
            height: 1.85,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        _ornament(AppColors.gold),
        const SizedBox(height: 10),
        Text(
          khatmaDuaAtharLines,
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: TextStyle(
            fontFamily: 'Amiri',
            fontSize: 16,
            height: 1.85,
            color: AppColors.textMuted,
          ),
        ),
      ]),
    );
  }
}

/// نسخة الصورة اللي بتتبعت: ورق ٣٦٠×٥٠٩ زي الشهادة بالظبط.
class KhatmaDuaPaperCard extends StatelessWidget {
  static const double width = 360;
  static const double height = 509;

  const KhatmaDuaPaperCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      color: _paper,
      padding: const EdgeInsets.all(11),
      child: Container(
        decoration: BoxDecoration(
            border: Border.all(color: _gold.withOpacity(0.80), width: 1.8)),
        padding: const EdgeInsets.all(5),
        child: Container(
          decoration: BoxDecoration(
              border: Border.all(color: _gold.withOpacity(0.32), width: 0.9)),
          padding: const EdgeInsets.fromLTRB(20, 26, 20, 20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _ornament(_gold),
              const SizedBox(height: 26),
              Text(
                khatmaDuaLines,
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: const TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 26,
                  height: 1.95,
                  color: _ink,
                ),
              ),
              const SizedBox(height: 22),
              _ornament(_gold),
              const SizedBox(height: 18),
              Text(
                khatmaDuaAtharLines,
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: const TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 17,
                  height: 1.95,
                  color: _muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// بيصوّر كارت الورق كصورة PNG — من غير مشاركة، عشان الاختبار يقدر يتأكد
/// من المقاس والملف.
Future<File> exportDuaCard(GlobalKey boundaryKey) async {
  final boundary =
      boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
  if (boundary == null) throw StateError('card not painted');
  final image = await boundary.toImage(pixelRatio: 4.0);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  if (data == null) throw StateError('no png bytes');
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/khatma_dua.png');
  await file.writeAsBytes(data.buffer.asUint8List());
  return file;
}

/// زرار «شارك الدعاء»: بيحتفظ بكارت الورق مرسوم برّه الشاشة، عشان الصورة
/// اللي بتتبعت تبقى هي نسخة الورق مش نسخة الواجهة.
class DuaShareButton extends StatefulWidget {
  /// شكل الزرار: دهبي مليان في لحظة الختمة، وحيطة في شاشة الشهادة.
  final bool filled;
  const DuaShareButton({super.key, this.filled = true});

  @override
  State<DuaShareButton> createState() => _DuaShareButtonState();
}

class _DuaShareButtonState extends State<DuaShareButton> {
  final GlobalKey _paperKey = GlobalKey();
  bool _busy = false;

  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final file = await exportDuaCard(_paperKey);
      await Share.shareXFiles([XFile(file.path)], text: 'دعاء الختم');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('مش قادر أجهّز الصورة، جرّب تاني'),
        ));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filled = widget.filled;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        GestureDetector(
          onTap: _share,
          behavior: HitTestBehavior.opaque,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: filled ? AppColors.gold : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              border: filled
                  ? null
                  : Border.all(color: AppColors.gold.withOpacity(0.5)),
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              AppIcon(AppIcons.share2,
                  size: 18,
                  color: filled ? AppColors.bg : AppColors.gold),
              const SizedBox(width: 8),
              Text(
                _busy ? 'بجهّز الصورة...' : 'شارك الدعاء',
                style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic',
                  fontSize: 15,
                  fontWeight: filled ? FontWeight.bold : FontWeight.normal,
                  color: filled ? AppColors.bg : AppColors.gold,
                ),
              ),
            ]),
          ),
        ),
        // نسخة الورق مرسومة برّه الشاشة: لازم تترسم عشان تتصوّر، ومش بتتشاف.
        Positioned(
          left: -2000,
          top: 0,
          child: RepaintBoundary(
            key: _paperKey,
            child: const KhatmaDuaPaperCard(),
          ),
        ),
      ],
    );
  }
}
