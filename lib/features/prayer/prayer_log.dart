import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../shared/services/day_boundary.dart';
import '../../shared/services/prayer_widget_service.dart';
import 'prayer_times.dart';

/// حالة صلاة واحدة في يوم.
enum PrayerState {
  /// وقتها لسه ماجاش.
  upcoming,

  /// وقتها دخل ومحصلش تسجيل — الفرصة لسه مفتوحة.
  open,

  /// اتسجلت إنها اتصلّت في وقتها. ده الحاجة الوحيدة اللي بتتكتب.
  prayed,

  /// الوقت فات ومحصلش تسجيل. دي **حسبة** من المواقيت مش علامة بيكتبها
  /// المستخدم، لكن من ١.١٣٫٢٩ بقت بتتحسب في عدّاد الفوائت مرة واحدة
  /// (`accrue`)، وممكن تتشال لو سجّل إنه صلّاها.
  missed,

  /// اتقضت بعدين. سجل لوحده، واليوم نفسه بيفضل زي ما هو.
  qada,
}

/// صلوات يوم واحد: الحالة المحسوبة، واللي اتسجل فعلاً.
class PrayerDay {
  final String dayKey;
  final List<PrayerState> states;

  /// false معناها مفيش مواقيت محسوبة (مفيش موقع)، فمفيش «فاتت» أصلًا:
  /// اللي مش متسجل بيفضل مفتوح بدل ما ندّعي إنه ضاع.
  final bool hasTimes;

  const PrayerDay({
    required this.dayKey,
    required this.states,
    required this.hasTimes,
  });

  int get prayedCount => states.where((s) => s == PrayerState.prayed).length;
  int get qadaCount => states.where((s) => s == PrayerState.qada).length;
  bool get anyRecord =>
      states.any((s) => s == PrayerState.prayed || s == PrayerState.qada);
}

/// سجل الصلوات والسنن الرواتب.
///
/// ثلاث خزانات، كل واحدة معناها حاجة واحدة:
///  • `prayer_log`  — اللي اتصلّى في وقته (نفس المفتاح اللي الودجت بيقراه،
///    فمفيش نسختين من الحقيقة).
///  • `prayer_qada` — اللي اتقضى بعدين، منفصل عشان اليوم ما يتلوّنش غلط.
///  • `prayer_rawatib` — مجموعات الرواتب اللي اتصلّت في يوم.
class PrayerLog {
  PrayerLog._();

  static const String keyQada = 'prayer_qada';
  static const String keyRawatib = 'prayer_rawatib';

  /// عدّاد الفوائت: `{'0': 3, …}` — فاضل كام في كل صلاة.
  static const String keyFawaet = 'prayer_fawaet';

  /// أي (يوم، صلاة) اتحسب في العدّاد خلاص — عشان مايتحسبش مرتين.
  static const String keyAccrued = 'prayer_accrued';

  /// آخر مرة اتقضت فيها صلاة (قضاء من الشريط أو نقصان في العدّاد).
  static const String keyLastQada = 'prayer_last_qada';

  static const List<String> names = PrayerWidgetService.prayerNames;

  /// نفس الأسماء من غير «ال» — عشان الجملة تتبني صح: «مفيش تسجيل للعشاء».
  static const List<String> namesBare = ['فجر', 'ظهر', 'عصر', 'مغرب', 'عشاء'];

  /// مجموعات السنن الرواتب: اثنتان قبل الفجر، وأربع قبل الظهر، واثنتان
  /// بعده، واثنتان بعد المغرب، واثنتان بعد العشاء — اتناشر ركعة.
  static const List<String> rawatibLabels = [
    '٢ قبل الفجر',
    '٤ قبل الظهر',
    '٢ بعد الظهر',
    '٢ بعد المغرب',
    '٢ بعد العشاء',
  ];
  static const List<int> rawatibRakahs = [2, 4, 2, 2, 2];

  static const int rawatibTotal =
      12; // ٢+٤+٢+٢+٢ — مكتوبة كده عشان تتقري

  static List<int> _clean(dynamic list) {
    if (list is! List) return const [];
    final out = list
        .whereType<int>()
        .where((i) => i >= 0 && i < 5)
        .toSet()
        .toList()
      ..sort();
    return out;
  }

  static Map<String, dynamic> _decode(String? raw) {
    if (raw == null) return <String, dynamic>{};
    try {
      final j = jsonDecode(raw);
      return j is Map ? j.map((k, v) => MapEntry(k as String, v)) : {};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  static Future<Map<String, dynamic>> _read(String key) async {
    try {
      final p = await SharedPreferences.getInstance();
      return _decode(p.getString(key));
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  static Future<void> _write(String key, Map<String, dynamic> map) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(key, jsonEncode(map));
    } catch (_) {}
  }

  // ── الصلوات ────────────────────────────────────────────────────────────────

  static Future<List<int>> prayedOn(String dayKey) async =>
      _clean((await _read(PrayerWidgetService.keyLog))[dayKey]);

  static Future<List<int>> qadaOn(String dayKey) async =>
      _clean((await _read(keyQada))[dayKey]);

  /// تسجيل صلاة في وقتها، أو شيل العلامة.
  ///
  /// لو الصلاة دي كانت اتحسبت فائتة، التسجيل بيشيلها من العدّاد — من غير
  /// ما يسجّل «قضاء»، لأنه صلّاها في وقتها ونسي يسجّلها بس.
  static Future<void> setPrayed(String dayKey, int index, bool on) async {
    final map = await _read(PrayerWidgetService.keyLog);
    final set = _clean(map[dayKey]).toSet();
    if (on) {
      set.add(index);
    } else {
      set.remove(index);
    }
    map[dayKey] = set.toList()..sort();
    await _write(PrayerWidgetService.keyLog, map);
    if (on) {
      if (await _unaccrue(dayKey, index)) {
        await _bump(index, -1, stamp: false);
      }
    } else {
      // شيل العلامة بيرجّع الفائتة لو وقتها كان خلص.
      await accrue();
    }
    // الودجت بيقرا نفس السجل، فلازم يتحدّث معاه.
    await PrayerWidgetService.refreshWidgets();
  }

  /// تسجيل قضاء، أو شيله.
  ///
  /// القضاء بيسدّ الفائتة: العدّاد بينقص واحد، والتاريخ بيتسجّل.
  static Future<void> setQada(String dayKey, int index, bool on) async {
    final map = await _read(keyQada);
    final set = _clean(map[dayKey]).toSet();
    if (on) {
      set.add(index);
    } else {
      set.remove(index);
    }
    map[dayKey] = set.toList()..sort();
    await _write(keyQada, map);
    if (on) {
      if (await _unaccrue(dayKey, index)) await _bump(index, -1, stamp: false);
      await _stampQada();
    } else {
      await accrue();
    }
  }

  // ── الفوائت ────────────────────────────────────────────────────────────────

  static int _count(Map<String, dynamic> m, int i) {
    final v = m['$i'];
    return v is int && v > 0 ? v : 0;
  }

  /// فاضل كام فائتة في كل صلاة، بالترتيب: فجر، ظهر، عصر، مغرب، عشاء.
  static Future<List<int>> fawaet() async {
    final m = await _read(keyFawaet);
    return [for (var i = 0; i < 5; i++) _count(m, i)];
  }

  static int totalFawaet(List<int> f) => f.fold(0, (a, b) => a + b);

  /// آخر مرة اتقضت فيها صلاة، أو null لو لسه مفيش قضاء.
  static Future<DateTime?> lastQadaAt() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(keyLastQada);
      return raw == null ? null : DateTime.tryParse(raw);
    } catch (_) {
      return null;
    }
  }

  /// زيادة فائتة أو نقصانها بإيد المستخدم.
  ///
  /// [delta] سالب معناها «قضيتها» — فبيتسجّل التاريخ. والنقصان بيقف عند صفر.
  static Future<void> addFawaet(int index, int delta) async {
    if (index < 0 || index > 4 || delta == 0) return;
    await _bump(index, delta, stamp: delta < 0);
  }

  static Future<void> _bump(int index, int delta, {required bool stamp}) async {
    final m = await _read(keyFawaet);
    m['$index'] = (_count(m, index) + delta).clamp(0, 100000);
    await _write(keyFawaet, m);
    if (stamp) await _stampQada();
  }

  static Future<void> _stampQada() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(keyLastQada, DateTime.now().toIso8601String());
    } catch (_) {}
  }

  /// بيشيل (يوم، صلاة) من اللي اتحسب. بيرجّع true لو كان متحسب فعلًا.
  static Future<bool> _unaccrue(String dayKey, int index) async {
    final m = await _read(keyAccrued);
    final set = _clean(m[dayKey]).toSet();
    if (!set.remove(index)) return false;
    m[dayKey] = set.toList()..sort();
    await _write(keyAccrued, m);
    return true;
  }

  /// حسبة الفوائت اللي بتتكتب لوحدها: كل صلاة وقتها خلص ومحصلش تسجيل
  /// بتتحسب فائتة مرة واحدة، والعدّاد مابيتكررش لنفس اليوم.
  ///
  /// بتحسب امبارح والنهاردة في كل مرة (الحسبة idempotent)، وأي فجوة أقدم
  /// من كده بحد أقصى ٧ أيام. أول مرة بتشتغل بتبدأ من امبارح، فمابتحاسبش
  /// على أيام قبل الميزة.
  static Future<List<int>> accrue({DateTime? now}) async {
    // الساعة من DayBoundary عشان الاختبارات تقدر تثبّت الوقت.
    final at = now ?? DayBoundary.now;
    final logs = await _read(PrayerWidgetService.keyLog);
    final qada = await _read(keyQada);
    final accrued = await _read(keyAccrued);
    final faw = await _read(keyFawaet);

    final today = DayBoundary.dayDate(at);
    final floor = DayBoundary.shiftDays(today, -7);
    var start = DayBoundary.shiftDays(today, -1);
    final keys = accrued.keys.toList()..sort();
    if (keys.isNotEmpty) {
      final last = _dateOf(keys.last);
      if (last != null) {
        final next = DayBoundary.shiftDays(last, 1);
        if (next.isBefore(start)) start = next;
      }
    }
    if (start.isBefore(floor)) start = floor;

    var changed = false;
    for (var d = start; !d.isAfter(today); d = DayBoundary.shiftDays(d, 1)) {
      final k = DayBoundary.keyOfDate(d);
      final day = await _statesFor(k, logs, qada, at);
      final done = _clean(accrued[k]).toSet();
      var touched = false;
      for (var i = 0; i < 5; i++) {
        if (day.states[i] != PrayerState.missed) continue;
        if (!done.add(i)) continue;
        faw['$i'] = _count(faw, i) + 1;
        touched = true;
      }
      if (touched) {
        accrued[k] = done.toList()..sort();
        changed = true;
      }
    }

    // علامات الحسبة بتمسك آخر شهرين بس؛ الأقدم مالوش لازمة والعدّاد محفوظ.
    final cut = DayBoundary.keyOfDate(DayBoundary.shiftDays(today, -60));
    final before = accrued.length;
    accrued.removeWhere((k, v) => k.compareTo(cut) < 0);
    if (accrued.length != before) changed = true;

    if (changed) {
      await _write(keyAccrued, accrued);
      await _write(keyFawaet, faw);
    }
    return [for (var i = 0; i < 5; i++) _count(faw, i)];
  }

  static DateTime? _dateOf(String dayKey) {
    final p = dayKey.split('-');
    if (p.length != 3) return null;
    final y = int.tryParse(p[0]);
    final m = int.tryParse(p[1]);
    final d = int.tryParse(p[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  /// حالة الصلوات الخمس في يوم، محسوبة من السجل + مواقيت اليوم نفسه.
  ///
  /// [now] للاختبارات. مفيش مواقيت (مفيش موقع) → كل اللي مش متسجل بيفضل
  /// مفتوح، لأن «فاتت» محتاجة وقت نعرف بيه إن الوقت عدّى.
  static Future<PrayerDay> dayStates(String dayKey,
      {DateTime? now}) async {
    final logs = await _read(PrayerWidgetService.keyLog);
    final qada = await _read(keyQada);
    return _statesFor(dayKey, logs, qada, now ?? DateTime.now());
  }

  /// حالة الصلوات لآخر [days] يوم — بقراية واحدة من كل خزان.
  static Future<Map<String, PrayerDay>> history(int days,
      {DateTime? now}) async {
    final at = now ?? DateTime.now();
    final logs = await _read(PrayerWidgetService.keyLog);
    final qada = await _read(keyQada);
    final out = <String, PrayerDay>{};
    // نفس قاعدة worship_stats: المفاتيح من تاريخ اليوم المنطقي. `keyFor` على
    // منتصف ليل يوم فات بيرجّع اللي قبله، فـ«امبارح» كان بيبقى أول امبارح.
    final day0 = DayBoundary.dayDate(at);
    for (var i = days - 1; i >= 0; i--) {
      final k = DayBoundary.keyOfDate(DayBoundary.shiftDays(day0, -i));
      out[k] = await _statesFor(k, logs, qada, at);
    }
    return out;
  }

  static Future<PrayerDay> _statesFor(String dayKey,
      Map<String, dynamic> logs, Map<String, dynamic> qada, DateTime at) async {
    final prayed = _clean(logs[dayKey]).toSet();
    final madeUp = _clean(qada[dayKey]).toSet();
    final times = await _timesOf(dayKey);
    final states = <PrayerState>[];

    for (var i = 0; i < 5; i++) {
      if (prayed.contains(i)) {
        states.add(PrayerState.prayed);
        continue;
      }
      if (madeUp.contains(i)) {
        states.add(PrayerState.qada);
        continue;
      }
      if (times == null) {
        states.add(PrayerState.open);
        continue;
      }
      final start = times.five[i].at;
      // وقت الفجر بيخلص بالشروق مش بالظهر، والباقي بالصلاة اللي بعده،
      // والعشاء بفجر بكرة. من غير كده التطبيق كان بيقبل تسجيل فجر
      // الساعة ١١ الصبح على إنه «في وقته».
      final end = i == 0
          ? times.sunrise
          : i < 4
              ? times.five[i + 1].at
              : await _fajrAfter(dayKey);
      if (at.isBefore(start)) {
        states.add(PrayerState.upcoming);
      } else if (end != null && at.isBefore(end)) {
        states.add(PrayerState.open);
      } else {
        states.add(PrayerState.missed);
      }
    }

    return PrayerDay(dayKey: dayKey, states: states, hasTimes: times != null);
  }

  /// تنبيه واحد بيتقال في وش كارت الصلاة، بناءً على أيام ورا بعض من غير
  /// تسجيل. بيسمّي كل صلاة ظاهر جنبها «مفيش تسجيل» — مش أطول فترة بس —
  /// عشان اللي شايف الصلاة في الكارت يلاقيها في التنبيه. كل اللي بيتقال عن
  /// السجل: التطبيق ما بيعرفش إذا كان صلّى.
  static PrayerNudge? nudge(Map<String, PrayerDay> history) {
    final keys = history.keys.toList()..sort();
    if (keys.isEmpty) return null;
    final today = history[keys.last]!;

    int missedRun(int i) {
      var run = 0;
      var started = false;
      for (final k in keys.reversed) {
        final s = history[k]!.states[i];
        // آخر يوم لسه وقته مفتوح أو ماجاش: مش غياب، وما بيقطعش الحسبة.
        // أي فتحة أقدم من كده بتوقف العدّ.
        if (!started && (s == PrayerState.open || s == PrayerState.upcoming)) {
          continue;
        }
        started = true;
        if (s != PrayerState.missed) break;
        run++;
      }
      return run;
    }

    final runs = [for (var i = 0; i < 5; i++) missedRun(i)];
    final longest = runs.fold(0, (a, b) => b > a ? b : a);
    // التنبيه بيظهر لما فيه فجوة يومين ورا بعض على الأقل.
    if (longest < 2) return null;

    final named = <int>[
      for (var i = 0; i < 5; i++)
        if (runs[i] >= 2 || today.states[i] == PrayerState.missed) i,
    ];
    if (named.isEmpty) return null;

    // «من كام يوم» تتقال بس لو كل الصلوات المسمّاة فعلًا ليها فجوة؛ لو فيه
    // واحدة فاتت النهاردة بس، الكلام يبقى من غير مدة عشان مايبالغش.
    final everyNamedHasRun = named.every((i) => runs[i] >= 2);
    return PrayerNudge(
      prayers: named,
      kind: longest >= 3 ? PrayerNudgeKind.steady : PrayerNudgeKind.firm,
      days: !everyNamedHasRun
          ? PrayerNudgeDays.none
          : longest >= 3
              ? PrayerNudgeDays.some
              : PrayerNudgeDays.two,
    );
  }

  /// فجر اليوم اللي بعد [dayKey] — نهاية وقت العشاء.
  static Future<DateTime?> _fajrAfter(String dayKey) async {
    final parts = dayKey.split('-').map(int.parse).toList();
    final next = DateTime(parts[0], parts[1], parts[2] + 1);
    final t = await _timesOfDate(next);
    return t?.fajr;
  }

  /// مواقيت يوم كامل من الموقع المخزّن، أو null لو مفيش موقع.
  static Future<PrayerTimes?> _timesOf(String dayKey) async {
    final parts = dayKey.split('-').map(int.parse).toList();
    return _timesOfDate(DateTime(parts[0], parts[1], parts[2]));
  }

  static Future<PrayerTimes?> _timesOfDate(DateTime date) async {
    try {
      final p = await SharedPreferences.getInstance();
      final lat = p.getDouble('prayer_lat');
      final lng = p.getDouble('prayer_lng');
      if (lat == null || lng == null) return null;
      return computePrayerTimes(
        date: date,
        lat: lat,
        lng: lng,
        utcOffset: date.timeZoneOffset,
      );
    } catch (_) {
      return null;
    }
  }

  /// اسم الصلاة اللي إحنا في وقتها دلوقتي، أو null لو مفيش مواقيت.
  /// بتتستخدم عشان «أذكار بعد الصلاة» تفتح على الصلاة الحالية.
  static Future<String?> currentPrayerName({DateTime? now}) async {
    final at = now ?? DateTime.now();
    final key = DayBoundary.keyOfDate(at);
    final t = await _timesOf(key);
    if (t == null) return null;
    String? current;
    for (var i = 0; i < 5; i++) {
      if (!at.isBefore(t.five[i].at)) current = names[i];
    }
    return current;
  }

  // ── السنن الرواتب ──────────────────────────────────────────────────────────

  static Future<Set<int>> rawatibOn(String dayKey) async {
    final raw = (await _read(keyRawatib))[dayKey];
    if (raw is! List) return <int>{};
    return raw
        .whereType<int>()
        .where((i) => i >= 0 && i < rawatibLabels.length)
        .toSet();
  }

  static Future<void> toggleRawatib(String dayKey, int set) async {
    final map = await _read(keyRawatib);
    final on = (await rawatibOn(dayKey)).toSet();
    if (!on.remove(set)) on.add(set);
    map[dayKey] = on.toList()..sort();
    await _write(keyRawatib, map);
  }

  /// كام ركعة رواتب اتصلّت في اليوم ده.
  static int rakahsOf(Set<int> sets) =>
      sets.fold(0, (s, i) => s + rawatibRakahs[i]);
}

/// نوع التنبيه: يومين ورا بعض، أو تلاتة وأكتر (وده السقف).
enum PrayerNudgeKind { firm, steady }

/// المدة اللي بتتقال في التنبيه. [none] لما الصلوات المسمّاة مش كلها ليها
/// فجوة، فمانقولش مدة على حد.
enum PrayerNudgeDays { none, two, some }

class PrayerNudge {
  /// الصلوات اللي من غير تسجيل، بترتيب الصلوات الخمس.
  final List<int> prayers;
  final PrayerNudgeKind kind;
  final PrayerNudgeDays days;

  const PrayerNudge({
    required this.prayers,
    required this.kind,
    required this.days,
  });

  int get prayer => prayers.first;

  String get text {
    final subject = PrayerNudgeText.subject(prayers);
    final dayPart = switch (days) {
      PrayerNudgeDays.none => '',
      PrayerNudgeDays.two => ' ${PrayerNudgeText.twoDays}',
      PrayerNudgeDays.some => ' ${PrayerNudgeText.someDays}',
    };
    final plural = prayers.length > 1;
    final tail = kind == PrayerNudgeKind.steady
        ? (plural ? PrayerNudgeText.steadyPlural : PrayerNudgeText.steady)
        : (plural ? PrayerNudgeText.firmPlural : PrayerNudgeText.firm);
    return '${PrayerNudgeText.head}$subject$dayPart. $tail';
  }
}

/// نصوص التنبيه في مكان واحد — تغيير الكلمة سطر واحد هنا ومابيلمسش الكود.
/// كلها عن السجل: مفيش جملة بتقول إنه ما صلّاش.
class PrayerNudgeText {
  static const String head = 'مفيش تسجيل ';

  static const String twoDays = 'يومين ورا بعض';
  static const String someDays = 'من كام يوم';

  static const String firm = 'لو صلّيتها سجّلها، ولو فاتت ينفع تقضيها.';
  static const String firmPlural = 'لو صلّيتهم سجّلهم، ولو فاتوا ينفع تقضيهم.';

  /// «زي الأول» كانت جملة مبهة: معناها إن السجل بيرجع متصل من غير فجوة،
  /// وإن القضاء لسه متاح — مش إن حاجة «اتصلحت».
  static const String steady =
      'القضاء لسه متاح، والسجل بيرجع متصل من غير فجوة أول ما تسجّلها.';
  static const String steadyPlural =
      'القضاء لسه متاح، والسجل بيرجع متصل أول ما تسجّلهم.';

  static const Map<int, String> _countWord = {3: 'تلات', 4: 'أربع', 5: 'خمس'};

  /// «للفجر»، «للفجر والمغرب»، أو «لتلات صلوات» — الأسماء بتطول مع
  /// التلاتة، والسطر لازم يفضل سطرين بالكتير.
  static String subject(List<int> prayers) {
    if (prayers.length <= 2) {
      final names = [for (final i in prayers) PrayerLog.namesBare[i]];
      final parts = ['لل${names.first}'];
      for (final n in names.skip(1)) {
        parts.add('وال$n');
      }
      return parts.join(' ');
    }
    final word = _countWord[prayers.length] ?? 'خمس';
    return 'ل$word صلوات';
  }
}
