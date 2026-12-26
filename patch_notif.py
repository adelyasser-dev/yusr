import re

root = '/tmp/kp'

# ── 1) service: the quran cut is the non-prayer sound ───────────────────────
p = root + '/lib/shared/services/notification_service.dart'
s = open(p).read()

s = s.replace("""  static String _notifKey = 'system';""",
              """  static String _notifKey = 'quran';""")

s = s.replace("""  /// صوت التنبيهات اللي مش أذان: نغمة النظام لحد ما يتختار تسجيل.
  static String? get _notifSoundRaw => null;""",
"""  /// صوت التنبيهات اللي مش أذان: مقتطع من تلاوة، من نفس مصدر الأذان.
  static const String notifRawName = 'notif_quran';
  static String? get _notifSoundRaw =>
      _notifKey == 'quran' ? notifRawName : null;""")

s = s.replace("""    if (_notifKey != 'system') _notifKey = 'system';""",
              """    if (_notifKey != 'quran' && _notifKey != 'system') _notifKey = 'quran';""")

s = s.replace("""        'صوت باقي التنبيهات',
        'نغمة النظام',""",
"""        'صوت باقي التنبيهات',
        'تلاوة — من $adhanSourceName',""")

open(p, 'w').write(s)
print('service: notifRawName' in open(p).read(), s.count('notifRawName'))

# ── 2) settings: the row comes back, with a listen button ───────────────────
p = root + '/lib/features/settings/settings_screen.dart'
s = open(p).read()
anchor = """            trailing: TextButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                backgroundColor: AppColors.card,
                shape: const RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(22))),
                builder: (_) => _AdhanSheet(state: state),
              ),
              child: Text('تغيير', style: TextStyle(color: AppColors.gold)))),
"""
assert anchor in s
s = s.replace(anchor, anchor + """          SettingsRow(
            icon: AppIcons.bookOpen,
            label: 'صوت باقي التنبيهات',
            desc: 'تلاوة — من ${NotificationService.adhanSourceName}',
            trailing: TextButton(
              onPressed: () async {
                final ok = await NotificationService.previewNotifSound();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(ok
                        ? 'هيوصلك إشعار دلوقتي بصوت التلاوة'
                        : 'مش قادر يشغّل الصوت — الإشعارات مقفولة للتطبيق')));
              },
              child: Text('اسمع', style: TextStyle(color: AppColors.gold)))),
""", 1)
open(p, 'w').write(s)
print('settings row back:', s.count('صوت باقي التنبيهات'))

# ── 3) credits: one more line, same source ─────────────────────────────────
p = root + '/lib/features/settings/credits_screen.dart'
s = open(p).read()
s = s.replace("""                Text(
                  'تسجيلات الأذان الخمسة في التطبيق من ${NotificationService.adhanSourceName}.',
                  style: AppTextStyles.bodyMuted.copyWith(height: 1.6),
                ),""",
"""                Text(
                  'تسجيلات الأذان الخمسة في التطبيق من ${NotificationService.adhanSourceName}.',
                  style: AppTextStyles.bodyMuted.copyWith(height: 1.6),
                ),
                const SizedBox(height: 10),
                Text(
                  'صوت التنبيهات غير الصلاة مقتطع من تلاوة، من '
                  '${NotificationService.adhanSourceName} أيضًا.',
                  style: AppTextStyles.bodyMuted.copyWith(height: 1.6),
                ),""")
open(p, 'w').write(s)
print('credits updated:', 'صوت التنبيهات غير الصلاة' in s)

# ── 4) test: the notification cut exists ───────────────────────────────────
p = root + '/test/adhan_sound_test.dart'
s = open(p).read()
s = s.replace("""    final expected = <String>[
      for (final o in NotificationService.adhanOptions) '${o.rawName}.ogg',
    ];""",
"""    final expected = <String>[
      for (final o in NotificationService.adhanOptions) '${o.rawName}.ogg',
      '${NotificationService.notifRawName}.ogg',
    ];""")
open(p, 'w').write(s)
print('test updated')
