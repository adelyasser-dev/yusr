import os, re, shutil

root = '/tmp/kp'
raw = root + '/android/app/src/main/res/raw'

# ── assets: his five only ────────────────────────────────────────────────────
for f in ['adhan_aishatu.ogg', 'adhan_tunisia.ogg', 'adhan_beautiful.ogg', 'notif_chime.ogg']:
    p = os.path.join(raw, f)
    if os.path.exists(p):
        os.remove(p)
print('raw:', sorted(os.listdir(raw)))

# ── notification_service: five options, no chime, prune old channels ─────────
p = root + '/lib/shared/services/notification_service.dart'
s = open(p).read()

s = s.replace("""  /// نغمة التنبيهات اللي مش أذان: مولّدة جوّه التطبيق، مفيش طرف تالت.
  static const String chimeRawName = 'notif_chime';

  /// التسجيلات المتاحة لصوت الأذان. كل واحد له قناة إشعار لوحده، لأن أندرويد
  /// بيثبّت صوت القناة أول مرة تتعمل، ومابيقبلش تغييره بعد كده.
  static const List<AdhanOption> adhanOptions = [
    AdhanOption(key: 'beautiful', label: 'Adam-synagda', rawName: 'adhan_beautiful'),
    AdhanOption(key: 'aishatu',   label: 'Aishatu98',    rawName: 'adhan_aishatu'),
    AdhanOption(key: 'tunisia',   label: 'B9.',          rawName: 'adhan_tunisia'),
  ];

  static String _adhanKey = 'beautiful';""",
"""  /// مصدر التسجيلات الصوتية. بيتكتب في شاشة الحقوق زي ما هو، من غير أي
  /// كلام عن رخصة أو تحقق.
  static const String adhanSourceName = 'IslamWeb';
  static const String adhanSourceUrl = 'https://www.islamweb.net';

  /// التسجيلات المتاحة لصوت الأذان. كل واحد له قناة إشعار لوحده، لأن أندرويد
  /// بيثبّت صوت القناة أول مرة تتعمل، ومابيقبلش تغييره بعد كده.
  static const List<AdhanOption> adhanOptions = [
    AdhanOption(key: 'islamweb_1', label: 'تسجيل ١', rawName: 'adhan_islamweb_1'),
    AdhanOption(key: 'islamweb_2', label: 'تسجيل ٢', rawName: 'adhan_islamweb_2'),
    AdhanOption(key: 'islamweb_3', label: 'تسجيل ٣', rawName: 'adhan_islamweb_3'),
    AdhanOption(key: 'islamweb_4', label: 'تسجيل ٤', rawName: 'adhan_islamweb_4'),
    AdhanOption(key: 'islamweb_5', label: 'تسجيل ٥', rawName: 'adhan_islamweb_5'),
  ];

  static String _adhanKey = 'islamweb_1';""")

s = s.replace("""  /// صوت الأذان المختار، أو null لو الجهاز هيستخدم صوته الافتراضي.
  static String? get _notifSoundRaw => _notifKey == 'chime' ? chimeRawName : null;""",
"""  /// صوت التنبيهات اللي مش أذان: نغمة النظام لحد ما يتختار تسجيل.
  static String? get _notifSoundRaw => null;""")

s = s.replace("""    if (_notifKey != 'chime' && _notifKey != 'system') _notifKey = 'chime';""",
"""    if (_notifKey != 'system') _notifKey = 'system';""")

s = s.replace("""  static String _notifKey = 'chime';""",
"""  static String _notifKey = 'system';""")

# prune old prayer channels whenever we schedule
s = s.replace("""  static Future<void> schedulePrayer({
    required List<({String title, String body, DateTime at})> items,
  }) async {
    await init();
    if (_disabled) return;
    await cancelPrayerNotifications();""",
"""  static Future<void> schedulePrayer({
    required List<({String title, String body, DateTime at})> items,
  }) async {
    await init();
    if (_disabled) return;
    await cancelPrayerNotifications();
    // قناة واحدة بس للصلاة: اللي اتغيرت بتتمسح، وأي قناة قديمة من نسخة سابقة
    // بتتمسح كمان، عشان إعدادات التليفون ماتبقاش مليانة قنوات ميتة.
    await _pruneAdhanChannels(keep: currentAdhan);""")

s = s.replace("""  static Future<void> setAdhanSound(String key) async {""",
"""  /// بيمسح قنوات الأذان غير المختارة، وأي قناة من النسخ القديمة.
  static Future<void> _pruneAdhanChannels({required AdhanOption keep}) async {
    if (_disabled) return;
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    for (final o in adhanOptions) {
      if (o.key == keep.key) continue;
      try {
        await android?.deleteNotificationChannel(o.channelId);
      } catch (_) {}
    }
    for (final legacy in const [
      'prayer_times',
      'prayer_adhan_beautiful',
      'prayer_adhan_aishatu',
      'prayer_adhan_tunisia',
    ]) {
      try {
        await android?.deleteNotificationChannel(legacy);
      } catch (_) {}
    }
  }

  static Future<void> setAdhanSound(String key) async {""")

# preview of a non-prayer sound no longer references a bundled chime
s = s.replace("""        'صوت باقي التنبيهات',
        _notifKey == 'chime' ? 'نغمة التطبيق' : 'نغمة النظام',""",
"""        'صوت باقي التنبيهات',
        'نغمة النظام',""")

open(p, 'w').write(s)
print('service ok, chime refs:', s.count('chimeRawName'))

# ── credits: the source and nothing more ────────────────────────────────────
open(root + '/lib/features/settings/credits_screen.dart', 'w').write('''import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/services/notification_service.dart';

/// مصدر الأصوات اللي جوه التطبيق.
///
/// سطر مصدر وبس: مين اللي جاب التسجيلات، ومنين. مفيش كلام عن رخصة، ومفيش
/// ادعاء إن حد راجعها.
class CreditsScreen extends StatelessWidget {
  const CreditsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        title: const Text('الأذان في تنبيه الصلاة'),
        iconTheme: IconThemeData(color: AppColors.textPrimary),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.divider),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _line('المصدر', NotificationService.adhanSourceName),
                _line('الموقع', NotificationService.adhanSourceUrl),
                const SizedBox(height: 6),
                Text(
                  'تسجيلات الأذان الخمسة في التطبيق من ${NotificationService.adhanSourceName}.',
                  style: AppTextStyles.bodyMuted.copyWith(height: 1.6),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _line(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 72,
              child: Text(label,
                  style: AppTextStyles.caption.copyWith(color: AppColors.gold)),
            ),
            Expanded(
              child: Text(value,
                  style: AppTextStyles.bodyMuted.copyWith(height: 1.5)),
            ),
          ],
        ),
      );
}
''')
print('credits ok')

# ── settings sheet: say where they come from ────────────────────────────────
p = root + '/lib/features/settings/settings_screen.dart'
s = open(p).read()
s = s.replace("""              desc: o.key == current ? 'المختار دلوقتي' : null,
              trailing: TextButton(
                onPressed: () async {
                  final ok = await NotificationService.previewAdhan(o);""",
"""              desc: o.key == current
                  ? 'المختار دلوقتي — من ${NotificationService.adhanSourceName}'
                  : 'من ${NotificationService.adhanSourceName}',
              trailing: TextButton(
                onPressed: () async {
                  final ok = await NotificationService.previewAdhan(o);""")
s = s.replace("""              'الصوت ده لتنبيه الصلاة بس. باقي التنبيهات ليها صوتها المنفصل تحت.',""",
"""              'الصوت ده لتنبيه الصلاة بس. باقي التنبيهات ليها صوتها المنفصل تحت.',""")
s = s.replace("""            desc: state.notifSoundKey == 'chime' ? 'نغمة التطبيق' : 'نغمة النظام',""",
"""            desc: 'نغمة النظام',""")
open(p, 'w').write(s)
print('settings ok')
