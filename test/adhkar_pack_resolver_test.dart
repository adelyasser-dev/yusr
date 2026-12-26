import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/features/adhkar/adhkar_audio_service.dart';
import 'package:khatma_pro/features/adhkar/adhkar_screen.dart';
import 'package:khatma_pro/features/adhkar/adhkar_service.dart';

/// القارئ المختار لوحده هو اللي بيشتغل، حتى لو الحزمة التانية ملفاتها على
/// الجهاز. الاختبار ده بيمشي على تبويب الأذكار نفسه من غير ما يفتح الشيت،
/// عشان يمسك الحالة اللي المستخدم شافها: اختيار محفوظ، والتطبيق بيبدأ من
/// الافتراضي.
class _FakePathProvider extends PathProviderPlatform {
  final String dir;
  _FakePathProvider(this.dir);
  @override
  Future<String?> getApplicationSupportPath() async => dir;
}

class _FakeAudioPlatform extends JustAudioPlatform {
  _FakeAudioPlatform(this.log);
  final List<String> log;
  @override
  Future<AudioPlayerPlatform> init(InitRequest request) async =>
      _FakePlayer(log);
  @override
  Future<DisposePlayerResponse> disposePlayer(
          DisposePlayerRequest request) async =>
      DisposePlayerResponse();
  @override
  Future<DisposeAllPlayersResponse> disposeAllPlayers(
          DisposeAllPlayersRequest request) async =>
      DisposeAllPlayersResponse();
}

class _FakePlayer extends AudioPlayerPlatform {
  _FakePlayer(this.log) : super('fake');
  final List<String> log;
  final _events = StreamController<PlaybackEventMessage>.broadcast();

  String _uris(Map<dynamic, dynamic> m) {
    if (m['uri'] != null) return '${m['uri']}';
    final kids = m['children'];
    if (kids is List) return kids.map((k) => _uris(k as Map)).join('|');
    return '${m['id']}';
  }

  void _emit(ProcessingStateMessage st, {Duration? duration}) {
    _events.add(PlaybackEventMessage(
      processingState: st,
      updateTime: DateTime.now(),
      updatePosition: Duration.zero,
      bufferedPosition: duration ?? Duration.zero,
      duration: duration,
      icyMetadata: null,
      currentIndex: null,
      androidAudioSessionId: null,
    ));
  }

  @override
  Stream<PlaybackEventMessage> get playbackEventMessageStream =>
      _events.stream;

  @override
  Future<LoadResponse> load(LoadRequest request) async {
    log.add('load:${_uris(request.audioSourceMessage.toMap())}');
    Timer(const Duration(milliseconds: 5),
        () => _emit(ProcessingStateMessage.ready,
            duration: const Duration(seconds: 60)));
    return LoadResponse(duration: const Duration(seconds: 60));
  }

  @override
  Future<PlayResponse> play(PlayRequest request) async {
    // ميكروتاسك بدل مؤقّت: بيشتغل حتى لو الاختبار ماشي على fake async.
    scheduleMicrotask(() => _emit(ProcessingStateMessage.completed));
    return PlayResponse();
  }

  @override
  Future<PauseResponse> pause(PauseRequest request) async => PauseResponse();
  @override
  Future<SeekResponse> seek(SeekRequest request) async => SeekResponse();
  @override
  Future<SetVolumeResponse> setVolume(SetVolumeRequest request) async =>
      SetVolumeResponse();
  @override
  Future<SetSpeedResponse> setSpeed(SetSpeedRequest request) async =>
      SetSpeedResponse();
  @override
  Future<SetPitchResponse> setPitch(SetPitchRequest request) async =>
      SetPitchResponse();
  @override
  Future<SetSkipSilenceResponse> setSkipSilence(
          SetSkipSilenceRequest request) async =>
      SetSkipSilenceResponse();
  @override
  Future<SetLoopModeResponse> setLoopMode(SetLoopModeRequest request) async =>
      SetLoopModeResponse();
  @override
  Future<SetShuffleModeResponse> setShuffleMode(
          SetShuffleModeRequest request) async =>
      SetShuffleModeResponse();
  @override
  Future<SetShuffleOrderResponse> setShuffleOrder(
          SetShuffleOrderRequest request) async =>
      SetShuffleOrderResponse();
  @override
  Future<SetAutomaticallyWaitsToMinimizeStallingResponse>
      setAutomaticallyWaitsToMinimizeStalling(
              SetAutomaticallyWaitsToMinimizeStallingRequest request) async =>
          SetAutomaticallyWaitsToMinimizeStallingResponse();
  @override
  Future<SetAndroidAudioAttributesResponse> setAndroidAudioAttributes(
          SetAndroidAudioAttributesRequest request) async =>
      SetAndroidAudioAttributesResponse();
  @override
  Future<DisposeResponse> dispose(DisposeRequest request) async {
    await _events.close();
    return DisposeResponse();
  }
}

Future<void> sparse(File f, int size) async {
  await f.parent.create(recursive: true);
  final r = await f.open(mode: FileMode.write);
  await r.truncate(size);
  await r.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  final log = <String>[];
  late String chapterPath;
  late String jumahPath;

  setUpAll(() {
    JustAudioPlatform.instance = _FakeAudioPlatform(log);
  });

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('adhkar_pack_resolver');
    PathProviderPlatform.instance = _FakePathProvider(tmp.path);
    AdhkarAudioService.debugReset();
    AdhkarAudioService.activePack.value = AdhkarAudioService.packJumah;
    log.clear();
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  tearDown(() async {
    AdhkarAudioService.debugReset();
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  Future<void> seedBothPacks() async {
    final m = await AdhkarAudioService.manifest();
    final c = m.byNumber(27)!;
    final cf = await AdhkarAudioService.fileFor(c);
    await sparse(cf, c.bytes);
    chapterPath = cf.path;

    final im = await AdhkarAudioService.itemAudio();
    for (final t in im.tracks) {
      final f = await AdhkarAudioService.itemFileFor(t);
      await sparse(f, t.bytes);
      if (t.itemId == 'hisn/h-027/5') jumahPath = f.path;
    }
  }

  test('الحزمة المختارة بس هي اللي بتشتغل، في الاتجاهين، والحزمتين على الجهاز',
      () async {
    await seedBothPacks();

    // الدريهم: ملف الباب، ومفيش ملف جمعة خالص.
    await AdhkarAudioService.setPack(AdhkarAudioService.packDuraihim);
    log.clear();
    expect(await AdhkarAudioService.playItem('hisn/h-027/5', 'am'), isTrue);
    expect(log.join(' '), contains(chapterPath));
    expect(log.join(' '), isNot(contains(jumahPath)));

    // جمعة: ملف OpenDua، ومفيش ملف الباب خالص.
    await AdhkarAudioService.setPack(AdhkarAudioService.packJumah);
    log.clear();
    expect(await AdhkarAudioService.playItem('hisn/h-027/5', 'am'), isTrue);
    expect(log.join(' '), contains(jumahPath));
    expect(log.join(' '), isNot(contains(chapterPath)));
  });

  test('الباب كله مابيتشغّلش في حزمة جمعة حتى لو ملفه متحمّل', () async {
    await seedBothPacks();
    await AdhkarAudioService.setPack(AdhkarAudioService.packJumah);
    log.clear();
    expect(await AdhkarAudioService.canPlayChapter(27, 'am'), isFalse);
    expect(await AdhkarAudioService.playChapter(27), isFalse);
    expect(log, isEmpty);
  });
}
