import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// صوت الأذكار — تحميل اختياري، مش جوّه الـAPK.
///
/// التسجيل: الشيخ حمد الدريهم، منشور على IslamHouse.com، وبإذنهم للاستخدام
/// كتحميل اختياري داخل التطبيق بدون تعديل وبدون مزج، مع نسبة التسجيل لهم.
/// الملفات بتنزل على الجهاز زي ما هي (ملف لكل باب)، والتطبيق بيشغّلها من
/// التخزين المحلي — مفيش أي ستريمنج.
class AdhkarAudioChapter {
  final String chapterId;
  final int num;
  final String title;
  final String sourceTitle;
  final String url;
  final int bytes;

  const AdhkarAudioChapter({
    required this.chapterId,
    required this.num,
    required this.title,
    required this.sourceTitle,
    required this.url,
    required this.bytes,
  });

  factory AdhkarAudioChapter.fromJson(Map<String, dynamic> j) =>
      AdhkarAudioChapter(
        chapterId: j['chapterId'] as String,
        num: j['num'] as int,
        title: j['title'] as String,
        sourceTitle: j['sourceTitle'] as String,
        url: j['url'] as String,
        bytes: j['bytes'] as int,
      );
}

/// تسجيل واحد لذكر واحد من OpenDua (ملف كامل، مفيش قص ولا مدى).
class AdhkarItemTrack {
  final String itemId;

  /// 'both' = نفس الملف في الصباح والمساء، 'am' = نسخة الصباح، 'pm' = نسخة المساء.
  final String variant;
  final String url;
  final int bytes;
  final double durationSec;

  const AdhkarItemTrack({
    required this.itemId,
    required this.variant,
    required this.url,
    required this.bytes,
    required this.durationSec,
  });

  factory AdhkarItemTrack.fromJson(Map<String, dynamic> j) => AdhkarItemTrack(
        itemId: j['itemId'] as String,
        variant: j['variant'] as String,
        url: j['url'] as String,
        bytes: j['bytes'] as int,
        durationSec: (j['durationSec'] as num).toDouble(),
      );
}

/// صوت الأذكار من OpenDua: ملف لكل ذكر، ونسخة منفصلة للصباح ونسخة للمساء.
class AdhkarItemAudio {
  final String reciter;
  final String publisher;
  final String attribution;
  final String licence;
  final String licenceUrl;
  final String itemUrl;
  final String audioVersion;
  final int totalBytes;

  /// true بس لما كل ملفات التبويب تتأكد مطابقتها للنص المعروض كلمة بكلمة.
  final bool sequencesVerified;
  final List<AdhkarItemTrack> tracks;

  const AdhkarItemAudio({
    required this.reciter,
    required this.publisher,
    required this.attribution,
    required this.licence,
    required this.licenceUrl,
    required this.itemUrl,
    required this.audioVersion,
    required this.totalBytes,
    required this.sequencesVerified,
    required this.tracks,
  });

  /// التراك اللي يخص الذكر في النسخة المعروضة: الملف الخاص بالنسخة أولًا،
  /// وبعده الملف المشترك.
  AdhkarItemTrack? forItem(String itemId, String? variant) {
    AdhkarItemTrack? shared;
    for (final t in tracks) {
      if (t.itemId != itemId) continue;
      if (t.variant == variant) return t;
      if (t.variant == 'both') shared = t;
    }
    return shared;
  }

  bool hasItem(String itemId) => tracks.any((t) => t.itemId == itemId);
}

class AdhkarAudioManifest {
  final String reciter;
  final String publisher;
  final String itemUrl;
  final String licence;
  final int totalBytes;
  final List<AdhkarAudioChapter> chapters;

  const AdhkarAudioManifest({
    required this.reciter,
    required this.publisher,
    required this.itemUrl,
    required this.licence,
    required this.totalBytes,
    required this.chapters,
  });

  AdhkarAudioChapter? byNumber(int? num) {
    if (num == null) return null;
    for (final c in chapters) {
      if (c.num == num) return c;
    }
    return null;
  }
}

enum AdhkarAudioPhase { idle, downloading, ready, partial }

class AdhkarAudioState {
  final AdhkarAudioPhase phase;
  final int doneBytes;
  final int totalBytes;
  final int doneFiles;
  final int totalFiles;
  final int failedFiles;
  final String? currentTitle;

  const AdhkarAudioState({
    required this.phase,
    required this.doneBytes,
    required this.totalBytes,
    required this.doneFiles,
    required this.totalFiles,
    this.failedFiles = 0,
    this.currentTitle,
  });

  static const empty = AdhkarAudioState(
      phase: AdhkarAudioPhase.idle,
      doneBytes: 0,
      totalBytes: 0,
      doneFiles: 0,
      totalFiles: 0);

  double get progress =>
      totalBytes <= 0 ? 0 : (doneBytes / totalBytes).clamp(0.0, 1.0);
}

class AdhkarAudioService {
  AdhkarAudioService._();

  /// الحالة بتتقرأ من أي شاشة (الإعدادات + شاشة الأذكار).
  static final ValueNotifier<AdhkarAudioState> state =
      ValueNotifier<AdhkarAudioState>(AdhkarAudioState.empty);

  static final AudioPlayer player = AudioPlayer();
  static final ValueNotifier<int?> playingNum = ValueNotifier<int?>(null);

  static AdhkarAudioManifest? _manifest;
  static bool _downloading = false;
  static bool _cancelled = false;

  static Future<AdhkarAudioManifest> manifest() async {
    final cached = _manifest;
    if (cached != null) return cached;
    final raw = await rootBundle.loadString('assets/adhkar/adhkar_audio.json');
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final m = AdhkarAudioManifest(
      reciter: j['reciter'] as String,
      publisher: j['publisher'] as String,
      itemUrl: j['itemUrl'] as String,
      licence: j['licence'] as String,
      totalBytes: j['totalBytes'] as int,
      chapters: (j['chapters'] as List)
          .map((e) => AdhkarAudioChapter.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
    );
    _manifest = m;
    return m;
  }

  static AdhkarItemAudio? _items;
  static Future<AdhkarItemAudio> itemAudio() async {
    final cached = _items;
    if (cached != null) return cached;
    final raw = await rootBundle.loadString('assets/adhkar/adhkar_audio_items.json');
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final m = AdhkarItemAudio(
      reciter: j['reciter'] as String,
      publisher: j['publisher'] as String,
      attribution: j['attribution'] as String,
      licence: j['licence'] as String,
      licenceUrl: j['licenceUrl'] as String,
      itemUrl: j['itemUrl'] as String,
      audioVersion: j['audioVersion'] as String,
      totalBytes: j['totalBytes'] as int,
      sequencesVerified: j['sequencesVerified'] as bool? ?? false,
      tracks: (j['tracks'] as List)
          .map((e) => AdhkarItemTrack.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
    );
    _items = m;
    return m;
  }

  static Future<Directory> _itemsDir() async {
    final base = await getApplicationSupportDirectory();
    final d = Directory('${base.path}/adhkar_items');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  static Future<File> itemFileFor(AdhkarItemTrack t) async {
    final d = await _itemsDir();
    return File('${d.path}/${t.url.split('/').last}');
  }

  static Future<bool> isItemReady(AdhkarItemTrack t) async {
    final f = await itemFileFor(t);
    if (!await f.exists()) return false;
    return ((await f.length()) - t.bytes).abs() <= 1024;
  }

  /// هل الذكر ده له ملف كامل متحمّل؟ (بيفضّل ملف النسخة المعروضة.)
  static Future<bool> isItemAudioReady(String itemId, String? variant) async {
    final m = await itemAudio();
    final t = m.forItem(itemId, variant);
    if (t == null) return false;
    return isItemReady(t);
  }

  static Future<Directory> _dir() async {
    final base = await getApplicationSupportDirectory();
    final d = Directory('${base.path}/adhkar_audio');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  static Future<File> fileFor(AdhkarAudioChapter c) async {
    final d = await _dir();
    final name = c.url.split('/').last;
    return File('${d.path}/$name');
  }

  /// الملف موجود وبالحجم الصح؟ (الحجم من المانيفست، مش تخمين.)
  static Future<bool> isReady(AdhkarAudioChapter c) async {
    final f = await fileFor(c);
    if (!await f.exists()) return false;
    final len = await f.length();
    // هامش صغير: بعض السيرفرات بترسل نفس البايتات بالظبط، ولو اختلف بفرق
    // كبير يبقى الملف ناقص ويتحمّل تاني.
    return (len - c.bytes).abs() <= 1024;
  }

  /// بيعيد حساب الحالة من على القرص. بيتنادى عند فتح الإعدادات وشاشة الأذكار.
  static Future<AdhkarAudioState> refresh() async {
    if (_downloading) return state.value;
    final m = await manifest();
    var done = 0;
    var bytes = 0;
    for (final c in m.chapters) {
      if (await isReady(c)) {
        done++;
        bytes += c.bytes;
      }
    }
    final phase = done == 0
        ? AdhkarAudioPhase.idle
        : (done == m.chapters.length
            ? AdhkarAudioPhase.ready
            : AdhkarAudioPhase.partial);
    final s = AdhkarAudioState(
      phase: phase,
      doneBytes: bytes,
      totalBytes: m.totalBytes,
      doneFiles: done,
      totalFiles: m.chapters.length,
    );
    state.value = s;
    return s;
  }

  static void cancel() {
    if (_downloading) _cancelled = true;
  }

  /// التحميل بيمشي في الخدمة نفسها، فالشيت لو اتقفل التحميل بيكمل، ولو
  /// التطبيق اتقفل الملفات اللي خلصت بتفضل والمرة الجاية بتكمّل من عندها.
  static Future<void> startDownload() async {
    if (_downloading) return;
    _downloading = true;
    _cancelled = false;
    final m = await manifest();
    var bytes = 0;
    var done = 0;
    var failed = 0;
    for (final c in m.chapters) {
      if (_cancelled) break;
      final ready = await isReady(c);
      if (!ready) {
        state.value = AdhkarAudioState(
          phase: AdhkarAudioPhase.downloading,
          doneBytes: bytes,
          totalBytes: m.totalBytes,
          doneFiles: done,
          totalFiles: m.chapters.length,
          failedFiles: failed,
          currentTitle: c.title,
        );
        final ok = await _downloadOne(c, onBytes: (delta) {
          state.value = AdhkarAudioState(
            phase: AdhkarAudioPhase.downloading,
            doneBytes: bytes + delta,
            totalBytes: m.totalBytes,
            doneFiles: done,
            totalFiles: m.chapters.length,
            failedFiles: failed,
            currentTitle: c.title,
          );
        });
        if (!ok) {
          failed++;
          continue;
        }
      }
      done++;
      bytes += c.bytes;
    }
    _downloading = false;
    final phase = done == m.chapters.length
        ? AdhkarAudioPhase.ready
        : (done == 0 ? AdhkarAudioPhase.idle : AdhkarAudioPhase.partial);
    state.value = AdhkarAudioState(
      phase: phase,
      doneBytes: bytes,
      totalBytes: m.totalBytes,
      doneFiles: done,
      totalFiles: m.chapters.length,
      failedFiles: failed,
    );
  }

  /// حزمة الصباح والمساء منفصلة: تحميل اختياري لوحده، من غير ما يلمس
  /// ملفات تسجيل الدريهم.
  static final ValueNotifier<AdhkarAudioState> itemState =
      ValueNotifier<AdhkarAudioState>(AdhkarAudioState.empty);
  static bool _downloadingItems = false;

  static Future<AdhkarAudioState> refreshItems() async {
    if (_downloadingItems) return itemState.value;
    final m = await itemAudio();
    var done = 0;
    var bytes = 0;
    for (final t in m.tracks) {
      if (await isItemReady(t)) {
        done++;
        bytes += t.bytes;
      }
    }
    final phase = done == 0
        ? AdhkarAudioPhase.idle
        : (done == m.tracks.length
            ? AdhkarAudioPhase.ready
            : AdhkarAudioPhase.partial);
    final st = AdhkarAudioState(
      phase: phase,
      doneBytes: bytes,
      totalBytes: m.totalBytes,
      doneFiles: done,
      totalFiles: m.tracks.length,
    );
    itemState.value = st;
    return st;
  }

  static Future<void> startItemDownload() async {
    if (_downloadingItems) return;
    _downloadingItems = true;
    final m = await itemAudio();
    var done = 0;
    var bytes = 0;
    var failed = 0;
    for (final t in m.tracks) {
      final target = await itemFileFor(t);
      if (await isItemReady(t)) {
        done++;
        bytes += t.bytes;
        continue;
      }
      itemState.value = AdhkarAudioState(
        phase: AdhkarAudioPhase.downloading,
        doneBytes: bytes,
        totalBytes: m.totalBytes,
        doneFiles: done,
        totalFiles: m.tracks.length,
        failedFiles: failed,
        currentTitle: t.itemId,
      );
      final ok = await _downloadUrl(t.url, t.bytes, target, onBytes: (delta) {
        itemState.value = AdhkarAudioState(
          phase: AdhkarAudioPhase.downloading,
          doneBytes: bytes + delta,
          totalBytes: m.totalBytes,
          doneFiles: done,
          totalFiles: m.tracks.length,
          failedFiles: failed,
          currentTitle: t.itemId,
        );
      });
      if (!ok) {
        failed++;
        continue;
      }
      done++;
      bytes += t.bytes;
    }
    _downloadingItems = false;
    itemState.value = AdhkarAudioState(
      phase: done == m.tracks.length
          ? AdhkarAudioPhase.ready
          : (done == 0 ? AdhkarAudioPhase.idle : AdhkarAudioPhase.partial),
      doneBytes: bytes,
      totalBytes: m.totalBytes,
      doneFiles: done,
      totalFiles: m.tracks.length,
      failedFiles: failed,
    );
  }

  static Future<bool> _downloadOne(AdhkarAudioChapter c,
      {required void Function(int delta) onBytes}) async {
    return _downloadUrl(c.url, c.bytes, await fileFor(c), onBytes: onBytes);
  }

  static Future<bool> _downloadUrl(String url, int bytes, File target,
      {required void Function(int delta) onBytes}) async {
    final part = File('${target.path}.part');
    for (var attempt = 0; attempt < 2; attempt++) {
      HttpClient? client;
      IOSink? sink;
      try {
        if (await part.exists()) await part.delete();
        client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
        final req = await client.getUrl(Uri.parse(url));
        final res = await req.close();
        if (res.statusCode != 200) {
          client.close(force: true);
          continue;
        }
        sink = part.openWrite();
        var got = 0;
        await for (final chunk in res) {
          if (_cancelled) break;
          sink.add(chunk);
          got += chunk.length;
          onBytes(got);
        }
        await sink.flush();
        await sink.close();
        sink = null;
        client.close();
        if (_cancelled) return false;
        final len = await part.length();
        if ((len - bytes).abs() > 1024) continue;
        if (await target.exists()) await target.delete();
        await part.rename(target.path);
        return true;
      } catch (_) {
        try {
          await sink?.close();
        } catch (_) {}
        client?.close(force: true);
        onBytes(0);
      }
    }
    return false;
  }

  /// للتحقق الحقيقي من التحميل في اختبار شبكة (مش مستخدم في التطبيق).
  @visibleForTesting
  static Future<bool> downloadOneForTest(AdhkarAudioChapter c) =>
      _downloadOne(c, onBytes: (_) {});

  static Future<void> deleteAll() async {
    await stop();
    for (final d in [await _dir(), await _itemsDir()]) {
      if (await d.exists()) {
        await for (final e in d.list()) {
          try {
            await e.delete(recursive: true);
          } catch (_) {}
        }
      }
    }
    await refresh();
    await refreshItems();
  }

  /// المدى الصوتي لذكر معيّن جوه ملف الباب الأصلي (بدون أي قص للملف).
  static List<Map<String, dynamic>>? _ranges;
  static Future<Map<String, dynamic>?> rangeFor(
      String itemId, String? variant) async {
    _ranges ??= (jsonDecode(await rootBundle
            .loadString('assets/adhkar/adhkar_audio_ranges.json'))['ranges']
        as List)
        .cast<Map<String, dynamic>>();
    for (final r in _ranges!) {
      if (r['itemId'] != itemId) continue;
      final v = r['variant'] as String;
      if (v == 'both' || variant == null || v == variant) return r;
    }
    return null;
  }

  /// الحزمة المختارة: صوت واحد بس في المرة. مفيش ذكر بياخد صوته من
  /// الحزمة التانية — لو الذكر مالوش تسجيل في الصوت المختار يبقى ساكت.
  static const String packJumah = 'jumah';
  static const String packDuraihim = 'duraihim';
  static const String _packKey = 'adhkar_audio_pack';
  static final ValueNotifier<String> activePack =
      ValueNotifier<String>(packJumah);

  static Future<void> loadPack() async {
    try {
      final p = await SharedPreferences.getInstance();
      activePack.value = p.getString(_packKey) ?? packJumah;
    } catch (_) {}
  }

  static Future<void> setPack(String pack) async {
    activePack.value = pack;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_packKey, pack);
    } catch (_) {}
  }

  /// الذكر ده له صوت في الحزمة المختارة؟ (من غير أي استعارة من التانية)
  static Future<bool> playableInPack(
      String itemId, String? variant, String pack) async {
    if (pack == packJumah) {
      return isItemAudioReady(itemId, variant);
    }
    final r = await rangeFor(itemId, variant);
    if (r == null) return false;
    final num = int.parse(itemId.split('/')[1].substring(2));
    final c = (await manifest()).byNumber(num);
    return c != null && await isReady(c);
  }

  /// الذكر نفسه: [itemId] زي `hisn/h-027/5`، والباب من رقمه.
  static final ValueNotifier<String?> playingItem = ValueNotifier<String?>(null);

  /// آخر مصدر فعلي اتبعت للمشغّل (مسار الملف أو مسارات السلسلة) + المدى.
  /// للاختبارات بس: بنتأكد بيه إن اللي بيتشغّل هو ملف الحزمة المختارة.
  static String? debugLastSource;
  static int? debugLastClipStartMs;
  static int? debugLastClipEndMs;
  static StreamSubscription<PlayerState>? _sub;

  static Future<bool> playItem(String itemId, String? variant) async {
    // صوت واحد بس: بنشغّل من الحزمة المختارة، ولو الذكر مش فيها بنرجع false
    // ومابناخدش صوته من الحزمة التانية.
    if (activePack.value == packJumah) {
      final m = await itemAudio();
      final t = m.forItem(itemId, variant);
      if (t == null || !await isItemReady(t)) return false;
      return _playFile(await itemFileFor(t), itemId);
    }
    final r = await rangeFor(itemId, variant);
    if (r == null) return false;
    final num = int.parse(itemId.split('/')[1].substring(2));
    return playChapterRange(num, r['startMs'] as int, r['endMs'] as int, itemId);
  }

  static Future<bool> _playFile(File f, String key) async {
    await _sub?.cancel();
    await player.stop();
    debugLastSource = f.path;
    debugLastClipStartMs = null;
    debugLastClipEndMs = null;
    await player.setFilePath(f.path);
    playingNum.value = null;
    playingSequence.value = null;
    playingItem.value = key;
    _sub = player.playerStateStream.listen((ps) {
      if (ps.processingState == ProcessingState.completed) {
        playingItem.value = null;
        player.stop();
      }
    });
    await player.play();
    return true;
  }

  /// تشغيل الصباح أو المساء كامل: ملفات كاملة ورا بعض بالترتيب، من غير قص.
  /// بيرجع false لو أي ذكر في السلسلة ملفه مش متحمّل — عشان ما نسمّيش
  /// الناقص كامل.
  static final ValueNotifier<String?> playingSequence = ValueNotifier<String?>(null);

  /// كل ملفات السلسلة موجودة على القرص؟ (من غير بوابة المطابقة)
  static Future<bool> sequenceFilesReady(
      List<String> itemIds, String? variant) async {
    final m = await itemAudio();
    if (itemIds.isEmpty) return false;
    for (final id in itemIds) {
      final t = m.forItem(id, variant);
      if (t == null || !await isItemReady(t)) return false;
    }
    return true;
  }

  /// التشغيل الكامل بيتاح بس لما الملفات تكون موجودة **و** المطابقة الكاملة
  /// للنص المعروض تكون متأكدة. لحد ما ده يحصل، مفيش زرار ومفيش وعد بالكمال.
  static Future<bool> sequenceReady(List<String> itemIds, String? variant) async {
    if (activePack.value != packJumah) return false;
    final m = await itemAudio();
    if (!m.sequencesVerified) return false;
    return sequenceFilesReady(itemIds, variant);
  }

  static Future<bool> playSequence(
      List<String> itemIds, String? variant, String key) async {
    // السلسلة بتاعة حزمة جمعة بس: مفيش سلسلة بتخلط قارئين.
    if (activePack.value != packJumah) return false;
    final m = await itemAudio();
    if (!m.sequencesVerified) return false;
    if (itemIds.isEmpty) return false;
    final files = <String>[];
    for (final id in itemIds) {
      final t = m.forItem(id, variant);
      if (t == null || !await isItemReady(t)) return false;
      files.add((await itemFileFor(t)).path);
    }
    await _sub?.cancel();
    await player.stop();
    playingItem.value = null;
    playingNum.value = null;
    debugLastSource = files.join('|');
    debugLastClipStartMs = null;
    debugLastClipEndMs = null;
    await player.setAudioSource(ConcatenatingAudioSource(
        children: [for (final p in files) AudioSource.file(p)]));
    playingSequence.value = key;
    _sub = player.playerStateStream.listen((ps) {
      if (ps.processingState == ProcessingState.completed) {
        playingSequence.value = null;
        player.stop();
      }
    });
    await player.play();
    return true;
  }

  /// يشغّل مدى من ملف الباب المتحمّل **زي ما هو** ويقف في آخره. مفيش قص ولا
  /// نسخ ولا تشغيل تلقائي لحاجة بعده.
  static Future<bool> playChapterRange(
      int chapterNum, int startMs, int endMs, String key) async {
    // ملفات الأبواب هي تسجيل باب الدريهم: مابتتشغّلش في حزمة تانية.
    if (activePack.value != packDuraihim) return false;
    if (endMs <= startMs) return false;
    final m = await manifest();
    final c = m.byNumber(chapterNum);
    if (c == null || !await isReady(c)) return false;
    final f = await fileFor(c);
    await _sub?.cancel();
    await player.stop();
    debugLastSource = f.path;
    debugLastClipStartMs = startMs;
    debugLastClipEndMs = endMs;
    await player.setFilePath(f.path);
    await player.setClip(
        start: Duration(milliseconds: startMs),
        end: Duration(milliseconds: endMs));
    playingNum.value = null;
    playingItem.value = key;
    _sub = player.playerStateStream.listen((ps) {
      if (ps.processingState == ProcessingState.completed) {
        playingItem.value = null;
        player.stop();
      }
    });
    await player.play();
    return true;
  }

  /// نسخة التسجيل لكل باب: الباب اللي التسجيل فيه بيقرأ نسخة واحدة بس
  /// (زي ٢٧ = صباح) بيتسجل هنا. اللي مش موجود معناه إن التسجيل ينفع لأي نسخة.
  static Map<String, String>? _chapterVariants;
  static Future<String?> chapterAudioVariant(int num) async {
    if (_chapterVariants == null) {
      final j = jsonDecode(await rootBundle
              .loadString('assets/adhkar/adhkar_audio_ranges.json'))
          as Map<String, dynamic>;
      final raw = j['chapterVariants'];
      _chapterVariants = raw is Map
          ? raw.map((k, v) => MapEntry('$k', '$v'))
          : <String, String>{};
    }
    return _chapterVariants!['$num'];
  }

  /// الباب كله زي ما اتسجل — ملف واحد من أوله لآخره، من غير أي قص.
  static Future<bool> playChapter(int num) async {
    // الباب كله من تسجيل باب الدريهم: مابتشغّلوش في حزمة جمعة حتى لو
    // الملف متحمّل على الجهاز من قبل.
    if (activePack.value != packDuraihim) return false;
    final m = await manifest();
    final c = m.byNumber(num);
    if (c == null || !await isReady(c)) return false;
    final f = await fileFor(c);
    await _sub?.cancel();
    await player.stop();
    await player.setFilePath(f.path);
    playingItem.value = null;
    playingNum.value = num;
    _sub = player.playerStateStream.listen((ps) {
      if (ps.processingState == ProcessingState.completed) {
        playingNum.value = null;
        player.stop();
      }
    });
    await player.play();
    return true;
  }

  /// هل ينفع نشغّل الباب كله في النسخة المعروضة؟ الملف لازم يكون متحمّل،
  /// ولو التسجيل بيقرأ نسخة معيّنة لازم تكون هي المعروضة (مش بنشغّل
  /// نسخة الصباح في تبويب المساء).
  static Future<bool> canPlayChapter(int num, String? variant) async {
    if (activePack.value != packDuraihim) return false;
    final m = await manifest();
    final c = m.byNumber(num);
    if (c == null || !await isReady(c)) return false;
    final v = await chapterAudioVariant(num);
    // 'mixed' = التسجيل فيه أكتر من نسخة في نفس الملف، فمفيش تشغيل كامل
    // منسوب لتبويب واحد.
    if (v == 'mixed') return false;
    return v == null || v == variant;
  }

  static Future<void> stopChapter() async {
    playingNum.value = null;
    await player.stop();
  }

  static Future<void> stopItem() async {
    playingItem.value = null;
    playingNum.value = null;
    await player.stop();
  }

  static Future<void> pause() => player.pause();
  static Future<void> resume() => player.play();
  static Future<void> stop() async {
    playingNum.value = null;
    playingItem.value = null;
    playingSequence.value = null;
    await player.stop();
  }

  /// للاختبارات.
  @visibleForTesting
  static void debugReset() {
    _manifest = null;
    _downloading = false;
    _cancelled = false;
    state.value = AdhkarAudioState.empty;
    playingNum.value = null;
    playingItem.value = null;
    _ranges = null;
    _chapterVariants = null;
    _items = null;
    playingSequence.value = null;
    _downloadingItems = false;
    itemState.value = AdhkarAudioState.empty;
  }
}
