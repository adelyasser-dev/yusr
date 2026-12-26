import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/arabic_numbers.dart';
import '../prayer/prayer_clock.dart';
import '../prayer/prayer_service.dart';
import 'sky_scene.dart';
import 'sky_state.dart';

/// شاشة السما الكاملة: المشهد بيملأ الشاشة من الحرف للحرف، فوقه اسم الصلاة
/// ووقتها وسطر صادق عن موضع الشمس، وتحتهم الخمس صلوات للتنقّل بينها.
///
/// الرسم نفسه محسوب من مكان المستخدم ووقت الصلاة — مفيش صورة ولا شبكة.
class SkyScreen extends StatefulWidget {
  const SkyScreen({super.key});

  @override
  State<SkyScreen> createState() => _SkyScreenState();
}

class _SkyScreenState extends State<SkyScreen> {
  bool _loading = true;
  bool _noLocation = false;
  double _lat = 0;
  double _lng = 0;
  bool _use24 = false;
  List<({String name, DateTime at})> _prayers = const [];
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final today = await PrayerService.todayTimes();
    if (!mounted) return;
    if (today == null) {
      setState(() {
        _loading = false;
        _noLocation = true;
      });
      return;
    }
    final five = today.times.five;
    // الافتراضي: الصلاة الجاية، ولو اليوم خلص فالعشاء.
    final now = DateTime.now();
    var index = five.indexWhere((p) => p.at.isAfter(now));
    if (index < 0) index = five.length - 1;
    setState(() {
      _lat = today.lat;
      _lng = today.lng;
      _use24 = today.use24;
      _prayers = five;
      _index = index;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const ColoredBox(
        color: Color(0xFF0A1013),
        child: Center(
            child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2))),
      );
    }
    if (_noLocation || _prayers.isEmpty) {
      return _NoLocationScaffold(onBack: () => Navigator.maybePop(context));
    }

    final current = _prayers[_index];
    final state = SkyState.at(at: current.at, lat: _lat, lng: _lng);

    return Scaffold(
      backgroundColor: const Color(0xFF060B0E),
      body: Stack(
        fit: StackFit.expand,
        children: [
          SkyScene(
            at: current.at,
            lat: _lat,
            lng: _lng,
            label: current.name,
            bare: true,
          ),
          // تعتيم خفيف فوق وتحت عشان النص يتقرا في الظهر وفي الليل.
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x8C000000),
                    Color(0x00000000),
                    Color(0x00000000),
                    Color(0xC4000000),
                  ],
                  stops: [0.0, 0.16, 0.62, 1.0],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _topBar(context),
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        current.name,
                        style: const TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 46,
                          height: 1.35,
                          color: Color(0xFFF6F1E3),
                        ),
                      ),
                      Text(
                        formatPrayerClock(current.at, use24: _use24),
                        style: const TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                          color: Color(0xFFC9A84C),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        skyNote(state),
                        style: TextStyle(
                          fontFamily: 'IBMPlexSansArabic',
                          fontSize: 12.5,
                          height: 1.35,
                          color: const Color(0xFFF6F1E3)
                              .withValues(alpha: 0.78),
                        ),
                      ),
                    ],
                  ),
                ),
                _prayerStrip(),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _topBar(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(10, 6, 18, 0),
        child: Row(
          children: [
            IconButton(
              onPressed: () => Navigator.maybePop(context),
              icon: const Icon(Icons.arrow_back, size: 20),
              color: const Color(0xFFF6F1E3),
              tooltip: 'رجوع',
            ),
            const SizedBox(width: 2),
            Text(
              'سماء النهاردة',
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 13,
                color: const Color(0xFFF6F1E3).withValues(alpha: 0.72),
              ),
            ),
          ],
        ),
      );

  Widget _prayerStrip() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          for (var i = 0; i < _prayers.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(child: _chip(i)),
          ],
        ],
      ),
    );
  }

  Widget _chip(int i) {
    final p = _prayers[i];
    final selected = i == _index;
    return GestureDetector(
      onTap: () => setState(() => _index = i),
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: selected
              ? const Color(0xFFC9A84C).withValues(alpha: 0.22)
              : Colors.black.withValues(alpha: 0.28),
          border: Border.all(
            color: selected
                ? const Color(0xFFC9A84C).withValues(alpha: 0.75)
                : const Color(0xFFF6F1E3).withValues(alpha: 0.16),
          ),
        ),
        child: Column(
          children: [
            Text(
              p.name,
              maxLines: 1,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                color: const Color(0xFFF6F1E3),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              formatPrayerClock(p.at, use24: _use24, compact: true),
              maxLines: 1,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 10,
                color: const Color(0xFFF6F1E3).withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// حالة «مفيش مكان محفوظ»: بنقولها بصراحة وبنوديه للإعدادات، بدل ما نرسم
/// سما مكان مش عارفينه.
class _NoLocationScaffold extends StatelessWidget {
  final VoidCallback onBack;
  const _NoLocationScaffold({required this.onBack});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(backgroundColor: AppColors.bg, title: const Text('سماء النهاردة')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'محتاجين مكانك عشان نحسب مكان الشمس',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              arStr('شغّل تنبيهات الصلاة مرة واحدة، وبعدها الشاشة دي بتشتغل '
                  'من غير إنترنت ومن غير ما تسأل تاني.'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'IBMPlexSansArabic',
                fontSize: 13,
                height: 1.5,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
