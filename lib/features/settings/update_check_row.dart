import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/ui/app_icons.dart';
import '../../shared/services/update_service.dart';
import '../../shared/widgets/common_widgets.dart';
import 'update_screen.dart';

/// سطر «فحص التحديث» في الإعدادات: بيقول بالكلام العادي إن التطبيق بيعمل
/// طلب واحد للسؤال «فيه نسخة أحدث؟»، وإنه مابيبعتش أي حاجة عن المستخدم،
/// وبمفتاح واحد يتقفل خالص — ولما يتقفل مفيش أي طلب شبكة، لا تلقائي ولا يدوي.
class UpdateCheckRow extends StatefulWidget {
  /// الفحص نفسه. بيتغيّر في الرندر والاختبار.
  final Future<UpdateCheckResult> Function() check;

  const UpdateCheckRow({super.key, this.check = UpdateService.checkNow});

  @override
  State<UpdateCheckRow> createState() => _UpdateCheckRowState();
}

class _UpdateCheckRowState extends State<UpdateCheckRow> {
  bool _busy = false;
  bool? _enabled;
  String? _message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final on = await UpdateService.isEnabled();
    if (!mounted) return;
    setState(() => _enabled = on);
  }

  Future<void> _toggle(bool value) async {
    setState(() {
      _enabled = value;
      _message = value ? null : UpdateService.resultMessage(
          const UpdateCheckResult(status: UpdateCheckStatus.disabled));
    });
    await UpdateService.setEnabled(value);
  }

  Future<void> _run() async {
    if (_busy || _enabled == false) return;
    setState(() {
      _busy = true;
      _message = 'بيتفحص…';
    });
    final r = await widget.check();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = UpdateService.resultMessage(r);
    });
    if (r.status == UpdateCheckStatus.updateAvailable &&
        r.info != null &&
        mounted) {
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => UpdateScreen(info: r.info!),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = _enabled ?? true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsRow(
          icon: AppIcons.refreshCw,
          label: 'فحص التحديث',
          desc: 'التطبيق بيعمل طلب واحد لموقع التطبيق الرسمي بيسأل: فيه نسخة '
              'أحدث؟ مابيبعتش أي حاجة عنك — لا اسم ولا موقع ولا استخدام. '
              'المواقيت والمصحف والأذكار والصوت شغالين أوفلاين بالكامل.',
          trailing: Switch(
            value: enabled,
            activeColor: AppColors.gold,
            onChanged: _toggle,
          ),
        ),
        if (enabled)
          SettingsRow(
            icon: AppIcons.download,
            label: 'تحقق الآن',
            desc: _message ?? 'بتقدر تفحص بنفسك في أي وقت',
            trailing: TextButton(
              onPressed: _busy ? null : _run,
              child: Text(_busy ? '…' : 'افحص',
                  style: TextStyle(color: AppColors.gold)),
            ),
          ),
      ],
    );
  }
}
