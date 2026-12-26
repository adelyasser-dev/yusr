import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_icons.dart';
import '../reading/app_state.dart';

/// نيّة الختمة: نص حر اختياري بيتحفظ مع الختمة المفتوحة، وبيظهر على كارت
/// الختمة وبطاقة المشاركة وشاشة الإتمام. فيه اختيارات جاهزة منها إهداء
/// التطبيق نفسه، وبس.
Future<void> showIntentionDialog(BuildContext context, AppState state) {
  return showDialog<void>(
    context: context,
    builder: (_) => _IntentionDialog(state: state),
  );
}

class _IntentionDialog extends StatefulWidget {
  final AppState state;
  const _IntentionDialog({required this.state});

  @override
  State<_IntentionDialog> createState() => _IntentionDialogState();
}

class _IntentionDialogState extends State<_IntentionDialog> {
  late final TextEditingController _ctrl =
      TextEditingController(text: widget.state.khatmaIntention ?? '');

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await widget.state.setKhatmaIntention(_ctrl.text);
    if (!mounted) return;
    Navigator.pop(context);
  }

  Future<void> _clear() async {
    await widget.state.setKhatmaIntention(null);
    if (!mounted) return;
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.bg2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(children: [
        AppIcon(AppIcons.sparkles, size: 18, stroke: 1.8, color: AppColors.gold),
        const SizedBox(width: 8),
        const Text('نيّة الختمة'),
      ]),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('اكتب النيّة اللي بتختم لأجلها، أو اختار واحدة جاهزة.',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final preset in AppConstants.intentionPresets)
                GestureDetector(
                  onTap: () => setState(() => _ctrl.text = preset),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.border),
                      color: _ctrl.text.trim() == preset
                          ? AppColors.gold.withOpacity(0.16)
                          : Colors.transparent,
                    ),
                    child: Text(preset,
                        style: TextStyle(
                          fontFamily: AppTheme.uiFont,
                          fontSize: 12,
                          color: _ctrl.text.trim() == preset
                              ? AppColors.goldLight
                              : AppColors.textMuted,
                        )),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _ctrl,
            maxLines: 2,
            maxLength: 60,
            textAlign: TextAlign.right,
            style: TextStyle(fontFamily: AppTheme.uiFont,
                fontSize: 14, color: AppColors.textPrimary),
            decoration: InputDecoration(
              hintText: 'مثال: صدقة جارية لوالدي رحمه الله',
              hintStyle: TextStyle(fontSize: 12, color: AppColors.textMuted),
              counterStyle:
                  TextStyle(fontSize: 10, color: AppColors.textMuted),
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppColors.border),
              ),
            ),
          ),
        ]),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء')),
        if ((widget.state.khatmaIntention ?? '').isNotEmpty)
          TextButton(
            onPressed: _clear,
            child: Text('مسح',
                style: TextStyle(color: AppColors.danger))),
        TextButton(
          onPressed: _save,
          child: Text('حفظ', style: TextStyle(color: AppColors.gold))),
      ],
    );
  }
}
