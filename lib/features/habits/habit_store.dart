import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// عادة يكتبها المستخدم بنفسه: اسم وبس.
///
/// مفيش تكرار ولا هدف ولا نسبة ولا تصنيف — عشان مايتحولش لجدول التزام.
/// العادة بتتعلّم بلمسة في اليوم، وبتتشال بلمسة تانية.
class Habit {
  final String id;
  final String name;

  const Habit({required this.id, required this.name});

  Habit copyWith({String? name}) => Habit(id: id, name: name ?? this.name);

  Map<String, dynamic> toJson() => {'id': id, 'name': name};

  static Habit? fromJson(dynamic j) {
    if (j is! Map) return null;
    final id = (j['id'] ?? '') as String;
    final name = (j['name'] ?? '') as String;
    if (id.isEmpty || name.trim().isEmpty) return null;
    return Habit(id: id, name: name.trim());
  }
}

/// قائمة عادات المستخدم في التخزين المحلي.
///
/// أول مرة بتتحط ثلاث عادات شائعة، وبيشيلها أو يغيّرها زي ما يحب. «صدقة»
/// بنفس المعرّف القديم اللي كان في التطبيق، فتاريخ اللي اتسجل قبل كده
/// مايضيعش.
class HabitStore {
  HabitStore._();

  static const String _key = 'habits_list';

  static const List<Habit> seeds = [
    Habit(id: 'charity', name: 'صدقة'),
    Habit(id: 'kinship', name: 'صلة رحم'),
    Habit(id: 'reading', name: 'قراءة خارج الختمة'),
  ];

  static Future<List<Habit>> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_key);
      if (raw == null) {
        // أول مرة: البذور بتتكتب مرة واحدة، فلو شالها مش بترجع تاني.
        await p.setString(_key, jsonEncode([for (final h in seeds) h.toJson()]));
        return List<Habit>.from(seeds);
      }
      final j = jsonDecode(raw);
      if (j is! List) return <Habit>[];
      return [for (final e in j) if (Habit.fromJson(e) != null) Habit.fromJson(e)!];
    } catch (_) {
      return <Habit>[];
    }
  }

  static Future<List<Habit>> save(List<Habit> list) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(
          _key, jsonEncode([for (final h in list) h.toJson()]));
    } catch (_) {}
    return list;
  }

  static Future<List<Habit>> add(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return load();
    final list = await load();
    final id = 'h${DateTime.now().microsecondsSinceEpoch}';
    return save([...list, Habit(id: id, name: trimmed)]);
  }

  static Future<List<Habit>> rename(String id, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return load();
    final list = await load();
    return save([
      for (final h in list) h.id == id ? h.copyWith(name: trimmed) : h,
    ]);
  }

  static Future<List<Habit>> remove(String id) async {
    final list = await load();
    return save(list.where((h) => h.id != id).toList());
  }
}
