import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../features/reading/app_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../../core/ui/app_icons.dart';
import '../../core/constants/app_constants.dart';
import '../../shared/services/backup_service.dart';
import 'backup_password_dialog.dart';
import '../../shared/services/notification_service.dart';
import '../../shared/services/device_state.dart';
import '../../shared/services/ongoing_summary.dart';
import '../../shared/widgets/common_widgets.dart';
import 'backups_screen.dart';
import 'credits_screen.dart';
import 'open_source_screen.dart';
import '../permissions/first_run_permissions.dart';
import 'adhan_voice_screen.dart';
import '../prayer/qada_screen.dart';
import '../prayer/prayer_alert_line.dart';
import '../prayer/prayer_clock.dart';
import '../prayer/prayer_settings_screen.dart';
import '../qibla/qibla_screen.dart';
import '../prayer/prayer_today_row.dart';
import '../prayer/prayer_alarm_screen.dart';
import '../../shared/services/prayer_alarm.dart';
import 'update_check_row.dart';
import '../reminders/interval_reminder.dart';
import '../reminders/interval_reminder_row.dart';
import 'plan_screen.dart';
import '../adhkar/adhkar_audio_sheet.dart';
import '../reading/digital/mushaf_screen.dart';
import '../../core/utils/arabic_numbers.dart';
import '../../core/utils/hijri.dart';
import '../prayer/adhan_gap.dart';

class SettingsScreen extends StatelessWidget {
  /// لما يبقى true الشاشة بتفتح على «الصلاة والتنبيهات» على طول — ده اللي
  /// دوسة «الأذان» و«التنبيهات» في شريط الصلاة بتستعمله، بدل ما تعمل نسخة
  /// تانية من نفس الصفوف.
  final bool startAtPrayer;

  const SettingsScreen({super.key, this.startAtPrayer = false});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    if (startAtPrayer) return _prayerScreen(context, state);
    final s     = state.settings;
    final rs    = state.planStatus;

    // السطر بيعرض التاريخ نفسه، والحالة كلمة قصيرة جنبه. مفيش «بعد 0 يوم»
    // ولا أي رقم نسبي ممكن يطلع صفر أو يتلخبط مع المنطقة الزمنية.
    String firstDayDesc = 'لم يُحدَّد بعد';
    if (s.effectivePlanStart != null) {
      final d = s.effectivePlanStart!;
      final date =
          '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';
      if (rs.isDuring) {
        firstDayDesc = arStr('$date') + ' · اليوم ${arNum(rs.currentDay)} من ${arNum(rs.totalDays)}';
      } else if (rs.isBefore) {
        firstDayDesc = arStr('$date · لسه ما بدأتش');
      } else if (rs.isAfter) {
        firstDayDesc = arStr('$date · انتهت الخطة');
      } else {
        firstDayDesc = date;
      }
    }

    final notifTime =
        '${s.notifHour.toString().padLeft(2,'0')}:${s.notifMinute.toString().padLeft(2,'0')}';

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        title: Text('الإعدادات', style: AppTextStyles.headline3),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Center(
              child: Text('٥ مجموعات · ١٠ صفوف', style: AppTextStyles.caption),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(0, 16, 0, 80),
      child: Column(children: [

        // ── الصلاة والتنبيهات ───────────────────────────────────────────────
        SettingsGroup(title: 'الصلاة والتنبيهات', children: [
          SettingsRow(
            icon: AppIcons.bell,
            label: 'تنبيه وقت الصلاة',
            desc: state.prayerEnabled
                ? 'شغّال — كل صلاة معاها ورد اليوم، والأصوات وشاشة القفل من هنا.'
                : 'كل صلاة معاها ورد اليوم. الأصوات وشاشة القفل من هنا.',
            trailing: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
              Switch(
                value: state.prayerEnabled,
                activeColor: AppColors.gold,
                onChanged: (v) async {
                  final r = await state.setPrayerEnabled(v);
                  if (!r.ok && context.mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(r.message)));
                  }
                }),
              IconButton(
                key: const Key('settings-prayer-details'),
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => _prayerScreen(context, state))),
                icon: Icon(Icons.chevron_left, color: AppColors.gold, size: 20)),
            ])),
          SettingsRow(
            icon: AppIcons.rotateCcw,
            label: 'قضاء الفوائت',
            desc: 'فاضل كام في كل صلاة، وتاريخ آخر قضاء',
            trailing: TextButton(
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const QadaScreen())),
              child: Text('افتح', style: TextStyle(color: AppColors.gold)))),
          SettingsRow(
            icon: AppIcons.moon,
            label: 'طريقة الحساب والتوقيت',
            desc: 'أوقات، تعديل الدقايق، ١٢/٢٤ ساعة',
            trailing: TextButton(
              onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const PrayerSettingsScreen())),
              child: Text('تعديل', style: TextStyle(color: AppColors.gold)))),
          SettingsRow(
            icon: AppIcons.smartphone,
            label: 'الأذونات',
            desc: 'الموقع، الإشعارات، البطارية',
            trailing: TextButton(
              onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (ctx) => FirstRunPermissions(
                          onDone: () => Navigator.pop(ctx)))),
              child: Text('مراجعة', style: TextStyle(color: AppColors.gold)))),
        ]),

        // ── الخطة والهدف ───────────────────────────────────────────────────
        SettingsGroup(title: 'الخطة والهدف', children: [
          SettingsRow(
            key: const Key('settings-plan-row'),
            icon: AppIcons.target,
            label: 'الخطة والهدف',
            desc: firstDayDesc + ' · ' + daysCount(state.planDays),
            trailing: TextButton(
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => _planScreen(context, state))),
              child: Text('افتح', style: TextStyle(color: AppColors.gold)))),
        ]),

        // ── بياناتي ────────────────────────────────────────────────────────
        SettingsGroup(title: 'بياناتي', children: [
          SettingsRow(
            icon: AppIcons.database,
            label: 'النسخ الاحتياطي',
            desc: 'آخر ٧ أيام على الجهاز، واستعادة من نسخة',
            trailing: TextButton(
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const BackupsScreen())),
              child: Text('عرض', style: TextStyle(color: AppColors.gold)))),
          SettingsRow(
            icon: AppIcons.upload,
            label: 'تصدير نسخة',
            desc: 'ملف واحد فيه كل بياناتك',
            trailing: TextButton(
              onPressed: () => _exportBackup(context),
              child: Text('تصدير', style: TextStyle(color: AppColors.gold)))),
        ]),

        // ── المظهر ─────────────────────────────────────────────────────────
        SettingsGroup(title: 'المظهر', children: [
          SettingsRow(
                      icon: AppIcons.sun, label: 'وضع الألوان',
                      desc: switch (s.themeMode) {
                        'light' => 'فاتح — ورق دافئ',
                        'dark'  => 'داكن — زي الأول',
                        _       => 'يتبع إعداد التليفون',
                      },
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        ModeChip(
                          label: 'تلقائي', selected: s.themeMode == 'system',
                          onTap: () => state.updateSettings(
                            s.copyWith(themeMode: 'system'))),
                        const SizedBox(width: 6),
                        ModeChip(
                          label: 'فاتح', selected: s.themeMode == 'light',
                          onTap: () => state.updateSettings(
                            s.copyWith(themeMode: 'light'))),
                        const SizedBox(width: 6),
                        ModeChip(
                          label: 'داكن', selected: s.themeMode == 'dark',
                          onTap: () => state.updateSettings(
                            s.copyWith(themeMode: 'dark'))),
                      ])),
          SettingsRow(
                      icon: AppIcons.moon, label: 'وضع الليل',
                      desc: 'يضيف فلتر دافئ على المصحف',
                      trailing: Switch(
                        value: s.nightMode,
                        onChanged: (_) => state.toggleNightMode())),
        ]),

        // ── عن التطبيق ─────────────────────────────────────────────────────
        SettingsGroup(title: 'عن التطبيق', children: [
          SettingsRow(
            icon: AppIcons.smartphone,
            label: 'الإصدار',
            desc: arStr(AppConstants.appVersion) + ' · أوفلاين بالكامل',
            trailing: TextButton(
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => _aboutScreen(context, state))),
              child: Text('تفاصيل', style: TextStyle(color: AppColors.gold)))),
          SettingsRow(
            icon: AppIcons.trash2,
            label: 'إعادة ضبط البيانات',
            desc: 'بيمسح كل حاجة ويرجّع التطبيق جديد',
            trailing: TextButton(
              onPressed: () => _confirmReset(context, state),
              child: Text('إعادة ضبط',
                  style: TextStyle(color: AppColors.danger)))),
        ]),
      ]),
      ),
    );
  }


  // ── الشاشات الفرعية: كل حاجة كانت في الصفوف الـ٣٢ ليها مكان هنا ──────────

  Widget _subScreen(String title, List<Widget> children) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: AppColors.bg,
          appBar: AppBar(
            backgroundColor: AppColors.bg,
            title: Text(title, style: AppTextStyles.headline3),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(0, 8, 0, 40),
            children: children,
          ),
        ),
      );

  /// نفس وصف «بداية الخطة» اللي في الشاشة الرئيسية للإعدادات.
  Widget _prayerScreen(BuildContext context, AppState state) {
    final s = state.settings;
    return _subScreen(
        'الصلاة والتنبيهات',
        <Widget>[
          const PrayerTodayRow(),
          const PrayerAlertLine(),
          SettingsGroup(title: 'التنبيهات', children: [
                    SettingsRow(
                      icon: AppIcons.timer,
                      label: 'تنبيه وقت الصلاة',
                      desc: state.prayerEnabled
                          ? 'شغّال — كل صلاة معاها ورد اليوم. المواقيت بتتحسب على جهازك.'
                          : 'كل صلاة معاها ورد اليوم. محتاج إذن الموقع والإشعارات، والمواقيت بتتحسب على جهازك.',
                      trailing: Switch(
                        value: state.prayerEnabled,
                        activeColor: AppColors.gold,
                        onChanged: (v) async {
                          final r = await state.setPrayerEnabled(v);
                          if (!r.ok && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(r.message)));
                          }
                        })),

                    SettingsRow(
                      icon: AppIcons.moon,
                      label: 'طريقة الحساب والتوقيت',
                      desc: 'طريقة حساب المواقيت، تعديل الدقايق لكل صلاة، وصيغة ١٢/٢٤ ساعة',
                      trailing: TextButton(
                        onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const PrayerSettingsScreen())),
                        child: Text('تعديل', style: TextStyle(color: AppColors.gold)))),

                    SettingsRow(
                      icon: AppIcons.position,
                      label: 'اتجاه القبلة',
                      desc: 'بوصلة بتشاور على القبلة من مكانك',
                      trailing: TextButton(
                        onPressed: () => Navigator.push(context,
                            MaterialPageRoute(builder: (_) => const QiblaScreen())),
                        child: Text('افتح', style: TextStyle(color: AppColors.gold)))),

                    SettingsRow(
                      icon: AppIcons.smartphone,
                      label: 'الأذونات',
                      desc: 'الموقع والإشعارات والتنبيه المضبوط والبطارية، وليه كل واحد محتاجينه',
                      trailing: TextButton(
                        onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (ctx) => FirstRunPermissions(
                                    onDone: () => Navigator.pop(ctx)))),
                        child: Text('مراجعة', style: TextStyle(color: AppColors.gold)))),

                    const OngoingSummaryRow(),

                    // السطر الوحيد اللي بيقول الحاجة الناقصة، تحت السويتش مباشرة.
                    const PrayerAlertLine(),

                    const PrayerTodayRow(),

                    // معاينة: بتفتح نفس شاشة الأذان بنفس الشكل من غير
                    // ما نستنى تنبيه حقيقي. بتفصل الشاشة عن مسار التنبيه.
                    SettingsRow(
                      icon: AppIcons.bell,
                      label: 'معاينة شاشة الأذان',
                      desc: 'تفتح نفس الشاشة اللي بتظهر وقت الأذان',
                      trailing: TextButton(
                        onPressed: () {
                          final now = DateTime.now();
                          final alarm = PrayerAlarm(
                            name: 'المغرب',
                            timeLabel: '٤:٥٧ م',
                            wirdLine: 'وردك النهاردة: ٤ صفحات',
                            at: DateTime(
                                now.year, now.month, now.day, 16, 57),
                          );
                          Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              fullscreenDialog: true,
                              builder: (ctx) => PrayerAlarmScreen(
                                alarm: alarm,
                                onStop: () => Navigator.pop(ctx),
                                onSnooze: () => Navigator.pop(ctx),
                              ),
                            ),
                          );
                        },
                        child:
                            Text('معاينة', style: TextStyle(color: AppColors.gold)),
                      ),
                    ),

                    SettingsRow(
                      icon: AppIcons.bookMarked, label: 'المكوّنات والتراخيص',
                      desc: 'محرّك التسميع ونص القرآن وتراخيصهم',
                      trailing: TextButton(
                        onPressed: () => Navigator.push(context,
                          MaterialPageRoute(builder: (_) => const OpenSourceScreen())),
                        child: Text('عرض', style: TextStyle(color: AppColors.gold)))),

                    SettingsRow(
                      icon: AppIcons.bookMarked, label: 'حقوق الأصوات',
                      desc: 'مصادر ورخص الأصوات المضمّنة في التطبيق',
                      trailing: TextButton(
                        onPressed: () => Navigator.push(context,
                          MaterialPageRoute(builder: (_) => const CreditsScreen())),
                        child: Text('عرض', style: TextStyle(color: AppColors.gold)))),
                  ]),
          SettingsGroup(title: 'تذكيرات متكررة', children: [
                    IntervalReminderRow(
                      storageKey: IntervalReminderStore.salawatKey,
                      icon: AppIcons.sparkles,
                      label: 'الصلاة على النبي',
                      description: 'تذكير بيتكرر كل مدة تختارها — وبيسمع '
                          'والتليفون صامت.',
                    ),
                    IntervalReminderRow(
                      storageKey: IntervalReminderStore.dhikrKey,
                      icon: AppIcons.tasbih,
                      label: 'تذكير بذكر',
                      description: 'بيفتح شاشة الذكر ويشغّل التسجيل بصوت '
                          'قارئ، مش نغمة تنبيه.',
                    ),
                  ]),
          SettingsGroup(title: 'الأصوات', children: [
                    SettingsRow(
                      icon: AppIcons.bell,
                      label: 'صوت باقي الصلوات',
                      desc: NotificationService.currentAdhan.label,
                      trailing: TextButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const AdhanVoiceScreen(fajr: false),
                          ),
                        ),
                        child: Text('تغيير', style: TextStyle(color: AppColors.gold)))),
                    _HijriOffsetRow(),
                    SettingsRow(
                      icon: AppIcons.bell,
                      label: 'صوت أذان الفجر',
                      desc: NotificationService.adhanFajrKey ==
                              NotificationService.fajrSameKey
                          ? 'زي باقي الصلوات'
                          : NotificationService.fajrAdhan.label,
                      trailing: TextButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const AdhanVoiceScreen(fajr: true),
                          ),
                        ),
                        child: Text('تغيير', style: TextStyle(color: AppColors.gold)))),
                    // سطر واحد بس، ولو فيه حاجة ناقصة بتمنع الأذان فعلًا.
                    // لو كل حاجة ممنوحة مفيش أي كلام بيظهر.
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: AdhanGapLine(),
                    ),
                    SettingsRow(
                      icon: AppIcons.bookOpen,
                      label: 'صوت باقي التنبيهات',
                      desc: arStr('تلاوة — من ${NotificationService.adhanSourceName}'),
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
                  ]),
          SettingsGroup(title: 'صوت الأذكار', children: [
                    SettingsRow(
                      icon: AppIcons.download,
                      label: 'تحميل صوت الأذكار',
                      desc: 'بصوت حمد الدريهم من IslamHouse — ينزل مرة واحدة ويشتغل بدون إنترنت',
                      trailing: TextButton(
                        onPressed: () => showAdhkarAudioSheet(context),
                        child: Text('إدارة', style: TextStyle(color: AppColors.gold)))),
                  ]),
          const LockWidgetRow(),
        ],
      );
  }

  /// الخطة والهدف + التسميع والحفظ — من صف «الخطة والهدف».
  /// الخطة والهدف: شاشة مستقلة، نفسها اللي بتتفتح من كارت الورد في الرئيسية.
  Widget _planScreen(BuildContext context, AppState state) => const PlanScreen();

  /// الإصدار والتخزين والقراءة والعلامات — من صف «الإصدار».
  Widget _aboutScreen(BuildContext context, AppState state) {
    final s = state.settings;
    return _subScreen(
        'عن التطبيق',
        <Widget>[
          SettingsGroup(title: 'عن التطبيق', children: [
                    SettingsRow(
                      icon: AppIcons.smartphone, label: 'يَسِر', desc: arStr('الإصدار ${AppConstants.appVersion}'),
                      trailing: const SizedBox.shrink()),
                    SettingsRow(
                      icon: AppIcons.cloudSun,
                      label: 'أوفلاين بالكامل',
                      desc: 'المواقيت والمصحف والأذكار والصوت شغالين من غير إنترنت. '
                          'الحاجة الوحيدة اللي بتستخدم الشبكة هي فحص التحديث اللي تحت، '
                          'وتقدر تقفله.',
                      trailing: const SizedBox.shrink()),
                    const UpdateCheckRow(),
                    const _AboutAttribution(),
                    SettingsRow(
                      icon: AppIcons.bookOpen, label: 'المصحف',
                      desc: arStr('604 صفحة — نص عثماني كامل داخل التطبيق، يعمل بدون إنترنت'),
                      trailing: Text('مضمّن',
                        style: TextStyle(fontSize: 11, color: AppColors.emeraldLight))),
                    SettingsRow(
                      icon: AppIcons.database, label: 'التخزين',
                      desc: 'البيانات محفوظة محليًا على الجهاز',
                      trailing: Text('آمن',
                        style: TextStyle(fontSize: 11, color: AppColors.emeraldLight))),
                  ]),
          SettingsGroup(title: 'وضع القراءة', children: [
                    SettingsRow(
                      icon: AppIcons.bookOpen, label: 'الوضع الافتراضي',
                      desc: s.readingMode == AppConstants.modeManual
                          ? 'مصحف ورقي (يدوي)' : 'مصحف رقمي (تلقائي)',
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        ModeChip(
                          label: 'يدوي', selected: s.readingMode == AppConstants.modeManual,
                          onTap: () => state.updateSettings(
                            s.copyWith(readingMode: AppConstants.modeManual))),
                        const SizedBox(width: 6),
                        ModeChip(
                          label: 'رقمي', selected: s.readingMode == AppConstants.modeDigital,
                          onTap: () => state.updateSettings(
                            s.copyWith(readingMode: AppConstants.modeDigital))),
                      ])),
                    SettingsRow(
                      icon: AppIcons.bookMarked, label: 'آخر صفحة',
                      desc: arStr('الصفحة ${state.currentPage}'),
                      trailing: TextButton(
                        onPressed: () => Navigator.push(context,
                          MaterialPageRoute(builder: (_) =>
                            MushafScreen(startPage: state.currentPage))),
                        child: Text('فتح المصحف',
                          style: TextStyle(color: AppColors.gold, fontSize: 12)))),
                  ]),
          _BookmarksGroup(state: state),
        ],
      );
  }

  /// تصدير نسخة احتياطية ومشاركتها. كلمة السر اختيارية: من غيرها الملف
  /// زي ما هو، وبها الملف بيتشفّر.
  Future<void> _exportBackup(BuildContext ctx) async {
    final pw = await askBackupPassword(
      ctx,
      title: 'تصدير نسخة',
      note: 'لو سيبتها فاضية، الملف بيتحفظ زي ما هو من غير تشفير. '
          'لو كتبت كلمة سر، الملف بيتشفّر بيها، ومفيش طريقة لاسترجاعها لو نسيتها.',
    );
    if (pw == null) return;
    try {
      await BackupService.shareBackup(password: pw);
    } catch (e) {
      if (!ctx.mounted) return;
      ScaffoldMessenger.of(ctx).showSnackBar(
        SnackBar(content: Text('مش قادر أعمل النسخة: $e')));
    }
  }

  /// مدة الخطة: قوالب جاهزة (رمضان واحد منها) أو أي عدد أيام يختاره.
  Future<void> _pickNotifTime(BuildContext ctx, AppState state) async {
    final picked = await showTimePicker(
      context: ctx,
      initialTime: TimeOfDay(
        hour: state.settings.notifHour,
        minute: state.settings.notifMinute),
      builder: (c, child) => Theme(
        data: Theme.of(c).brightness == Brightness.dark
            ? AppTheme.dark
            : AppTheme.light,
        child: child!),
    );
    if (picked != null) {
      final warning = await state.updateSettings(state.settings.copyWith(
        notifHour: picked.hour, notifMinute: picked.minute));
      if (warning != null && ctx.mounted) {
        ScaffoldMessenger.of(ctx)
            .showSnackBar(SnackBar(content: Text(warning)));
      }
    }
  }

  Future<void> _confirmReset(BuildContext ctx, AppState state) async {
    final confirmed = await showDialog<bool>(
      context: ctx,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.bg2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('إعادة الضبط',
          style: TextStyle(color: AppColors.danger)),
        content: Text(
          'هل أنت متأكد من حذف جميع بيانات القراءة؟\nلا يمكن التراجع عن هذا الإجراء.',
          style: TextStyle(color: AppColors.textMuted, height: 1.7)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('إلغاء', style: TextStyle(color: AppColors.textMuted))),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger, foregroundColor: Colors.white),
            child: const Text('حذف الكل')),
        ],
      ),
    );
    if (confirmed == true) {
      await state.resetAll();
      if (ctx.mounted) {
        ScaffoldMessenger.of(ctx).showSnackBar(
          const SnackBar(content: Text('تم مسح جميع البيانات')));
      }
    }
  }
}

// ── Bookmarks Group ───────────────────────────────────────────────────────────
class _BookmarksGroup extends StatelessWidget {
  final AppState state;
  const _BookmarksGroup({required this.state});

  @override
  Widget build(BuildContext context) {
    final bookmarks = state.bookmarks;
    return SettingsGroup(
      title: 'العلامات المرجعية',
      children: [
        if (bookmarks.isEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text('لا توجد علامات بعد — أضف من المصحف الرقمي',
              style: AppTextStyles.bodyMuted, textAlign: TextAlign.center),
          )
        else
          ...bookmarks.map((b) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.divider))),
            child: Row(children: [
              AppIcon(AppIcons.bookmark, size: 16, stroke: 1.8, color: AppColors.gold),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(arStr('صفحة ${b.pageNumber}'), style: AppTextStyles.body),
                  if (b.note.isNotEmpty)
                    Text(b.note, style: AppTextStyles.caption),
                ]),
              ),
              Row(mainAxisSize: MainAxisSize.min, children: [
                TextButton(
                  onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) =>
                      MushafScreen(startPage: b.pageNumber))),
                  child: Text('فتح',
                    style: TextStyle(color: AppColors.gold, fontSize: 12))),
                IconButton(
                  icon: AppIcon(AppIcons.trash2,
                    color: AppColors.danger, size: 18),
                  onPressed: () => state.removeBookmark(b.id)),
              ]),
            ]),
          )),
      ],
    );
  }
}

class ModeChip extends StatelessWidget {
  final String label;
  final bool   selected;
  final VoidCallback onTap;
  const ModeChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: selected ? AppColors.gold : AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: selected ? AppColors.gold : AppColors.border)),
      child: Text(label,
        style: TextStyle(
          fontSize: 12,
          color: selected ? AppColors.bg : AppColors.textPrimary,
          fontWeight: FontWeight.w600)),
    ),
  );
}

/// توقيع التطبيق: الحقوق، الإنشاء، والإهداء. بيتقرأ كسطر مقصود مش حاشية صغيرة،
/// فالإهداء واخد سطره لوحده ومسافة تنفّس فوقه.
class _AboutAttribution extends StatelessWidget {
  const _AboutAttribution();

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(18, 15, 18, 20),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: AppColors.divider))),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(AppConstants.copyright,
          textAlign: TextAlign.center,
          style: AppTextStyles.caption.copyWith(height: 1.5)),
        const SizedBox(height: 5),
        Text(AppConstants.createdBy,
          textAlign: TextAlign.center,
          style: AppTextStyles.bodyMuted.copyWith(fontSize: 12.5, height: 1.5)),
        const SizedBox(height: 18),
        Text(AppConstants.dedication,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'Amiri',
            fontSize: 18,
            color: AppColors.goldLight,
            height: 1.9,
            leadingDistribution: TextLeadingDistribution.even)),
      ]),
  );
}


/// اختيار صوت الأذان: كل تسجيل بسطر، «اسمع» بيبعت إشعار حقيقي بصوته،
/// والضغط على السطر نفسه بيختاره.
///
/// المعاينة إشعار حقيقي مش تشغيل من مسار تاني: اللي بيسمعه دلوقتي هو بالظبط
/// اللي هيسمعه في وقته، وده بيثبت القناة والصوت مع بعض.
/// تصحيح التاريخ الهجري ±يومين: التواريخ الهجرية بتختلف من بلد لبلد.
class _HijriOffsetRow extends StatefulWidget {
  @override
  State<_HijriOffsetRow> createState() => _HijriOffsetRowState();
}

class _HijriOffsetRowState extends State<_HijriOffsetRow> {
  @override
  Widget build(BuildContext context) {
    final label = hijriLabelFor(DateTime.now()) ?? '—';
    return SettingsRow(
      icon: AppIcons.calendar,
      label: 'التاريخ الهجري',
      desc: arStr('النهاردة $label · تقويم أم القرى'
          '${hijriOffsetDays == 0 ? '' : ' (معدّل ${hijriOffsetDays > 0 ? '+' : ''}$hijriOffsetDays يوم)'}'),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: <Widget>[
        TextButton(
          onPressed: hijriOffsetDays <= -2
              ? null
              : () async {
                  await setHijriOffset(hijriOffsetDays - 1);
                  if (mounted) setState(() {});
                },
          child: Text('−', style: TextStyle(color: AppColors.gold)),
        ),
        TextButton(
          onPressed: hijriOffsetDays >= 2
              ? null
              : () async {
                  await setHijriOffset(hijriOffsetDays + 1);
                  if (mounted) setState(() {});
                },
          child: Text('+', style: TextStyle(color: AppColors.gold)),
        ),
      ]),
    );
  }
}

/// مجموعة الإشعارات: مفتاح، ووقت.
///
/// السبب في الشكل ده: أدل ظبط وقت والتذكير مقفول، فمفيش حاجة اتبرمجت ومفيش
/// حاجة قالت له. فبقى اختيار الوقت بيفعّل التذكير بنفس الحركة، والتأكيد بعد
/// الحفظ هو اللي بيقول التنبيه اتبرمج إمتى — قراءة من النظام نفسه، مش متغير.
class _ReminderSettings extends StatefulWidget {
  final AppState state;
  const _ReminderSettings({required this.state});

  @override
  State<_ReminderSettings> createState() => _ReminderSettingsState();
}

class _ReminderSettingsState extends State<_ReminderSettings> {
  DateTime? _next;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final next = await NotificationService.nextScheduled();
    if (!mounted) return;
    setState(() {
      _next = next?.at;
    });
  }

  String _hhmm(DateTime d) => arStr(
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}');

  String _whenLabel(DateTime d) {
    final now = DateTime.now();
    final today =
        d.year == now.year && d.month == now.month && d.day == now.day;
    final tomorrow = DateTime(now.year, now.month, now.day)
        .add(const Duration(days: 1));
    if (today) return arStr('النهاردة ${_hhmm(d)}');
    if (d.year == tomorrow.year &&
        d.month == tomorrow.month &&
        d.day == tomorrow.day) {
      return arStr('بكرة ${_hhmm(d)}');
    }
    return arStr('${d.day}/${d.month}') + ' — ${_hhmm(d)}';
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _setEnabled(bool value) async {
    final s = widget.state.settings;
    final warning = await widget.state
        .updateSettings(s.copyWith(notificationsEnabled: value));
    await _load();
    if (warning != null) {
      _toast(warning);
    } else if (value) {
      _toast(_next == null
          ? 'التذكير شغّال — بس مفيش موعد مفتوح، ضيف موعد تحت'
          : arStr('التذكير شغّال — أقرب تنبيه ${_whenLabel(_next!)}'));
    }
  }

  Future<TimeOfDay?> _pickTimeOfDay({TimeOfDay? initial}) => showTimePicker(
        context: context,
        initialTime: initial ?? const TimeOfDay(hour: 5, minute: 30),
        builder: (c, child) => Theme(
          data: Theme.of(c).brightness == Brightness.dark
              ? AppTheme.dark
              : AppTheme.light,
          child: child!,
        ),
      );

  String _hhmmOf(TimeOfDay t) => formatPrayerClockHm(
        t.hour,
        t.minute,
        use24: use24FromSetting(widget.state.settings.timeFormat),
      );

  String _nextLabel() =>
      _next == null ? 'مفيش تنبيه متبرمج' : arStr('أقرب تنبيه ${_whenLabel(_next!)}');

  Future<void> _addTime() async {
    final picked = await _pickTimeOfDay();
    if (picked == null || !mounted) return;
    final warning =
        await widget.state.addReminderTime(picked.hour, picked.minute);
    await _load();
    _toast(warning ?? arStr('اتضاف موعد ${_hhmmOf(picked)} — ${_nextLabel()}'));
  }

  Future<void> _toggleTime(int index, bool value) async {
    final warning = await widget.state.setReminderTimeEnabled(index, value);
    await _load();
    if (warning != null) {
      _toast(warning);
      return;
    }
    _toast(value
        ? arStr('الموعد شغّال تاني — ${_nextLabel()}')
        : 'الموعد ده اتقفل — باقي المواعيد زي ما هي');
  }

  /// الضغط على الموعد بيفتح ورقة فيها الوقت نفسه: تغييره أو حذفه.
  Future<void> _openTimeSheet(int index) async {
    final times = widget.state.reminderTimes;
    if (index < 0 || index >= times.length) return;
    final t = times[index];
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * 0.5),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 16),
          Text(
              t.label(
                  use24: use24FromSetting(widget.state.settings.timeFormat)),
              style: AppTextStyles.goldMedium),
          const SizedBox(height: 2),
          Text(t.enabled ? 'كل يوم' : 'مقفول دلوقتي',
              style: AppTextStyles.caption),
          const SizedBox(height: 8),
          ListTile(
            dense: true,
            visualDensity: VisualDensity.compact,
            leading: AppIcon(AppIcons.clock, size: 20, color: AppColors.gold),
            title: Text('تغيير الوقت', style: AppTextStyles.body),
            onTap: () => Navigator.pop(context, 'change'),
          ),
          ListTile(
            dense: true,
            visualDensity: VisualDensity.compact,
            leading: AppIcon(AppIcons.trash2, size: 20, color: AppColors.gold),
            title: Text('حذف الوقت', style: AppTextStyles.body),
            onTap: () => Navigator.pop(context, 'delete'),
          ),
          const SizedBox(height: 18),
            ]),
          ),
        ),
      ),
    );
    if (!mounted || action == null) return;

    if (action == 'delete') {
      final warning = await widget.state.removeReminderTimeAt(index);
      await _load();
      _toast(warning ??
          arStr('اتشال موعد ${t.label(use24: use24FromSetting(
              widget.state.settings.timeFormat))}'));
      return;
    }
    final picked =
        await _pickTimeOfDay(initial: TimeOfDay(hour: t.hour, minute: t.minute));
    if (picked == null || !mounted) return;
    final warning =
        await widget.state.changeReminderTime(index, picked.hour, picked.minute);
    await _load();
    _toast(warning ?? arStr('الموعد بقى ${_hhmmOf(picked)} — ${_nextLabel()}'));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state.settings;
    final times = s.effectiveReminderTimes;
    final on = s.notificationsEnabled;

    return Column(children: [
      SettingsGroup(title: 'الإشعارات', children: [
        SettingsRow(
          icon: AppIcons.bell,
          label: 'تفعيل التذكير',
          desc: on
              ? (times.where((t) => t.enabled).isEmpty
                  ? 'شغّال — بس مفيش موعد مفتوح، ضيف موعد تحت'
                  : 'شغّال — هيوصلك على المواعيد اللي تحت')
              : 'مقفول — مفيش تنبيهات هتوصلك',
          trailing: Switch(
            value: on,
            activeColor: AppColors.gold,
            onChanged: _setEnabled,
          ),
        ),
      ]),
      SettingsGroup(title: 'تذكير الورد', children: [
        if (times.isEmpty)
          SettingsRow(
            icon: AppIcons.clock,
            label: 'لسه مفيش مواعيد',
            desc: 'ضيف وقت عشان يوصلك تذكير كل يوم',
            trailing: TextButton(
              onPressed: _addTime,
              child: Text('إضافة وقت',
                  style: TextStyle(color: AppColors.gold)),
            ),
          ),
        for (var i = 0; i < times.length; i++)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _openTimeSheet(i),
            child: SettingsRow(
              icon: AppIcons.clock,
              label: times[i].label(use24: use24FromSetting(s.timeFormat)),
              desc: !on
                  ? 'التذكير كله مقفول'
                  : (times[i].enabled ? 'كل يوم' : 'مقفول — مش هيوصلك'),
              trailing: Switch(
                value: on && times[i].enabled,
                activeColor: AppColors.gold,
                onChanged: (v) => _toggleTime(i, v),
              ),
            ),
          ),
        if (times.isNotEmpty)
          SettingsRow(
            icon: AppIcons.plus,
            label: 'إضافة وقت',
            desc: 'زود موعد تاني في اليوم',
            trailing: TextButton(
              onPressed: _addTime,
              child: Text('إضافة', style: TextStyle(color: AppColors.gold)),
            ),
          ),
      ]),
    ]);
  }
}

/// مفتاح «ملخص على شاشة القفل».
///
/// الصدق هنا مهم: أندرويد مابيسمحش لتطبيق عادي يحط ودجت على شاشة القفل غير
/// في النسخ اللي فيها الميزة دي، فبنبدأ بالحاجة اللي بتشتغل في أي تليفون:
/// تنبيه ثابت بيبان على شاشة القفل، وفيه الهجري والورد والصلاة الجاية.
class OngoingSummaryRow extends StatefulWidget {
  const OngoingSummaryRow({super.key});

  @override
  State<OngoingSummaryRow> createState() => _OngoingSummaryRowState();
}

class _OngoingSummaryRowState extends State<OngoingSummaryRow> {
  bool? _on;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final on = await OngoingSummary.isEnabled();
    if (!mounted) return;
    setState(() => _on = on);
  }

  @override
  Widget build(BuildContext context) {
    final on = _on ?? false;
    return SettingsRow(
      icon: AppIcons.calendar,
      label: 'ملخص على شاشة القفل',
      desc: 'التاريخ الهجري، ووردك النهاردة، والصلاة الجاية — في تنبيه ثابت '
          'بيبان على شاشة القفل في أي تليفون. بيتحدّث كل مرة تفتح التطبيق.',
      trailing: Switch(
        value: on,
        activeColor: AppColors.gold,
        onChanged: (v) async {
          setState(() => _on = v);
          await OngoingSummary.setEnabled(v,
              state: context.read<AppState>());
        },
      ),
    );
  }
}

/// سطر «ودجت على شاشة القفل».
///
/// بيظهر بس على الأجهزة اللي بتسمح فعلًا بودجت من تطبيق خارجي على شاشة
/// القفل: أندرويد ١٦ QPR2+ على بيكسل/AOSP، وسامسونج عبر Good Lock → LockStar.
/// على شاومي وأي أندرويد ١٤ أو أقل بنخفيه، لأن مفيش host بيقبل ودجتنا.
class LockWidgetRow extends StatefulWidget {
  const LockWidgetRow({super.key});

  @override
  State<LockWidgetRow> createState() => _LockWidgetRowState();
}

class _LockWidgetRowState extends State<LockWidgetRow> {
  String? _support;

  @override
  void initState() {
    super.initState();
    DeviceState.lockWidgetSupport().then((v) {
      if (mounted) setState(() => _support = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final support = _support;
    if (support == null || support == 'none') return const SizedBox.shrink();
    final desc = support == 'goodlock'
        ? 'شفاف على وولبر تليفونك: التاريخ الهجري، والصلاة الجاية بعدّاد، وورد '
            'النهاردة. على سامسونج بيتحط من تطبيق Good Lock ← موديول LockStar ← '
            'ودجت ← «ملخص على شاشة القفل».'
        : 'شفاف على وولبر تليفونك: التاريخ الهجري، والصلاة الجاية بعدّاد، وورد '
            'النهاردة. ضيفه من شاشة القفل: اضغط مطوّل ← ودجتات ← «ملخص على شاشة '
            'القفل».';
    return SettingsRow(
      icon: AppIcons.calendar,
      label: 'ودجت على شاشة القفل',
      desc: desc,
      trailing: const SizedBox.shrink(),
    );
  }
}

