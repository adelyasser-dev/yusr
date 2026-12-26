import 'package:flutter/services.dart';

/// اهتزاز الغلط في التسميع.
///
/// [HapticFeedback] في فلاتر بيروح على performHapticFeedback، وده بيتأثر
/// بإعداد «اهتزاز اللمس» في النظام وبيبقى ميّت على أجهزة كتير — وآدل قال
/// «مفيش اهتزاز» على ١.١٣٫١٩. فبقينا نضرب الـVibrator مباشرة، والـ
/// HapticFeedback بقي fallback لو الجهاز ماعندوش هزّاز.
class TasmeeHaptics {
  TasmeeHaptics._();

  static const MethodChannel _ch = MethodChannel('com.khatma.pro/haptics');

  /// حركة غلط: قصيرة وخفيفة.
  static const int minorMs = 35;

  /// كلمة غلط: أطول شوية وواضحة.
  static const int wrongMs = 70;

  /// آية ناقصة (المحرك خلّص والكلام مكمّلش).
  static const int missingMs = 110;

  /// بيرجع true لو الجهاز اهتز فعلاً.
  static Future<bool> buzz(int ms) async {
    try {
      final ok = await _ch.invokeMethod<bool>('buzz', <String, dynamic>{
        'ms': ms,
        'amplitude': ms >= missingMs ? 200 : (ms >= wrongMs ? 180 : 120),
      });
      if (ok == true) return true;
    } catch (_) {
      // القناة مش موجودة (اختبار/منصة تانية) — بنكمّل للـfallback.
    }
    await HapticFeedback.mediumImpact();
    return false;
  }
}
