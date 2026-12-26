import 'package:flutter/services.dart';

/// Triggers home screen widget refresh after saving data
class HomeWidgetService {
  static const _channel = MethodChannel('com.khatma.pro/widget');

  static Future<void> update() async {
    try {
      await _channel.invokeMethod('updateWidget');
    } catch (_) {
      // Widget updates automatically every 30 min even without this
    }
  }
}
