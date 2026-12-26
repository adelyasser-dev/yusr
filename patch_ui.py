import io, os, shutil

root = '/tmp/kp'

# ── 1) AppState: sound getters + setters ─────────────────────────────────────
p = root + '/lib/features/reading/app_state.dart'
s = open(p).read()
anchor = """  /// نص الورد اللي بيروح جوه تنبيه الصلاة."""
assert anchor in s
s = s.replace(anchor, """  /// صوت الأذان المختار، وصوت باقي التنبيهات — بيتقرا من الخدمة عشان
  /// يفضل مصدر واحد للحقيقة.
  String get adhanSoundKey => NotificationService.adhanKey;
  String get notifSoundKey => NotificationService.notifKey;

  /// تغيير صوت الأذان. القناة القديمة بتتمسح، وتنبيهات الصلاة بتتعاد جدولتها
  /// على القناة الجديدة — وإلا هتفضل معلّقة على صوت مش موجود.
  Future<void> setAdhanSound(String key) async {
    await NotificationService.setAdhanSound(key);
    notifyListeners();
    if (prayerEnabled) {
      await PrayerService.reschedule(wirdText: prayerWirdText);
    }
  }

  /// تغيير صوت التنبيهات اللي مش أذان، وإعادة جدولة التذكيرات عليه.
  Future<void> setNotifSound(String key) async {
    await NotificationService.setNotifSound(key);
    notifyListeners();
    if (_settings.notificationsEnabled) {
      await _syncNotifications(
          hour: _settings.notifHour, minute: _settings.notifMinute);
    }
  }

  /// نص الورد اللي بيروح جوه تنبيه الصلاة.""", 1)
open(p, 'w').write(s)
print('app_state ok')

# ── 2) Settings: the sounds group ────────────────────────────────────────────
p = root + '/lib/features/settings/settings_screen.dart'
s = open(p).read()
anchor = """          SettingsRow(
            icon: AppIcons.bookMarked, label: 'حقوق الأصوات',
            desc: 'مصادر ورخص الأصوات المضمّنة في التطبيق',
            trailing: TextButton(
              onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const CreditsScreen())),
              child: Text('عرض', style: TextStyle(color: AppColors.gold)))),
        ]),
"""
assert anchor in s
s = s.replace(anchor, anchor + """
        // ── الأصوات ────────────────────────────────────────────────
        SettingsGroup(title: 'الأصوات', children: [
          SettingsRow(
            icon: AppIcons.bell,
            label: 'صوت الأذان',
            desc: state.adhanSoundKey == null
                ? null
                : NotificationService.currentAdhan.label,
            trailing: TextButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                backgroundColor: AppColors.card,
                shape: const RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(22))),
                builder: (_) => _AdhanSheet(state: state),
              ),
              child: Text('تغيير', style: TextStyle(color: AppColors.gold)))),
          SettingsRow(
            icon: AppIcons.play,
            label: 'صوت باقي التنبيهات',
            desc: state.notifSoundKey == 'chime' ? 'نغمة التطبيق' : 'نغمة النظام',
            trailing: TextButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                backgroundColor: AppColors.card,
                shape: const RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(22))),
                builder: (_) => _NotifSoundSheet(state: state),
              ),
              child: Text('تغيير', style: TextStyle(color: AppColors.gold)))),
        ]),
""", 1)

# the two sheets, appended before the reminder group class
marker = "/// مجموعة الإشعارات: مفتاح، ووقت."
assert marker in s
sheets = '''/// اختيار صوت الأذان: كل تسجيل بسطر، «اسمع» بيبعت إشعار حقيقي بصوته،
/// والضغط على السطر نفسه بيختاره.
///
/// المعاينة إشعار حقيقي مش تشغيل من مسار تاني: اللي بيسمعه دلوقتي هو بالظبط
/// اللي هيسمعه في وقته، وده بيثبت القناة والصوت مع بعض.
class _AdhanSheet extends StatelessWidget {
  final AppState state;
  const _AdhanSheet({required this.state});

  @override
  Widget build(BuildContext context) {
    final current = state.adhanSoundKey;
    return SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text('صوت الأذان',
                style: AppTextStyles.caption.copyWith(color: AppColors.gold)),
          ),
        ),
        for (final o in NotificationService.adhanOptions)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () async {
              await state.setAdhanSound(o.key);
              if (!context.mounted) return;
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('صوت الأذان بقى ${o.label}')));
            },
            child: SettingsRow(
              icon: o.key == current ? AppIcons.check : AppIcons.bell,
              label: o.label,
              desc: o.key == current ? 'المختار دلوقتي' : null,
              trailing: TextButton(
                onPressed: () async {
                  final ok = await NotificationService.previewAdhan(o);
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(ok
                          ? 'هيوصلك إشعار دلوقتي بصوت ${o.label}'
                          : 'مش قادر يشغّل الصوت — الإشعارات مقفولة للتطبيق')));
                },
                child: Text('اسمع', style: TextStyle(color: AppColors.gold)),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
          child: Text(
              'الصوت ده لتنبيه الصلاة بس. باقي التنبيهات ليها صوتها المنفصل تحت.',
              style: AppTextStyles.caption.copyWith(height: 1.6)),
        ),
      ]),
    );
  }
}

/// اختيار صوت التنبيهات اللي مش أذان: نغمة التطبيق، أو نغمة النظام.
class _NotifSoundSheet extends StatelessWidget {
  final AppState state;
  const _NotifSoundSheet({required this.state});

  @override
  Widget build(BuildContext context) {
    const options = [('chime', 'نغمة التطبيق'), ('system', 'نغمة النظام')];
    final current = state.notifSoundKey;
    return SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text('صوت باقي التنبيهات',
                style: AppTextStyles.caption.copyWith(color: AppColors.gold)),
          ),
        ),
        for (final o in options)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () async {
              await state.setNotifSound(o.$1);
              if (!context.mounted) return;
              Navigator.pop(context);
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text('بقى ${o.$2}')));
            },
            child: SettingsRow(
              icon: o.$1 == current ? AppIcons.check : AppIcons.play,
              label: o.$2,
              desc: o.$1 == current ? 'المختار دلوقتي' : null,
              trailing: TextButton(
                onPressed: () async {
                  await NotificationService.setNotifSound(o.$1);
                  final ok = await NotificationService.previewNotifSound();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(ok
                          ? 'هيوصلك إشعار دلوقتي بالصوت ده'
                          : 'مش قادر يشغّل الصوت — الإشعارات مقفولة للتطبيق')));
                },
                child: Text('اسمع', style: TextStyle(color: AppColors.gold)),
              ),
            ),
          ),
        const SizedBox(height: 18),
      ]),
    );
  }
}

'''
s = s.replace(marker, sheets + marker, 1)
open(p, 'w').write(s)
print('settings ok')

# ── 3) version ───────────────────────────────────────────────────────────────
p = root + '/pubspec.yaml'
s = open(p).read().replace('version: 1.7.4+24', 'version: 1.7.5+26', 1)
open(p, 'w').write(s)
p = root + '/lib/core/constants/app_constants.dart'
s = open(p).read().replace("appVersion = '1.7.4'", "appVersion = '1.7.5'", 1)
open(p, 'w').write(s)
print('version ok')

# ── 4) audio assets ──────────────────────────────────────────────────────────
raw = root + '/android/app/src/main/res/raw'
for f in ['adhan_short.ogg']:
    fp = os.path.join(raw, f)
    if os.path.exists(fp):
        os.remove(fp)
for src, dst in [
    ('/tmp/adhan/full_beautiful.ogg', 'adhan_beautiful.ogg'),
    ('/tmp/adhan/full_aishatu.ogg', 'adhan_aishatu.ogg'),
    ('/tmp/adhan/full_tunisia.ogg', 'adhan_tunisia.ogg'),
    ('/tmp/adhan/chime.ogg', 'notif_chime.ogg'),
]:
    shutil.copy(src, os.path.join(raw, dst))
print('raw now:', sorted(os.listdir(raw)))
