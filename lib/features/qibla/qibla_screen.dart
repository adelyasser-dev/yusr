import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/arabic_numbers.dart';
import '../reading/app_state.dart';
import 'qibla_math.dart';

/// شاشة القبلة: بوصلة حقيقية من حسّاسات الجهاز، والاتجاه محسوب من إحداثيات
/// المستخدم المحفوظة (نفس اللي المواقيت بتتحسب بيها).
///
/// الحالات اللي بتتعرض بوضوح بدل السكوت: مفيش موقع محفوظ، أو الجهاز مالوش
/// حسّاس، أو الحسّاس مابيبعتش قراءات.
class QiblaScreen extends StatefulWidget {
  /// للرندر بس: اتجاه جاهز بدل الحسّاس، وإحداثيات جاهزة بدل المحفوظة.
  final double? debugHeading;
  final double? debugLat;
  final double? debugLng;

  const QiblaScreen({
    super.key,
    this.debugHeading,
    this.debugLat,
    this.debugLng,
  });

  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen> {
  StreamSubscription? _magSub;
  StreamSubscription? _accelSub;

  double? _heading;
  double? _lat;
  double? _lng;
  bool _loadingLocation = true;
  bool _noSensor = false;
  Timer? _sensorTimer;

  // آخر قراءة من كل حسّاس، بنحسب منهم الاتجاه.
  double? _ax, _ay, _az, _mx, _my, _mz;

  @override
  void initState() {
    super.initState();
    if (widget.debugLat != null && widget.debugLng != null) {
      _lat = widget.debugLat;
      _lng = widget.debugLng;
      _loadingLocation = false;
    } else {
      _loadLocation();
    }
    if (widget.debugHeading != null) {
      _heading = widget.debugHeading;
    } else {
      _startSensors();
    }
  }

  Future<void> _loadLocation() async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble('prayer_lat');
    final lng = prefs.getDouble('prayer_lng');
    if (!mounted) return;
    setState(() {
      _lat = lat;
      _lng = lng;
      _loadingLocation = false;
    });
  }

  void _startSensors() {
    // لو مفيش قراءة في ٣ ثواني، الجهاز غالبًا مالوش بوصلة — بنقولها صريحة
    // بدل ما نفضل مستنيين للأبد.
    _sensorTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      if (_heading == null) setState(() => _noSensor = true);
    });

    try {
      _magSub = magnetometerEventStream().listen((e) {
        _mx = e.x;
        _my = e.y;
        _mz = e.z;
        _recompute();
      }, onError: (_) {
        if (mounted) setState(() => _noSensor = true);
      });
      _accelSub = accelerometerEventStream().listen((e) {
        _ax = e.x;
        _ay = e.y;
        _az = e.z;
        _recompute();
      }, onError: (_) {});
    } catch (_) {
      setState(() => _noSensor = true);
    }
  }

  void _recompute() {
    if (_ax == null || _mx == null) return;
    final h = deviceHeading(
      accelX: _ax!,
      accelY: _ay!,
      accelZ: _az!,
      magX: _mx!,
      magY: _my!,
      magZ: _mz!,
    );
    if (h == null || !mounted) return;
    // تنعيم بسيط عشان الإبرة ما تترعشش.
    final next = _heading == null ? h : _smooth(_heading!, h);
    setState(() {
      _heading = next;
      _noSensor = false;
    });
  }

  /// متوسط دائري: الفرق بيتاخد على أقصر مسار عشان ٣٥٩ و١ يبقوا قريبين.
  double _smooth(double prev, double next) {
    final d = shortestTurn(next, prev);
    return (prev + d * 0.2) % 360;
  }

  @override
  void dispose() {
    _sensorTimer?.cancel();
    _magSub?.cancel();
    _accelSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        title: const Text('اتجاه القبلة'),
        iconTheme: IconThemeData(color: AppColors.textPrimary),
      ),
      body: SafeArea(child: _body()),
    );
  }

  Widget _body() {
    if (_loadingLocation) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_lat == null || _lng == null) {
      return _message(
        title: 'محتاجين موقعك',
        body: 'القبلة بتتحسب من مكانك، ومفيش موقع محفوظ لحد دلوقتي. '
            'شغّل تنبيه الصلاة مرة واحدة واسمح بالموقع، وبعدها الشاشة دي هتشتغل.',
        actionLabel: 'احسب موقعي دلوقتي',
        onAction: _requestLocation,
      );
    }

    final bearing = qiblaBearing(_lat!, _lng!);

    if (_noSensor) {
      return _message(
        title: 'جهازك مالوش بوصلة',
        body: 'مفيش قراءة من حسّاس الاتجاه على التليفون ده. '
            'القبلة من مكانك على ',
        bearing: bearing,
        actionLabel: 'جرّب تاني',
        onAction: () {
          setState(() => _noSensor = false);
          _sensorTimer?.cancel();
          _startSensors();
        },
      );
    }

    final heading = _heading;
    return Column(
      children: [
        const SizedBox(height: 18),
        Text('القبلة من مكانك على ${arNum(bearing.round())}° من الشمال',
            style: AppTextStyles.bodyMuted),
        const SizedBox(height: 18),
        Expanded(
          child: Center(
            child: heading == null
                ? const CircularProgressIndicator()
                : SizedBox(
                    width: 300,
                    height: 300,
                    child: CustomPaint(
                      painter: _CompassPainter(
                        heading: heading,
                        qibla: bearing,
                        gold: AppColors.gold,
                        ring: AppColors.border,
                        needle: AppColors.emerald,
                        text: AppColors.textPrimary,
                        muted: AppColors.textMuted,
                        font: AppTheme.uiFont,
                      ),
                    ),
                  ),
          ),
        ),
        if (heading != null) ...[
          Text(_instruction(bearing, heading),
              textAlign: TextAlign.center,
              style: AppTextStyles.body.copyWith(
                  fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 26),
            child: Text(
              'لو الإبرة بتتحرك لوحدها أو واقفة غلط، حرّك التليفون على شكل ٨ '
              'مرة أو مرتين عشان البوصلة تتعاير، وخليه بعيد عن أي حاجة معدنية.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMuted.copyWith(height: 1.7),
            ),
          ),
        ],
        const SizedBox(height: 26),
      ],
    );
  }

  String _instruction(double qibla, double heading) {
    final turn = shortestTurn(qibla, heading);
    final abs = turn.abs();
    if (abs <= 5) return 'أنت في اتجاه القبلة دلوقتي';
    final side = turn > 0 ? 'يمين' : 'شمال';
    return 'لف ${arNum(abs.round())}° على ${side}';
  }

  Future<void> _requestLocation() async {
    setState(() => _loadingLocation = true);
    final r = await context.read<AppState>().ensurePrayerLocation();
    if (!mounted) return;
    if (!r.ok) {
      setState(() => _loadingLocation = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(r.message)));
      return;
    }
    await _loadLocation();
  }

  Widget _message({
    required String title,
    required String body,
    double? bearing,
    String? actionLabel,
    VoidCallback? onAction,
  }) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(26, 40, 26, 26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title,
                textAlign: TextAlign.center,
                style: AppTextStyles.body.copyWith(
                    fontSize: 22, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            if (bearing == null)
              Text(body,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodyMuted.copyWith(height: 1.8))
            else
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: body),
                  TextSpan(
                      text: '${arNum(bearing.round())}° من الشمال',
                      style: TextStyle(
                          color: AppColors.gold, fontWeight: FontWeight.w700)),
                  const TextSpan(text: '، فخد الاتجاه ده من بوصلة تانية.'),
                ]),
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMuted.copyWith(height: 1.8),
              ),
            const SizedBox(height: 22),
            if (actionLabel != null)
              SizedBox(
                height: 50,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.gold,
                    foregroundColor: AppColors.isDark
                        ? AppColors.mushafChrome
                        : const Color(0xFF1B1A16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: onAction,
                  child: Text(actionLabel,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.bold)),
                ),
              ),
          ],
        ),
      );
}

/// قرص البوصلة: الشمال ثابت فوق، والإبرة بتلف مع الموبايل، والسهم الذهبي
/// بيشاور على القبلة.
class _CompassPainter extends CustomPainter {
  final double heading;
  final double qibla;
  final Color gold;
  final Color ring;
  final Color needle;
  final Color text;
  final Color muted;
  final String font;

  _CompassPainter({
    required this.heading,
    required this.qibla,
    required this.gold,
    required this.ring,
    required this.needle,
    required this.text,
    required this.muted,
    required this.font,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 10;

    canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = ring);

    // علامات كل ٣٠ درجة، وكل ٩٠ أطول.
    for (var d = 0; d < 360; d += 30) {
      final a = (d - heading) * math.pi / 180;
      final long = d % 90 == 0;
      final p1 = c + Offset(math.sin(a), -math.cos(a)) * (r - (long ? 14 : 8));
      final p2 = c + Offset(math.sin(a), -math.cos(a)) * r;
      canvas.drawLine(
          p1,
          p2,
          Paint()
            ..strokeWidth = long ? 2 : 1
            ..color = long ? gold : muted);
    }

    // الشمال على القرص بيلف مع الموبايل، عشان يبان فين الشمال الحقيقي
    // بالنسبة للي إيدك ماسكاه.
    final na = (-heading) * math.pi / 180;
    _label(canvas, 'ش', c + Offset(math.sin(na), -math.cos(na)) * (r - 26),
        gold);

    // علامة فوق ثابتة = الناحية اللي الموبايل بيبص عليها.
    final top = c + Offset(0, -r + 2);
    final path = Path()
      ..moveTo(top.dx, top.dy + 10)
      ..lineTo(top.dx - 8, top.dy - 6)
      ..lineTo(top.dx + 8, top.dy - 6)
      ..close();
    canvas.drawPath(path, Paint()..color = needle);

    // سهم القبلة: من فوق (اتجاه الموبايل) ناحية القبلة.
    final qa = (qibla - heading) * math.pi / 180;
    final qTip = c + Offset(math.sin(qa), -math.cos(qa)) * (r * 0.82);
    _arrow(canvas, c, qTip, gold);

    canvas.drawCircle(c, 6, Paint()..color = gold);
  }

  void _arrow(Canvas canvas, Offset from, Offset to, Color color) {
    final paint = Paint()..color = color;
    final dir = (to - from);
    final len = dir.distance;
    if (len == 0) return;
    final unit = dir / len;
    final perp = Offset(-unit.dy, unit.dx);
    final base = to - unit * 18;
    final path = Path()
      ..moveTo(to.dx, to.dy)
      ..lineTo(base.dx + perp.dx * 9, base.dy + perp.dy * 9)
      ..lineTo(base.dx - perp.dx * 9, base.dy - perp.dy * 9)
      ..close();
    canvas.drawPath(path, paint);
    canvas.drawLine(
        from,
        base,
        Paint()
          ..strokeWidth = 3
          ..color = color.withOpacity(0.55));
  }

  void _label(Canvas canvas, String s, Offset at, Color color) {
    final tp = TextPainter(
      text: TextSpan(
          text: s,
          style: TextStyle(color: color, fontSize: 16, fontFamily: font)),
      textDirection: TextDirection.rtl,
    )..layout();
    tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_CompassPainter old) =>
      old.heading != heading || old.qibla != qibla;
}
