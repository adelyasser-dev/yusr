import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

/// تلاوة العفاسي مع توقيت كل كلمة.
///
/// الصوت من EveryAyah بنفس التسجيلات اللي اتعملت عليها التوقيتات بالظبط
/// (`Alafasy_128kbps`)، والتوقيتات من بيانات «زاد المسلم»
/// (github.com/Ah-Bassiouny/zad-quran-data، رخصة CC BY-NC 4.0).
///
/// كل آية ملف لوحدها في المصدر، فالتشغيل آية آية: التوقيتات كلها محسوبة من
/// بداية ملف الآية، فمفيش أي إزاحة ولا إعادة محاذاة. والملفات بتتنزّل مرة
/// واحدة على الجهاز وتتخزن، فبعد أول سماع بتشتغل أوفلاين.
class AlafasyRecitation extends ChangeNotifier {
  AlafasyRecitation._();

  static final AlafasyRecitation instance = AlafasyRecitation._();

  /// تسجيلات العفاسي على EveryAyah — نفس المجلد اللي التوقيتات اتعملت عليه.
  static const String audioBase =
      'https://everyayah.com/data/Alafasy_128kbps/';

  /// ملف التوقيتات (≈٠٫٥ ميجا) من نفس الإصدار اللي اتقيّم.
  static const String timingsUrl =
      'https://cdn.jsdelivr.net/gh/Ah-Bassiouny/zad-quran-data@v1/data/timings/Alafasy_128kbps.json';

  static const String _timingsFile = 'alafasy_timings_v1.json';

  AudioPlayer? _player;
  Timer? _tick;
  /// لكل سورة → لكل آية → قائمة أزواج [رقم الكلمة من ١، الوقت بالمللي].
  List<List<List<List<int>>>>? _timings;
  bool _loadingTimings = false;
  String? _error;

  int? sura;
  int? ayah;
  int activeWord = -1; // ٠ = أول كلمة
  bool playing = false;
  bool loading = false;

  String? get error => _error;
  bool get hasTimings => _timings != null;

  /// رقم الآية في المصحف بالشكل اللي EveryAyah بيستخدمه: ٣ أرقام لكل جزء.
  static String fileName(int sura, int ayah) =>
      '${sura.toString().padLeft(3, '0')}${ayah.toString().padLeft(3, '0')}';

  static String audioUrl(int sura, int ayah) => '$audioBase${fileName(sura, ayah)}.mp3';

  Future<Directory> _dir() async {
    final base = await getApplicationSupportDirectory();
    final d = Directory('${base.path}/recitation');
    if (!d.existsSync()) d.createSync(recursive: true);
    return d;
  }

  /// توقيتات آية واحدة: قائمة أزواج (رقم الكلمة من ١، الوقت بالمللي).
  ///
  /// في البيانات، الآية اللي فيها إعادة بتبقى أزواج، واللي مافيهاش إعادة
  /// بتبقى أوقات بس بترتيب الكلمات.
  List<List<int>> wordTimes(int s, int a) {
    final t = _timings;
    if (t == null || s < 1 || s > t.length) return const <List<int>>[];
    final surah = t[s - 1];
    if (a < 1 || a > surah.length) return const <List<int>>[];
    return surah[a - 1];
  }

  /// الكلمة اللي بتتقال دلوقتي عند وقت معيّن (٠ لو لسه مابدأتش).
  ///
  /// بيرجّع فهرس الكلمة من ٠ عشان يطابق تقسيم النص عندنا، و-١ لو خلصت الآية.
  int wordAt(int s, int a, int ms) {
    final times = wordTimes(s, a);
    if (times.isEmpty) return -1;
    var idx = 0;
    for (var i = 0; i < times.length; i++) {
      if (ms >= times[i][1]) {
        idx = times[i][0] - 1;
      } else {
        break;
      }
    }
    return ms < times.first[1] ? 0 : idx;
  }

  /// توقيتات جاهزة للتستات (بدون شبكة ولا تخزين).
  @visibleForTesting
  void debugSetTimings(List<List<List<List<int>>>> t) {
    _timings = t;
  }

  Future<void> ensureTimings() async {
    if (_timings != null || _loadingTimings) return;
    _loadingTimings = true;
    notifyListeners();
    try {
      final f = File('${(await _dir()).path}/$_timingsFile');
      String text;
      if (f.existsSync() && f.lengthSync() > 100000) {
        text = f.readAsStringSync();
      } else {
        final client = HttpClient()
          ..connectionTimeout = const Duration(seconds: 30)
          ..userAgent = 'YusrApp (Flutter)';
        final res = await (await client.getUrl(Uri.parse(timingsUrl))).close();
        if (res.statusCode != 200) {
          throw Exception('السيرفر رجّع ${res.statusCode}');
        }
        text = await res.transform(utf8.decoder).join();
        client.close(force: true);
        f.writeAsStringSync(text);
      }
      final raw = jsonDecode(text) as List;
      final surahs = <List<List<List<int>>>>[];
      for (final surahRaw in raw) {
        final ayat = <List<List<int>>>[];
        for (final ayahRaw in (surahRaw as List)) {
          final pairs = <List<int>>[];
          var implicit = 1;
          for (final item in (ayahRaw as List)) {
            if (item is List && item.length >= 2) {
              // إعادة: [رقم الكلمة، الوقت] بترتيب النطق.
              pairs.add(<int>[(item[0] as num).toInt(), (item[1] as num).toInt()]);
            } else {
              pairs.add(<int>[implicit, (item as num).toInt()]);
              implicit++;
            }
          }
          ayat.add(pairs);
        }
        surahs.add(ayat);
      }
      _timings = surahs;
      _error = null;
    } catch (e) {
      _error = 'توقيتات التلاوة مش راجعة: $e';
    } finally {
      _loadingTimings = false;
      notifyListeners();
    }
  }

  Future<AudioPlayer> _ensurePlayer() async {
    final p = _player ??= AudioPlayer();
    return p;
  }

  /// تشغيل آية. [onFinished] بيتنادى لما الآية تخلص (عشان الأب ينقل للي بعدها).
  Future<void> playAyah(int s, int a, {VoidCallback? onFinished}) async {
    await ensureTimings();
    if (_timings == null) return;
    _startTick();
    final p = await _ensurePlayer();
    sura = s;
    ayah = a;
    activeWord = 0;
    loading = true;
    playing = false;
    _error = null;
    notifyListeners();
    try {
      await p.setUrl(audioUrl(s, a));
      loading = false;
      playing = true;
      notifyListeners();
      await p.play();
      if (!playing) return; // اتوقفت في النص
      onFinished?.call();
    } catch (e) {
      loading = false;
      playing = false;
      _error = 'الصوت مش راجع: $e';
      notifyListeners();
    }
  }

  void _startTick() {
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(milliseconds: 60), (_) {
      final p = _player;
      final s = sura, a = ayah;
      if (p == null || s == null || a == null) return;
      final ms = p.position.inMilliseconds;
      final w = wordAt(s, a, ms);
      if (w != activeWord) {
        activeWord = w;
        notifyListeners();
      }
    });
  }

  Future<void> stop() async {
    _tick?.cancel();
    _tick = null;
    playing = false;
    loading = false;
    activeWord = -1;
    try {
      await _player?.stop();
    } catch (_) {}
    notifyListeners();
  }

  /// تشغيل صفحة كاملة: من أول آية في الصفحة لآخرها.
  Future<void> playPage(List<({int sura, int ayah})> verses,
      {required int index}) async {
    if (index < 0 || index >= verses.length) return;
    _startTick();
    final v = verses[index];
    await playAyah(v.sura, v.ayah, onFinished: () {
      if (!playing) return;
      final next = index + 1;
      if (next >= verses.length) {
        stop();
        return;
      }
      playPage(verses, index: next);
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _player?.dispose();
    super.dispose();
  }
}
