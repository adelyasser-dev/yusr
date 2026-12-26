import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/date_utils.dart';
import '../models/models.dart';
import 'day_boundary.dart';

/// التخزين المحلي (SharedPreferences).
///
/// ملاحظة: `saveLog` القديمة كانت بتقرأ الملف كله وتعدّل سجل واحد وترجّعه،
/// فلو حصل حفظين ورا بعض واحد منهم بيضيع. الحفظ دلوقتي بيتم من الذاكرة
/// في `AppState` عن طريق `saveAllLogs`.
class StorageService {
  static SharedPreferences? _prefs;

  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  static SharedPreferences get prefs {
    assert(_prefs != null, 'Call StorageService.init() first');
    return _prefs!;
  }

  // ── Settings ────────────────────────────────────────────────────────────────

  static AppSettings loadSettings() {
    final raw = prefs.getString('app_settings');
    if (raw == null) return const AppSettings();
    try {
      return AppSettings.fromJson(jsonDecode(raw));
    } catch (_) {
      return const AppSettings();
    }
  }

  static Future<void> saveSettings(AppSettings s) async {
    await prefs.setString('app_settings', jsonEncode(s.toJson()));
  }

  // ── Daily Logs ──────────────────────────────────────────────────────────────

  static Map<String, DailyLog> loadAllLogs() {
    final raw = prefs.getString('daily_logs');
    if (raw == null) return {};
    try {
      final Map<String, dynamic> json = jsonDecode(raw);
      return json.map((k, v) => MapEntry(k, DailyLog.fromJson(v)));
    } catch (_) {
      return {};
    }
  }

  static Future<void> saveAllLogs(Map<String, DailyLog> logs) async {
    final json = logs.map((k, v) => MapEntry(k, v.toJson()));
    await prefs.setString('daily_logs', jsonEncode(json));
  }

  static DailyLog? loadLog(String dateKey) => loadAllLogs()[dateKey];

  // ── Sessions ────────────────────────────────────────────────────────────────

  static List<ReadingSession> loadSessions() {
    final raw = prefs.getString('sessions');
    if (raw == null) return [];
    try {
      final List<dynamic> json = jsonDecode(raw);
      return json
          .map((e) => ReadingSession.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveSessions(List<ReadingSession> sessions) async {
    final json = sessions.map((s) => s.toJson()).toList();
    await prefs.setString('sessions', jsonEncode(json));
  }

  // ── Bookmarks ───────────────────────────────────────────────────────────────

  static List<Bookmark> loadBookmarks() {
    final raw = prefs.getString('bookmarks');
    if (raw == null) return [];
    try {
      final List<dynamic> json = jsonDecode(raw);
      return json
          .map((e) => Bookmark.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveBookmarks(List<Bookmark> bookmarks) async {
    final json = bookmarks.map((b) => b.toJson()).toList();
    await prefs.setString('bookmarks', jsonEncode(json));
  }

  static Future<void> addBookmark(Bookmark b) async {
    final list = loadBookmarks()..add(b);
    await saveBookmarks(list);
  }

  static Future<void> removeBookmark(String id) async {
    final list = loadBookmarks()..removeWhere((b) => b.id == id);
    await saveBookmarks(list);
  }

  // ── Khatmas ─────────────────────────────────────────────────────────────────

  static List<Khatma> loadKhatmas() {
    final raw = prefs.getString('khatmas');
    if (raw == null || raw.isEmpty) return <Khatma>[];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(Khatma.fromJson)
          .toList();
    } catch (_) {
      return <Khatma>[];
    }
  }

  static Future<void> saveKhatmas(List<Khatma> list) async => prefs.setString(
      'khatmas', jsonEncode(list.map((k) => k.toJson()).toList()));

  /// خلصت ختمة واللي بعدها لسه ما بدأتش — الكارت بيفضل معروض لحد ما يبدأها.
  static bool loadAwaitingNextKhatma() =>
      prefs.getBool('awaiting_next_khatma') ?? false;

  static Future<void> saveAwaitingNextKhatma(bool v) async =>
      prefs.setBool('awaiting_next_khatma', v);

  // ── Last Page ───────────────────────────────────────────────────────────────

  static int loadLastPage() => prefs.getInt(AppConstants.prefLastPage) ?? 1;

  static Future<void> saveLastPage(int page) async =>
      prefs.setInt(AppConstants.prefLastPage, page);

  // ── Streak ──────────────────────────────────────────────────────────────────

  static int loadStreak() => prefs.getInt(AppConstants.prefStreak) ?? 0;

  /// بتحسب من السجلات اللي في الذاكرة (مش بترجع تقرأ من التخزين).
  static Future<void> updateStreak(Map<String, DailyLog> logs) async {
    final readDates = logs.entries
        .where((e) => e.value.totalPages > 0)
        .map((e) => e.key)
        .toList();
    final streak =
        RamadanUtils.calculateStreak(readDates, today: DayBoundary.todayDate());
    await prefs.setInt(AppConstants.prefStreak, streak);
  }

  // ── Clear All ───────────────────────────────────────────────────────────────

  static Future<void> clearReadingData() async {
    await prefs.remove('daily_logs');
    await prefs.remove('sessions');
    await prefs.remove(AppConstants.prefLastPage);
    await prefs.remove(AppConstants.prefStreak);
    await prefs.remove('achievements');
    await prefs.remove('khatmas');
  }
}
