import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../reading/app_state.dart';
import '../reading/digital/quran_repository.dart';
import 'tafsir_service.dart';
import 'tafsir_sheet.dart' show TafsirEditionSwitch;

/// تفسير صفحة كاملة: كل آيات الصفحة اللي قدام القارئ، وتفسير كل واحدة تحتها.
///
/// ده المسار اللي مش بيعتمد على مكان اللمسة خالص — بيتفتح من زرار،
/// فمفيش طريقة يفشل بها من غير ما القارئ يشوف حاجة.
Future<void> showPageTafsirSheet(
  BuildContext context, {
  required int page,
  required List<QuranVerse> verses,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    constraints: const BoxConstraints(maxWidth: 880),
    builder: (_) => PageTafsirSheet(page: page, verses: verses),
  );
}

class PageTafsirSheet extends StatefulWidget {
  final int page;
  final List<QuranVerse> verses;

  const PageTafsirSheet(
      {super.key, required this.page, required this.verses});

  @override
  State<PageTafsirSheet> createState() => _PageTafsirSheetState();
}

class _PageTafsirSheetState extends State<PageTafsirSheet> {
  String? _edition;
  Map<int, String?> _texts = <int, String?>{};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    final st = context.read<AppState?>();
    _edition = st?.settings.tafsirEdition ?? TafsirService.defaultEditionId;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await TafsirService.load();
      final ed = _edition ?? TafsirService.defaultEditionId;
      final out = <int, String?>{};
      for (final v in widget.verses) {
        out[v.ayah] = await TafsirService.textFor(ed, v.surah, v.ayah);
      }
      if (!mounted) return;
      setState(() {
        _texts = out;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      // أي فشل في قراءة الأصول لازم يبان، مش يفضل سبينر ولا صفحة فاضية.
      setState(() {
        _loading = false;
        _error = '$e';
      });
    }
  }

  Future<void> _pick(String ed) async {
    setState(() => _edition = ed);
    final st = context.read<AppState?>();
    if (st != null) {
      await st.updateSettings(st.settings.copyWith(tafsirEdition: ed));
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final edition = TafsirService.edition(_edition ?? '') ??
        TafsirService.edition(TafsirService.defaultEditionId);
    final missing = _texts.values.where((t) => t == null).length;

    return Container(
      constraints: BoxConstraints(maxHeight: screen.height * 0.88),
      decoration: BoxDecoration(
        color: AppColors.bg2,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
              child: Row(
                children: [
                  Text('تفسير الصفحة', style: AppTextStyles.headline3),
                  const Spacer(),
                  Text('صفحة ${arNum(widget.page)}',
                      style: AppTextStyles.caption),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
              child: TafsirEditionSwitch(
                current: _edition ?? TafsirService.defaultEditionId,
                onPick: _pick,
              ),
            ),
            const SizedBox(height: 10),
            Flexible(
              child: _loading
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : _error != null
                      ? Padding(
                          padding: const EdgeInsets.all(18),
                          child: Text(
                            'مش عارف أقرا التفسير من التطبيق. جرّب تقفل الشيت وتفتحه تاني.\n($_error)',
                            style: AppTextStyles.bodyMuted,
                          ),
                        )
                      : ListView.builder(
                          shrinkWrap: true,
                          padding: const EdgeInsets.fromLTRB(18, 0, 18, 44),
                          itemCount: widget.verses.length,
                          itemBuilder: (_, i) {
                            final v = widget.verses[i];
                            final t = _texts[v.ayah];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.fromLTRB(
                                        12, 8, 12, 10),
                                    decoration: BoxDecoration(
                                      color: AppColors.surface
                                          .withOpacity(0.55),
                                      borderRadius: BorderRadius.circular(12),
                                      border:
                                          Border.all(color: AppColors.border),
                                    ),
                                    child: Text(
                                      '${v.text} ۝${arNum(v.ayah)}',
                                      textAlign: TextAlign.right,
                                      style: AppTextStyles.quran(
                                          size: 16,
                                          color: AppColors.textPrimary,
                                          height: 1.95),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    t ??
                                        'مفيش تفسير للآية دي في الطبعة اللي مختارة.',
                                    textAlign: TextAlign.right,
                                    style: AppTextStyles.body.copyWith(
                                        fontSize: 14,
                                        height: 1.95,
                                        color: AppColors.textPrimary),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
            ),
            if (edition != null && !_loading && _error == null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: AppColors.border)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (missing > 0)
                      Text(
                        '${arNum(missing)} آية في الصفحة دي ملهاش تفسير في الطبعة اللي مختارة.',
                        style: AppTextStyles.caption,
                      ),
                    Text(edition.credit, style: AppTextStyles.caption),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
