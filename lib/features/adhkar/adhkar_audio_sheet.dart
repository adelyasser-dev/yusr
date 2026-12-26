import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import 'adhkar_audio_service.dart';
import 'listening_review.dart';

/// إدارة صوت الأذكار: تنزيل اختياري، وحذف، ونسبة التسجيل.
Future<void> showAdhkarAudioSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const AdhkarAudioSheet(),
  );
}

class AdhkarAudioSheet extends StatefulWidget {
  const AdhkarAudioSheet({super.key});

  @override
  State<AdhkarAudioSheet> createState() => _AdhkarAudioSheetState();
}

class _AdhkarAudioSheetState extends State<AdhkarAudioSheet> {
  AdhkarAudioManifest? _m;
  AdhkarItemAudio? _im;

  @override
  void initState() {
    super.initState();
    AdhkarAudioService.manifest().then((m) {
      if (mounted) setState(() => _m = m);
    });
    AdhkarAudioService.itemAudio().then((m) {
      if (mounted) setState(() => _im = m);
    });
    AdhkarAudioService.loadPack();
    AdhkarAudioService.refresh();
  }

  String _mb(int bytes) => '${(bytes / 1000000).round()} ميجابايت';

  @override
  Widget build(BuildContext context) {
    final m = _m;
    final im = _im;
    return Container(
      constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85),
      decoration: BoxDecoration(
        color: AppColors.bg2,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: SafeArea(
        top: false,
        child: (m == null || im == null)
            ? const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              )
            : ValueListenableBuilder<AdhkarAudioState>(
                valueListenable: AdhkarAudioService.state,
                builder: (context, st, _) =>
                    ValueListenableBuilder<String>(
                  valueListenable: AdhkarAudioService.activePack,
                  builder: (context, pack, _) {
                    final jumah = pack == AdhkarAudioService.packJumah;
                    final items = im.tracks.map((t) => t.itemId).toSet().length;
                    return Column(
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
                          padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                          child: _packSelector(),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
                          child: Row(
                            children: [
                              Text('صوت الأذكار', style: AppTextStyles.headline3),
                              const Spacer(),
                              Text(
                                  jumah
                                      ? '${_mb(im.totalBytes)} — ${arNum(items)} ذكر'
                                      : '${_mb(m.totalBytes)} — ${arNum(m.chapters.length)} باب',
                                  style: AppTextStyles.caption),
                            ],
                          ),
                        ),
                        Flexible(
                          child: ListView(
                            shrinkWrap: true,
                            padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                            children: [
                              if (jumah) ...[
                                // الكارت والنسبة جوّه البلوك نفسه، مرة واحدة.
                                _itemPackBlock(im),
                              ] else ...[
                                _statusBlock(st, m),
                                _creditCard(m),
                              ],
                              if (kListeningReview) ...[
                                const SizedBox(height: 12),
                                OutlinedButton(
                                  key: const Key('open-listening-review'),
                                  onPressed: () => Navigator.of(context).push(
                                      MaterialPageRoute(
                                          builder: (_) =>
                                              const ListeningReviewScreen())),
                                  child: const Text(
                                      'مراجعة السمع (نسخة المراجعة بس)'),
                                ),
                              ],
                              if (jumah ||
                                  st.phase != AdhkarAudioPhase.downloading) ...[
                                const SizedBox(height: 8),
                                Text(
                                  'الصوت مش جوّه التطبيق، وبيتحمّل مرة واحدة على الواي فاي. '
                                  'بعد التحميل بيشتغل من غير إنترنت خالص.',
                                  style: AppTextStyles.caption,
                                ),
                              ],
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
                          decoration: BoxDecoration(
                            border:
                                Border(top: BorderSide(color: AppColors.border)),
                          ),
                          child: Text(
                            jumah ? im.licence : m.licence,
                            style: AppTextStyles.caption,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
      ),
    );
  }

  /// إسناد حق الناشر — سطر صغير هادي في آخر الشيت، مش كارت في النص.
  Widget _creditCard(AdhkarAudioManifest m) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'بصوت ${m.reciter}. منشور على ${m.publisher}، والتسجيل زي ما هو من '
            'غير تعديل.',
            style: AppTextStyles.caption.copyWith(color: AppColors.textDim),
          ),
          const SizedBox(height: 4),
          GestureDetector(
            onTap: () => launchUrl(Uri.parse(m.itemUrl),
                mode: LaunchMode.externalApplication),
            child: Text('المادة الأصلية على ${m.publisher}',
                style: AppTextStyles.caption.copyWith(
                    color: AppColors.gold,
                    decoration: TextDecoration.underline)),
          ),
        ],
      ),
    );
  }

  /// حزمة الصباح والمساء: تحميل اختياري لوحده، ونسبتها مع رخصتها.
  /// اختيار الحزمة: صوت واحد بس. مفيش ذكر بياخد صوته من الحزمة التانية.
  Widget _packSelector() {
    return ValueListenableBuilder<String>(
      valueListenable: AdhkarAudioService.activePack,
      builder: (context, pack, _) {
        Widget chip(String id, String label) {
          final on = pack == id;
          return Expanded(
            child: GestureDetector(
              onTap: () => AdhkarAudioService.setPack(id),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color:
                      on ? AppColors.gold.withOpacity(0.16) : Colors.transparent,
                  border:
                      Border.all(color: on ? AppColors.gold : AppColors.border),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(label,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.caption.copyWith(
                        color: on ? AppColors.gold : AppColors.textDim)),
              ),
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              chip(AdhkarAudioService.packJumah, 'محمد جمعة'),
              chip(AdhkarAudioService.packDuraihim, 'حمد الدريهم'),
            ]),
            const SizedBox(height: 6),
            Text(
                'الحزمة المختارة هي اللي بتشتغل. الذكر اللي مالوش تسجيل في الصوت ده بيفضل ساكت، ومابياخدش صوت القارئ التاني.',
                textAlign: TextAlign.right,
                style: AppTextStyles.caption.copyWith(color: AppColors.textDim)),
          ],
        );
      },
    );
  }

  /// نسبة تسجيل OpenDua: نص الرخصة مع رابطها، من غير أي إيحاء باعتماد.
  /// سطر صغير في آخر الشيت — النص كامل لأن ده شرط استخدام الملفات.
  Widget _itemCreditCard(AdhkarItemAudio im) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'أذكار الصباح والمساء بصوت ${im.reciter}. ${im.attribution} '
            'الملفات منشورة برخصة CC BY 4.0، والاستخدام داخل التطبيق أوفلاين '
            'مسموح بشرط ذكر المصدر. التطبيق مستقل ومش معتمد من ${im.publisher}.',
            style: AppTextStyles.caption.copyWith(color: AppColors.textDim),
          ),
          const SizedBox(height: 4),
          GestureDetector(
            onTap: () => launchUrl(Uri.parse(im.licenceUrl),
                mode: LaunchMode.externalApplication),
            child: Text('نص الرخصة (CC BY 4.0)',
                style: AppTextStyles.caption.copyWith(
                    color: AppColors.gold,
                    decoration: TextDecoration.underline)),
          ),
        ],
      ),
    );
  }

  Widget _itemPackBlock(AdhkarItemAudio im) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ValueListenableBuilder<AdhkarAudioState>(
          valueListenable: AdhkarAudioService.itemState,
          builder: (context, st, _) {
            final busy = st.phase == AdhkarAudioPhase.downloading;
            final ready = st.phase == AdhkarAudioPhase.ready;
            return Padding(
              padding: const EdgeInsets.fromLTRB(2, 10, 2, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (busy)
                    LinearProgressIndicator(value: st.progress)
                  else
                    OutlinedButton.icon(
                      onPressed: ready
                          ? null
                          : () => AdhkarAudioService.startItemDownload(),
                      icon: Icon(ready
                          ? Icons.check_circle_outline
                          : Icons.download_rounded),
                      label: Text(ready
                          ? 'حزمة محمد جمعة متحمّلة'
                          : 'تحميل حزمة محمد جمعة (${(im.totalBytes / 1000000).toStringAsFixed(1)} ميجابايت)'),
                    ),
                  if (busy)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                          '${arNum(st.doneFiles)} من ${arNum(st.totalFiles)} ملف',
                          style: AppTextStyles.caption),
                    ),
                ],
              ),
            );
          },
        ),
        _itemCreditCard(im),
      ],
    );
  }

  Widget _statusBlock(AdhkarAudioState st, AdhkarAudioManifest m) {
    if (st.phase == AdhkarAudioPhase.downloading) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            st.currentTitle == null
                ? 'بيتحمّل…'
                : 'بيتحمّل: ${st.currentTitle}',
            style: AppTextStyles.body,
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: st.progress,
              minHeight: 8,
              backgroundColor: AppColors.border,
              valueColor: AlwaysStoppedAnimation<Color>(AppColors.gold),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${arNum(st.doneFiles)} من ${arNum(st.totalFiles)} باب — '
            '${_mb(st.doneBytes)} من ${_mb(st.totalBytes)}',
            style: AppTextStyles.caption,
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: AdhkarAudioService.cancel,
            child: const Text('إلغاء التحميل'),
          ),
        ],
      );
    }

    final ready = st.phase == AdhkarAudioPhase.ready;
    final partial = st.phase == AdhkarAudioPhase.partial;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ready)
          Row(
            children: [
              Icon(Icons.check_circle, color: AppColors.gold, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text('الصوت على الجهاز — بيشتغل من غير إنترنت.',
                    style: AppTextStyles.body),
              ),
            ],
          )
        else if (partial)
          Text(
            'نزل ${arNum(st.doneFiles)} من ${arNum(st.totalFiles)} باب. '
            'تقدر تكمّل الباقي في أي وقت.',
            style: AppTextStyles.body,
          )
        else
          Text('الصوت مش متحمّل. هيتحمّل ${_mb(m.totalBytes)} مرة واحدة.',
              style: AppTextStyles.body),
        if (st.failedFiles > 0) ...[
          const SizedBox(height: 6),
          Text('${arNum(st.failedFiles)} باب مانزلوش. جرّب تاني.',
              style: AppTextStyles.caption.copyWith(color: AppColors.goldLight)),
        ],
        const SizedBox(height: 14),
        if (!ready)
          FilledButton(
            onPressed: AdhkarAudioService.startDownload,
            child: Text(partial ? 'كمّل التحميل' : 'نزّل الصوت (${_mb(m.totalBytes)})'),
          ),
        if (ready || partial) ...[
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: AdhkarAudioService.deleteAll,
            child: const Text('امسح الملفات من الجهاز'),
          ),
        ],
      ],
    );
  }
}
