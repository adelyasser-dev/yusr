import 'package:flutter/material.dart';

/// ودجت المتابعة (صلوات / ورد) — تصميم للعرض بس.
/// نفس لغة الودجت اللي التطبيق بيشحنه: خلفية داكنة، خط ذهبي رفيع، أرقام كبيرة.

enum TrackerKind { prayers, wird }

/// أرقام عربية-هندية، زي باقي التطبيق. الأرقام اللاتينية وسط نص عربي
/// بتبان غلط وبتبان كأنها من تطبيق تاني.
/// جمع عربي صح حسب الرقم: واحد، اتنين (مثنى)، ٣-١٠ جمع، ١١+ مفرد.
String _plural(int n, {required String one, required String two, required String few, required String many}) {
  if (n == 1) return one;
  if (n == 2) return two;
  if (n >= 3 && n <= 10) return '$few';
  return '$many';
}

String arNum(int n) {
  const western = '0123456789';
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  final out = StringBuffer();
  for (final ch in n.toString().split('')) {
    final i = western.indexOf(ch);
    out.write(i < 0 ? ch : arabic[i]);
  }
  return out.toString();
}

/// partial: اليوم لسه شغال. complete: خلص النهاردة. stale: الودجت شايف يوم فات.
enum TrackerState { partial, complete, stale }

class TrackerDesign extends StatelessWidget {
  final TrackerKind kind;
  final TrackerState state;

  // صلوات
  final int done;
  final int total;
  // ورد
  final int pages;
  final int target;

  final String dateLine;
  final String staleDateLine;

  const TrackerDesign({
    super.key,
    required this.kind,
    this.dark = true,
    this.state = TrackerState.partial,
    this.done = 2,
    this.total = 5,
    this.pages = 2,
    this.target = 4,
    this.dateLine = '٧ جمادى الآخرة ١٤٤٨',
    this.staleDateLine = 'أمس · الخميس ١٠ ديسمبر',
  });

  /// نفس بالِت الودجت في الكوتلن (values/colors.xml و values-night/colors.xml).
  final bool dark;
  Color get _gold      => dark ? const Color(0xFFC9A84C) : const Color(0xFF9C7622);
  Color get _goldLight => dark ? const Color(0xFFE8C96A) : const Color(0xFF8A6415);
  Color get _onGold    => dark ? const Color(0xFF0A1A12) : const Color(0xFF1B1A16);
  Color get _text      => dark ? const Color(0xFFB9CFC1) : const Color(0xFF1F2A1E);
  Color get _muted     => dark ? const Color(0xFF7E9A8C) : const Color(0xFF5F6E5C);
  Color get _dim       => dark ? const Color(0xFF8BA898) : const Color(0xFF78846F);
  Color get _line      => dark ? const Color(0x1FC9A84C) : const Color(0x409C7622);
  Color get _cardFill  => dark ? const Color(0xE60A1A12) : const Color(0xFFF2E8D4);

  static const _prayers = [
    ('الفجر', '٥:٠٨'),
    ('الظهر', '١١:٤٨'),
    ('العصر', '٢:٣٧'),
    ('المغرب', '٤:٥٦'),
    ('العشاء', '٦:١٨'),
  ];

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData(
          useMaterial3: false, fontFamily: 'IBMPlexSansArabic'),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: SizedBox(
          width: 344,
          height: 160,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: _cardFill,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _line, width: 1),
            ),
            child: DefaultTextStyle(
              style: TextStyle(
                  fontFamily: 'IBMPlexSansArabic', color: _text),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: kind == TrackerKind.prayers
                    ? _prayersBody()
                    : _wirdBody(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── الصلوات ────────────────────────────────────────────────────────────────
  Widget _prayersBody() {
    final stale = state == TrackerState.stale;
    final complete = state == TrackerState.complete;
    final shownDone = stale ? 4 : (complete ? 5 : done);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _head(stale ? staleDateLine : dateLine, stale: stale),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text('${arNum(shownDone)} من ٥',
                style: TextStyle(
                    fontSize: 32,
                    height: 1.0,
                    fontWeight: FontWeight.w700,
                    color: _gold)),
            const SizedBox(width: 8),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(_prayerLabel(stale, complete, shownDone),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 10,
                        color: complete && !stale ? _goldLight : _muted)),
              ),
            ),
          ],
        ),
        const Spacer(),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(5, (i) {
            final isDone = i < shownDone;
            return SizedBox(
              width: 56,
              child: Column(
              children: [
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: isDone ? _gold : Colors.transparent,
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: isDone ? _gold : const Color(0x4DC9A84C),
                        width: 1.2),
                  ),
                  child: isDone
                      ? Icon(Icons.check, size: 13, color: _onGold)
                      : null,
                ),
                const SizedBox(height: 4),
                Text(_prayers[i].$1,
                    style: TextStyle(
                        fontSize: 8.5,
                        fontWeight:
                            isDone ? FontWeight.w700 : FontWeight.w400,
                        color: isDone ? _gold : _muted)),
                Text(_prayers[i].$2,
                    style: TextStyle(fontSize: 8.5, color: _dim)),
              ],
            ));
          }),
        ),
        const SizedBox(height: 6),
        _progress(shownDone / 5, stale: stale),
      ],
    );
  }

  /// جمع الصفحات الصح: واحدة، صفحتين، صفحات، وبعد العشرة صفحة.
  String _leftPages(int n) {
    if (n == 0) return 'خلصت وردك — تقبّل الله';
    if (n == 1) return 'فاضل صفحة واحدة';
    if (n == 2) return 'فاضل صفحتين';
    if (n <= 10) return 'فاضل ${arNum(n)} صفحات';
    return 'فاضل ${arNum(n)} صفحة';
  }

  String _prayerLabel(bool stale, bool complete, int shownDone) {
    if (stale) return 'افتح يَسِر عشان يحدّث';
    final left = 5 - shownDone;
    if (complete || left == 0) return 'خلصت النهاردة — تقبّل الله';
    final word = left == 1
        ? 'فاضل صلاة واحدة'
        : left == 2
            ? 'فاضل صلاتين'
            : left <= 10
                ? 'فاضل ${arNum(left)} صلوات'
                : 'فاضل ${arNum(left)} صلاة';
    return word;
  }

  // ── الورد ──────────────────────────────────────────────────────────────────
  Widget _wirdBody() {
    final stale = state == TrackerState.stale;
    final complete = state == TrackerState.complete;
    final shownPages = stale ? 3 : (complete ? target : pages);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _head(stale ? staleDateLine : dateLine, stale: stale, title: 'ورد النهاردة'),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text('${arNum(shownPages)} / ${arNum(target)}',
                style: TextStyle(
                    fontSize: 32,
                    height: 1.0,
                    fontWeight: FontWeight.w700,
                    color: _gold)),
            const SizedBox(width: 8),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                    stale
                        ? 'افتح يَسِر عشان يحدّث'
                        : complete
                            ? 'خلصت وردك — تقبّل الله'
                            : _leftPages(target - shownPages),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 10,
                        color: complete && !stale ? _goldLight : _muted)),
              ),
            ),
          ],
        ),
        const Spacer(),
        // علامات الصفحات: صفحة لكل مربع.
        Row(
          children: List.generate(target, (i) {
            final isDone = i < shownPages;
            return Expanded(
              child: Container(
                height: 10,
                margin: const EdgeInsets.only(left: 5),
                decoration: BoxDecoration(
                  color: isDone ? _gold : Colors.transparent,
                  borderRadius: BorderRadius.circular(3),
                  border: Border.all(
                      color: isDone ? _gold : const Color(0x4DC9A84C),
                      width: 1),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 7),
        Row(
          children: [
            Expanded(
              child: Text('فاضل ${arNum(23)} صفحة في ختمة الشهر',
                  style: TextStyle(fontSize: 9, color: _muted)),
            ),
            _action(stale: stale, complete: complete),
          ],
        ),
        const SizedBox(height: 6),
        _progress(shownPages / target, stale: stale),
      ],
    );
  }

  Widget _head(String date, {required bool stale, String title = 'صلوات اليوم'}) =>
      Row(
        children: [
          Text(title,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _goldLight)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(date,
                textAlign: TextAlign.left,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 9, color: stale ? _gold : _muted)),
          ),
        ],
      );

  /// إجراء واحد بس، كبير، وبيفتح التطبيق — مش خمس خانات صغيرة.
  Widget _action({required bool stale, required bool complete}) {
    // مفيش زرار على يوم خلص: زرار بيقول «خلصت» ومالوش وظيفة أسوأ من مفيش زرار.
    if (stale || complete) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: _gold,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Text(complete ? 'خلصت' : '+ صفحة',
          style: TextStyle(
              fontSize: 10, fontWeight: FontWeight.w700, color: _onGold)),
    );
  }

  Widget _progress(double v, {required bool stale}) => ClipRRect(
        borderRadius: BorderRadius.circular(100),
        child: Container(
          height: 3,
          color: _line,
          child: FractionallySizedBox(
            alignment: Alignment.centerRight,
            widthFactor: v.clamp(0, 1),
            child: Container(color: stale ? _dim : _gold),
          ),
        ),
      );
}
