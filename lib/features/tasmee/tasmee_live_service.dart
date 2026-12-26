import 'dart:async';

import 'package:flutter/services.dart';

import 'tasmee_live_words.dart';

/// جسر محرّك التسميع الحقيقي (Golden-Quran tasmee-engine) مع دارت.
///
/// الكوتلن هو اللي بيفتح الميكروفون ويغذّي المحرك، ودارت بيبعت كلمات المقطع
/// قبل التشغيل وبيستقبل حالة كل كلمة وهي بتتقرا. مفيش أي نت ومفيش أي حساب:
/// الموديل ملف على الجهاز والمحرك بيشتغل جوّه التطبيق.
class TasmeeLiveService {
  TasmeeLiveService._();

  static const MethodChannel _method =
      MethodChannel('com.khatma.pro/tasmee_live');
  static const EventChannel _events =
      EventChannel('com.khatma.pro/tasmee_live/events');

  static StreamSubscription<dynamic>? _sub;
  static final StreamController<TasmeeLiveEvent> _out =
      StreamController<TasmeeLiveEvent>.broadcast();
  static bool _attached = false;

  /// أحداث المحرك: تقدّم الحكم، أو إنه سمع، أو خطأ، أو مستوى الصوت.
  static Stream<TasmeeLiveEvent> get events => _out.stream;

  static void _attach() {
    if (_attached) return;
    _attached = true;
    _sub = _events.receiveBroadcastStream().listen((raw) {
      if (raw is! Map) return;
      final type = raw['type'] as String?;
      if (type == 'progress') {
        _out.add(TasmeeLiveProgress.fromMap(raw));
      } else if (type == 'level') {
        _out.add(TasmeeLiveLevel(
          level: (raw['level'] as num?)?.toDouble() ?? 0,
          speech: raw['speech'] == true,
        ));
      } else if (type == 'listening') {
        _out.add(const TasmeeLiveListening());
      } else if (type == 'complete') {
        _out.add(const TasmeeLiveComplete());
      } else if (type == 'error') {
        _out.add(TasmeeLiveError(raw['message'] as String? ?? ''));
      }
    });
  }

  /// يبدأ التسميع لمقطع من الآيات. [ayahs] كلمات كل آية بالترتيب.
  ///
  /// بيرجع false لو الموديل مش موجود على الجهاز أو المحرك رفض يبدأ.
  static Future<bool> start({
    required int sura,
    required int first,
    required List<List<String>> ayahs,
    required String modelPath,
    String? spansPath,
  }) async {
    _attach();
    try {
      return await _method.invokeMethod<bool>('start', <String, dynamic>{
        'sura': sura,
        'first': first,
        'ayahs': ayahs,
        'modelPath': modelPath,
        'spansPath': spansPath,
      }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// هل الجهاز يقدر يشغّل المحرك؟ (المكتبة عايزة أندرويد 24+ والتطبيق شغال من 21.)
  static Future<bool> supported() async {
    try {
      return await _method.invokeMethod<bool>('supported') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> stop() async {
    try {
      await _method.invokeMethod<void>('stop');
    } catch (_) {}
  }

  static Future<void> release() async {
    try {
      await _method.invokeMethod<void>('release');
    } catch (_) {}
    await _sub?.cancel();
    _sub = null;
    _attached = false;
  }
}

/// حدث واحد من المحرك.
sealed class TasmeeLiveEvent {
  const TasmeeLiveEvent();
}

/// الحكم اتغيّر: حالة كل كلمة في المقطع.
class TasmeeLiveProgress extends TasmeeLiveEvent {
  /// الآيات بترتيب المقطع، كل واحدة بكلماتها وحالتها.
  final List<List<TasmeeWordState>> ayahs;

  /// رقم الآية اللي فيها المؤشر، أو null لو خلص.
  final int? currentAyah;

  /// هل المحرك شاف آخر الآية؟ (بترتيب [ayahs]).
  ///
  /// مهمة عشان آخر كلمة بتفضل `current` كتير بعد ما القارئ يخلص، فلو
  /// استنينا كل الكلمات تبقى `correct` الشاشة ممكن ماتتقدمش أبدًا.
  final List<bool> ayahComplete;

  const TasmeeLiveProgress(this.ayahs, this.currentAyah,
      {this.ayahComplete = const <bool>[]});

  factory TasmeeLiveProgress.fromMap(Map<dynamic, dynamic> raw) {
    final list = <List<TasmeeWordState>>[];
    final complete = <bool>[];
    for (final a in (raw['ayahs'] as List? ?? const [])) {
      final words = <TasmeeWordState>[];
      for (final w in ((a as Map)['words'] as List? ?? const [])) {
        final m = w as Map;
        words.add(TasmeeWordState(
          (m['t'] as String?) ?? '',
          mark: _mark(m['s'] as String?),
          reason: _reasonOf(m['h'] as String?),
          heard: (m['h'] as String?)?.isEmpty ?? true ? null : m['h'] as String,
        ));
      }
      list.add(words);
      complete.add(((a)['complete'] as bool?) ?? false);
    }
    final cur = raw['current'];
    return TasmeeLiveProgress(list, cur is int && cur >= 0 ? cur : null,
        ayahComplete: complete);
  }

  static TasmeeWordMark _mark(String? s) {
    switch (s) {
      case 'correct':
        return TasmeeWordMark.correct;
      case 'harakat':
        return TasmeeWordMark.harakat;
      case 'wrong':
        return TasmeeWordMark.wrong;
      case 'current':
        return TasmeeWordMark.current;
      default:
        return TasmeeWordMark.pending;
    }
  }

  /// المحرك بيبعت السبب مع «حركة غلط» في نص اللي اتسمع أحيانًا؛ بنستخرجه لو جه.
  static String? _reasonOf(String? heard) => null;
}

class TasmeeLiveListening extends TasmeeLiveEvent {
  const TasmeeLiveListening();
}

class TasmeeLiveComplete extends TasmeeLiveEvent {
  const TasmeeLiveComplete();
}

class TasmeeLiveError extends TasmeeLiveEvent {
  final String message;
  const TasmeeLiveError(this.message);
}

class TasmeeLiveLevel extends TasmeeLiveEvent {
  final double level;
  final bool speech;
  const TasmeeLiveLevel({required this.level, required this.speech});
}
