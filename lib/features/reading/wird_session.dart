import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// جلسة ورد مفتوحة **بقرار من المستخدم**.
///
/// فتح المصحف مش جلسة: القراءة العادية، التفسير، البحث، والقفز لصفحة
/// مابيسجلوش حاجة. الصفحات بتتعد بس من «ابدأ ورد النهاردة» لحد «خلّصت»،
/// والجلسة محفوظة على الجهاز فبتفضل مفتوحة لو التطبيق اتقفل.
class WirdSession {
  final String id;
  final DateTime startedAt;
  final int startPage;
  final int target;
  final List<int> pages;

  const WirdSession({
    required this.id,
    required this.startedAt,
    required this.startPage,
    required this.target,
    required this.pages,
  });

  int get done => pages.length;
  bool get reachedTarget => target > 0 && done >= target;

  WirdSession copyWith({List<int>? pages}) => WirdSession(
        id: id,
        startedAt: startedAt,
        startPage: startPage,
        target: target,
        pages: pages ?? this.pages,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'startedAt': startedAt.toIso8601String(),
        'startPage': startPage,
        'target': target,
        'pages': pages,
      };

  static WirdSession? fromJson(Map<String, dynamic> j) {
    final started = DateTime.tryParse('${j['startedAt']}');
    if (started == null) return null;
    return WirdSession(
      id: '${j['id']}',
      startedAt: started,
      startPage: (j['startPage'] as num?)?.toInt() ?? 1,
      target: (j['target'] as num?)?.toInt() ?? 0,
      pages: [
        for (final p in (j['pages'] as List? ?? const []))
          if (p is num) p.toInt(),
      ],
    );
  }
}

/// حالة الورد المفتوح — نسخة واحدة في التطبيق كله، والشاشات بتسمع منها.
class WirdStore extends ChangeNotifier {
  WirdStore._();
  static final WirdStore instance = WirdStore._();

  static const String key = 'wird_session';

  WirdSession? _active;
  WirdSession? get active => _active;
  bool get isActive => _active != null;

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(key);
      if (raw == null || raw.isEmpty) {
        _active = null;
      } else {
        final j = jsonDecode(raw);
        _active = j is Map<String, dynamic> ? WirdSession.fromJson(j) : null;
      }
    } catch (_) {
      _active = null;
    }
    notifyListeners();
  }

  Future<void> start({required int page, required int target}) async {
    _active = WirdSession(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      startedAt: DateTime.now(),
      startPage: page,
      target: target,
      pages: const [],
    );
    notifyListeners();
    await _save();
  }

  /// صفحة اتقرت أثناء الورد. المكرر مابيتحسبش.
  Future<void> addPage(int page) async {
    final s = _active;
    if (s == null || s.pages.contains(page)) return;
    _active = s.copyWith(pages: [...s.pages, page]);
    notifyListeners();
    await _save();
  }

  /// يقفل الورد ويرجّع عدد الصفحات اللي اتقرت (عشان تتسجل مرة واحدة).
  Future<int> finish() async {
    final n = _active?.done ?? 0;
    _active = null;
    notifyListeners();
    await _clear();
    return n;
  }

  /// إلغاء: مفيش تسجيل خالص.
  Future<void> cancel() async {
    _active = null;
    notifyListeners();
    await _clear();
  }

  Future<void> _save() async {
    try {
      final p = await SharedPreferences.getInstance();
      final s = _active;
      if (s == null) {
        await p.remove(key);
      } else {
        await p.setString(key, jsonEncode(s.toJson()));
      }
    } catch (_) {}
  }

  Future<void> _clear() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.remove(key);
    } catch (_) {}
  }
}
