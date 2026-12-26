import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'package:khatma_pro/features/adhkar/adhkar_audio_service.dart';

/// حزمة الصباح والمساء من OpenDua: الأذكار اللي اتطابق نصها بس، والنسخ
/// المنفصلة، والسلسلة مقفولة لحد ما المطابقة الكاملة تتأكد.
class _FakePathProvider extends PathProviderPlatform {
  final String dir;
  _FakePathProvider(this.dir);

  @override
  Future<String?> getApplicationSupportPath() async => dir;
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
  late List<Map<String, dynamic>> items;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('adhkar_items_test');
    PathProviderPlatform.instance = _FakePathProvider(tmp.path);
    AdhkarAudioService.debugReset();
    final raw = jsonDecode(await rootBundle.loadString('assets/adhkar/adhkar.json'))
        as Map<String, dynamic>;
    final hisn = (raw['collections'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((c) => c['id'] == 'hisn');
    final ch = (hisn['chapters'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((c) => c['num'] == 27);
    items = (ch['items'] as List).cast<Map<String, dynamic>>();
  });

  tearDown(() async {
    AdhkarAudioService.debugReset();
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  bool showsIn(Map<String, dynamic> it, String v) {
    final variant = it['variant'] as String?;
    return variant == null || variant == 'both' || variant == v;
  }

  test('الحزمة: ملف لكل ذكر مطابق في حصن المسلم، والمصدر والرخصة موجودين',
      () async {
    final m = await AdhkarAudioService.itemAudio();
    // ٢٠٩ ذكر مطابق: ٢١٤ ملف (خمسة أذكار ليها ملف صباح وملف مساء).
    expect(m.tracks.length, 214);
    expect(m.tracks.map((t) => t.itemId).toSet().length, 209);
    for (final t in m.tracks) {
      expect(t.itemId, startsWith('hisn/h-'));
    }
    expect(m.reciter, 'محمد جمعة');
    expect(m.attribution, 'Recitation by Muhammad Jumah for OpenDua');
    expect(m.licenceUrl, 'https://opendua.org/licence/audio');
    for (final t in m.tracks) {
      expect(t.url, startsWith('https://audio.opendua.org/hisn/v0.0.3/'));
      expect(t.bytes, greaterThan(10000));
      expect(['both', 'am', 'pm'], contains(t.variant));
    }
    expect(m.totalBytes, m.tracks.fold<int>(0, (a, t) => a + t.bytes));
  });

  test('الأذكار المتاحة في التبويبين، والباقي مالوش ملف', () async {
    final m = await AdhkarAudioService.itemAudio();
    final morning = items.where((i) => showsIn(i, 'am')).map((i) => i['id'] as String);
    final evening = items.where((i) => showsIn(i, 'pm')).map((i) => i['id'] as String);
    var mw = 0;
    for (final id in morning) {
      if (m.forItem(id, 'am') != null) mw++;
    }
    var ew = 0;
    for (final id in evening) {
      if (m.forItem(id, 'pm') != null) ew++;
    }
    // الباب كله بقى متغطّي في التبويبين: ٢٣ ذكر صباح و٢١ مساء.
    expect(mw, 23);
    expect(ew, 21);
    // كل أذكار الباب ليها ملف، ومفيش ذكر واحد ناقص.
    for (final it in items) {
      expect(m.forItem(it['id'] as String, 'am'), isNotNull,
          reason: 'ناقص ${it['id']}');
    }
  });

  test('النسخ المنفصلة: خمسة أذكار لها ملف صباح وملف مساء مختلفين', () async {
    final m = await AdhkarAudioService.itemAudio();
    expect(m.tracks.where((t) => t.variant != 'both').length, 10);
    for (final n in [3, 4, 7, 15, 16]) {
      final am = m.forItem('hisn/h-027/$n', 'am');
      final pm = m.forItem('hisn/h-027/$n', 'pm');
      expect(am!.url, isNot(pm!.url));
      expect(am.variant, 'am');
      expect(pm.variant, 'pm');
    }
    final a = m.forItem('hisn/h-027/5', 'am');
    final b = m.forItem('hisn/h-027/5', 'pm');
    expect(a!.url, b!.url);
  });

  test('صوت واحد بس: مفيش ذكر بياخد صوته من الحزمة التانية', () async {
    final m = await AdhkarAudioService.itemAudio();
    for (final t in m.tracks) {
      final f = await AdhkarAudioService.itemFileFor(t);
      await f.parent.create(recursive: true);
      await sparse(f, t.bytes);
    }
    final ch = (await AdhkarAudioService.manifest()).byNumber(27)!;
    final cf = await AdhkarAudioService.fileFor(ch);
    await cf.parent.create(recursive: true);
    await cf.writeAsBytes(List<int>.filled(ch.bytes, 0));

    expect(await AdhkarAudioService.playableInPack('hisn/h-027/5', 'am',
        AdhkarAudioService.packJumah), isTrue);
    expect(await AdhkarAudioService.playableInPack('hisn/h-028/8', 'am',
        AdhkarAudioService.packJumah), isFalse);
    expect(await AdhkarAudioService.playableInPack('hisn/h-027/2', 'am',
        AdhkarAudioService.packDuraihim), isTrue);
    expect(await AdhkarAudioService.playableInPack('hisn/h-027/1', 'am',
        AdhkarAudioService.packDuraihim), isFalse);
    expect(await AdhkarAudioService.playableInPack('hisn/h-027/1', 'am',
        AdhkarAudioService.packJumah), isTrue);
    expect(AdhkarAudioService.activePack.value, AdhkarAudioService.packJumah);
  });

  test('السلسلة مقفولة لحد ما المطابقة الكاملة تتأكد', () async {
    final m = await AdhkarAudioService.itemAudio();
    expect(m.sequencesVerified, isFalse);
    final ids = items
        .where((i) => showsIn(i, 'am'))
        .map((i) => i['id'] as String)
        .toList();
    for (final t in m.tracks) {
      final f = await AdhkarAudioService.itemFileFor(t);
      await f.parent.create(recursive: true);
      await sparse(f, t.bytes);
    }
    // كل ملفات التبويب بقت موجودة على الجهاز…
    expect(await AdhkarAudioService.sequenceFilesReady(ids, 'am'), isTrue);
    // …وبرضه مفيش تشغيل كامل، لأن المطابقة الكاملة للنص مش متأكدة.
    expect(await AdhkarAudioService.sequenceReady(ids, 'am'), isFalse);
  });

  test('الاثنا عشر اللي اتراجعوا باليد بقت لكل واحد ملفه', () async {
    final m = await AdhkarAudioService.itemAudio();
    // مراجعة يدوية: كل واحد من دول نصه اللي بيتقال موجود في ملف OpenDua
    // بنفس الكلمات، والملف واحد (مفيش -1/-2).
    const expected = {
      'hisn/h-014/1': 'OD-021',
      'hisn/h-015/2': 'OD-023',
      'hisn/h-040/2': 'OD-134',
      'hisn/h-042/1': 'OD-138',
      'hisn/h-052/1': 'OD-153',
      'hisn/h-080/1': 'OD-191',
      'hisn/h-084/1': 'OD-195',
      'hisn/h-105/1': 'OD-217',
      'hisn/h-109/1': 'OD-227',
      'hisn/h-113/1': 'OD-231',
      'hisn/h-119/1': 'OD-237',
      'hisn/h-124/1': 'OD-243',
      'hisn/h-016/5': 'OD-031',
      'hisn/h-025/1': 'OD-066',
      'hisn/h-025/2': 'OD-067',
      'hisn/h-028/1': 'OD-076',
      'hisn/h-051/2': 'OD-151',
      'hisn/h-129/3': 'OD-250',
      'hisn/h-130/1': 'OD-091',
      'hisn/h-130/2': 'OD-255',
      'hisn/h-130/3': 'OD-256',
      'hisn/h-130/6': 'OD-259',
      'hisn/h-130/7': 'OD-022',
    };
    for (final e in expected.entries) {
      final t = m.forItem(e.key, 'both');
      expect(t, isNotNull, reason: e.key);
      expect(t!.url, 'https://audio.opendua.org/hisn/v0.0.3/${e.value}.mp3',
          reason: e.key);
      expect(t.bytes, greaterThan(10000), reason: e.key);
    }
  });

  test('اللي مالوش تسجيل مطابق بيفضل ساكت', () async {
    final m = await AdhkarAudioService.itemAudio();
    // نماذج من اللي اتراجعوا واترفضوا: تعليمات، أو ذكر مالهوش ملف.
    for (final id in [
      'hisn/h-015/1', // تعليمات: «يقول مثل ما يقول المؤذن»
      'hisn/h-028/8', // تسبيح معدود ٣٣/٣٣/٣٤
      'hisn/h-129/1', // خبر نبوي مش صيغة ذكر
      'hisn/h-130/4', // أربع كلمات مفيش ملف ليهم مع بعض
      'hisn/h-069/1', // الملف المقابل مالوش تسجيل (404)
      'hisn/h-077/1', // الملف المقابل مالوش تسجيل (404)
      'hisn/h-106/1', // الملف المقابل مالوش تسجيل (404)
      'hisn/h-026/1', // نص الاستخارة في المصدر فيه فراغات تعبئة
      'hisn/h-118/1', // الملف بيغطي أول شق من الذكر بس
      'hisn/h-047/1', // محتاج ملفين ورا بعض
      'hisn/h-057/1', // محتاج ملفين ورا بعض
      'hisn/h-130/9', // محتاج ملفين ورا بعض
    ]) {
      expect(m.forItem(id, 'both'), isNull, reason: id);
    }
  });
}
