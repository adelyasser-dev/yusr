import 'package:flutter/services.dart';

/// تسجيل التلاوة عبر الميكروفون — كله على الجهاز.
///
/// الفشل بيرجع false/null بدل ما يرمي، عشان الشاشة تقول «مش قادر أسجّل»
/// بدل ما تقع. لو الإذن مرفوض، العلامات والتقارير بتفضل شغالة.
class TasmeeRecorder {
  TasmeeRecorder._();

  static const MethodChannel _channel = MethodChannel('com.khatma.pro/tasmee');

  static Future<bool> hasPermission() async {
    try {
      return await _channel.invokeMethod<bool>('hasPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> requestPermission() async {
    try {
      return await _channel.invokeMethod<bool>('requestPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> start(String id) async {
    try {
      return await _channel.invokeMethod<bool>('start', {'id': id}) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// بيرجّع (المسار، الثواني) أو null لو التسجيل فشل/كان قصير جدًا.
  static Future<({String path, int seconds})?> stop() async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>('stop');
      if (raw == null) return null;
      final path = raw['path'] as String?;
      final seconds = (raw['seconds'] as num?)?.toInt() ?? 0;
      if (path == null || path.isEmpty) return null;
      return (path: path, seconds: seconds);
    } catch (_) {
      return null;
    }
  }

  static Future<void> cancel() async {
    try {
      await _channel.invokeMethod<void>('cancel');
    } catch (_) {}
  }

  static Future<bool> delete(String path) async {
    try {
      return await _channel.invokeMethod<bool>('delete', {'path': path}) ?? false;
    } catch (_) {
      return false;
    }
  }
}
