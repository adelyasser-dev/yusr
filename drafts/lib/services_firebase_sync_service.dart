import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../models/models.dart';
import '../models/spiritual_assistant_models.dart';

/// خدمة المزامنة السحابية مع Firebase
class FirebaseSyncService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // ── Authentication ────────────────────────────────────────────────────────

  /// تسجيل مستخدم جديد
  static Future<User?> registerUser({
    required String email,
    required String password,
    required String displayName,
  }) async {
    try {
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      
      await userCredential.user?.updateDisplayName(displayName);
      await _createUserDocument(userCredential.user!);
      
      return userCredential.user;
    } on FirebaseAuthException catch (e) {
      throw _handleAuthError(e);
    }
  }

  /// تسجيل الدخول
  static Future<User?> loginUser({
    required String email,
    required String password,
  }) async {
    try {
      final userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return userCredential.user;
    } on FirebaseAuthException catch (e) {
      throw _handleAuthError(e);
    }
  }

  /// تسجيل الخروج
  static Future<void> logout() async {
    await _auth.signOut();
  }

  /// الحصول على المستخدم الحالي
  static User? getCurrentUser() => _auth.currentUser;

  /// التحقق من تسجيل الدخول
  static Stream<User?> authStateChanges() => _auth.authStateChanges();

  // ── User Data Sync ────────────────────────────────────────────────────────

  /// إنشاء وثيقة المستخدم
  static Future<void> _createUserDocument(User user) async {
    await _firestore.collection('users').doc(user.uid).set({
      'email': user.email,
      'displayName': user.displayName ?? 'مستخدم جديد',
      'createdAt': DateTime.now().toIso8601String(),
      'lastSyncAt': DateTime.now().toIso8601String(),
      'profileImage': null,
      'totalPages': 0,
      'totalKhatm': 0,
      'currentStreak': 0,
      'longestStreak': 0,
    });
  }

  /// حفظ السجلات اليومية في السحابة
  static Future<void> syncDailyLogs(
    String userId,
    Map<String, DailyLog> logs,
  ) async {
    try {
      final logsData = logs.map((key, log) => MapEntry(key, log.toJson()));
      await _firestore.collection('users').doc(userId).update({
        'dailyLogs': logsData,
        'lastSyncAt': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      throw 'خطأ في مزامنة السجلات: $e';
    }
  }

  /// تحميل السجلات اليومية من السحابة
  static Future<Map<String, DailyLog>> loadDailyLogs(String userId) async {
    try {
      final doc = await _firestore.collection('users').doc(userId).get();
      if (!doc.exists) return {};

      final data = doc.data();
      if (data == null || data['dailyLogs'] == null) return {};

      final logsData = data['dailyLogs'] as Map<String, dynamic>;
      return logsData.map((key, value) => MapEntry(key, DailyLog.fromJson(value)));
    } catch (e) {
      throw 'خطأ في تحميل السجلات: $e';
    }
  }

  /// حفظ الخطة المخصصة
  static Future<void> syncPersonalizedPlan(
    String userId,
    PersonalizedPlan plan,
  ) async {
    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('settings')
          .doc('personalizedPlan')
          .set(plan.toJson());
    } catch (e) {
      throw 'خطأ في حفظ الخطة: $e';
    }
  }

  /// تحميل الخطة المخصصة
  static Future<PersonalizedPlan?> loadPersonalizedPlan(String userId) async {
    try {
      final doc = await _firestore
          .collection('users')
          .doc(userId)
          .collection('settings')
          .doc('personalizedPlan')
          .get();

      if (!doc.exists) return null;
      return PersonalizedPlan.fromJson(doc.data()!);
    } catch (e) {
      throw 'خطأ في تحميل الخطة: $e';
    }
  }

  /// حفظ الإنجازات
  static Future<void> syncAchievements(
    String userId,
    List<Achievement> achievements,
  ) async {
    try {
      final achievementsData = achievements.map((a) => a.toJson()).toList();
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('achievements')
          .doc('list')
          .set({'achievements': achievementsData});
    } catch (e) {
      throw 'خطأ في حفظ الإنجازات: $e';
    }
  }

  /// تحميل الإنجازات
  static Future<List<Achievement>> loadAchievements(String userId) async {
    try {
      final doc = await _firestore
          .collection('users')
          .doc(userId)
          .collection('achievements')
          .doc('list')
          .get();

      if (!doc.exists) return [];

      final data = doc.data();
      if (data == null || data['achievements'] == null) return [];

      final achievementsData = data['achievements'] as List<dynamic>;
      return achievementsData
          .map((a) => Achievement.fromJson(a as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw 'خطأ في تحميل الإنجازات: $e';
    }
  }

  // ── Family Groups ─────────────────────────────────────────────────────────

  /// إنشاء مجموعة عائلية
  static Future<FamilyGroup> createFamilyGroup(
    String userId,
    String groupName,
  ) async {
    try {
      final groupRef = _firestore.collection('familyGroups').doc();
      final group = FamilyGroup(
        id: groupRef.id,
        name: groupName,
        adminId: userId,
        memberIds: [userId],
        createdAt: DateTime.now(),
        inviteCode: _generateInviteCode(),
      );

      await groupRef.set(group.toJson());
      return group;
    } catch (e) {
      throw 'خطأ في إنشاء المجموعة: $e';
    }
  }

  /// الانضمام إلى مجموعة عائلية
  static Future<void> joinFamilyGroup(
    String userId,
    String inviteCode,
  ) async {
    try {
      final query = await _firestore
          .collection('familyGroups')
          .where('inviteCode', isEqualTo: inviteCode)
          .limit(1)
          .get();

      if (query.docs.isEmpty) {
        throw 'كود الدعوة غير صحيح';
      }

      final groupDoc = query.docs.first;
      final group = FamilyGroup.fromJson(groupDoc.data());

      if (!group.memberIds.contains(userId)) {
        final updatedMembers = [...group.memberIds, userId];
        await groupDoc.reference.update({
          'memberIds': updatedMembers,
        });
      }
    } catch (e) {
      throw 'خطأ في الانضمام للمجموعة: $e';
    }
  }

  /// الحصول على مجموعات المستخدم
  static Future<List<FamilyGroup>> getUserFamilyGroups(String userId) async {
    try {
      final query = await _firestore
          .collection('familyGroups')
          .where('memberIds', arrayContains: userId)
          .get();

      return query.docs
          .map((doc) => FamilyGroup.fromJson(doc.data()))
          .toList();
    } catch (e) {
      throw 'خطأ في تحميل المجموعات: $e';
    }
  }

  /// الحصول على أعضاء المجموعة مع إحصائياتهم
  static Future<List<GroupMember>> getGroupMembers(String groupId) async {
    try {
      final groupDoc = await _firestore.collection('familyGroups').doc(groupId).get();
      if (!groupDoc.exists) return [];

      final group = FamilyGroup.fromJson(groupDoc.data()!);
      final members = <GroupMember>[];

      for (final memberId in group.memberIds) {
        final userDoc = await _firestore.collection('users').doc(memberId).get();
        if (userDoc.exists) {
          final userData = userDoc.data()!;
          members.add(GroupMember(
            userId: memberId,
            name: userData['displayName'] ?? 'مستخدم',
            profileImage: userData['profileImage'],
            todayPages: userData['todayPages'] ?? 0,
            totalPages: userData['totalPages'] ?? 0,
            currentStreak: userData['currentStreak'] ?? 0,
            joinedAt: DateTime.tryParse(userData['createdAt'] ?? '') ?? DateTime.now(),
          ));
        }
      }

      return members;
    } catch (e) {
      throw 'خطأ في تحميل أعضاء المجموعة: $e';
    }
  }

  /// تحديث إحصائيات المستخدم
  static Future<void> updateUserStats(
    String userId, {
    required int totalPages,
    required int totalKhatm,
    required int currentStreak,
    required int longestStreak,
  }) async {
    try {
      await _firestore.collection('users').doc(userId).update({
        'totalPages': totalPages,
        'totalKhatm': totalKhatm,
        'currentStreak': currentStreak,
        'longestStreak': longestStreak,
        'lastSyncAt': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      throw 'خطأ في تحديث الإحصائيات: $e';
    }
  }

  /// الحصول على إحصائيات المستخدم
  static Future<Map<String, dynamic>> getUserStats(String userId) async {
    try {
      final doc = await _firestore.collection('users').doc(userId).get();
      if (!doc.exists) return {};
      return doc.data() ?? {};
    } catch (e) {
      throw 'خطأ في تحميل الإحصائيات: $e';
    }
  }

  // ── Leaderboard ───────────────────────────────────────────────────────────

  /// الحصول على لوحة الترتيب الجماعية
  static Future<List<Map<String, dynamic>>> getGroupLeaderboard(String groupId) async {
    try {
      final members = await getGroupMembers(groupId);
      final leaderboard = members
          .map((m) => {
            'name': m.name,
            'totalPages': m.totalPages,
            'currentStreak': m.currentStreak,
            'todayPages': m.todayPages,
          })
          .toList();

      leaderboard.sort((a, b) => (b['totalPages'] as int).compareTo(a['totalPages'] as int));
      return leaderboard;
    } catch (e) {
      throw 'خطأ في تحميل لوحة الترتيب: $e';
    }
  }

  // ── Utilities ─────────────────────────────────────────────────────────────

  static String _generateInviteCode() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    String result = '';
    for (int i = 0; i < 6; i++) {
      result += chars[(DateTime.now().millisecond + i) % chars.length];
    }
    return result;
  }

  static String _handleAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'weak-password':
        return 'كلمة المرور ضعيفة جداً';
      case 'email-already-in-use':
        return 'البريد الإلكتروني مستخدم بالفعل';
      case 'invalid-email':
        return 'البريد الإلكتروني غير صحيح';
      case 'user-not-found':
        return 'المستخدم غير موجود';
      case 'wrong-password':
        return 'كلمة المرور غير صحيحة';
      default:
        return 'حدث خطأ: ${e.message}';
    }
  }

  /// تفعيل المزامنة التلقائية
  static Stream<DocumentSnapshot> watchUserStats(String userId) {
    return _firestore.collection('users').doc(userId).snapshots();
  }
}
