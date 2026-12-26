import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_icons.dart';
import '../../shared/services/auto_backup_service.dart';
import '../../shared/services/backup_service.dart';
import '../../shared/services/backup_crypto.dart';
import 'backup_password_dialog.dart';
import '../reading/app_state.dart';
import '../../core/utils/arabic_numbers.dart';

/// النسخ الاحتياطية: النسخ التلقائية اللي على الجهاز، واستعادة من ملف.
/// كل حاجة محلية، ومفيش أي حاجة بتطلع من التليفون.
class BackupsScreen extends StatefulWidget {
  const BackupsScreen({super.key});

  @override
  State<BackupsScreen> createState() => _BackupsScreenState();
}

class _BackupsScreenState extends State<BackupsScreen> {
  List<AutoBackup>? _items;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await AutoBackups.list();
    if (!mounted) return;
    setState(() => _items = items);
  }

  String _fmt(DateTime d) =>
      '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';

  Future<void> _confirmAndRestore({
    required String source,
    required BackupSummary summary,
    required Future<int> Function() run,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dctx) => AlertDialog(
        backgroundColor: AppColors.bg2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('استعادة نسخة'),
        content: Column(mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
          Text(source, style: AppTextStyles.caption),
          const SizedBox(height: 12),
          _line('أيام مسجّلة', arStr('${summary.days}')),
          _line('صفحات', arNum(summary.pages)),
          _line('ختمات', arNum(summary.khatmas)),
          _line('علامات', arStr('${summary.bookmarks}')),
          if (summary.hasPrayer) ...[
            _line('أيام صلاة مسجّلة', arStr('${summary.prayerDays}')),
            _line('فوائت', summary.fawaet == 0 ? 'مفيش' : arNum(summary.fawaet)),
          ],
          if (summary.exportedAt != null)
            _line('تاريخ النسخة', _fmt(summary.exportedAt!)),
          const SizedBox(height: 14),
          Text('البيانات الحالية هتتغيّر. هاخد نسخة منها الأول وهتلاقيها في القائمة.',
              style: TextStyle(fontSize: 12, color: AppColors.danger)),
        ]),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dctx, false),
            child: const Text('إلغاء')),
          TextButton(
            onPressed: () => Navigator.pop(dctx, true),
            child: Text('استعادة', style: TextStyle(color: AppColors.gold))),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final state     = context.read<AppState>();
    try {
      // نسخة من البيانات الحالية قبل أي استبدال، عشان الاستعادة تبقى قابلة
      // للرجوع لو طلعت غلط.
      final snapshot = await AutoBackups.writeRestorePoint();
      if (snapshot == null) {
        throw const FormatException(
            'مش قادر آخد نسخة من بياناتك الحالية، فالاستعادة ما اتعملتش');
      }
      final days = await run();
      await state.init();
      if (!mounted) return;
      messenger.showSnackBar(
          SnackBar(content: Text(arStr('تم استرجاع $days يوم. نسخة بياناتك القديمة محفوظة في القائمة.'))));
      Navigator.pop(context);
    } catch (e) {
      messenger.showSnackBar(
          SnackBar(content: Text('الملف مش صالح، وبياناتك زي ما هي: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _line(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Text(label, style: AppTextStyles.caption),
          const Spacer(),
          Text(value,
              style: AppTextStyles.body.copyWith(fontWeight: FontWeight.bold)),
        ]),
      );

  Future<void> _pickFile() async {
    setState(() => _busy = true);
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['json'],
        withData: false,
      );
      final path = picked?.files.single.path;
      if (path == null) return;
      final raw = await File(path).readAsString();
      var password = '';
      if (BackupCrypto.isEncrypted(raw)) {
        final entered = await askBackupPassword(
          context,
          title: 'النسخة متشفّرة',
          note: 'اكتب كلمة السر اللي حطّيتها وقت التصدير. '
              'من غيرها مفيش طريقة لفتح الملف.',
        );
        if (entered == null || entered.isEmpty) return;
        password = entered;
      }
      final summary =
          await BackupService.summariseAsync(raw, password: password);
      if (!mounted) return;
      final name = path.split('/').last;
      await _confirmAndRestore(
        source: name,
        summary: summary,
        run: () => BackupService.restoreFromFile(path, password: password),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('مش قادر أقرأ الملف: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        elevation: 0,
        title: Text('النسخ الاحتياطية', style: AppTextStyles.headline3),
        leading: IconButton(
          icon: AppIcon(AppIcons.chevronRight, size: 20,
              color: AppColors.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: AppColors.cardGradient,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('نسخة تلقائية كل يوم', style: AppTextStyles.body
                  .copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text('بتتكتب لوحدها بعد كل تسجيل، وآخر ٧ أيام بتتحفظ على الجهاز ده.',
                  style: AppTextStyles.caption),
              const SizedBox(height: 6),
              Text('دي للاسترجاع على نفس التليفون بس. لو التليفون ضاع أو التطبيق اتشال، النسخ دي بتضيع معاه — صدّر نسخة واحفظها برّه لو محتاج.', 
                  style: AppTextStyles.caption.copyWith(
                      fontSize: 11, color: AppColors.textMuted)),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _pickFile,
                  icon: AppIcon(AppIcons.download, size: 18,
                      color: AppColors.gold),
                  label: Text('استعادة من ملف على الجهاز',
                      style: TextStyle(color: AppColors.gold, fontSize: 13)),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: AppColors.gold.withOpacity(0.5)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () => showPasteBackupDialog(
                          context, context.read<AppState>()),
                  icon: AppIcon(AppIcons.bookMarked, size: 18,
                      color: AppColors.gold),
                  label: Text('لصق محتوى نسخة قديمة',
                      style: TextStyle(color: AppColors.gold, fontSize: 13)),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: AppColors.gold.withOpacity(0.35)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 18),
          Text('نسخ على الجهاز', style: AppTextStyles.headline3),
          const SizedBox(height: 10),
          if (items == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                  child: Text('بجمع النسخ...', style: AppTextStyles.caption)),
            )
          else if (items.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: AppColors.cardGradient,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border),
              ),
              child: Text('مفيش نسخ تلقائية بعد. أول تسجيل هيبدأ يعملها.',
                  style: AppTextStyles.caption),
            )
          else
            for (final b in items)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  gradient: AppColors.cardGradient,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(children: [
                  AppIcon(AppIcons.database, size: 18,
                      color: AppColors.gold),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(b.isRestorePoint
                                ? arStr('قبل استعادة ${_fmt(b.date)}')
                                : _fmt(b.date),
                            style: AppTextStyles.body
                                .copyWith(fontWeight: FontWeight.bold)),
                        Text(
                          b.summary == null
                              ? 'ملف مش مقروء'
                              : '${pagesCount(b.summary!.pages)} — ${daysCount(b.summary!.days)}',
                          style: AppTextStyles.caption,
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: _busy || b.summary == null
                        ? null
                        : () => _confirmAndRestore(
                              source: b.isRestorePoint
                                  ? arStr('نسخة اتاخدت قبل استعادة ${_fmt(b.date)}')
                                  : arStr('نسخة ${_fmt(b.date)}'),
                              summary: b.summary!,
                              run: () => AutoBackups.restoreFile(b.path),
                            ),
                    child: Text('استعادة',
                        style: TextStyle(
                            color: b.summary == null
                                ? AppColors.textMuted
                                : AppColors.gold,
                            fontSize: 13)),
                  ),
                ]),
              ),
        ],
      ),
    );
  }
}

/// استعادة نسخة من نص JSON ملصوق — للنسخ القديمة اللي اتصدّرت كنص.
/// مكانها هنا جنب «استعادة من ملف»، عشان الإعدادات تفضل ١٠ صفوف.
  /// استعادة نسخة احتياطية من نص JSON ملصوق.
  Future<void> showPasteBackupDialog(BuildContext ctx, AppState state) async {
    final ctrl = TextEditingController();
    await showDialog(
      context: ctx,
      builder: (dctx) => AlertDialog(
        backgroundColor: AppColors.bg2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('استعادة نسخة'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('الصق محتوى ملف النسخة هنا. البيانات الحالية هتتغيّر.',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
          const SizedBox(height: 12),
          TextField(
            controller: ctrl,
            maxLines: 6,
            decoration: const InputDecoration(hintText: '{ "app": "khatma_pro", ... }'),
          ),
        ]),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dctx),
            child: const Text('إلغاء')),
          TextButton(
            onPressed: () async {
              final raw = ctrl.text.trim();
              if (raw.isEmpty) return;
              var password = '';
              if (BackupCrypto.isEncrypted(raw)) {
                final entered = await askBackupPassword(
                  dctx,
                  title: 'النسخة متشفّرة',
                  note: 'اكتب كلمة السر اللي حطّيتها وقت التصدير. '
                      'من غيرها مفيش طريقة لفتح الملف.',
                );
                if (entered == null || entered.isEmpty) return;
                password = entered;
              }
              try {
                final days =
                    await BackupService.restoreFromJson(raw, password: password);
                await state.init();
                if (dctx.mounted) Navigator.pop(dctx);
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                      content: Text(arStr('تم استرجاع $days يوم من النسخة'))));
                }
              } catch (e) {
                if (dctx.mounted) {
                  ScaffoldMessenger.of(dctx).showSnackBar(
                      SnackBar(content: Text('الملف مش صالح: $e')));
                }
              }
            },
            child: const Text('استعادة')),
        ],
      ),
    );
  }

