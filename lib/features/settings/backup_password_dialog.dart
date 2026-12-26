import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// كلمة سر اختيارية للنسخة الاحتياطية.
///
/// بترجّع:
/// - `null` لو المستخدم لغى،
/// - نص فاضي لو حب يصدّر من غير تشفير،
/// - النص اللي كتبه لو حب يشفّر.
Future<String?> askBackupPassword(
  BuildContext context, {
  required String title,
  required String note,
}) async {
  final ctrl = TextEditingController();
  var obscure = true;
  final res = await showDialog<String>(
    context: context,
    builder: (dctx) => StatefulBuilder(
      builder: (dctx, setLocal) => AlertDialog(
        backgroundColor: AppColors.bg2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title, style: AppTextStyles.headline3),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(note,
              style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
          const SizedBox(height: 12),
          TextField(
            controller: ctrl,
            obscureText: obscure,
            autofocus: true,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              hintText: 'كلمة السر (اختياري)',
              suffixIcon: IconButton(
                icon: Icon(obscure ? Icons.visibility_off : Icons.visibility,
                    size: 18, color: AppColors.textMuted),
                onPressed: () => setLocal(() => obscure = !obscure),
              ),
            ),
          ),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dctx),
              child: const Text('إلغاء')),
          TextButton(
              onPressed: () => Navigator.pop(dctx, ctrl.text),
              child: const Text('تم')),
        ],
      ),
    ),
  );
  ctrl.dispose();
  return res;
}

/// بيسأل عن كلمة سر نسخة مشفّرة، ويفضل يسأل لحد ما المستخدم يلغي
/// أو الكلمة تفتح الملف. بيرجّع النص المفكوك، أو null لو لغى.
Future<String?> unlockEncryptedBackup(
  BuildContext context, {
  required String raw,
  required String Function(String raw, String password) decrypt,
  required bool Function(String raw) isEncrypted,
}) async {
  var password = '';
  while (true) {
    final entered = await askBackupPassword(
      context,
      title: 'النسخة متشفّرة',
      note: 'اكتب كلمة السر اللي حطّيتها وقت التصدير. من غيرها مفيش طريقة لفتح الملف.',
    );
    if (entered == null) return null;
    password = entered;
    try {
      return decrypt(raw, password);
    } catch (e) {
      if (!context.mounted) return null;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')));
      if (!isEncrypted(raw)) rethrow;
    }
  }
}
