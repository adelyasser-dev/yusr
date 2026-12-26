import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/launch/launch_sequence.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_palette.dart';
import 'core/theme/app_theme.dart';
import 'core/ui/app_icons.dart';
import 'features/analytics/analytics_screen.dart';
import 'features/home/home_screen.dart';
import 'features/reading/app_state.dart';
import 'features/reading/digital/mushaf_screen.dart';
import 'features/reading/manual/manual_log_screen.dart';
import 'features/settings/settings_screen.dart';
import 'shared/services/launch_service.dart';
import 'shared/services/device_state.dart';
import 'shared/services/notification_service.dart';
import 'shared/services/spiritual_assistant_service.dart';
import 'shared/services/storage_service.dart';
import 'features/tafsir/tafsir_service.dart';
import 'shared/services/update_service.dart';
import 'features/permissions/first_run_permissions.dart';
import 'features/prayer/prayer_alarm_screen.dart';
import 'features/reminders/dhikr_alarm_screen.dart';
import 'features/reminders/interval_reminder.dart';
import 'features/reminders/interval_reminder_service.dart';
import 'features/settings/update_screen.dart';
import 'shared/services/prayer_alarm.dart';
import 'shared/services/ongoing_summary.dart';
import 'shared/services/prayer_widget_service.dart';
import 'features/adhkar/adhkar_audio_service.dart';
import 'features/adhkar/adhkar_screen.dart';
import 'features/hadith/hadith_home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // مفيش قفل اتجاه: التطبيق بيمشي على إعداد الدوران بتاع التليفون نفسه.
  // القفل القديم على الوضع الطولي كان بيمنع الشاشة تدور حتى لو المستخدم
  // مفعّل التدوير التلقائي.
  await SystemChrome.setPreferredOrientations(DeviceOrientation.values);

  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
    statusBarColor:           Colors.transparent,
    statusBarIconBrightness:  Brightness.light,
    systemNavigationBarColor: AppColors.bg,
  ));

  await StorageService.init();
  // الحزمة الصوتية المختارة بتتقرأ مع بدء التطبيق، قبل أي شاشة.
  await AdhkarAudioService.loadPack();
  // تفسير الآيات: أصول محلية صغيرة، بنحمّلها مع بدء التطبيق عشان أول ضغطة
  // مطوّلة على آية تلاقي التفسير.
  unawaited(TafsirService.load());
  await SpiritualAssistantService.init();
  await NotificationService.init();

  // تنبيه صلاة فتح التطبيق؟ الشاشة تبقى أول حاجة يشوفها، مش الرئيسية
  // وبعدين قفزة عليها.
  final launched = await NotificationService.launchAlarm();

  final state = AppState();
  await state.init();
  // الطريقة الفعّالة لازم تتظبط قبل أي جدولة أو حساب مواقيت.
  await AppState.configurePrayerMethod(state.settings);
  _liveState = state;
  _permissionsShown = await FirstRunPermissions.wasShown();
  unawaited(PrayerWidgetService.sync(state));
  // ملخص شاشة القفل (هجري + ورد + الصلاة الجاية) لو المستخدم شغّله.
  unawaited(OngoingSummary.refresh(state));

  runApp(
    ChangeNotifierProvider<AppState>.value(
      value: state,
      child: KhatmaProApp(
        initialAlarm: launched?.alarm,
        initialAlarmId: launched?.id ?? 0,
      ),
    ),
  );

  // تذكير الذكر: نفس مسار التنبيهات، وبيفتح شاشة الذكر اللي بتشغّل الصوت.
  NotificationService.listenIntervalReminders((key, clipId) {
    // الاتنين بيفتحوا نفس الشاشة، وكل واحد بيعرض/بيشغّل نفس المقطع اللي
    // اتبعت مع التنبيه (مش يختار واحد تاني).
    unawaited(_openReminderAlarm(
        key == IntervalReminderStore.dhikrKey ? 'dhikr' : 'salawat', clipId));
  });

  // قنوات التذكيرات (ستريم المنبه + تجاوز «عدم الإزعاج» لو الإذن ممنوح)،
  // وإعادة جدولة التذكيرين كل مرة التطبيق يفتح — نفس قاعدة تنبيهات الصلاة.
  unawaited(() async {
    await DeviceState.ensureAlarmChannels();
    for (final k in [
      IntervalReminderStore.salawatKey,
      IntervalReminderStore.dhikrKey,
    ]) {
      final r = await IntervalReminderStore.load(k);
      if (r.enabled) await IntervalReminderService.apply(k, r);
    }
  }());

  // تنبيه صلاة والتطبيق شغّال أو في الخلفية: نفس الشاشة تطلع فوق اللي مفتوح.
  NotificationService.listenAlarms((alarm, id) {
    unawaited(_showAlarm(alarm, id));
  });

  // «ابدأ ختمة جديدة» من تنبيه إتمام الختمة: دوسة واحدة، والتطبيق بيبدأ
  // الخطة المقترحة اللي هو شايفها في التنبيه.
  NotificationService.listenStartNextKhatma(() {
    unawaited(_startSuggestedKhatma(state));
  });
  unawaited(() async {
    if (await NotificationService.launchCompletionAction()) {
      await _startSuggestedKhatma(state);
    }
  }());

  // ترتيب الفتحة: لو جاية من الودجت، فحص التحديث مايتعملش خالص في الفتحة
  // دي — شاشة «فيه نسخة أحدث» ماينفعش تغطي المصحف اللي المستخدم طلبه،
  // واليوم مايتحرقش كمان لأن مفيش محاولة اتبعتت.
  unawaited(runLaunchSequence(
    handleWidgetAction: () => _openFromWidget(state),
    checkForUpdate: _checkForUpdate,
  ));
}

/// الأرقام الحيّة اللي شاشة التنبيه بتقرا منها سطر الورد وقت ما تفتح.
/// الـ payload بيفضل خطة وقت الجدولة، وممكن يكون فات عليه أيام.
AppState? _liveState;

/// هل شاشة الأذونات الأولية ات عرضت؟ بتتقرا قبل runApp عشان مايبقاش فيه
/// وميض للشاشة الرئيسية قبلها.
bool _permissionsShown = true;

/// سطر الورد اللي بيتعرض: من أرقام التطبيق لو محمّلة، وإلا اللي جوه التنبيه.
String _wirdLineFor(PrayerAlarm alarm) {
  final s = _liveState;
  if (s == null || s.loading) return alarm.wirdLine;
  return s.prayerWirdText;
}

/// بيبدأ الختمة الجاية بالخطة المقترحة (نفس الرقم اللي في التنبيه والكارت).
///
/// لو مفيش ختمة مستنية تبدأ، مفيش حاجة بتحصل — الدوسة التانية على الزرار
/// مش هتعمل ختمتين.
Future<void> _startSuggestedKhatma(AppState state) async {
  if (!state.awaitingNextKhatma) return;
  final s = state.nextPlanSuggestion;
  final label = s?.planLabel ?? '';
  final warning = await state.startNextKhatma();
  final messenger = appMessengerKey.currentState;
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(
    content: Text(warning ??
        (label.isEmpty
            ? 'بدأت ختمة جديدة'
            : 'بدأت ختمة جديدة — $label، والتذكيرات على نفس المواعيد')),
  ));
}

/// مفتاح التنقّل عشان شاشة التحديث تتفتح من برّه الشجرة.
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

/// مفتاح الرسائل القصيرة — عشان «بدأت ختمة جديدة» توصل من زرار التنبيه
/// والتطبيق لسه بيفتح.
final GlobalKey<ScaffoldMessengerState> appMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

Future<void> _checkForUpdate() async {
  await UpdateService.checkInBackground();
  final info = UpdateService.available.value;
  if (info == null) return;
  // تنبيه بصوت بوجود نسخة جديدة — مرة في اليوم على الأكثر.
  unawaited(NotificationService.sendUpdateAvailable(version: info.latest));
  final nav = await _navigator();
  if (nav == null) return;
  unawaited(nav.push(MaterialPageRoute<void>(
    builder: (_) => UpdateScreen(info: info),
  )));
}

/// إجراء الودجت: يفتح شاشة على طول، أو يستقبل إجراء والتطبيق شغّال.
Future<bool> _openFromWidget(AppState state) async {
  LaunchService.listen(
    (action) => _runAction(action, state),
    onAlarm: (payload) {
      final alarm = PrayerAlarm.parse(payload);
      if (alarm != null) unawaited(_showAlarm(alarm, 0));
    },
  );
  final initial = await LaunchService.takeInitial();
  if (initial == null) return false;
  await _runAction(initial, state);
  return true;
}

Future<void> _runAction(LaunchAction action, AppState state) async {
  final nav = await _navigator();
  if (nav == null) return;
  if (action.isAdd) {
    unawaited(nav.push(MaterialPageRoute<void>(
      builder: (_) => const ManualLogScreen(),
    )));
    return;
  }
  final page = (action.page ?? state.currentPage).clamp(1, 604);
  unawaited(nav.push(MaterialPageRoute<void>(
    builder: (_) => MushafScreen(startPage: page),
  )));
}

/// شاشة التذكير فوق أي حاجة مفتوحة: بتشغّل تسجيل الدور المطلوب.
Future<void> _openReminderAlarm(String role, String clipId) async {
  final nav = await _navigator();
  if (nav == null) return;
  await nav.push(MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) => DhikrAlarmScreen(role: role, clipId: clipId),
  ));
}

/// شاشة التنبيه المفتوحة دلوقتي، لو فيه — عشان صلاة تانية ما تفتحش شاشة
/// تحتها وهي لسه على الشاشة: واحدة بتتبدّل، مش اتنين يتراكموا.
Route<void>? _alarmRoute;

/// شاشة تنبيه الصلاة فوق أي حاجة مفتوحة. الإيقاف أو التأجيل بيقفلها،
/// والرجوع بالسستم بيعمل زي الإيقاف.
Future<void> _showAlarm(PrayerAlarm alarm, int id) async {
  final nav = await _navigator();
  if (nav == null) return;
  // الشاشة بتعرض أرقام النهاردة، مش أرقام يوم الجدولة.
  alarm = alarm.withWirdLine(_wirdLineFor(alarm));
  final route = MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) => PrayerAlarmScreen(
      alarm: alarm,
      onStop: () {
        unawaited(NotificationService.stopAlarm(id));
        unawaited(NotificationService.stopNativeAdhan());
        if (nav.canPop()) nav.pop();
      },
      onSnooze: () {
        unawaited(NotificationService.snoozeAlarm(alarm, id));
        unawaited(NotificationService.stopNativeAdhan());
        if (nav.canPop()) nav.pop();
      },
    ),
  );
  final previous = _alarmRoute;
  _alarmRoute = route;
  unawaited(route.popped.then((_) {
    if (identical(_alarmRoute, route)) _alarmRoute = null;
  }));
  if (previous != null && previous.isActive) {
    // الصلاة اللي فاتت لسه على الشاشة: الجديدة بتحل مكانها.
    nav.pushReplacement(route);
    return;
  }
  unawaited(nav.push(route));
}

/// بنستنى الشجرة تبقى جاهزة، بحد أقصى ثانيتين، وبعدها بنسيبها.
Future<NavigatorState?> _navigator() async {
  for (var i = 0; i < 40; i++) {
    final nav = appNavigatorKey.currentState;
    if (nav != null) return nav;
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  return null;
}

class KhatmaProApp extends StatefulWidget {
  /// تنبيه صلاة فتح التطبيق، لو فيه.
  final PrayerAlarm? initialAlarm;
  final int initialAlarmId;

  const KhatmaProApp({super.key, this.initialAlarm, this.initialAlarmId = 0});

  @override
  State<KhatmaProApp> createState() => _KhatmaProAppState();
}

class _KhatmaProAppState extends State<KhatmaProApp> {
  late PrayerAlarm? _alarm = widget.initialAlarm;

  /// بعد الإيقاف أو التأجيل، الشاشة تتشال من الذاكرة — عشان أي إعادة بناء
  /// للتطبيق (تغيير الوضع، مثلاً) ماترجّعهاش تاني.
  void _leaveAlarm() {
    setState(() => _alarm = null);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final mode = state.settings.themeMode;
    // لو التطبيق كان مقفول، الأرقام بتتحمّل قبل الشاشة ما تتبني، فبناخد
    // سطر الورد منها؛ ولو لسه بتتحمّل بنرجع للي جوه التنبيه.
    final alarm = _alarm == null
        ? null
        : _alarm!.withWirdLine(
            state.loading ? _alarm!.wirdLine : state.prayerWirdText);
    final needsPermissions = !_permissionsShown && alarm == null;

    return MaterialApp(
        navigatorKey: appNavigatorKey,
        scaffoldMessengerKey: appMessengerKey,
        title: 'يَسِر',
        debugShowCheckedModeBanner: false,
        // الداكن هو نفسه اللي كان من الأول، والفاتح ورق دافئ بنفس الذهبي.
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: switch (mode) {
          'light' => ThemeMode.light,
          'dark'  => ThemeMode.dark,
          _       => ThemeMode.system,
        },
        // البالِت بيتحدّد هنا قبل ما أي شاشة تتبني، والمفتاح بيخلّي الشجرة
        // كلها تتبني من جديد لما الوضع يتغيّر.
        builder: (context, child) {
          final dark = Theme.of(context).brightness == Brightness.dark;
          AppColors.palette = dark ? AppPalette.dark : AppPalette.light;
          return _ResumeReloader(
            child: KeyedSubtree(
              key: ValueKey<bool>(dark),
              child: child ?? const SizedBox.shrink(),
            ),
          );
        },
        // من غير السطور دي التطبيق كله بيفضل LTR: الصفوف بتتعكس،
        // وأرقام الصفحات والنصوص بتتظبط في غير مكانها.
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: needsPermissions
            ? FirstRunPermissions(
                onDone: () => setState(() => _permissionsShown = true))
            : alarm == null
            ? const MainScaffold()
            : PrayerAlarmScreen(
                alarm: alarm,
                onStop: () {
                  unawaited(NotificationService.stopAlarm(widget.initialAlarmId));
                  unawaited(NotificationService.stopNativeAdhan());
                  _leaveAlarm();
                },
                onSnooze: () {
                  unawaited(NotificationService.snoozeAlarm(
                      alarm, widget.initialAlarmId));
                  unawaited(NotificationService.stopNativeAdhan());
                  _leaveAlarm();
                },
              ),
      );
  }
}

// ── Main Scaffold ─────────────────────────────────────────────────────────────

class MainScaffold extends StatefulWidget {
  const MainScaffold({super.key});

  @override
  State<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends State<MainScaffold> {
  int _index = 0;

  void _goTo(int index) => setState(() => _index = index);

  /// الإعدادات شاشة من الترس، والرجوع منها بيرجع لنفس التاب (الـIndexedStack
  /// محافظ على حالته).
  Future<void> _openSettings() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const SettingsScreen(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final loading = context.watch<AppState>().loading;

    if (loading) {
      return Scaffold(
        backgroundColor: AppColors.bg,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('﷽',
                  style: TextStyle(fontSize: 18, color: AppColors.gold)),
              SizedBox(height: 24),
              CircularProgressIndicator(color: AppColors.gold),
              SizedBox(height: 16),
              Text('يَسِر',
                  style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 24,
                      color: AppColors.goldLight)),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Stack(
        children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(-0.7, -1),
                  radius: 1.3,
                  colors: [Color(0x2D1A6B47), AppColors.bg],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0.9, 1),
                  radius: 1.0,
                  colors: [AppColors.goldGlow, Colors.transparent],
                ),
              ),
            ),
          ),
          IndexedStack(
            index: _index,
            children: [
              HomeScreen(
                  active: _index == 0,
                  onOpenSettings: _openSettings,
                  onGoToTab: _goTo),
              const MushafScreen(),
              const AdhkarScreen(),
              const HadithHomeScreen(embedded: true),
              const AnalyticsScreen(),
            ],
          ),
          // الترس على كل التابات: الإعدادات بقت شاشة بتتفتح، مش تاب.
          Positioned(
            top: 0,
            left: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(left: 8, top: 4),
                child: IconButton(
                  key: const Key('settings-gear'),
                  tooltip: 'الإعدادات',
                  onPressed: _openSettings,
                  icon: Icon(Icons.settings_outlined,
                      color: AppColors.gold, size: 22),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: AppBottomNav(
        currentIndex: _index,
        onTap: _goTo,
      ),
    );
  }
}

// ── Bottom Navigation ─────────────────────────────────────────────────────────

/// شريط التبويبات. عام (مش `_`) عشان رندرات التصميم ترسمه هو نفسه، مش نسخة
/// منه، فأي تغيير في الأيقونات أو الأوزان بيبان في الرندر على طول.
class AppBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  const AppBottomNav({super.key, required this.currentIndex, required this.onTap});

  /// أربع تابات بس: الرئيسية · المصحف · الأذكار · تقدمي.
  /// الإعدادات بقت شاشة من الترس، مش تاب.
  static const _items = [
    _NavItem(icon: AppIcons.bookOpen, label: 'الرئيسية'),
    _NavItem(icon: AppIcons.mushaf, label: 'المصحف'),
    _NavItem(icon: AppIcons.tasbih, label: 'الأذكار'),
    _NavItem(icon: AppIcons.bookMarked, label: 'الحديث'),
    _NavItem(icon: AppIcons.chartColumn, label: 'تقدمي'),
  ];

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: AppColors.navBar,
          border: Border(top: BorderSide(color: AppColors.border, width: 1)),
        ),
        child: SafeArea(
          child: SizedBox(
            height: 64,
            child: Row(
              children: _items.asMap().entries.map((e) {
                final active = e.key == currentIndex;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => onTap(e.key),
                    behavior: HitTestBehavior.opaque,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // مساحة ثابتة للأيقونة وللنقطة تحت كل عنصر، عشان
                        // العنصر المفعّل ميبقاش أعلى من التانيين.
                        SizedBox(
                          width: 28,
                          height: 26,
                          child: Center(
                            child: AnimatedScale(
                              scale: active ? 1.12 : 1.0,
                              duration: const Duration(milliseconds: 200),
                              child: AppIcon(
                                e.value.icon,
                                size: 23,
                                stroke: active ? 2.0 : 1.7,
                                color: active
                                    ? AppColors.gold
                                    : AppColors.textMuted,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          e.value.label,
                          style: TextStyle(
                            fontSize: 10,
                            color: active ? AppColors.gold : AppColors.textMuted,
                            fontWeight:
                                active ? FontWeight.w700 : FontWeight.normal,
                          ),
                        ),
                        const SizedBox(height: 3),
                        SizedBox(
                          height: 5,
                          width: 5,
                          child: AnimatedOpacity(
                            opacity: active ? 1 : 0,
                            duration: const Duration(milliseconds: 200),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: AppColors.gold,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      );
}

class _NavItem {
  final AppIcons icon;
  final String label;
  const _NavItem({required this.icon, required this.label});
}

/// لما التطبيق يرجع من الخلفية: بيقرا السجلات تاني، لأن أزرار الودجت
/// ممكن تكون كتبت فيها وهو مقفول.
class _ResumeReloader extends StatefulWidget {
  final Widget child;
  const _ResumeReloader({required this.child});

  @override
  State<_ResumeReloader> createState() => _ResumeReloaderState();
}

class _ResumeReloaderState extends State<_ResumeReloader>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final ctx = context;
    if (!ctx.mounted) return;
    final s = ctx.read<AppState>();
    unawaited(s.reloadLogs());
    // لو المنطقة الزمنية اتغيّرت (سفر أو تغيير يدوي) والتلقائي شغّال،
    // الطريقة بتتحدّث والتنبيهات بتتعاد جدولتها.
    unawaited(s.refreshPrayerMethodIfNeeded());
    // الودجت بيقرا من الأرقام دي، فبنحدّثها كل ما التطبيق يرجع للشاشة.
    unawaited(PrayerWidgetService.sync(s));
    // نفس الحكاية للملخص اللي على شاشة القفل.
    unawaited(OngoingSummary.refresh(s));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
