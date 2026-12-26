import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../services/app_state.dart';

class ShareService {
  /// مشاركة إحصائيات نصية منسّقة
  static Future<void> shareText(AppState state) async {
    final info = state.ramadanInfo;
    final text = '''
📖 إحصائياتي في ختمة برو

🌙 اليوم ${info.currentDay} من رمضان
📄 الصفحات المقروءة: ${state.allPages} صفحة
🏆 الختمات المكتملة: ${state.khatmatDone} ختمة
⚡ المعدل اليومي: ${state.avgPages} صفحة/يوم
📊 نسبة الإنجاز: ${state.monthlyPct.toStringAsFixed(1)}%
📅 أيام مسجّلة: ${state.savedDaysCount} يوم

جعل الله قراءتي وقراءتكم في ميزان الحسنات 🤲

#رمضان #ختم_القرآن #ختمة_برو'''.trim();

    await Share.share(text, subject: 'إحصائياتي في ختمة برو 📖');
  }

  /// مشاركة البطاقة كصورة PNG عالية الجودة
  static Future<void> shareImage({
    required BuildContext context,
    required AppState state,
    required GlobalKey repaintKey,
  }) async {
    try {
      final boundary = repaintKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) {
        await shareText(state);
        return;
      }
      // Capture at 3x for high resolution
      final image    = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) { await shareText(state); return; }

      final dir  = await getTemporaryDirectory();
      final file = File('${dir.path}/khatma_stats_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(byteData.buffer.asUint8List());

      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'image/png')],
        text: 'إحصائياتي في ختمة برو 📖🌙\n#رمضان #ختم_القرآن #ختمة_برو',
        subject: 'ختمة برو — إحصائياتي',
      );
    } catch (e) {
      // Fallback to text if image capture fails
      await shareText(state);
    }
  }
}
