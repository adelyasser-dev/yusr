import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khatma_pro/core/theme/app_colors.dart';
import 'package:khatma_pro/core/theme/app_palette.dart';
import 'package:khatma_pro/core/theme/app_theme.dart';
import 'package:khatma_pro/features/reading/digital/quran_repository.dart';

/// تصميم فهرس المصحف + خانة البحث — رندر بس، مش متوصّل بالتطبيق.
/// كل الأرقام حقيقية: أسماء السور، عدد الآيات، أول صفحة لكل سورة/جزء،
/// ونتايج البحث من نص المصحف المضمّن نفسه.
void main() {
  const outDir = '/tmp/index_shots';
  final key = GlobalKey();
  late _Index data;

  setUpAll(() async {
    await _font('Amiri', 'assets/fonts/AmiriQuran-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Regular.ttf');
    await _font('IBMPlexSansArabic', 'assets/fonts/IBMPlexSansArabic-Bold.ttf');
    await _font('ArefRuqaa', 'assets/fonts/ArefRuqaa-Regular.ttf');
    await _font('MaterialIcons',
        '/tmp/fl329/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    await QuranRepository.instance.ensureLoaded();
    data = _Index.load();
  });

  Future<void> shot(WidgetTester tester, String name) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory(outDir).createSync(recursive: true);
      File('$outDir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      image.dispose();
    });
    // ignore: avoid_print
    print('SHOT $outDir/$name.png');
  }

  Widget host(Widget child) => MaterialApp(
        theme: AppColors.isDark ? AppTheme.dark : AppTheme.light,
        locale: const Locale('ar'),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(
            key: key,
            child: Scaffold(backgroundColor: AppColors.bg, body: child),
          ),
        ),
      );

  Future<void> render(
    WidgetTester tester,
    String name,
    Widget sheet,
    AppPalette palette,
  ) async {
    tester.view.physicalSize = const Size(860, 1864);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    AppColors.palette = palette;
    await tester.pumpWidget(host(Column(children: [
      const Expanded(child: SizedBox()),
      sheet,
    ])));
    await shot(tester, name);
  }

  final surahs = <_SurahRow>[];
  final juzs = <_JuzRow>[];
  List<_Hit> hits = [];

  setUp(() {
    surahs
      ..clear()
      ..addAll(data.surahs.take(12));
    juzs
      ..clear()
      ..addAll(data.juzs.take(10));
    hits = data.search('الصبر');
  });

  testWidgets('light: surah index', (tester) async {
    await render(
      tester,
      'i1_surah_light',
      IndexSheet(
        surahs: surahs,
        juzs: juzs,
        tab: IndexTab.surah,
        hits: const [],
        query: '',
      ),
      AppPalette.light,
    );
  });

  testWidgets('dark: surah index', (tester) async {
    await render(
      tester,
      'i2_surah_dark',
      IndexSheet(
        surahs: surahs,
        juzs: juzs,
        tab: IndexTab.surah,
        hits: const [],
        query: '',
      ),
      AppPalette.dark,
    );
  });

  testWidgets('light: juz index', (tester) async {
    await render(
      tester,
      'i3_juz_light',
      IndexSheet(
        surahs: surahs,
        juzs: juzs,
        tab: IndexTab.juz,
        hits: const [],
        query: '',
      ),
      AppPalette.light,
    );
  });

  testWidgets('dark: juz index', (tester) async {
    await render(
      tester,
      'i4_juz_dark',
      IndexSheet(
        surahs: surahs,
        juzs: juzs,
        tab: IndexTab.juz,
        hits: const [],
        query: '',
      ),
      AppPalette.dark,
    );
  });

  testWidgets('light: search results', (tester) async {
    await render(
      tester,
      'i5_search_light',
      IndexSheet(
        surahs: surahs,
        juzs: juzs,
        tab: IndexTab.surah,
        hits: hits,
        query: 'الصبر',
      ),
      AppPalette.light,
    );
  });

  testWidgets('dark: search results', (tester) async {
    await render(
      tester,
      'i6_search_dark',
      IndexSheet(
        surahs: surahs,
        juzs: juzs,
        tab: IndexTab.surah,
        hits: hits,
        query: 'الصبر',
      ),
      AppPalette.dark,
    );
  });
}

Future<void> _font(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) return;
  final bytes = f.readAsBytesSync();
  final loader = FontLoader(family)
    ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

// ── البيانات الحقيقية ────────────────────────────────────────────────────────

class _SurahRow {
  final int number;
  final String name;
  final int ayahCount;
  final int page;
  final bool madani;
  const _SurahRow(this.number, this.name, this.ayahCount, this.page, this.madani);
}

/// السور المدنية — من quran.com API v4 (`/chapters`) ومتطابقة مع
/// alquran.cloud (`/surah`): ٢٨ سورة، والباقي مكية.
const _madani = <int>{
  2, 3, 4, 5, 8, 9, 13, 22, 24, 33, 47, 48, 49, 55,
  57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 76, 98, 99, 110,
};

class _JuzRow {
  final int number;
  final String opening;
  final int page;
  const _JuzRow(this.number, this.opening, this.page);
}

class _Hit {
  final String key; // 2:153
  final String surahName;
  final int page;
  final String text; // نص عثماني كامل
  final int matchStart; // موضع الكلمة المطابقة في النص الخام
  final int matchEnd;
  const _Hit(this.key, this.surahName, this.page, this.text,
      this.matchStart, this.matchEnd);
}

const _juzStartKeys = <int, String>{
  1: '1:1', 2: '2:142', 3: '2:253', 4: '3:93', 5: '4:24', 6: '4:148',
  7: '5:82', 8: '6:111', 9: '7:88', 10: '8:41', 11: '9:93', 12: '11:6',
  13: '12:53', 14: '15:1', 15: '17:1', 16: '18:75', 17: '21:1', 18: '23:1',
  19: '25:21', 20: '27:56', 21: '29:46', 22: '33:31', 23: '36:28',
  24: '39:32', 25: '41:47', 26: '46:1', 27: '51:31', 28: '58:1',
  29: '67:1', 30: '78:1',
};

class _Index {
  final List<_SurahRow> surahs;
  final List<_JuzRow> juzs;
  final List<List<String>> _verses; // [key, page, norm, raw]

  _Index(this.surahs, this.juzs, this._verses);

  /// بيرجّع النص من غير تشكيل + خريطة لكل حرف لموضعه في النص الأصلي.
  static (String, List<int>) normalizeMapped(String s) {
    final b = StringBuffer();
    final map = <int>[];
    var i = 0;
    for (final r in s.runes) {
      final keep = !((r >= 0x064B && r <= 0x065F) ||
          r == 0x0670 ||
          (r >= 0x06D6 && r <= 0x06ED) ||
          r == 0x0640 ||
          (r >= 0x0610 && r <= 0x0615) ||
          r == 0x0653 ||
          r == 0x0654 ||
          r == 0x0655);
      if (keep) {
        var c = r;
        if (c == 0x0623 || c == 0x0625 || c == 0x0622 || c == 0x0671) c = 0x0627;
        if (c == 0x0649) c = 0x064A;
        if (c == 0x0624) c = 0x0648;
        if (c == 0x0626) c = 0x064A;
        if (c == 0x0629) c = 0x0647;
        b.writeCharCode(c);
        map.add(i);
      }
      i += String.fromCharCode(r).length;
    }
    return (b.toString(), map);
  }

  static String normalize(String s) {
    final b = StringBuffer();
    for (final r in s.runes) {
      if ((r >= 0x064B && r <= 0x065F) ||
          r == 0x0670 ||
          (r >= 0x06D6 && r <= 0x06ED) ||
          r == 0x0640 ||
          (r >= 0x0610 && r <= 0x0615) ||
          r == 0x0653 ||
          r == 0x0654 ||
          r == 0x0655) {
        continue;
      }
      var c = r;
      if (c == 0x0623 || c == 0x0625 || c == 0x0622 || c == 0x0671) c = 0x0627;
      if (c == 0x0649) c = 0x064A;
      if (c == 0x0624) c = 0x0648;
      if (c == 0x0626) c = 0x064A;
      if (c == 0x0629) c = 0x0647;
      b.writeCharCode(c);
    }
    return b.toString();
  }

  static _Index load() {
    final raw = File('assets/quran/mushaf.dat').readAsStringSync();
    final verses = <List<String>>[];
    final perSurah = <int, int>{};
    final firstAyahOfJuz = <int, String>{};
    for (final ln in raw.split('\n')) {
      if (ln.trim().isEmpty) continue;
      final f = ln.split('\t');
      if (f.length < 5) continue;
      final page = int.parse(f[0]);
      final juz = int.parse(f[1]);
      final seg = f[4].split('\u001f');
      for (var i = 0; i + 1 < seg.length; i += 2) {
        final k = seg[i];
        if (!k.contains(':')) continue;
        final s = int.parse(k.split(':')[0]);
        perSurah[s] = (perSurah[s] ?? 0) + 1;
        firstAyahOfJuz.putIfAbsent(juz, () => seg[i + 1]);
        verses.add([k, '$page', normalize(seg[i + 1]), seg[i + 1]]);
      }
    }
    final repo = QuranRepository.instance;
    final surahs = <_SurahRow>[];
    for (var s = 1; s <= 114; s++) {
      surahs.add(_SurahRow(
        s,
        QuranRepository.surahName(s),
        perSurah[s] ?? 0,
        repo.pageOfSurah(s),
        _madani.contains(s),
      ));
    }
    final byKey = <String, String>{};
    for (final v in verses) {
      byKey[v[0]] = v[3];
    }
    final juzs = <_JuzRow>[];
    for (var j = 1; j <= 30; j++) {
      final key = _juzStartKeys[j]!;
      juzs.add(_JuzRow(j, byKey[key] ?? firstAyahOfJuz[j] ?? '',
          repo.pageOfJuz(j)));
    }
    return _Index(surahs, juzs, verses);
  }

  List<_Hit> search(String q) {
    final nq = normalize(q.trim());
    if (nq.isEmpty) return const [];
    final out = <_Hit>[];
    for (final v in _verses) {
      final at = v[2].indexOf(nq);
      if (at < 0) continue;
      final (_, map) = normalizeMapped(v[3]);
      final rawStart = map[at];
      final rawEnd = map[(at + nq.length - 1).clamp(0, map.length - 1)] + 1;
      final surah = int.parse(v[0].split(':')[0]);
      out.add(_Hit(v[0], QuranRepository.surahName(surah), int.parse(v[1]),
          v[3], rawStart, rawEnd));
      if (out.length >= 40) break;
    }
    return out;
  }
}

// ── التصميم ──────────────────────────────────────────────────────────────────

enum IndexTab { surah, juz }

String _ar(int n) {
  const d = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return '$n'.split('').map((c) => d[int.parse(c)]).join();
}

class IndexSheet extends StatelessWidget {
  final List<_SurahRow> surahs;
  final List<_JuzRow> juzs;
  final IndexTab tab;
  final List<_Hit> hits;
  final String query;

  const IndexSheet({
    super.key,
    required this.surahs,
    required this.juzs,
    required this.tab,
    required this.hits,
    required this.query,
  });

  bool get searching => query.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.8,
      decoration: BoxDecoration(
        color: AppColors.bg2,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Column(children: [
        const SizedBox(height: 10),
        Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            color: AppColors.textDim,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(children: [
            Text('الفهرس',
                style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 19,
                    fontWeight: FontWeight.bold)),
            const Spacer(),
            Icon(Icons.close, size: 20, color: AppColors.textMuted),
          ]),
        ),
        const SizedBox(height: 12),
        _SearchField(query: query),
        const SizedBox(height: 12),
        if (!searching)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(children: [
              _Seg(label: 'سور', selected: tab == IndexTab.surah),
              const SizedBox(width: 8),
              _Seg(label: 'أجزاء', selected: tab == IndexTab.juz),
            ]),
          ),
        const SizedBox(height: 8),
        Expanded(child: searching ? _results() : _list()),
      ]),
    );
  }

  Widget _list() => tab == IndexTab.surah
      ? ListView.separated(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
          itemCount: surahs.length,
          separatorBuilder: (_, __) =>
              Divider(height: 1, color: AppColors.divider),
          itemBuilder: (_, i) => _SurahTile(surahs[i]),
        )
      : ListView.separated(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
          itemCount: juzs.length,
          separatorBuilder: (_, __) =>
              Divider(height: 1, color: AppColors.divider),
          itemBuilder: (_, i) => _JuzTile(juzs[i]),
        );

  Widget _results() {
    if (hits.isEmpty) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.search_off, size: 34, color: AppColors.textDim),
          const SizedBox(height: 10),
          Text('مفيش نتيجة لـ«$query»',
              style: TextStyle(color: AppColors.textMuted, fontSize: 14)),
          const SizedBox(height: 4),
          Text('جرّب كلمة واحدة من غير تشكيل',
              style: TextStyle(color: AppColors.textDim, fontSize: 12)),
        ]),
      );
    }
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 6),
        child: Row(children: [
          Text('${_ar(hits.length)} نتيجة',
              style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
          const Spacer(),
          Text('مرتّبة بترتيب المصحف',
              style: TextStyle(color: AppColors.textDim, fontSize: 11)),
        ]),
      ),
      Expanded(
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
          itemCount: hits.length,
          separatorBuilder: (_, __) =>
              Divider(height: 1, color: AppColors.divider),
          itemBuilder: (_, i) => _HitTile(hits[i], query),
        ),
      ),
    ]);
  }
}

class _SearchField extends StatelessWidget {
  final String query;
  const _SearchField({required this.query});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(children: [
            Icon(Icons.search, size: 19, color: AppColors.gold),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                query.isEmpty ? 'ابحث بكلمة، أو باسم سورة أو جزء' : query,
                style: TextStyle(
                  color: query.isEmpty ? AppColors.textDim : AppColors.textPrimary,
                  fontSize: 14,
                ),
              ),
            ),
            if (query.isNotEmpty)
              Icon(Icons.close, size: 17, color: AppColors.textMuted),
          ]),
        ),
      );
}

class _Seg extends StatelessWidget {
  final String label;
  final bool selected;
  const _Seg({required this.label, required this.selected});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.gold : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: selected ? AppColors.gold : AppColors.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppColors.bg : AppColors.textMuted,
            fontSize: 13,
            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      );
}

class _SurahTile extends StatelessWidget {
  final _SurahRow s;
  const _SurahTile(this.s);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
            ),
            child: Text(_ar(s.number),
                style: TextStyle(
                    color: AppColors.gold,
                    fontSize: 12,
                    fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('سورة ${s.name}',
                  style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(
                  '${s.madani ? 'مدنية' : 'مكية'} · ${_ar(s.ayahCount)} آية · تبدأ صفحة ${_ar(s.page)}',
                  style: TextStyle(color: AppColors.textDim, fontSize: 11)),
            ]),
          ),
          Icon(Icons.chevron_left, size: 18, color: AppColors.textDim),
        ]),
      );
}

class _JuzTile extends StatelessWidget {
  final _JuzRow j;
  const _JuzTile(this.j);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: AppColors.surface,
              border: Border.all(color: AppColors.border),
            ),
            child: Text(_ar(j.number),
                style: TextStyle(
                    color: AppColors.gold,
                    fontSize: 12,
                    fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('الجزء ${_ar(j.number)}',
                  style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 3),
              Text(
                _cutAtWord(j.opening, 46),
                maxLines: 2,
                overflow: TextOverflow.clip,
                style: TextStyle(
                    color: AppColors.textMuted, fontSize: 12, height: 1.7, fontFamily: 'Amiri'),
              ),
            ]),
          ),
          const SizedBox(width: 8),
          Text('صفحة ${_ar(j.page)}',
              style: TextStyle(color: AppColors.textDim, fontSize: 11)),
        ]),
      );
}

TextStyle get _bodyStyle => TextStyle(
    color: AppColors.textPrimary, fontSize: 15, height: 1.9, fontFamily: 'Amiri');

class _Window {
  final String lead;
  final String match;
  final String trail;
  const _Window(this.lead, this.match, this.trail);
}

/// نافذة حوالين الكلمة المطابقة، والقطع عند مسافة مش في نص كلمة.
_Window _window(String raw, int start, int end) {
  var s = start - 45;
  if (s < 0) s = 0;
  if (s > 0) {
    final sp = raw.indexOf(' ', s);
    if (sp >= 0 && sp < start) s = sp + 1;
  }
  var e = end + 110;
  if (e > raw.length) e = raw.length;
  if (e < raw.length) {
    final sp = raw.lastIndexOf(' ', e);
    if (sp > end) e = sp;
  }
  final lead = (s > 0 ? '… ' : '') + raw.substring(s, start).trimLeft();
  final trail = raw.substring(end, e).trimRight() + (e < raw.length ? ' …' : '');
  return _Window(lead, raw.substring(start, end), trail);
}

String _cutAtWord(String raw, int max) {
  if (raw.length <= max) return raw;
  var e = max;
  final sp = raw.lastIndexOf(' ', e);
  if (sp > max ~/ 2) e = sp;
  return '${raw.substring(0, e).trimRight()} …';
}

class _HitTile extends StatelessWidget {
  final _Hit hit;
  final String query;
  const _HitTile(this.hit, this.query);

  @override
  Widget build(BuildContext context) {
    final w = _window(hit.text, hit.matchStart, hit.matchEnd);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('${hit.surahName} ${_ar(int.parse(hit.key.split(':')[1]))}',
              style: TextStyle(
                  color: AppColors.gold,
                  fontSize: 12,
                  fontWeight: FontWeight.bold)),
          const Spacer(),
          Text('صفحة ${_ar(hit.page)}',
              style: TextStyle(color: AppColors.textDim, fontSize: 11)),
        ]),
        const SizedBox(height: 4),
        Text.rich(
          TextSpan(children: [
            if (w.lead.isNotEmpty)
              TextSpan(text: w.lead, style: _bodyStyle),
            TextSpan(
              text: w.match,
              style: _bodyStyle.copyWith(
                color: AppColors.gold,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (w.trail.isNotEmpty)
              TextSpan(text: w.trail, style: _bodyStyle),
          ]),
          textAlign: TextAlign.right,
          textDirection: TextDirection.rtl,
        ),
      ]),
    );
  }
}
