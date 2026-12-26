import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_icons.dart';
import '../../core/utils/arabic_numbers.dart';

/// شريط حالة التشغيل في شاشة التذكير: تقدّم حقيقي، ووقت، وزرار.
///
/// مكوّن عرض بس (مفيش مشغّل جواه)، فبيترسم في الاختبار بقيم ثابتة وبيبان
/// بنفس الشكل اللي المستخدم هيشوفه. الحالة بتتحسب من [position] و[duration]
/// و[completed]، مش من شكل ثابت.
class PlaybackBar extends StatelessWidget {
  final Duration position;
  final Duration duration;
  final bool playing;

  /// خلص المقطع: الشريط بيقف على الآخر والزرار بيبقى «أعد».
  final bool completed;

  /// لو المشغّل رفض الملف: بنقولها بالعربي بدل شريط ميت.
  final String? error;

  final VoidCallback onPlayPause;
  final VoidCallback onReplay;
  final VoidCallback? onRetry;

  const PlaybackBar({
    super.key,
    required this.position,
    required this.duration,
    required this.playing,
    required this.completed,
    required this.onPlayPause,
    required this.onReplay,
    this.error,
    this.onRetry,
  });

  static String clock(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return arStr('$m:${s.toString().padLeft(2, '0')}');
  }

  double get progress {
    if (duration.inMilliseconds <= 0) return 0;
    final v = position.inMilliseconds / duration.inMilliseconds;
    return v.clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final err = error;
    if (err != null) {
      return Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          AppIcon(AppIcons.alertTriangle, size: 15, color: AppColors.warning),
          const SizedBox(width: 8),
          Flexible(
            child: Text(err,
                textAlign: TextAlign.center,
                style: AppTextStyles.caption
                    .copyWith(fontSize: 12, height: 1.6)),
          ),
        ]),
        if (onRetry != null) ...[
          const SizedBox(height: 8),
          TextButton(
            onPressed: onRetry,
            child: Text('حاول تاني',
                style: TextStyle(color: AppColors.gold, fontSize: 12)),
          ),
        ],
      ]);
    }

    final done = completed || (duration > Duration.zero && position >= duration);
    return Column(children: [
      // شريط رفيع: ٤ نقط ارتفاع، زي أي مؤشر تقدّم في التطبيق.
      ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: LinearProgressIndicator(
          value: done ? 1 : progress,
          minHeight: 4,
          backgroundColor: AppColors.border,
          valueColor: AlwaysStoppedAnimation<Color>(AppColors.gold),
        ),
      ),
      const SizedBox(height: 10),
      Row(children: [
        // «من» بدل الشرطة: رقمين جنب بعض بشرطة في سطر RTL بيتقلبوا
        // بصريًا، والقاري بيقرا الوقت مقلوب.
        Text(
          '${clock(done ? duration : position)} من ${clock(duration)}',
          style: AppTextStyles.caption.copyWith(fontSize: 12),
        ),
        const Spacer(),
        if (done)
          TextButton.icon(
            key: const Key('reminder-replay'),
            onPressed: onReplay,
            icon: AppIcon(AppIcons.rotateCcw, size: 16, color: AppColors.gold),
            label: Text('أعد',
                style: TextStyle(color: AppColors.gold, fontSize: 13)),
          )
        else
          IconButton(
            key: const Key('reminder-play-pause'),
            onPressed: onPlayPause,
            icon: AppIcon(playing ? AppIcons.pause : AppIcons.play,
                size: 22, color: AppColors.gold),
          ),
      ]),
    ]);
  }
}
