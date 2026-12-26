// ════════════════════════════════════════════════════════════
//  SPIRITUAL ASSISTANT MODELS — المساعد الروحي الذكي
// ════════════════════════════════════════════════════════════

import '../../core/ui/app_icons.dart';

/// نموذج الخطة المخصصة للمستخدم
class PersonalizedPlan {
  final String id;
  final int targetKhatm;              // عدد الختمات المستهدفة
  final int dailyAvailableMinutes;    // الوقت المتاح يومياً بالدقائق
  final int suggestedDailyPages;      // عدد الصفحات المقترح يومياً
  final String planType;              // 'comfortable' | 'moderate' | 'intensive'
  final DateTime createdAt;
  final DateTime? updatedAt;

  const PersonalizedPlan({
    required this.id,
    required this.targetKhatm,
    required this.dailyAvailableMinutes,
    required this.suggestedDailyPages,
    required this.planType,
    required this.createdAt,
    this.updatedAt,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'targetKhatm': targetKhatm,
    'dailyAvailableMinutes': dailyAvailableMinutes,
    'suggestedDailyPages': suggestedDailyPages,
    'planType': planType,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt?.toIso8601String(),
  };

  factory PersonalizedPlan.fromJson(Map<String, dynamic> j) => PersonalizedPlan(
    id: j['id'] ?? '',
    targetKhatm: j['targetKhatm'] ?? 1,
    dailyAvailableMinutes: j['dailyAvailableMinutes'] ?? 60,
    suggestedDailyPages: j['suggestedDailyPages'] ?? 20,
    planType: j['planType'] ?? 'moderate',
    createdAt: DateTime.tryParse(j['createdAt'] ?? '') ?? DateTime.now(),
    updatedAt: j['updatedAt'] != null ? DateTime.tryParse(j['updatedAt']) : null,
  );
}

/// خرائط أيقونات الإنجازات المخزّنة قبل توحيد الأيقونات (كانت إيموجي).
AppIcons _iconFromJson(dynamic v) {
  final s = (v ?? '').toString();
  for (final e in AppIcons.values) {
    if (e.name == s) return e;
  }
  // قديم: الإنجازات كانت متخزّنة بإيموجي. بنقارن بالكودات مش بالحرف نفسه
  // عشان مفيش إيموجي يفضل في الكود، والقيمة دي بتتقارن بس ومش بتتعرض.
  switch (s) {
    case '\u{1F4D6}': return AppIcons.bookOpen;   // open book
    case '\u{1F319}': return AppIcons.moon;       // crescent moon
    case '\u{1F31F}': return AppIcons.sparkles;   // glowing star
    case '\u{1F3C6}': return AppIcons.trophy;     // trophy
    case '\u{1F525}':
    case '\u{1F525}\u{1F525}': return AppIcons.flame;
    case '\u{1F4AA}': return AppIcons.zap;        // flexed biceps
  }
  return AppIcons.bookOpen;
}

/// نموذج الإنجاز (Badge/Achievement)
class Achievement {
  final String id;
  final String title;
  final String description;
  final AppIcons icon;
  final String type;  // 'pages' | 'streak' | 'challenge' | 'khatm'
  final int threshold;
  final DateTime unlockedAt;

  const Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.type,
    required this.threshold,
    required this.unlockedAt,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'icon': icon.name,
    'type': type,
    'threshold': threshold,
    'unlockedAt': unlockedAt.toIso8601String(),
  };

  factory Achievement.fromJson(Map<String, dynamic> j) => Achievement(
    id: j['id'] ?? '',
    title: j['title'] ?? '',
    description: j['description'] ?? '',
    icon: _iconFromJson(j['icon']),
    type: j['type'] ?? 'pages',
    threshold: j['threshold'] ?? 0,
    unlockedAt: DateTime.tryParse(j['unlockedAt'] ?? '') ?? DateTime.now(),
  );
}

/// نموذج الإحصائيات المتقدمة
class AdvancedStats {
  final int totalPages;
  final int totalSessions;
  final int totalDurationSecs;
  final int khatmatDone;
  final int currentStreak;
  final int longestStreak;
  final int daysWithReading;
  final double avgPagesPerDay;
  final double avgPagesPerSession;
  final double completionPercentage;
  final int pagesNeededToComplete;
  final int daysRemainingToComplete;
  final int suggestedDailyPages;
  final bool isOnTrack;
  final List<Achievement> achievements;

  const AdvancedStats({
    required this.totalPages,
    required this.totalSessions,
    required this.totalDurationSecs,
    required this.khatmatDone,
    required this.currentStreak,
    required this.longestStreak,
    required this.daysWithReading,
    required this.avgPagesPerDay,
    required this.avgPagesPerSession,
    required this.completionPercentage,
    required this.pagesNeededToComplete,
    required this.daysRemainingToComplete,
    required this.suggestedDailyPages,
    required this.isOnTrack,
    required this.achievements,
  });

  factory AdvancedStats.empty() => const AdvancedStats(
    totalPages: 0,
    totalSessions: 0,
    totalDurationSecs: 0,
    khatmatDone: 0,
    currentStreak: 0,
    longestStreak: 0,
    daysWithReading: 0,
    avgPagesPerDay: 0,
    avgPagesPerSession: 0,
    completionPercentage: 0,
    pagesNeededToComplete: 604,
    daysRemainingToComplete: 30,
    suggestedDailyPages: 20,
    isOnTrack: true,
    achievements: [],
  );
}

/// نموذج الإشعار الذكي
class SmartNotification {
  final String id;
  final String title;
  final String body;
  final String type;  // 'reminder' | 'warning' | 'celebration' | 'suggestion'
  final DateTime scheduledAt;
  final bool isSent;

  const SmartNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.scheduledAt,
    required this.isSent,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'type': type,
    'scheduledAt': scheduledAt.toIso8601String(),
    'isSent': isSent,
  };

  factory SmartNotification.fromJson(Map<String, dynamic> j) => SmartNotification(
    id: j['id'] ?? '',
    title: j['title'] ?? '',
    body: j['body'] ?? '',
    type: j['type'] ?? 'reminder',
    scheduledAt: DateTime.tryParse(j['scheduledAt'] ?? '') ?? DateTime.now(),
    isSent: j['isSent'] ?? false,
  );
}

/// نموذج مجموعة العائلة
class FamilyGroup {
  final String id;
  final String name;
  final String adminId;
  final List<String> memberIds;
  final DateTime createdAt;
  final String? inviteCode;

  const FamilyGroup({
    required this.id,
    required this.name,
    required this.adminId,
    required this.memberIds,
    required this.createdAt,
    this.inviteCode,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'adminId': adminId,
    'memberIds': memberIds,
    'createdAt': createdAt.toIso8601String(),
    'inviteCode': inviteCode,
  };

  factory FamilyGroup.fromJson(Map<String, dynamic> j) => FamilyGroup(
    id: j['id'] ?? '',
    name: j['name'] ?? '',
    adminId: j['adminId'] ?? '',
    memberIds: List<String>.from(j['memberIds'] ?? []),
    createdAt: DateTime.tryParse(j['createdAt'] ?? '') ?? DateTime.now(),
    inviteCode: j['inviteCode'],
  );
}

/// نموذج عضو المجموعة
class GroupMember {
  final String userId;
  final String name;
  final String? profileImage;
  final int todayPages;
  final int totalPages;
  final int currentStreak;
  final DateTime joinedAt;

  const GroupMember({
    required this.userId,
    required this.name,
    this.profileImage,
    required this.todayPages,
    required this.totalPages,
    required this.currentStreak,
    required this.joinedAt,
  });

  Map<String, dynamic> toJson() => {
    'userId': userId,
    'name': name,
    'profileImage': profileImage,
    'todayPages': todayPages,
    'totalPages': totalPages,
    'currentStreak': currentStreak,
    'joinedAt': joinedAt.toIso8601String(),
  };

  factory GroupMember.fromJson(Map<String, dynamic> j) => GroupMember(
    userId: j['userId'] ?? '',
    name: j['name'] ?? '',
    profileImage: j['profileImage'],
    todayPages: j['todayPages'] ?? 0,
    totalPages: j['totalPages'] ?? 0,
    currentStreak: j['currentStreak'] ?? 0,
    joinedAt: DateTime.tryParse(j['joinedAt'] ?? '') ?? DateTime.now(),
  );
}
