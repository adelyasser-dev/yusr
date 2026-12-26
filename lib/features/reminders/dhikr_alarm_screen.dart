import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_icons.dart';
import '../../core/utils/arabic_numbers.dart';
import '../adhkar/adhkar_audio_service.dart';
import 'playback_bar.dart';
import 'reminder_audio.dart';

/// شاشة التذكير: بتفتح مع التنبيه وبتشغّل تسجيل ذكر بصوت قارئ — مش نغمة.
///
/// من فين الصوت؟ بالترتيب:
///  ١. خانة `assets/reminder_audio/manifest.json` (تسجيلات صاحب التطبيق).
///  ٢. صوت الأذكار اللي المستخدم نزّله بالفعل (لو الخانة فاضية).
///  ٣. مفيش: بنقولها صريحة، ومابنشغّلش نغمة ونسميها ذكر.
///
/// الصوت بيتظبط على ستريم المنبه (USAGE_ALARM) عشان يسمع والتليفون صامت.
class DhikrAlarmScreen extends StatefulWidget {
  /// دور التسجيل في الخانة: `dhikr` أو `salawat`.
  final String role;

  /// للاختبار: بنثبّت السطر اللي بيتعرض بدل ما نختار.
  @visibleForTesting
  static String? debugForceClipId;

  /// للاختبار: من غير تشغيل صوت (مفيش مشغّل في بيئة الاختبار).
  @visibleForTesting
  static bool debugNoAudio = false;

  /// للاختبار: بنثبّت حالة التشغيل عشان نرسم «شغّال في النص» و«خلص».
  @visibleForTesting
  static ({Duration position, Duration duration, bool playing})? debugPlayback;

  /// المقطع اللي اتبعت مع التنبيه — الشاشة بتعرضه هو، مش تختار واحد تاني.
  final String clipId;

  const DhikrAlarmScreen({super.key, this.role = 'dhikr', this.clipId = ''});

  @override
  State<DhikrAlarmScreen> createState() => _DhikrAlarmScreenState();
}

class _DhikrAlarmScreenState extends State<DhikrAlarmScreen> {
  ReminderAudioClip? _clip;
  bool _checked = false;

  /// المشغّل رفض الملف: بنقولها على الشاشة بدل شريط ميت.
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    if (!DhikrAlarmScreen.debugNoAudio) AdhkarAudioService.player.stop();
    super.dispose();
  }

  Future<void> _start() async {
    // سطر واحد بيتختار لكل تنبيه، ومابيتكررش اللي قبله.
    ReminderAudioClip? clip;
    final forced = (DhikrAlarmScreen.debugForceClipId ?? '').isNotEmpty
        ? DhikrAlarmScreen.debugForceClipId!
        : widget.clipId;
    if (forced.isNotEmpty) {
      for (final c in await ReminderAudio.forRole(widget.role)) {
        if (c.id == forced) {
          clip = c;
          break;
        }
      }
    }
    clip ??= await ReminderAudio.pickFor(widget.role);
    final chosen = clip;
    if (chosen == null) {
      if (!mounted) return;
      setState(() {
        _checked = true;
        _failed = true;
      });
      return;
    }

    // النص بيتعرض فورًا، والصوت بيجي بعده.
    if (!mounted) return;
    setState(() {
      _clip = chosen;
      _checked = true;
    });

    if (DhikrAlarmScreen.debugNoAudio) return;
    await _play(chosen);
  }

  Future<void> _play(ReminderAudioClip clip) async {
    // ستريم المنبه: من غيره الصوت بيروح على ستريم الميديا، والصامت بيسكته.
    try {
      final session = await AudioSession.instance
          .timeout(const Duration(seconds: 2));
      await session
          .configure(const AudioSessionConfiguration(
            androidAudioAttributes: AndroidAudioAttributes(
              contentType: AndroidAudioContentType.sonification,
              usage: AndroidAudioUsage.alarm,
            ),
            androidAudioFocusGainType: AndroidAudioFocusGainType.gainTransient,
          ))
          .timeout(const Duration(seconds: 2));
    } catch (_) {}
    try {
      final player = AdhkarAudioService.player;
      await player.setAsset(clip.assetPath);
      if (!mounted) return;
      setState(() => _failed = false);
      await player.play();
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  Future<void> _toggle() async {
    final player = AdhkarAudioService.player;
    try {
      if (player.playing) {
        await player.pause();
      } else {
        await player.play();
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _replay() async {
    final clip = _clip;
    if (clip == null) return;
    try {
      await AdhkarAudioService.player.seek(Duration.zero);
      await AdhkarAudioService.player.play();
    } catch (_) {
      await _play(clip);
    }
  }

  @override
  Widget build(BuildContext context) {
    final clip = _clip;
    final forced = DhikrAlarmScreen.debugPlayback;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.bg,
        appBar: AppBar(
          backgroundColor: AppColors.bg,
          title: Text(widget.role == 'salawat' ? 'الصلاة على النبي' : 'ذكر',
              style: AppTextStyles.headline3),
        ),
        body: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // الذكر هو أكبر حاجة على الشاشة.
              Text(
                clip?.title ?? '',
                textAlign: TextAlign.center,
                style: AppTextStyles.quran(
                    size: 30, color: AppColors.textPrimary, height: 1.7),
              ),
              const SizedBox(height: 28),
              if (!_checked)
                const Center(child: CircularProgressIndicator())
              else if (clip == null || _failed)
                PlaybackBar(
                  position: Duration.zero,
                  duration: Duration.zero,
                  playing: false,
                  completed: false,
                  onPlayPause: () {},
                  onReplay: () {},
                  error: clip == null
                      ? 'مفيش تسجيل ذكر في التطبيق لسه'
                      : 'مش قادر أشغّل التسجيل على الجهاز ده',
                  onRetry: clip == null ? null : () => _play(clip),
                )
              else if (forced != null)
                PlaybackBar(
                  position: forced.position,
                  duration: forced.duration,
                  playing: forced.playing,
                  completed: false,
                  onPlayPause: () {},
                  onReplay: () {},
                )
              else
                StreamBuilder<Duration>(
                  stream: AdhkarAudioService.player.positionStream,
                  builder: (context, posSnap) {
                    final pos = posSnap.data ?? Duration.zero;
                    return StreamBuilder<Duration?>(
                      stream: AdhkarAudioService.player.durationStream,
                      builder: (context, durSnap) {
                        final dur = durSnap.data ??
                            Duration(seconds: clip.durationSeconds);
                        return StreamBuilder<bool>(
                          stream: AdhkarAudioService.player.playingStream,
                          builder: (context, playSnap) {
                            final playing = playSnap.data ?? false;
                            return PlaybackBar(
                              position: pos,
                              duration: dur,
                              playing: playing,
                              completed:
                                  dur > Duration.zero && pos >= dur && !playing,
                              onPlayPause: _toggle,
                              onReplay: _replay,
                            );
                          },
                        );
                      },
                    );
                  },
                ),
              const Spacer(),
              ElevatedButton(
                onPressed: () async {
                  if (!DhikrAlarmScreen.debugNoAudio) {
                    await AdhkarAudioService.player.stop();
                  }
                  if (!mounted) return;
                  Navigator.of(context).maybePop();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.gold,
                  foregroundColor: AppColors.bg,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: Text(arStr('تم'),
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
