import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_icons.dart';
import '../../shared/models/models.dart';
import '../../shared/widgets/common_widgets.dart';
import 'khatma_certificate.dart';
import 'khatma_dua_card.dart';

/// شاشة شهادة الختمة: الاسم والجهة، معاينة الشهادة زي ما هتطلع بالظبط،
/// وزرار يحفظها صورة ويبعتها.
class CertificateScreen extends StatefulWidget {
  final Khatma khatma;
  const CertificateScreen({super.key, required this.khatma});

  @override
  State<CertificateScreen> createState() => _CertificateScreenState();
}

class _CertificateScreenState extends State<CertificateScreen> {
  final GlobalKey _cardKey = GlobalKey();
  final TextEditingController _name = TextEditingController();
  bool _busy = false;

  /// مقفول دايمًا في البداية، ومش بيتحفظ في أي مكان: النيّة بتظهر على
  /// الشهادة دي بس لو المستخدم فعّلها بنفسه.
  bool _showIntention = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _hasIntention =>
      widget.khatma.intention != null &&
      widget.khatma.intention!.trim().isNotEmpty;

  Future<void> _export() async {
    if (_busy || _name.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      final boundary =
          _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) throw StateError('card not painted');
      final image = await boundary.toImage(pixelRatio: 4.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) throw StateError('no png bytes');
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/khatma_certificate.png');
      await file.writeAsBytes(byteData.buffer.asUint8List());
      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'شهادة ختمة من يَسِر',
      );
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
    final k = widget.khatma;
    final pages = k.pagesRead > 0 ? k.pagesRead : AppConstants.quranPages;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        elevation: 0,
        title: Text('شهادة الختمة', style: AppTextStyles.headline3),
        leading: IconButton(
          icon: AppIcon(AppIcons.chevronRight,
              size: 20, color: AppColors.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          _label('اسم صاحب الختمة'),
          _field(
            controller: _name,
            hint: 'الاسم زي ما يتكتب على الشهادة',
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 14),
          if (_hasIntention) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 4, 6, 4),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('إظهار النيّة على الشهادة',
                          style: AppTextStyles.caption
                              .copyWith(color: AppColors.textPrimary)),
                      const SizedBox(height: 2),
                      Text('خاصة — بتظهر في الصورة دي بس',
                          style: AppTextStyles.caption.copyWith(fontSize: 10)),
                    ],
                  ),
                ),
                Switch(
                  value: _showIntention,
                  activeColor: AppColors.gold,
                  trackOutlineColor: WidgetStatePropertyAll(AppColors.border),
                  onChanged: (v) => setState(() => _showIntention = v),
                ),
              ]),
            ),
          ],
          const SizedBox(height: 18),
          _label('المعاينة'),
          const SizedBox(height: 8),
          Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: KhatmaCertificate.width,
                height: KhatmaCertificate.height,
                child: RepaintBoundary(
                  key: _cardKey,
                  child: KhatmaCertificate(
                    name: _name.text.trim().isEmpty
                        ? 'اسم صاحب الختمة'
                        : _name.text,
                    startedAt: k.startedAt,
                    finishedAt: k.finishedAt,
                    pages: pages,
                    showIntention: _showIntention,
                    intention: k.intention,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          GoldBtn(
            label: _busy ? 'بجهّز الصورة...' : 'حفظ ومشاركة الصورة',
            iconGlyph: AppIcons.share2,
            loading: _busy,
            onTap: _name.text.trim().isEmpty ? null : _export,
          ),
          if (_name.text.trim().isEmpty) ...[
            const SizedBox(height: 8),
            Text('اكتب اسم صاحب الختمة الأول',
                textAlign: TextAlign.center, style: AppTextStyles.caption),
          ],
          const SizedBox(height: 10),
          Text('الصورة بتطلع ١٤٤٠×٢٠٣٦ — تنفع تتبعت على واتساب أو تتطبع.',
              textAlign: TextAlign.center, style: AppTextStyles.caption),
          const SizedBox(height: 26),
          const KhatmaDuaCard(),
          const SizedBox(height: 14),
          const DuaShareButton(filled: false),
        ],
      ),
    );
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(t,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.bold,
            )),
      );

  Widget _field({
    required TextEditingController controller,
    required String hint,
    ValueChanged<String>? onChanged,
  }) =>
      TextField(
        controller: controller,
        onChanged: onChanged,
        textDirection: TextDirection.rtl,
        style: AppTextStyles.body,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: AppTextStyles.caption,
          filled: true,
          fillColor: AppColors.card,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: AppColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: AppColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: AppColors.gold),
          ),
        ),
      );
}
