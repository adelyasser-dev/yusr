import 'package:flutter/material.dart';

/// تصميم ودجت مواقيت الصلاة على الشاشة الرئيسية — للعرض بس.
///
/// الألوان مكتوبة صريحة هنا مش من AppColors، عشان الرندر ما يتأثرش بالبالِت
/// العام وقت التصوير.

class WColors {
  final bool dark;
  const WColors(this.dark);

  Color get cardFill => dark ? const Color(0xE60A1A12) : const Color(0xFFF2E8D4);
  Color get stroke => dark ? const Color(0x33C9A84C) : const Color(0x409C7622);
  Color get gold => dark ? const Color(0xFFC9A84C) : const Color(0xFF9C7622);
  Color get goldLight =>
      dark ? const Color(0xFFE8C96A) : const Color(0xFF8A6415);
  Color get onGold => dark ? const Color(0xFF0A1A12) : const Color(0xFF1B1A16);
  Color get text => dark ? const Color(0xFFB9CFC1) : const Color(0xFF1F2A1E);
  Color get muted => dark ? const Color(0xFF7E9A8C) : const Color(0xFF5F6E5C);
  Color get dim => dark ? const Color(0xFF8BA898) : const Color(0xFF78846F);
  Color get pill => dark ? const Color(0xFF1A3828) : const Color(0xFFE4D6B8);
  Color get warn =>
      dark ? const Color(0xFFE0A63A) : const Color(0xFF8F5C0E);
}

/// حالة الودجت.
enum WState { normal, noLocation, blocked }

class PrayerWidgetDesign extends StatelessWidget {
  final bool dark;
  final bool compact;
  final WState state;

  // بيانات العرض
  final String currentName;
  final String currentTime;
  final String nextName;
  final String nextTime;
  final String countdown;
  final String hijri;
  final String city;
  final int currentIndex;

  const PrayerWidgetDesign({
    super.key,
    required this.dark,
    this.compact = false,
    this.state = WState.normal,
    this.currentName = 'العصر',
    this.currentTime = '٢:٣٧',
    this.nextName = 'المغرب',
    this.nextTime = '٤:٥٦',
    this.countdown = '٣٥:٣٨',
    this.hijri = '٧ جمادى الآخرة ١٤٤٨',
    this.city = 'القاهرة',
    this.currentIndex = 2,
  });

  static const _prayers = [
    ('الفجر', '٥:٠٨'),
    ('الظهر', '١١:٤٨'),
    ('العصر', '٢:٣٧'),
    ('المغرب', '٤:٥٦'),
    ('العشاء', '٦:١٨'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = WColors(dark);
    return SizedBox(
      width: 344,
      height: compact ? 76 : 160,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.cardFill,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: c.stroke, width: 1),
        ),
        child: DefaultTextStyle(
          style: const TextStyle(
              fontFamily: 'IBMPlexSansArabic', color: Color(0xFFB9CFC1)),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: compact ? _compact(c) : _wide(c),
          ),
        ),
      ),
    );
  }

  // ── الواسع ٤×٢ ──────────────────────────────────────────────────────────────
  Widget _wide(WColors c) {
    if (state == WState.noLocation) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // مفيش مدينة هنا: الودجت لسه بيقول «حدد مدينتك»، فماينفعش يكتب
          // اسم مدينة جنبه. التاريخ بس.
          _headRow(
              c,
              trailing:
                  Text(hijri, style: TextStyle(fontSize: 9, color: c.muted))),
          const Spacer(),
          Row(
            children: [
              Icon(Icons.location_off_outlined, size: 20, color: c.gold),
              const SizedBox(width: 8),
              Expanded(
                child: Text('مواقيت الصلاة متوقفة',
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: c.gold)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text('دوس عشان تحدد مدينتك وتشغّل المواقيت',
              style: TextStyle(fontSize: 10, color: c.muted)),
          const Spacer(),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _headRow(
          c,
          trailing: state == WState.blocked
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.warning_amber_rounded, size: 11, color: c.warn),
                    const SizedBox(width: 3),
                    Text('التنبيهات مقفولة',
                        style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: c.warn)),
                  ],
                )
              : _hijriText(c),
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Icon(_icon(currentIndex), size: 15, color: c.gold),
            ),
            const SizedBox(width: 5),
            Text(currentName,
                style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 26,
                    height: 1.15,
                    color: c.gold)),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(currentTime,
                  style: TextStyle(fontSize: 11, color: c.muted)),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(countdown,
                style: TextStyle(
                    fontSize: 34,
                    height: 1.0,
                    fontWeight: FontWeight.w700,
                    color: c.gold,
                    letterSpacing: 0)),
            const SizedBox(width: 8),
            Text('باقي على $nextName $nextTime',
                style: TextStyle(fontSize: 10, color: c.muted)),
          ],
        ),
        const Spacer(),
        _strip(c),
        const SizedBox(height: 7),
        _progress(c),
      ],
    );
  }

  // ── المضغوط ٤×١ ─────────────────────────────────────────────────────────────
  Widget _compact(WColors c) {
    if (state == WState.noLocation) {
      return Row(
        children: [
          Icon(Icons.location_off_outlined, size: 18, color: c.gold),
          const SizedBox(width: 8),
          Expanded(
            child: Text('مواقيت الصلاة متوقفة — دوس عشان تحدد مدينتك',
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w600, color: c.gold)),
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(currentName,
                style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 19,
                    height: 1.0,
                    color: c.gold)),
            const SizedBox(height: 2),
            Text(currentTime,
                style: TextStyle(fontSize: 9, color: c.muted)),
          ],
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(countdown,
                  style: TextStyle(
                      fontSize: 24,
                      height: 1.0,
                      fontWeight: FontWeight.w700,
                      color: c.gold)),
              const SizedBox(height: 2),
              Text('باقي على $nextName $nextTime',
                  style: TextStyle(fontSize: 9, color: c.muted)),
            ],
          ),
        ),
        _dots(c),
      ],
    );
  }

  Widget _headRow(WColors c, {required Widget trailing}) => Row(
        children: [
          Text('مواقيت الصلاة',
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: c.goldLight)),
          const Spacer(),
          trailing,
        ],
      );

  Widget _hijriText(WColors c) => Text('$hijri · $city',
      style: TextStyle(fontSize: 9, color: c.muted));

  Widget _strip(WColors c) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(_prayers.length, (i) {
          final active = i == currentIndex;
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: active ? c.gold : Colors.transparent,
              borderRadius: BorderRadius.circular(100),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_prayers[i].$1,
                    style: TextStyle(
                        fontSize: 9,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w400,
                        color: active ? c.onGold : c.muted)),
                const SizedBox(width: 3),
                Text(_prayers[i].$2,
                    style: TextStyle(
                        fontSize: 9,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w400,
                        color: active ? c.onGold : c.dim)),
              ],
            ),
          );
        }),
      );

  Widget _dots(WColors c) => Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(_prayers.length, (i) {
          final active = i == currentIndex;
          return Container(
            width: active ? 8 : 5,
            height: active ? 8 : 5,
            margin: const EdgeInsets.only(right: 4),
            decoration: BoxDecoration(
              color: active ? c.gold : c.pill,
              shape: BoxShape.circle,
              border: Border.all(
                  color: active ? c.gold : c.stroke, width: 1),
            ),
          );
        }),
      );

  /// شريط رفيع بيبيّن فين إحنا من وقت الصلاة الحالية — نفس لغة الودجت
  /// اللي التطبيق بيشحنه.
  Widget _progress(WColors c) => ClipRRect(
        borderRadius: BorderRadius.circular(100),
        child: Container(
          height: 3,
          color: dark ? const Color(0x1FC9A84C) : const Color(0x1F9C7622),
          child: FractionallySizedBox(
            alignment: Alignment.centerRight,
            widthFactor: 0.74,
            child: Container(color: c.gold),
          ),
        ),
      );

  IconData _icon(int i) => switch (i) {
        0 => Icons.nightlight_round,
        1 => Icons.wb_sunny_outlined,
        2 => Icons.wb_twilight,
        3 => Icons.brightness_4_outlined,
        _ => Icons.nights_stay_outlined,
      };
}
