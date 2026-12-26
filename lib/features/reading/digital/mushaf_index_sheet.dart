import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import 'quran_repository.dart';
import '../../../core/utils/arabic_numbers.dart';

/// اللي الفهرس بيرجّعه للمصحف: صفحة، وممكن آية معيّنة تتظلل.
class IndexTarget {
  final int page;
  final String? ayahKey;
  const IndexTarget(this.page, {this.ayahKey});
}

String _ar(int n) {
  const d = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return '$n'.split('').map((c) => d[int.parse(c)]).join();
}

/// قصّ نص عند مسافة، مش في نص كلمة.
String _cutAtWord(String raw, int max) {
  if (raw.length <= max) return raw;
  var e = max;
  final sp = raw.lastIndexOf(' ', e);
  if (sp > max ~/ 2) e = sp;
  return '${raw.substring(0, e).trimRight()} …';
}

class _Window {
  final String lead;
  final String match;
  final String trail;
  const _Window(this.lead, this.match, this.trail);
}

/// نافذة حوالين الكلمة المطابقة، والقطع عند مسافة.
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
  final trail =
      raw.substring(end, e).trimRight() + (e < raw.length ? ' …' : '');
  return _Window(lead, raw.substring(start, end), trail);
}

/// فهرس المصحف: بحث، وسور، وأجزاء — مع الأحزاب والصفحة زي الأول.
class MushafIndexSheet extends StatefulWidget {
  final QuranRepository repo;
  final int currentPage;

  const MushafIndexSheet({
    super.key,
    required this.repo,
    required this.currentPage,
  });

  @override
  State<MushafIndexSheet> createState() => _MushafIndexSheetState();
}

class _MushafIndexSheetState extends State<MushafIndexSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  late final TextEditingController _query;
  late final TextEditingController _pageCtrl;
  List<AyahHit> _hits = const <AyahHit>[];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
    _query = TextEditingController();
    _pageCtrl = TextEditingController(text: arNum(widget.currentPage));
    _query.addListener(_onQuery);
  }

  @override
  void dispose() {
    _query.removeListener(_onQuery);
    _tabs.dispose();
    _query.dispose();
    _pageCtrl.dispose();
    super.dispose();
  }

  void _onQuery() {
    final q = _query.text.trim();
    setState(() {
      _hits = q.isEmpty ? const <AyahHit>[] : widget.repo.search(q, limit: 40);
    });
  }

  void _go(int page, {String? ayahKey}) => Navigator.pop(
      context, IndexTarget(page.clamp(1, QuranRepository.pageCount),
          ayahKey: ayahKey));

  bool get _searching => _query.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.8,
      decoration: BoxDecoration(
        color: AppColors.bg2,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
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
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(children: [
            Text('الفهرس', style: AppTextStyles.headline3),
            const Spacer(),
            IconButton(
              icon: Icon(Icons.close, size: 20, color: AppColors.textMuted),
              onPressed: () => Navigator.pop(context),
              padding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: _SearchField(
            controller: _query,
            onClear: () {
              _query.clear();
            },
          ),
        ),
        const SizedBox(height: 8),
        if (!_searching)
          TabBar(
            controller: _tabs,
            labelColor: AppColors.gold,
            unselectedLabelColor: AppColors.textMuted,
            indicatorColor: AppColors.gold,
            dividerColor: Colors.transparent,
            tabs: const [
              Tab(text: 'سور'),
              Tab(text: 'أجزاء'),
              Tab(text: 'أحزاب'),
              Tab(text: 'صفحة'),
            ],
          ),
        Expanded(
          child: _searching
              ? _results()
              : TabBarView(
                  controller: _tabs,
                  children: [
                    _surahTab(),
                    _juzTab(),
                    _gridTab(
                      count: QuranRepository.hizbCount,
                      pageOf: widget.repo.pageOfHizb,
                      label: 'حزب',
                    ),
                    _pageTab(),
                  ],
                ),
        ),
      ]),
    );
  }

  // ── البحث ────────────────────────────────────────────────────────────────

  Widget _results() {
    final q = _query.text.trim();
    final surahMatches = <int>[];
    final nq = QuranRepository.normalize(q);
    for (var s = 1; s <= 114; s++) {
      final name = QuranRepository.normalize(QuranRepository.surahName(s));
      if (name.contains(nq)) surahMatches.add(s);
    }

    if (surahMatches.isEmpty && _hits.isEmpty) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.search_off, size: 34, color: AppColors.textDim),
          const SizedBox(height: 10),
          Text(arStr('مفيش نتيجة لـ«$q»'),
              style: TextStyle(color: AppColors.textMuted, fontSize: 14)),
          const SizedBox(height: 4),
          Text('جرّب كلمة واحدة من غير تشكيل',
              style: TextStyle(color: AppColors.textDim, fontSize: 12)),
        ]),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
      children: [
        for (final s in surahMatches.take(6))
          ListTile(
            dense: true,
            onTap: () => _go(widget.repo.pageOfSurah(s)),
            leading: _Badge(text: _ar(s)),
            title: Text(arStr('سورة ${QuranRepository.surahName(s)}'),
                style: AppTextStyles.body),
            trailing: Text('صفحة ${_ar(widget.repo.pageOfSurah(s))}',
                style: AppTextStyles.caption),
          ),
        if (_hits.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 10, 6, 4),
            child: Row(children: [
              Text('${_ar(_hits.length)} آية',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
              const Spacer(),
              Text('مرتّبة بترتيب المصحف',
                  style: TextStyle(color: AppColors.textDim, fontSize: 11)),
            ]),
          ),
        for (final h in _hits) _hitTile(h),
      ],
    );
  }

  Widget _hitTile(AyahHit h) {
    final w = _window(h.text, h.matchStart, h.matchEnd);
    final base = AppTextStyles.quran(size: 17, color: AppColors.textPrimary);
    return InkWell(
      onTap: () => _go(h.page, ayahKey: h.key),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('${QuranRepository.surahName(h.surah)} ${_ar(h.ayah)}',
                style: TextStyle(
                    color: AppColors.gold,
                    fontSize: 12,
                    fontWeight: FontWeight.bold)),
            const Spacer(),
            Text('صفحة ${_ar(h.page)}',
                style: TextStyle(color: AppColors.textDim, fontSize: 11)),
          ]),
          const SizedBox(height: 4),
          Text.rich(
            TextSpan(children: [
              if (w.lead.isNotEmpty) TextSpan(text: w.lead, style: base),
              TextSpan(
                text: w.match,
                style: base.copyWith(
                  color: AppColors.gold,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (w.trail.isNotEmpty) TextSpan(text: w.trail, style: base),
            ]),
            textAlign: TextAlign.right,
            textDirection: TextDirection.rtl,
          ),
        ]),
      ),
    );
  }

  // ── التابات ──────────────────────────────────────────────────────────────

  Widget _surahTab() => ListView.separated(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
        itemCount: 114,
        separatorBuilder: (_, __) =>
            Divider(height: 1, color: AppColors.divider),
        itemBuilder: (_, i) {
          final s = i + 1;
          final first = widget.repo.pageOfSurah(s);
          final count = widget.repo.surahAyahCount(s);
          final makkiya = !QuranRepository.surahIsMadani(s);
          return ListTile(
            dense: true,
            onTap: () => _go(first),
            leading: _Badge(text: _ar(s)),
            title: Text(arStr('سورة ${QuranRepository.surahName(s)}'),
                style: AppTextStyles.body),
            subtitle: Text(
              '${makkiya ? 'مكية' : 'مدنية'} · ${_ar(count)} آية · تبدأ صفحة ${_ar(first)}',
              style: AppTextStyles.caption,
            ),
            trailing: Icon(Icons.chevron_left,
                size: 18, color: AppColors.textDim),
          );
        },
      );

  Widget _juzTab() => ListView.separated(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
        itemCount: QuranRepository.juzCount,
        separatorBuilder: (_, __) =>
            Divider(height: 1, color: AppColors.divider),
        itemBuilder: (_, i) {
          final j = i + 1;
          final page = widget.repo.pageOfJuz(j);
          return ListTile(
            dense: true,
            onTap: () => _go(page, ayahKey: QuranRepository.juzStartKeys[j]),
            leading: _Badge(text: _ar(j), filled: true),
            title: Text('الجزء ${_ar(j)}', style: AppTextStyles.body),
            subtitle: Text(
              _cutAtWord(widget.repo.juzOpening(j), 46),
              maxLines: 2,
              overflow: TextOverflow.clip,
              style: TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12,
                  height: 1.7,
                  fontFamily: 'Amiri'),
            ),
            trailing: Text('صفحة ${_ar(page)}',
                style: AppTextStyles.caption),
          );
        },
      );

  Widget _gridTab({
    required int count,
    required int Function(int) pageOf,
    required String label,
  }) =>
      GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 5,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.1,
        ),
        itemCount: count,
        itemBuilder: (_, i) {
          final n = i + 1;
          return InkWell(
            onTap: () => _go(pageOf(n)),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: Center(
                child: Text(
                  _ar(n),
                  style: TextStyle(
                    color: AppColors.gold,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          );
        },
      );

  Widget _pageTab() => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(children: [
          TextField(
            controller: _pageCtrl,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textPrimary),
            decoration: InputDecoration(
              labelText: 'رقم الصفحة (١ – ٦٠٤)',
              labelStyle: TextStyle(color: AppColors.textMuted),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppColors.gold),
              ),
            ),
            onSubmitted: (v) {
              final n = arToInt(v);
              if (n != null) _go(n);
            },
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                final n = arToInt(_pageCtrl.text);
                if (n != null) _go(n);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.gold,
                foregroundColor: AppColors.bg,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('انتقال'),
            ),
          ),
        ]),
      );
}

class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onClear;

  const _SearchField({required this.controller, required this.onClear});

  @override
  Widget build(BuildContext context) => Container(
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
            child: TextField(
              controller: controller,
              style: TextStyle(color: AppColors.textPrimary, fontSize: 14),
              decoration: InputDecoration(
                isDense: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                hintText: 'ابحث بكلمة أو باسم سورة',
                hintStyle:
                    TextStyle(color: AppColors.textDim, fontSize: 14),
              ),
            ),
          ),
          if (controller.text.isNotEmpty)
            GestureDetector(
              onTap: onClear,
              child:
                  Icon(Icons.close, size: 17, color: AppColors.textMuted),
            ),
        ]),
      );
}

class _Badge extends StatelessWidget {
  final String text;
  final bool filled;
  const _Badge({required this.text, this.filled = false});

  @override
  Widget build(BuildContext context) => Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: filled ? AppColors.surface : Colors.transparent,
          border: Border.all(
              color: filled
                  ? AppColors.border
                  : AppColors.gold.withOpacity(0.5)),
        ),
        child: Text(text,
            style: TextStyle(
                color: AppColors.gold,
                fontSize: 12,
                fontWeight: FontWeight.bold)),
      );
}
