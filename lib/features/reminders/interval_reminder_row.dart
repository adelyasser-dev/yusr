import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_icons.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../shared/services/device_state.dart';
import '../../shared/widgets/common_widgets.dart';
import 'interval_reminder.dart';
import 'interval_reminder_service.dart';
import 'reminder_audio.dart';

/// صف تذكير متكرر: سويتش + المدة، وجنبه تنبيه صغير لو إذن تجاوز
/// «عدم الإزعاج» مش ممنوح — لأن من غيره التذكير بيسمع على ستريم المنبه
/// بس، و«عدم الإزعاج» ممكن يسكته.
class IntervalReminderRow extends StatefulWidget {
  /// مفتاح التخزين: [IntervalReminderStore.salawatKey] أو
  /// [IntervalReminderStore.dhikrKey].
  final String storageKey;
  final AppIcons icon;
  final String label;
  final String description;

  const IntervalReminderRow({
    super.key,
    required this.storageKey,
    required this.icon,
    required this.label,
    required this.description,
  });

  @override
  State<IntervalReminderRow> createState() => _IntervalReminderRowState();
}

class _IntervalReminderRowState extends State<IntervalReminderRow> {
  IntervalReminder _r = const IntervalReminder();
  bool _loaded = false;
  bool _alarmAllowed = true;
  ReminderAudioClip? _clip;

  /// المصنّع + هل النظام بيقيّد التطبيق في الخلفية.
  String _oem = '';
  bool _batteryRestricted = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await IntervalReminderStore.load(widget.storageKey);
    final allowed = await DeviceState.ensureAlarmChannels();
    final role = widget.storageKey == IntervalReminderStore.dhikrKey
        ? 'dhikr'
        : 'salawat';
    final list = await ReminderAudio.forRole(role);
    // سطر الحقوق بيظهر بس لو المصدر موثّق. الملفات اللي مصدرها لسه
    // بيتوثّق مابنكتبش عنها أي كلام.
    try {
      final snap = await DeviceState.snapshot();
      final m = (snap['manufacturer'] as String?) ?? '';
      _oem = m;
      _batteryRestricted = snap['batteryOptimized'] == true;
    } catch (_) {}
    final clip = list.isEmpty
        ? null
        : (list.where((c) => c.hasLicence).toList().isEmpty
            ? null
            : list.firstWhere((c) => c.hasLicence));
    if (!mounted) return;
    setState(() {
      _r = r;
      _alarmAllowed = allowed;
      _clip = clip;
      _loaded = true;
    });
  }

  /// كل تغيير بيمشي من هنا: يتخزن، وبعدين يتجدول من الأول.
  Future<void> _save(IntervalReminder next) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _r = next;
    });
    await IntervalReminderStore.save(widget.storageKey, next);
    if (!mounted) return;
    setState(() => _busy = false);
    // الجدولة بعد ما الواجهة ترجع شغّالة: ٢٤ موعد مش حاجة المستخدم يستناها،
    // وفشلها (إذن مرفوض مثلًا) مابيضيّعش الإعداد نفسه.
    unawaited(() async {
      await DeviceState.ensureAlarmChannels();
      await IntervalReminderService.apply(widget.storageKey, next);
    }());
  }

  String _intervalLabel(int minutes) {
    if (minutes % 60 == 0) {
      final h = minutes ~/ 60;
      if (h == 1) return 'كل ساعة';
      if (h == 2) return 'كل ساعتين';
      return 'كل ${arNum(h)} ساعات';
    }
    return 'كل ${arNum(minutes)} دقيقة';
  }

  Future<void> _pickInterval() async {
    final ctrl = TextEditingController(text: arNum(_r.minutes));
    final picked = await showDialog<int>(
      context: context,
      builder: (dctx) => AlertDialog(
        backgroundColor: AppColors.bg2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('كل قد إيه؟'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final m in IntervalReminder.presets)
              ActionChip(
                label: Text(_intervalLabel(m),
                    style: const TextStyle(fontSize: 12)),
                backgroundColor:
                    m == _r.minutes ? AppColors.gold.withOpacity(0.18) : null,
                onPressed: () => Navigator.pop(dctx, m),
              ),
          ]),
          const SizedBox(height: 16),
          TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.right,
            decoration: const InputDecoration(labelText: 'بالدقايق'),
          ),
          const SizedBox(height: 6),
          Text(
            'من ${arNum(IntervalReminder.minMinutes)} دقيقة لـ${arNum(IntervalReminder.maxMinutes ~/ 60)} ساعة',
            style: AppTextStyles.caption.copyWith(fontSize: 11),
          ),
        ]),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dctx),
            child: Text('إلغاء',
                style: TextStyle(color: AppColors.textMuted)),
          ),
          TextButton(
            onPressed: () {
              final v = arToInt(ctrl.text);
              if (v == null) return;
              Navigator.pop(dctx, v.clamp(
                  IntervalReminder.minMinutes, IntervalReminder.maxMinutes));
            },
            child: Text('حفظ', style: TextStyle(color: AppColors.gold)),
          ),
        ],
      ),
    );
    if (picked != null) await _save(_r.copyWith(minutes: picked));
  }

  @override
  Widget build(BuildContext context) {
    return SettingsRow(
      key: Key('interval-reminder-${widget.storageKey}'),
      icon: widget.icon,
      label: widget.label,
      desc: _r.enabled
          ? 'شغّال — ${_intervalLabel(_r.minutes)}'
          : widget.description,
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Switch(
          value: _r.enabled,
          activeColor: AppColors.gold,
          onChanged: _loaded && !_busy
              ? (v) => _save(_r.copyWith(enabled: v))
              : null,
        ),
        IconButton(
          tooltip: 'المدة',
          onPressed: _loaded && !_busy ? _pickInterval : null,
          icon: Icon(Icons.schedule, size: 20, color: AppColors.gold),
        ),
      ]),
      footer: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (_loaded && _batteryRestricted && _oemLine(_oem) != null)
          _oemWarning(_oemLine(_oem)!),
        if (_clip != null) _creditLine(_clip!),
        if (_loaded && _r.enabled && !_alarmAllowed) _permissionLine(),
      ]),
    );
  }

  /// نفس صياغة سطر الحقوق اللي في شاشة صوت الأذكار: بصوت محمد جمعة —
  /// OpenDua، ونص الرخصة برابطها، ومن غير أي إيحاء باعتماد.
  Widget _creditLine(ReminderAudioClip c) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(c.attribution,
              style: AppTextStyles.caption.copyWith(fontSize: 10)),
          Text(
            '${c.licence} · الملفات منشورة برخصة ${c.licence}، والاستخدام '
            'داخل التطبيق أوفلاين مسموح بشرط ذكر المصدر. التطبيق مستقل ومش '
            'معتمد من OpenDua.',
            style: AppTextStyles.caption
                .copyWith(fontSize: 10, color: AppColors.textMuted),
          ),
          GestureDetector(
            onTap: () => launchUrl(Uri.parse(c.licenceUrl),
                mode: LaunchMode.externalApplication),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.open_in_new, size: 12, color: AppColors.gold),
              const SizedBox(width: 4),
              Text('نص الرخصة (${c.licence})',
                  style: AppTextStyles.caption.copyWith(
                      fontSize: 10,
                      color: AppColors.gold,
                      decoration: TextDecoration.underline)),
            ]),
          ),
        ]),
      );

  /// ريلمي/أوبو/شاومي/فيفو/سامسونج/هواوي بيمنعوا التنبيه وهو مقفول إلا لو
  /// التطبيق مستثنى من توفير البطارية، وبعضهم عنده «تشغيل تلقائي» كمان.
  /// السطر ده بيقول للمستخدم بالعربي بدل ما التنبيه يختفي في السكات.
  String? _oemLine(String m) {
    if (m.contains('realme') || m.contains('oppo')) {
      return 'ريلمي/أوبو بيمنعوا التنبيه والتطبيق مقفول — اسمح للتطبيق '
          'يشتغل في الخلفية ومن «التشغيل التلقائي»';
    }
    if (m.contains('xiaomi') || m.contains('redmi') || m.contains('poco')) {
      return 'شاومي بتمنع التنبيه والتطبيق مقفول — فعّل «التشغيل التلقائي» '
          'واسمح بالعمل في الخلفية';
    }
    if (m.contains('vivo') || m.contains('iqoo')) {
      return 'فيفو بتمنع التنبيه والتطبيق مقفول — اسمح بالعمل في الخلفية';
    }
    if (m.contains('huawei') || m.contains('honor')) {
      return 'هواوي/أونر بيمنعوا التنبيه والتطبيق مقفول — اسمح بالعمل في '
          'الخلفية';
    }
    if (m.contains('samsung')) {
      return 'سامسونج بتأخر التنبيه والتطبيق مقفول — استثني يَسِر من '
          'توفير البطارية';
    }
    return null;
  }

  Widget _oemWarning(String text) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(children: [
          AppIcon(AppIcons.alertTriangle, size: 13, color: AppColors.warning),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text,
                style: AppTextStyles.caption
                    .copyWith(fontSize: 10, color: AppColors.textMuted)),
          ),
          TextButton(
            onPressed: DeviceState.openBatterySettings,
            child: Text('اسمح',
                style: TextStyle(color: AppColors.gold, fontSize: 11)),
          ),
        ]),
      );

  Widget _permissionLine() => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(children: [
          AppIcon(AppIcons.alertTriangle, size: 13, color: AppColors.warning),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'عشان يسمع والتليفون صامت لازم تسمح بتجاوز «عدم الإزعاج»',
              style: AppTextStyles.caption
                  .copyWith(fontSize: 10, color: AppColors.textMuted),
            ),
          ),
          TextButton(
            onPressed: DeviceState.openAlarmPolicySettings,
            child: Text('اسمح',
                style: TextStyle(color: AppColors.gold, fontSize: 11)),
          ),
        ]),
      );

}

