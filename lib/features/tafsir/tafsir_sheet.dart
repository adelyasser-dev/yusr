import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../reading/app_state.dart';
import '../reading/digital/quran_repository.dart';
import 'asbab_service.dart';
import 'tafsir_service.dart';

/// شيت التفسير: نص الآية فوق، والتفسير تحته، ومفتاح صغير بين الطبعتين.
///
/// بيتفتح من ضغطة طويلة على آية في المصحف. الطبعة اللي المستخدم يختارها
/// بتتحفظ في الإعدادات، والميسر هو الافتراضي.
Future<void> showTafsirSheet(
  BuildContext context, {
  required int surah,
  required int ayah,
  required String ayahText,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    // في العرضي الشيت بيبقى أعرض من الـ640 الافتراضي، عشان التفسير ياخد سطور
    // حقيقية بدل ما يقف في نص الشاشة بهوامش فاضية.
    constraints: const BoxConstraints(maxWidth: 880),
    builder: (_) => TafsirSheet(surah: surah, ayah: ayah, ayahText: ayahText),
  );
}

class TafsirSheet extends StatefulWidget {
  final int surah;
  final int ayah;
  final String ayahText;

  const TafsirSheet({
    super.key,
    required this.surah,
    required this.ayah,
    required this.ayahText,
  });

  @override
  State<TafsirSheet> createState() => _TafsirSheetState();
}

class _TafsirSheetState extends State<TafsirSheet> {
  String? _edition;
  String? _text;
  String? _asbab;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    final st = context.read<AppState?>();
    _edition = st?.settings.tafsirEdition ?? TafsirService.defaultEditionId;
    _load();
    _loadAsbab();
  }

  /// سبب النزول مالوش علاقة بالطبعة المختارة، فبيتحمّل مرة واحدة.
  Future<void> _loadAsbab() async {
    await AsbabService.load();
    final a = await AsbabService.textFor(widget.surah, widget.ayah);
    if (!mounted) return;
    setState(() => _asbab = a);
  }

  Future<void> _load() async {
    // لو الشيت اتفتح قبل ما الأصول تتحمّل (أول تشغيل)، بنحمّلها هنا.
    // التحميل مرة واحدة وبيرجع فورًا بعد كده.
    await TafsirService.load();
    if (!mounted) return;
    setState(() {});
    final ed = _edition ?? TafsirService.defaultEditionId;
    final t = await TafsirService.textFor(ed, widget.surah, widget.ayah);
    if (!mounted || ed != _edition) return;
    setState(() {
      _text = t;
      _loading = false;
    });
  }

  Future<void> _pick(String ed) async {
    if (ed == _edition) return;
    setState(() {
      _edition = ed;
      _text = null;
      _loading = true;
    });
    final st = context.read<AppState?>();
    if (st != null) {
      await st.updateSettings(st.settings.copyWith(tafsirEdition: ed));
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final landscape = screen.width > screen.height;
    final maxH = screen.height * (landscape ? 0.94 : 0.82);
    final edition = TafsirService.edition(_edition ?? '') ??
        TafsirService.edition(TafsirService.defaultEditionId);

    return Container(
      constraints: BoxConstraints(maxHeight: maxH),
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
                  Text('تفسير الآية', style: AppTextStyles.headline3),
                  const Spacer(),
                  Text(
                    '${_surahName(widget.surah)} · ${arNum(widget.ayah)}',
                    style: AppTextStyles.caption,
                  ),
                ],
              ),
            ),
            SizedBox(height: landscape ? 6 : 10),
            Flexible(
              child: Stack(
                children: [
                  ListView(
                shrinkWrap: true,
                // بادينج تحت يساوي الفيد + سطر، عشان آخر سطر يطلع كامل
                // فوق سطر المصدر مش مقصوص في نص الحرف.
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 44),
                children: [
                  Container(
                    key: const Key('tafsirAyahCard'),
                    padding: EdgeInsets.fromLTRB(14, landscape ? 6 : 10, 14,
                        landscape ? 8 : 12),
                    decoration: BoxDecoration(
                      color: AppColors.surface.withOpacity(0.55),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    // في العرضي كارت الآية بياخد حد أقصى من الارتفاع وبيسحب
                    // لوحده، عشان التفسير يفضل له النصيب الأكبر من الشيت.
                    child: landscape
                        ? ConstrainedBox(
                            constraints: BoxConstraints(
                                maxHeight: screen.height * 0.26),
                            child: SingleChildScrollView(
                              child: Text(
                                widget.ayahText,
                                key: const Key('tafsirAyahText'),
                                textAlign: TextAlign.right,
                                style: AppTextStyles.quran(
                                    size: 14.5,
                                    color: AppColors.textPrimary,
                                    height: 1.85),
                              ),
                            ),
                          )
                        : Text(
                            widget.ayahText,
                            key: const Key('tafsirAyahText'),
                            textAlign: TextAlign.right,
                            style: AppTextStyles.quran(
                                size: 18,
                                color: AppColors.textPrimary,
                                height: 2.0),
                          ),
                  ),
                  SizedBox(height: landscape ? 10 : 14),
                  TafsirEditionSwitch(
                    current: _edition ?? TafsirService.defaultEditionId,
                    onPick: _pick,
                  ),
                  SizedBox(height: landscape ? 10 : 14),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 28),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_text == null)
                    Text(
                      'مفيش تفسير للآية دي في الطبعة اللي مختارة.',
                      style: AppTextStyles.bodyMuted,
                    )
                  else
                    Text(
                      _text!,
                      textAlign: TextAlign.right,
                      style: AppTextStyles.body.copyWith(
                          fontSize: 15, height: 2.0, color: AppColors.textPrimary),
                    ),
                  if (_asbab != null) ...[
                    SizedBox(height: landscape ? 12 : 16),
                    _AsbabSection(
                      text: _asbab!,
                      credit: AsbabService.edition?.credit ?? '',
                    ),
                  ],
                ],
                  ),
                  // تلاشي قصير فوق سطر المصدر: النص اللي بيتقطع عند حد
                  // السحب بيبان كإنه بيدخل تحت الشريط، مش كحروف مقطوعة.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: IgnorePointer(
                      child: Container(
                        height: 26,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              AppColors.bg2.withOpacity(0.0),
                              AppColors.bg2,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // سطر المصدر ثابت تحت الشيت: الرخصة بتطلب إنه يبان مع النص،
            // ومش منطقي إنه يحتاج تمرير عشان يظهر.
            if (edition != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: AppColors.border)),
                ),
                child: Text(edition.credit, style: AppTextStyles.caption),
              ),
          ],
        ),
      ),
    );
  }
}

/// مفتاح الطبعتين: زرّين جانب بعض، المختار منهم بلون الدهب.
class TafsirEditionSwitch extends StatelessWidget {
  final String current;
  final ValueChanged<String> onPick;

  const TafsirEditionSwitch({required this.current, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final editions = TafsirService.editions;
    if (editions.length < 2) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.surface.withOpacity(0.5),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          for (final e in editions)
            Expanded(
              child: GestureDetector(
                key: Key('tafsirEdition-${e.id}'),
                behavior: HitTestBehavior.opaque,
                onTap: () => onPick(e.id),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: e.id == current
                        ? AppColors.gold.withOpacity(0.18)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: Text(
                    e.name,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.caption.copyWith(
                      fontSize: 12,
                      color: e.id == current
                          ? AppColors.gold
                          : AppColors.textMuted,
                      fontWeight:
                          e.id == current ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

String _surahName(int n) {
  const names = QuranRepository.surahNames;
  if (n < 1 || n > names.length) return '';
  return 'سورة ${names[n - 1]}';
}

/// قسم «سبب النزول» جوه شيت التفسير: بيظهر بس للآيات اللي ليها سبب،
/// بشكل من عيلة الشيت نفسه — مفيش تاب ولا زرار جديد.
class _AsbabSection extends StatelessWidget {
  final String text;
  final String credit;

  const _AsbabSection({required this.text, required this.credit});

  @override
  Widget build(BuildContext context) => Container(
        key: const Key('tafsirAsbabSection'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: AppColors.surface.withOpacity(0.45),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 3,
                  height: 14,
                  decoration: BoxDecoration(
                    color: AppColors.gold,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'سبب النزول',
                  style: AppTextStyles.caption.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.gold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              text,
              key: const Key('tafsirAsbabText'),
              textAlign: TextAlign.right,
              // خط الواجهة مافيهوش علامتي ﴿ ﴾، فبنرجّع لخط عربي فيهما
              // بدل ما يطلعوا مربعات فاضية وسط النص.
              style: AppTextStyles.body.copyWith(
                fontSize: 13.5,
                height: 1.95,
                color: AppColors.textPrimary,
                fontFamilyFallback: const <String>['Amiri'],
              ),
            ),
            if (credit.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(credit,
                  style: AppTextStyles.caption.copyWith(fontSize: 10)),
            ],
          ],
        ),
      );
}
