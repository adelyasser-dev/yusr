import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

/// خانة تسجيلات تذكير الذكر.
///
/// التطبيق ما بيجيبش صوت من عنده: كل ملف بيوصل من صاحب التطبيق وبيتسجّل هنا
/// بسطر فيه الملف والعنوان والمدة والرخصة ونص الإسناد. طول ما الخانة فاضية،
/// شاشة التذكير بتقول «مفيش تسجيل» بصراحة بدل ما تشغّل نغمة وتسميها ذكر.
class ReminderAudioClip {
  /// معرّف ثابت للسطر (بيتخزن عشان مايتكررش مرتين ورا بعض).
  final String id;

  /// الأدوار اللي الملف بيستخدمها: `dhikr` (الدوران) و/أو `salawat`
  /// (تذكير الصلاة على النبي). الملف الواحد ممكن يخدم الاتنين من غير ما
  /// يتكرر في الأصول.
  final List<String> roles;

  bool hasRole(String r) => roles.contains(r);

  /// اسم الملف جوه `assets/reminder_audio/`.
  final String file;
  final String title;
  final Duration duration;
  final String licence;
  final String licenceUrl;

  /// نص الإسناد اللي الرخصة بتطلبه بالحرف.
  final String credit;

  /// النص اللي بيتكتب تحت التسجيل (المصدر والإسناد).
  final String attribution;

  /// اسم الملف في `res/raw` اللي بيتحط صوتًا لقناة الإشعار بتاعته.
  final String rawSound;

  /// `cleared` = المصدر موثّق ومكتوب. `pending` = لسه بيتوثّق، والحقول
  /// فاضية، والتطبيق مابيدّعيش حاجة عن الترخيص.
  final String provenance;

  bool get hasLicence => licence.isNotEmpty && licenceUrl.isNotEmpty;

  int get durationSeconds => duration.inSeconds;

  const ReminderAudioClip({
    required this.id,
    required this.roles,
    required this.file,
    required this.title,
    required this.duration,
    required this.licence,
    required this.licenceUrl,
    required this.credit,
    required this.attribution,
    this.provenance = 'pending',
    this.rawSound = '',
  });

  String get assetPath => 'assets/reminder_audio/$file';

  static ReminderAudioClip? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final file = raw['file'];
    final title = raw['title'];
    if (file is! String || file.isEmpty || title is! String) return null;
    final secs = raw['duration'];
    final licence = raw['licence'];
    final licenceUrl = raw['licenceUrl'];
    final credit = raw['credit'];
    final attribution = raw['attribution'];
    final roles = <String>[];
    final rawRoles = raw['roles'];
    if (rawRoles is List) {
      for (final r in rawRoles) {
        if (r is String) roles.add(r);
      }
    }
    final single = raw['role'];
    if (roles.isEmpty && single is String) roles.add(single);
    final id = raw['id'];
    final prov = raw['provenance'];
    return ReminderAudioClip(
      id: id is String && id.isNotEmpty ? id : file,
      roles: roles,
      file: file,
      title: title,
      duration: Duration(seconds: secs is num ? secs.toInt() : 0),
      licence: licence is String ? licence : '',
      licenceUrl: licenceUrl is String ? licenceUrl : '',
      credit: credit is String ? credit : '',
      attribution: attribution is String ? attribution : '',
      provenance: prov is String ? prov : 'pending',
      rawSound: raw['rawSound'] is String ? raw['rawSound'] as String : '',
    );
  }
}

class ReminderAudio {
  ReminderAudio._();

  static const String manifestPath = 'assets/reminder_audio/manifest.json';

  static List<ReminderAudioClip>? _cache;

  /// بترجّع [] لو الخانة لسه فاضية — وده الوضع الحالي.
  static Future<List<ReminderAudioClip>> clips() async {
    final cached = _cache;
    if (cached != null) return cached;
    try {
      final raw = await rootBundle.loadString(manifestPath);
      final j = jsonDecode(raw);
      final items = j is Map ? j['items'] : null;
      final list = <ReminderAudioClip>[];
      if (items is List) {
        for (final e in items) {
          final c = ReminderAudioClip.fromJson(e);
          if (c != null) list.add(c);
        }
      }
      _cache = list;
      return list;
    } catch (_) {
      _cache = const <ReminderAudioClip>[];
      return _cache!;
    }
  }

  /// كل تسجيلات الدور ده (`salawat` / `dhikr`).
  static Future<List<ReminderAudioClip>> forRole(String role) async {
    final all = await clips();
    return all.where((c) => c.hasRole(role)).toList(growable: false);
  }

  static const String _lastKeyPrefix = 'reminder_last_clip_';

  /// اختيار التسجيل اللي هيشتغل دلوقتي.
  ///
  /// **مابيكررش اللي اشتغل قبل كده:** بنقرا آخر معرّف اتشغّل للدور ده من
  /// التخزين، ونستبعد سطره، وبنختار واحد من الباقي بالترتيب — فالتبديل
  /// بينهم بالتناوب مش عشوائي بلا ذاكرة. لو الدور فيه سطر واحد (زي الصلاة
  /// على النبي دلوقتي) بيرجع هو، لأن مفيش بديل.
  static Future<ReminderAudioClip?> pickFor(String role) async {
    final list = await forRole(role);
    if (list.isEmpty) return null;
    if (list.length == 1) {
      await _remember(role, list.first.id);
      return list.first;
    }
    String? last;
    try {
      final p = await SharedPreferences.getInstance();
      last = p.getString('$_lastKeyPrefix$role');
    } catch (_) {}
    var index = 0;
    final lastIndex = last == null
        ? -1
        : list.indexWhere((c) => c.id == last);
    if (lastIndex >= 0) index = (lastIndex + 1) % list.length;
    final chosen = list[index];
    await _remember(role, chosen.id);
    return chosen;
  }

  /// السطر اللي بعد [lastId] في الدوران (أو الأول لو مفيش).
  static ReminderAudioClip nextAfter(List<ReminderAudioClip> list, String? lastId) {
    if (list.isEmpty) throw StateError('no clips');
    final i = lastId == null ? -1 : list.indexWhere((c) => c.id == lastId);
    return list[(i + 1) % list.length];
  }

  static Future<void> rememberLastPlayed(String role, String id) =>
      _remember(role, id);

  static Future<void> _remember(String role, String id) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('$_lastKeyPrefix$role', id);
    } catch (_) {}
  }

  /// آخر سطر اتشغّل للدور (للاختبار وللعرض).
  static Future<String?> lastPlayed(String role) async {
    try {
      final p = await SharedPreferences.getInstance();
      return p.getString('$_lastKeyPrefix$role');
    } catch (_) {
      return null;
    }
  }

  /// أول تسجيل في الخانة، أو null لو لسه مفيش.
  static Future<ReminderAudioClip?> first() async {
    final all = await clips();
    return all.isEmpty ? null : all.first;
  }
}
