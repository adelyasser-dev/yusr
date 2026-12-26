import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pointycastle/digests/sha256.dart';


/// ملفات محرّك التسميع الجديد (Golden-Quran tasmee-engine): الموديل وجدول الكلمات.
///
/// القرار (آدل): **مش جوه الـAPK**. بينزلوا مرة واحدة عند أول استخدام، وبعدها
/// مفيش أي طلب شبكة أبدًا — المحرك بيشتغل جوّه التطبيق على الملفين دول.
///
/// كل حاجة في مكان واحد هنا: الروابط والأحجام والبصمات. لو الرابط اتغيّر،
/// بيتغيّر من [baseUrl] وبس.
class TasmeeEngineFiles {
  TasmeeEngineFiles._();

  /// مكان الملفين على موقع التطبيق.
  static const String baseUrl = 'https://yusr-quran.pages.dev/models/tasmee/';

  static const String modelName = 'model.tsm';
  static const String spansName = 'word_spans.json';

  static const int modelBytes = 24594952;
  static const String modelSha256 =
      '5ffe9f58cff84f2013611c6b760b67191c968f959b7104565f340abfe138994c';

  static const int spansBytes = 1754195;
  static const String spansSha256 =
      '6a34e4f826dbb4e8e983a1f41065dff69b8dd2248cb14b37ba57bd505219cf2a';

  static String get modelUrl => '$baseUrl$modelName';
  static String get spansUrl => '$baseUrl$spansName';

  /// آخر حالة معروفة للواجهة.
  static final ValueNotifier<TasmeeEngineState> state =
      ValueNotifier<TasmeeEngineState>(TasmeeEngineState.unknown);

  static Future<Directory> _dir() async {
    final base = await getApplicationSupportDirectory();
    final d = Directory('${base.path}/tasmee_engine');
    if (!d.existsSync()) d.createSync(recursive: true);
    return d;
  }

  static Future<File> _file(String name) async =>
      File('${(await _dir()).path}/$name');

  /// مسار الموديل لو موجود وبالحجم الصح، وإلا null.
  static Future<String?> modelPath() async {
    final f = await _file(modelName);
    if (!f.existsSync()) return null;
    return await f.length() == modelBytes ? f.path : null;
  }

  /// مسار جدول الكلمات لو موجود، وإلا null (المكتبة بترجع للأصول في الحالة دي).
  static Future<String?> spansPath() async {
    final f = await _file(spansName);
    if (!f.existsSync()) return null;
    return await f.length() == spansBytes ? f.path : null;
  }

  static Future<bool> isInstalled() async {
    final ok = await modelPath() != null;
    state.value = ok
        ? TasmeeEngineState.installed
        : TasmeeEngineState.notInstalled;
    return ok;
  }

  /// ينزّل اللي ناقص (الموديل وجدول الكلمات). بيرجع المسارين أو رسالة فشل.
  static Future<TasmeeEngineResult> ensure({
    void Function(int received, int total)? onProgress,
  }) async {
    try {
      state.value = TasmeeEngineState.downloading;
      final dir = await _dir();
      final model = File('${dir.path}/$modelName');
      final spans = File('${dir.path}/$spansName');

      if (!_ok(model, modelBytes)) {
        final r = await _download(modelUrl, model, modelBytes, modelSha256,
            onProgress);
        if (r != null) return TasmeeEngineResult.failed('الموديل: $r');
      }
      if (!_ok(spans, spansBytes)) {
        final r = await _download(
            spansUrl, spans, spansBytes, spansSha256, null);
        if (r != null) return TasmeeEngineResult.failed('جدول الكلمات: $r');
      }
      state.value = TasmeeEngineState.installed;
      return TasmeeEngineResult.ok(model.path, spans.path);
    } catch (e) {
      state.value = TasmeeEngineState.notInstalled;
      return TasmeeEngineResult.failed('التنزيل وقف: $e');
    }
  }

  /// بصمة الملف — نفس الطريقة اللي في موديل التسميع القديم.
  static String _sha256(File f) {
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

  static bool _ok(File f, int bytes) =>
      f.existsSync() && f.lengthSync() == bytes;

  /// بيرجّع null لو نجح، أو سبب الفشل.
  static Future<String?> _download(
    String url,
    File target,
    int bytes,
    String sha256,
    void Function(int received, int total)? onProgress,
  ) async {
    HttpClient? client;
    final tmp = File('${target.path}.part');
    try {
      if (tmp.existsSync()) tmp.deleteSync();
      client = HttpClient()..connectionTimeout = const Duration(seconds: 30);
      final res = await (await client.getUrl(Uri.parse(url))).close();
      if (res.statusCode != 200) return 'السيرفر رجّع ${res.statusCode}';
      final total = res.contentLength > 0 ? res.contentLength : bytes;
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

      if (received != bytes) {
        tmp.deleteSync();
        return 'الملف ناقص: $received من $bytes بايت';
      }
      if (_sha256(tmp) != sha256) {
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

  /// مسح الملفين. التسميع بيقف لحد ما ينزلوا تاني.
  static Future<void> delete() async {
    try {
      for (final name in <String>[modelName, spansName]) {
        final f = await _file(name);
        if (f.existsSync()) f.deleteSync();
        final part = File('${f.path}.part');
        if (part.existsSync()) part.deleteSync();
      }
    } catch (_) {}
    state.value = TasmeeEngineState.notInstalled;
  }
}

enum TasmeeEngineState { unknown, notInstalled, downloading, installed }

class TasmeeEngineResult {
  final String? modelPath;
  final String? spansPath;
  final String? error;
  const TasmeeEngineResult.ok(this.modelPath, this.spansPath) : error = null;
  const TasmeeEngineResult.failed(this.error)
      : modelPath = null,
        spansPath = null;
  bool get ok => error == null;
}
