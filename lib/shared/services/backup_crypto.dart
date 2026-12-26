import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

/// تشفير نسخة احتياطية بكلمة سر اختيارية.
///
/// الملف المشفّر يفضل JSON، وفيه هيدر واضح بيقول إنه مشفّر وإصداره،
/// عشان الاستيراد يعرف يطلب كلمة السر بدل ما يرفض الملف.
///
/// - الاشتقاق: PBKDF2-HMAC-SHA256، ٢١٠ ألف دورة، ملح عشوائي ١٦ بايت.
/// - التشفير: AES-256-GCM، نونس عشوائي ١٢ بايت، تاج ١٦ بايت.
/// - كلمة السر مش بتتخزن في أي مكان، ومفيش أي طريقة لاسترجاعها.
class BackupCrypto {
  static const String format = 'yusr-backup-enc';
  static const int version = 1;
  static const int iterations = 210000;
  static const int saltLen = 16;
  static const int nonceLen = 12;
  static const int tagBits = 128;

  /// الملف ده مشفّر؟
  static bool isEncrypted(String raw) {
    try {
      final d = jsonDecode(raw);
      return d is Map && d['encrypted'] == true && d['format'] == format;
    } catch (_) {
      return false;
    }
  }

  /// بيشفّر نص النسخة ويرجّع ملف JSON جاهز للحفظ.
  static String encrypt(String plaintext, String password) {
    final rnd = Random.secure();
    final salt = Uint8List.fromList(
        List<int>.generate(saltLen, (_) => rnd.nextInt(256)));
    final nonce = Uint8List.fromList(
        List<int>.generate(nonceLen, (_) => rnd.nextInt(256)));
    final key = _derive(password, salt, iterations);

    final gcm = GCMBlockCipher(AESEngine())
      ..init(
          true,
          AEADParameters(KeyParameter(key), tagBits, nonce, Uint8List(0)));
    final out = gcm.process(Uint8List.fromList(utf8.encode(plaintext)));

    return const JsonEncoder.withIndent('  ').convert({
      'app': 'khatma_pro',
      'encrypted': true,
      'format': format,
      'version': version,
      'kdf': 'PBKDF2-HMAC-SHA256',
      'iterations': iterations,
      'salt': base64Encode(salt),
      'cipher': 'AES-256-GCM',
      'nonce': base64Encode(nonce),
      'tagBits': tagBits,
      'data': base64Encode(out),
    });
  }

  /// بيفك التشفير ويرجّع نص النسخة الأصلي.
  /// كلمة سر غلط بترمي [BackupPasswordException]، وملف تالف بترمي
  /// [FormatException] — والحالتين قبل أي كتابة على بيانات المستخدم.
  static String decrypt(String raw, String password) {
    Map<String, dynamic> d;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('الملف مش نسخة احتياطية صالحة');
      }
      d = decoded;
    } catch (e) {
      throw const FormatException('الملف مش نسخة احتياطية صالحة');
    }
    if (d['format'] != format) {
      throw const FormatException('الملف مش نسخة مشفّرة معروفة');
    }
    if (d['version'] != version) {
      throw FormatException('إصدار النسخة المشفّرة مش مدعوم: ${d['version']}');
    }
    final Uint8List salt, nonce, data;
    final int iters;
    try {
      salt = base64Decode(d['salt'] as String);
      nonce = base64Decode(d['nonce'] as String);
      data = base64Decode(d['data'] as String);
      iters = d['iterations'] as int;
    } catch (_) {
      throw const FormatException('النسخة المشفّرة ناقصة أو تالفة');
    }
    if (salt.length != saltLen || nonce.length != nonceLen || data.length <= 16) {
      throw const FormatException('النسخة المشفّرة ناقصة أو تالفة');
    }

    final key = _derive(password, salt, iters);
    final gcm = GCMBlockCipher(AESEngine())
      ..init(false,
          AEADParameters(KeyParameter(key), tagBits, nonce, Uint8List(0)));
    Uint8List plain;
    try {
      plain = gcm.process(data);
    } catch (_) {
      // فشل التاج = كلمة سر غلط أو ملف متعدّل.
      throw const BackupPasswordException();
    }
    try {
      return utf8.decode(plain);
    } catch (_) {
      throw const FormatException('النسخة المشفّرة تالفة');
    }
  }

  /// نفس التشفير برّه الـ isolate الرئيسي: PBKDF2 بياخد حوالي ثانيتين،
  /// ومش عايزين الشاشة تتجمّد في الوقت ده.
  static Future<String> encryptAsync(String plaintext, String password) =>
      compute(_encryptTask, <String>[plaintext, password]);

  /// نفس الفك برّه الـ isolate الرئيسي.
  static Future<String> decryptAsync(String raw, String password) =>
      compute(_decryptTask, <String>[raw, password]);

  static Uint8List _derive(String password, Uint8List salt, int iters) {
    final k = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
      ..init(Pbkdf2Parameters(salt, iters, 32));
    return k.process(Uint8List.fromList(utf8.encode(password)));
  }
}

String _encryptTask(List<String> args) => BackupCrypto.encrypt(args[0], args[1]);

String _decryptTask(List<String> args) => BackupCrypto.decrypt(args[0], args[1]);

/// كلمة السر غلط. رسالة واضحة للمستخدم، ومفيش أي بيانات اتغيّرت.
class BackupPasswordException implements Exception {
  const BackupPasswordException();
  @override
  String toString() => 'كلمة السر غلط، والبيانات زي ما هي';
}
