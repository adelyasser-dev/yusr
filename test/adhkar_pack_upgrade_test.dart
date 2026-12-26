import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:khatma_pro/features/adhkar/adhkar_audio_service.dart';

/// ترقية حقيقية: الجهاز عليه كاش 1.10.9 (ملفات الأبواب بتاعة الدريهم)
/// وحزمة جمعة الجديدة، والمستخدم بيختار الصوت. الاختبار بيتأكد من المسار
/// اللي اتسلّم للمشغّل فعلاً، مش من نص الزرار.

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

  @override
  Stream<PlaybackEventMessage> get playbackEventMessageStream => _events.stream;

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
  Future<LoadResponse> load(LoadRequest request) async {
    log.add('load:${_uris(request.audioSourceMessage.toMap())}');
    Timer(const Duration(milliseconds: 5),
        () => _emit(ProcessingStateMessage.ready, duration: const Duration(seconds: 60)));
    return LoadResponse(duration: const Duration(seconds: 60));
  }

  /// التشغيل بيخلص فورًا: بنبعت حدث completed عشان `play()` في just_audio
  /// مايفضلش معلّق، والاختبار يشوف المسار اللي اتطلب.
  @override
  Future<PlayResponse> play(PlayRequest request) async {
    Timer(const Duration(milliseconds: 20), () {
      _events.add(PlaybackEventMessage(
        processingState: ProcessingStateMessage.completed,
        updateTime: DateTime.now(),
        updatePosition: const Duration(seconds: 1),
        bufferedPosition: const Duration(seconds: 1),
        duration: const Duration(seconds: 1),
        icyMetadata: null,
        currentIndex: null,
        androidAudioSessionId: null,
      ));
    });
    return PlayResponse();
  }

  @override
  Future<PauseResponse> pause(PauseRequest request) async => PauseResponse();

  @override
  Future<SeekResponse> seek(SeekRequest request) async {
    log.add('seek:${request.position}');
    return SeekResponse();
  }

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

/// ملف بالحجم المطلوب من غير ما نكتب ٤٥ ميجا في كل اختبار.
Future<void> sparse(File f, int size) async {
  await f.parent.create(recursive: true);
  final r = await f.open(mode: FileMode.write);
  await r.truncate(size);
  await r.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late List<String> log;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('adhkar_pack_upgrade');
    PathProviderPlatform.instance = _FakePathProvider(tmp.path);
    AdhkarAudioService.debugReset();
    AdhkarAudioService.activePack.value = AdhkarAudioService.packJumah;
    AdhkarAudioService.debugLastSource = null;
    AdhkarAudioService.debugLastClipStartMs = null;
    AdhkarAudioService.debugLastClipEndMs = null;
    log = <String>[];
    JustAudioPlatform.instance = _FakeAudioPlatform(log);
    // ترقية من 1.10.9: مفيش مفتاح حزمة محفوظ في التفضيلات.
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  tearDown(() async {
    AdhkarAudioService.debugReset();
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  Future<String> seedChapter27() async {
    final m = await AdhkarAudioService.manifest();
    final c = m.byNumber(27)!;
    final f = await AdhkarAudioService.fileFor(c);
    await f.parent.create(recursive: true);
    await sparse(f, c.bytes);
    return f.path;
  }

  Future<Map<String, String>> seedJumah() async {
    final im = await AdhkarAudioService.itemAudio();
    final paths = <String, String>{};
    for (final t in im.tracks) {
      final f = await AdhkarAudioService.itemFileFor(t);
      await f.parent.create(recursive: true);
      await sparse(f, t.bytes);
      paths['${t.itemId}/${t.variant}'] = f.path;
    }
    return paths;
  }

  test('ترقية بكاش القارئين: حزمة جمعة بتشغّل ملفاتها بس', () async {
    final chapterPath = await seedChapter27();
    final jumah = await seedJumah();

    // المستخدم بيفتح التطبيق بعد الترقية: الحزمة الافتراضية جمعة.
    await AdhkarAudioService.loadPack();
    expect(AdhkarAudioService.activePack.value, AdhkarAudioService.packJumah);

    // ذكر مدعوم (٥): بيتشغّل ملف OpenDua بتاعه، مش ملف الباب.
    log.clear();
    expect(await AdhkarAudioService.playItem('hisn/h-027/5', 'am'), isTrue);
    expect(log, hasLength(1));
    expect(log.last, startsWith('load:'));
    expect(log.last, contains(jumah['hisn/h-027/5/both']!));
    expect(log.last, isNot(contains(chapterPath)));

    // ذكر مش مدعوم في صوت جمعة (٢): مفيش تشغيل، ومفيش استعارة من الدريهم.
    log.clear();
    expect(await AdhkarAudioService.playItem('hisn/h-028/8', 'am'), isFalse);
    expect(log, isEmpty);

    // الباب كله والمدى: بتوع الدريهم، مابيتشغّلوش في حزمة جمعة.
    log.clear();
    expect(await AdhkarAudioService.canPlayChapter(27, 'am'), isFalse);
    expect(await AdhkarAudioService.playChapter(27), isFalse);
    expect(await AdhkarAudioService.playChapterRange(27, 0, 1000, 'x'), isFalse);
    expect(log, isEmpty);

    // السلسلة الكاملة في حزمة جمعة مقفولة (المطابقة الكاملة مش متأكدة).
    log.clear();
    expect(
        await AdhkarAudioService.sequenceReady(
            const ['hisn/h-027/5', 'hisn/h-027/7'], 'am'),
        isFalse);
    expect(
        await AdhkarAudioService.playSequence(
            const ['hisn/h-027/5'], 'am', 'k'),
        isFalse);
    expect(log, isEmpty);
  });

  test('إعادة تشغيل التطبيق: الاختيار بيفضل محفوظ', () async {
    await seedChapter27();
    await seedJumah();
    await AdhkarAudioService.setPack(AdhkarAudioService.packDuraihim);
    // إعادة تشغيل: الذاكرة بتتصفّر والاختيار بيتقرأ من التفضيلات.
    AdhkarAudioService.debugReset();
    AdhkarAudioService.activePack.value = AdhkarAudioService.packJumah;
    await AdhkarAudioService.loadPack();
    expect(AdhkarAudioService.activePack.value,
        AdhkarAudioService.packDuraihim);
  });

  test('حزمة الدريهم: المدى المتحقق بس، ومفيش رجوع لصوت جمعة', () async {
    final chapterPath = await seedChapter27();
    final jumah = await seedJumah();
    await AdhkarAudioService.setPack(AdhkarAudioService.packDuraihim);

    // ذكر له مدى متحقق (٢): ملف الباب نفسه + المدى.
    log.clear();
    expect(await AdhkarAudioService.playItem('hisn/h-027/2', 'am'), isTrue);
    expect(log.first, contains(chapterPath));
    expect(AdhkarAudioService.debugLastSource, chapterPath);
    final r = (await AdhkarAudioService.rangeFor('hisn/h-027/2', 'am'))!;
    expect(AdhkarAudioService.debugLastClipStartMs, r['startMs']);
    expect(AdhkarAudioService.debugLastClipEndMs, r['endMs']);

    // ذكر مالوش مدى متحقق (١): ساكت، ومابياخدش ملف جمعة الموجود على الجهاز.
    log.clear();
    expect(await AdhkarAudioService.playItem('hisn/h-027/1', 'am'), isFalse);
    expect(log, isEmpty);
    expect(AdhkarAudioService.debugLastSource, chapterPath);
    expect(await AdhkarAudioService.playSequence(
        const ['hisn/h-027/1'], 'am', 'k'), isFalse);
    expect(log, isEmpty);
    // وملف جمعة موجود فعلاً على الجهاز: يعني السكوت مش سببه إن الملف ناقص.
    expect(File(jumah['hisn/h-027/1/both']!).existsSync(), isTrue);
  });

  test('تبديل الحزمة بيغيّر اللي بيتشغّل فورًا', () async {
    await seedChapter27();
    await seedJumah();

    expect(await AdhkarAudioService.playableInPack('hisn/h-028/8', 'am',
        AdhkarAudioService.packJumah), isFalse);
    expect(await AdhkarAudioService.playableInPack('hisn/h-027/2', 'am',
        AdhkarAudioService.packDuraihim), isTrue);
    expect(await AdhkarAudioService.playableInPack('hisn/h-027/5', 'am',
        AdhkarAudioService.packJumah), isTrue);
    // ذكر مالوش صوت في أي حزمة (٢٨/٨): ساكت في الاتنين.
    expect(await AdhkarAudioService.playableInPack('hisn/h-028/8', 'am',
        AdhkarAudioService.packJumah), isFalse);
    expect(await AdhkarAudioService.playableInPack('hisn/h-028/8', 'am',
        AdhkarAudioService.packDuraihim), isFalse);
  });
}
