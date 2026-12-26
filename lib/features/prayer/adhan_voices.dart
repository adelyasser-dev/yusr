import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pointycastle/digests/sha256.dart';

/// أصوات المؤذنين اللي بتتنزّل عند الطلب.
///
/// القرار: الأصوات **مش جوه الـAPK**. الفهرس (اسم، نوع، مدة، حجم، بصمة) بيتحمّل
/// من الموقع مرة، والمستخدم ينزّل الصوت اللي يختاره مرة واحدة، وبعدها بيتشغّل
/// أوفلاين من الملف على الجهاز. نفس مسار موديل التسميع بالظبط.
class AdhanVoices {
  AdhanVoices._();

  /// فهرس الأصوات على موقع التطبيق.
  static const String catalogUrl =
      'https://yusr-quran.pages.dev/audio/adhan/index.json';

  /// نسخة الفهرس محفوظة على الجهاز عشان الشاشة تشتغل من غير نت بعد أول مرة.
  static const String _catalogFile = 'catalog.json';

  static final ValueNotifier<List<AdhanVoice>> voices =
      ValueNotifier<List<AdhanVoice>>(const <AdhanVoice>[]);

  static Future<Directory> _dir() async {
    final base = await getApplicationSupportDirectory();
    final d = Directory('${base.path}/adhan_voices');
    if (!d.existsSync()) d.createSync(recursive: true);
    return d;
  }

  static Future<File> _file(String name) async =>
      File('${(await _dir()).path}/$name');

  /// بيحمّل الفهرس: من الشبكة لو ممكن، وإلا من النسخة المحفوظة.
  /// بيرجّع قائمة فاضية لو مفيش ولا حاجة (أول تشغيل من غير نت).
  /// فهرس بديل للتستات والرندر — مش بيتقرا في التطبيق العادي.
  @visibleForTesting
  static List<AdhanVoice>? debugCatalog;

  static Future<List<AdhanVoice>> loadCatalog({bool force = false}) async {
    if (debugCatalog != null) {
      voices.value = debugCatalog!;
      return debugCatalog!;
    }
    final cached = await _readCachedCatalog();
    if (!force && cached.isNotEmpty) {
      voices.value = cached;
      return cached;
    }
    try {
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 20)
        // بعض شبكات الحماية بترفض الطلبات من غير User-Agent معروف.
        ..userAgent = 'YusrApp (Flutter)';
      final res = await (await client.getUrl(Uri.parse(catalogUrl))).close();
      if (res.statusCode == 200) {
        final text = await res.transform(utf8.decoder).join();
        final list = parseCatalog(text);
        if (list.isNotEmpty) {
          await _writeCachedCatalog(text);
          voices.value = list;
          client.close(force: true);
          return list;
        }
      }
      client.close(force: true);
    } catch (_) {
      // مفيش نت: بنكمل بالنسخة المحفوظة.
    }
    voices.value = cached;
    return cached;
  }

  static List<AdhanVoice> parseCatalog(String json) {
    try {
      final raw = jsonDecode(json);
      final list = raw is Map ? raw['voices'] : raw;
      if (list is! List) return const <AdhanVoice>[];
      final out = <AdhanVoice>[];
      for (final v in list) {
        if (v is! Map) continue;
        final voice = AdhanVoice.fromJson(v.cast<String, dynamic>());
        if (voice != null) out.add(voice);
      }
      return out;
    } catch (_) {
      return const <AdhanVoice>[];
    }
  }

  static Future<List<AdhanVoice>> _readCachedCatalog() async {
    try {
      final f = await _file(_catalogFile);
      if (!f.existsSync()) return const <AdhanVoice>[];
      return parseCatalog(f.readAsStringSync());
    } catch (_) {
      return const <AdhanVoice>[];
    }
  }

  static Future<void> _writeCachedCatalog(String text) async {
    try {
      final f = await _file(_catalogFile);
      f.writeAsStringSync(text);
    } catch (_) {}
  }

  static String fileNameOf(AdhanVoice v) => '${v.id}.mp3';

  static Future<String?> localPath(AdhanVoice v) async {
    try {
      final f = await _file(fileNameOf(v));
      if (!f.existsSync()) return null;
      return f.lengthSync() == v.bytes ? f.path : null;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> isDownloaded(AdhanVoice v) async =>
      await localPath(v) != null;

  /// ينزّل الصوت ويتحقق من الحجم والبصمة. بيرجّع null لو نجح، أو سبب الفشل.
  static Future<String?> download(
    AdhanVoice v, {
    void Function(int received, int total)? onProgress,
  }) async {
    final target = await _file(fileNameOf(v));
    final tmp = File('${target.path}.part');
    HttpClient? client;
    try {
      if (tmp.existsSync()) tmp.deleteSync();
      client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 30)
        ..userAgent = 'YusrApp (Flutter)';
      final res = await (await client.getUrl(Uri.parse(v.url))).close();
      if (res.statusCode != 200) return 'السيرفر رجّع ${res.statusCode}';
      final total = res.contentLength > 0 ? res.contentLength : v.bytes;
      final sink = tmp.openWrite();
      var received = 0;
      onProgress?.call(0, total);
      await for (final chunk in res) {
        sink.add(chunk);
        received += chunk.length;
        onProgress?.call(received, total);
      }
      await sink.flush();
      await sink.close();

      if (received != v.bytes) {
        tmp.deleteSync();
        return 'الملف ناقص: $received من ${v.bytes} بايت';
      }
      if (sha256Of(tmp) != v.sha256) {
        tmp.deleteSync();
        return 'بصمة الملف مش مطابقة';
      }
      if (target.existsSync()) target.deleteSync();
      tmp.renameSync(target.path);
      return null;
    } catch (e) {
      try {
        if (tmp.existsSync()) tmp.deleteSync();
      } catch (_) {}
      return 'التنزيل وقف: $e';
    } finally {
      client?.close(force: true);
    }
  }

  /// بصمة الملف بنفس طريقة موديل التسميع.
  static String sha256Of(File f) {
    final d = SHA256Digest();
    final bytes = f.readAsBytesSync();
    d.update(bytes, 0, bytes.length);
    final out = Uint8List(d.digestSize);
    d.doFinal(out, 0);
    final b = StringBuffer();
    for (final x in out) {
      b.write(x.toRadixString(16).padLeft(2, '0'));
    }
    return b.toString();
  }

  static Future<void> delete(AdhanVoice v) async {
    try {
      final f = await _file(fileNameOf(v));
      if (f.existsSync()) f.deleteSync();
      final part = File('${f.path}.part');
      if (part.existsSync()) part.deleteSync();
    } catch (_) {}
  }
}

enum AdhanVoiceKind { adhan, fajr, iqama }

class AdhanVoice {
  final String id;

  /// الاسم زي ما هو في المصدر (مؤذن أو مكان).
  final String label;
  final AdhanVoiceKind kind;

  /// مدة التسجيل بالثواني.
  final int seconds;

  /// حجم الملف بالبايت — بيتحقق منه بعد التنزيل.
  final int bytes;
  final String sha256;

  /// رابط الملف المباشر.
  final String url;

  const AdhanVoice({
    required this.id,
    required this.label,
    required this.kind,
    required this.seconds,
    required this.bytes,
    required this.sha256,
    required this.url,
  });

  static AdhanVoice? fromJson(Map<String, dynamic> j) {
    final id = (j['id'] as String?)?.trim() ?? '';
    final label = (j['label'] as String?)?.trim() ?? '';
    final url = (j['url'] as String?)?.trim() ?? '';
    final sha = (j['sha256'] as String?)?.trim() ?? '';
    final bytes = (j['bytes'] as num?)?.toInt() ?? 0;
    final seconds = (j['seconds'] as num?)?.toInt() ?? 0;
    final kind = switch ((j['kind'] as String?)?.toLowerCase()) {
      'fajr' => AdhanVoiceKind.fajr,
      'iqama' => AdhanVoiceKind.iqama,
      _ => AdhanVoiceKind.adhan,
    };
    if (id.isEmpty || url.isEmpty || bytes <= 0 || sha.length != 64) return null;
    return AdhanVoice(
      id: id,
      label: label.isEmpty ? id : label,
      kind: kind,
      seconds: seconds,
      bytes: bytes,
      sha256: sha,
      url: url,
    );
  }
}
