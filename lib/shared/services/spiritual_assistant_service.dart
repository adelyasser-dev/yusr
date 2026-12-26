import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../models/spiritual_assistant_models.dart';
import '../../core/ui/app_icons.dart';
import '../../core/utils/arabic_numbers.dart';

/// خدمة المساعد الروحي الذكي
class SpiritualAssistantService {
  static SharedPreferences? _prefs;

  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  /// هل الخدمة اتجهزت؟ بعض الشاشات بتتفتح في الاختبارات قبل init.
  static bool get isReady => _prefs != null;

  static SharedPreferences get prefs {
    assert(_prefs != null, 'Call SpiritualAssistantService.init() first');
    return _prefs!;
  }

  // ── Personalized Plan ─────────────────────────────────────────────────────────

  static PersonalizedPlan loadPlan() {
    final raw = prefs.getString('personalized_plan');
    if (raw == null) return _createDefaultPlan();
    try {
      return PersonalizedPlan.fromJson(jsonDecode(raw));
    } catch (_) {
      return _createDefaultPlan();
    }
  }

  static Future<void> savePlan(PersonalizedPlan plan) async {
    await prefs.setString('personalized_plan', jsonEncode(plan.toJson()));
  }

  static PersonalizedPlan _createDefaultPlan() => PersonalizedPlan(
    id: const Uuid().v4(),
    targetKhatm: 1,
    dailyAvailableMinutes: 60,
    suggestedDailyPages: 20,
    planType: 'moderate',
    createdAt: DateTime.now(),
  );

  /// حساب عدد الصفحات المقترح بناءً على الوقت المتاح
  static int calculateSuggestedPages(int dailyMinutes, int targetKhatm) {
    // متوسط قراءة الصفحة: 2-3 دقائق
    const pagesPerMinute = 0.4; // صفحة كل 2.5 دقيقة
    final suggestedPages = (dailyMinutes * pagesPerMinute).ceil();
    
    // التأكد من أن الهدف قابل للتحقق
    const totalPages = 604;
    final totalPagesNeeded = targetKhatm * totalPages;
    final maxDailyPages = (totalPagesNeeded / 30).ceil();
    
    return suggestedPages.clamp(5, maxDailyPages);
  }

  // ── Achievements ──────────────────────────────────────────────────────────────

  static List<Achievement> loadAchievements() {
    // ممكن تتنادى قبل init (الشاشة بتبني قبل ما الخدمة تجهز)، فبنرجّع
    // قائمة فاضية بدل ما نبني بإستثناء ونقفل الكارت كله.
    final p = _prefs;
    if (p == null) return [];
    final raw = p.getString('achievements');
    if (raw == null) return [];
    try {
      final List<dynamic> json = jsonDecode(raw);
      return json.map((e) => Achievement.fromJson(e)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveAchievements(List<Achievement> achievements) async {
    final json = achievements.map((a) => a.toJson()).toList();
    await prefs.setString('achievements', jsonEncode(json));
  }

  /// فحص وإضافة الإنجازات الجديدة
  static Future<void> checkAndUnlockAchievements({
    required int totalPages,
    required int currentStreak,
    required int longestStreak,
    required int khatmatDone,
  }) async {
    // من غير تهيئة الخدمة مفيش مكان نحفظ فيه؛ منكسرش أي مسار كتابة عشان كده.
    if (!isReady) return;
    final achievements = loadAchievements();
    final newAchievements = <Achievement>[];

    // إنجازات الصفحات
    if (totalPages >= 50 && !_hasAchievement(achievements, 'first_50_pages')) {
      newAchievements.add(Achievement(
        id: 'first_50_pages',
        title: 'البداية الموفقة',
        description: arStr('اقرأ 50 صفحة من القرآن الكريم'),
        icon: AppIcons.bookOpen,
        type: 'pages',
        threshold: 50,
        unlockedAt: DateTime.now(),
      ));
    }

    if (totalPages >= 150 && !_hasAchievement(achievements, 'quarter_khatm')) {
      newAchievements.add(Achievement(
        id: 'quarter_khatm',
        title: 'ربع الختمة',
        description: 'أكملت ربع القرآن الكريم',
        icon: AppIcons.moon,
        type: 'pages',
        threshold: 150,
        unlockedAt: DateTime.now(),
      ));
    }

    if (totalPages >= 302 && !_hasAchievement(achievements, 'half_khatm')) {
      newAchievements.add(Achievement(
        id: 'half_khatm',
        title: 'نصف الختمة',
        description: 'أكملت نصف القرآن الكريم',
        icon: AppIcons.sparkles,
        type: 'pages',
        threshold: 302,
        unlockedAt: DateTime.now(),
      ));
    }

    if (totalPages >= 604 && !_hasAchievement(achievements, 'first_khatm')) {
      newAchievements.add(Achievement(
        id: 'first_khatm',
        title: 'ختمة كاملة',
        description: 'أكملت ختم القرآن الكريم كاملاً',
        icon: AppIcons.trophy,
        type: 'khatm',
        threshold: 604,
        unlockedAt: DateTime.now(),
      ));
    }

    // إنجازات السلسلة (Streak)
    if (currentStreak >= 5 && !_hasAchievement(achievements, 'streak_5')) {
      newAchievements.add(Achievement(
        id: 'streak_5',
        title: 'خمس أيام متواصلة',
        description: arStr('قرأت القرآن 5 أيام متتالية'),
        icon: AppIcons.flame,
        type: 'streak',
        threshold: 5,
        unlockedAt: DateTime.now(),
      ));
    }

    if (currentStreak >= 10 && !_hasAchievement(achievements, 'streak_10')) {
      newAchievements.add(Achievement(
        id: 'streak_10',
        title: 'عشرة أيام متواصلة',
        description: arStr('قرأت القرآن 10 أيام متتالية'),
        icon: AppIcons.flame,
        type: 'streak',
        threshold: 10,
        unlockedAt: DateTime.now(),
      ));
    }

    if (longestStreak >= 15 && !_hasAchievement(achievements, 'streak_15')) {
      newAchievements.add(Achievement(
        id: 'streak_15',
        title: 'خمسة عشر يوماً متواصلاً',
        description: arStr('حافظت على الاستمرارية لمدة 15 يوماً'),
        icon: AppIcons.zap,
        type: 'streak',
        threshold: 15,
        unlockedAt: DateTime.now(),
      ));
    }

    if (newAchievements.isNotEmpty) {
      achievements.addAll(newAchievements);
      await saveAchievements(achievements);
    }
  }

  static bool _hasAchievement(List<Achievement> achievements, String id) {
    return achievements.any((a) => a.id == id);
  }

  // ── Smart Notifications ───────────────────────────────────────────────────────

  static List<SmartNotification> loadNotifications() {
    final raw = prefs.getString('smart_notifications');
    if (raw == null) return [];
    try {
      final List<dynamic> json = jsonDecode(raw);
      return json.map((e) => SmartNotification.fromJson(e)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveNotifications(List<SmartNotification> notifications) async {
    final json = notifications.map((n) => n.toJson()).toList();
    await prefs.setString('smart_notifications', jsonEncode(json));
  }

  /// إنشاء إشعارات ذكية بناءً على الحالة
  static SmartNotification? generateSmartNotification({
    required int todayPages,
    required int dailyTarget,
    required int remainingPages,
    required int remainingDays,
    required bool isOnTrack,
  }) {
    final now = DateTime.now();
    final hour = now.hour;

    // تحذير إذا اقترب نهاية اليوم ولم يقرأ المستخدم
    if (hour >= 20 && todayPages == 0) {
      return SmartNotification(
        id: const Uuid().v4(),
        title: 'لا تنسَ وردك اليوم',
        body: 'لسه قدامك ${pagesCount(dailyTarget)} قبل ما ينتهي اليوم',
        type: 'reminder',
        scheduledAt: now,
        isSent: false,
      );
    }

    // تنبيه إذا كان متأخراً
    if (!isOnTrack && remainingPages > 0) {
      final pagesPerDay = (remainingPages / remainingDays).ceil();
      return SmartNotification(
        id: const Uuid().v4(),
        title: 'أنت متأخر قليلاً',
        body: 'تحتاج ${pagesCount(pagesPerDay)} يومياً لإنهاء الهدف',
        type: 'warning',
        scheduledAt: now,
        isSent: false,
      );
    }

    // احتفال إذا أكمل الهدف اليومي
    if (todayPages >= dailyTarget && todayPages < dailyTarget + 5) {
      return SmartNotification(
        id: const Uuid().v4(),
        title: 'ما شاء الله!',
        body: 'أكملت وردك اليوم بنجاح. جزاك الله خيراً',
        type: 'celebration',
        scheduledAt: now,
        isSent: false,
      );
    }

    return null;
  }

  // ── Family Groups ─────────────────────────────────────────────────────────────

  static List<FamilyGroup> loadFamilyGroups() {
    final raw = prefs.getString('family_groups');
    if (raw == null) return [];
    try {
      final List<dynamic> json = jsonDecode(raw);
      return json.map((e) => FamilyGroup.fromJson(e)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveFamilyGroups(List<FamilyGroup> groups) async {
    final json = groups.map((g) => g.toJson()).toList();
    await prefs.setString('family_groups', jsonEncode(json));
  }

  static Future<FamilyGroup> createFamilyGroup(String name, String adminId) async {
    final group = FamilyGroup(
      id: const Uuid().v4(),
      name: name,
      adminId: adminId,
      memberIds: [adminId],
      createdAt: DateTime.now(),
      inviteCode: _generateInviteCode(),
    );
    final groups = loadFamilyGroups();
    groups.add(group);
    await saveFamilyGroups(groups);
    return group;
  }

  static Future<void> addMemberToGroup(String groupId, String userId) async {
    final groups = loadFamilyGroups();
    final groupIndex = groups.indexWhere((g) => g.id == groupId);
    if (groupIndex != -1) {
      final group = groups[groupIndex];
      if (!group.memberIds.contains(userId)) {
        final updatedMembers = [...group.memberIds, userId];
        groups[groupIndex] = FamilyGroup(
          id: group.id,
          name: group.name,
          adminId: group.adminId,
          memberIds: updatedMembers,
          createdAt: group.createdAt,
          inviteCode: group.inviteCode,
        );
        await saveFamilyGroups(groups);
      }
    }
  }

  static String _generateInviteCode() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    String result = '';
    for (int i = 0; i < 6; i++) {
      result += chars[(DateTime.now().millisecond + i) % chars.length];
    }
    return result;
  }
}
