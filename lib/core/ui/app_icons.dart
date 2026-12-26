import 'package:flutter/material.dart';

/// One icon language for the whole app: a 24x24 grid, round caps and joins,
/// stroke only, no fills. Path data comes from Lucide (ISC licence); the three
/// marks Lucide does not have (mushaf, khatma, reading position) are drawn on
/// the same grid with the same stroke weight.
///
/// Directional icons opt in with [AppIcon.mirrorInRtl] so nothing flips the
/// wrong way in Arabic.

enum AppIcons {
  bell, play, pause, rotateCcw, sunrise, sun, cloudSun, sunset, star, bookOpen, check, chevronLeft, chevronRight, timer, target, chartColumn, settings, bookmark, flame, crown, sprout, trophy, award, sparkles, calendar, clock, moon, smartphone, database, trash2, share2, trendingUp, pieChart, bookMarked, list, zap, activity, alertTriangle, circle, circlePlus, circleMinus, download, upload, refreshCw, chevronDown, plus, x, messageCircle, coins, smile, meh, frown, mushaf, khatma, position, search, tasbih,
}

class AppIcon extends StatelessWidget {
  const AppIcon(
    this.icon, {
    super.key,
    this.size = 24,
    this.color,
    this.stroke = 1.8,
    this.mirrorInRtl = false,
    this.semanticLabel,
  });

  final AppIcons icon;
  final double size;
  final Color? color;
  final double stroke;
  final bool mirrorInRtl;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final resolved = color ?? IconTheme.of(context).color ?? Colors.white;
    final mirror = mirrorInRtl && Directionality.of(context) == TextDirection.rtl;
    return Semantics(
      label: semanticLabel,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _AppIconPainter(icon, resolved, stroke, mirror),
        ),
      ),
    );
  }
}

class _AppIconPainter extends CustomPainter {
  _AppIconPainter(this.icon, this.color, this.stroke, this.mirror);

  final AppIcons icon;
  final Color color;
  final double stroke;
  final bool mirror;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    canvas.save();
    if (mirror) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    canvas.scale(s);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke / s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color
      ..isAntiAlias = true;
    canvas.drawPath(pathFor(icon), paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_AppIconPainter old) =>
      old.icon != icon || old.color != color || old.stroke != stroke || old.mirror != mirror;
}

Path pathFor(AppIcons icon) {
  switch (icon) {
      case AppIcons.bell:
        return _bell();
      case AppIcons.play:
        return _play();
      case AppIcons.pause:
        return _pause();
      case AppIcons.rotateCcw:
        return _rotateCcw();
      case AppIcons.sunrise:
        return _sunrise();
      case AppIcons.sun:
        return _sun();
      case AppIcons.cloudSun:
        return _cloudSun();
      case AppIcons.sunset:
        return _sunset();
      case AppIcons.star:
        return _star();
      case AppIcons.bookOpen:
        return _bookOpen();
      case AppIcons.check:
        return _check();
      case AppIcons.chevronLeft:
        return _chevronLeft();
      case AppIcons.chevronRight:
        return _chevronRight();
      case AppIcons.timer:
        return _timer();
      case AppIcons.target:
        return _target();
      case AppIcons.chartColumn:
        return _chartColumn();
      case AppIcons.settings:
        return _settings();
      case AppIcons.bookmark:
        return _bookmark();
      case AppIcons.flame:
        return _flame();
      case AppIcons.crown:
        return _crown();
      case AppIcons.sprout:
        return _sprout();
      case AppIcons.trophy:
        return _trophy();
      case AppIcons.award:
        return _award();
      case AppIcons.sparkles:
        return _sparkles();
      case AppIcons.calendar:
        return _calendar();
      case AppIcons.clock:
        return _clock();
      case AppIcons.moon:
        return _moon();
      case AppIcons.smartphone:
        return _smartphone();
      case AppIcons.database:
        return _database();
      case AppIcons.trash2:
        return _trash2();
      case AppIcons.share2:
        return _share2();
      case AppIcons.trendingUp:
        return _trendingUp();
      case AppIcons.pieChart:
        return _pieChart();
      case AppIcons.bookMarked:
        return _bookMarked();
      case AppIcons.zap:
        return _zap();
      case AppIcons.activity:
        return _activity();
      case AppIcons.list:
        return _list();
      case AppIcons.search:
        return _search();
      case AppIcons.alertTriangle:
        return _alertTriangle();
      case AppIcons.circle:
        return _circle();
      case AppIcons.circlePlus:
        return _circlePlus();
      case AppIcons.circleMinus:
        return _circleMinus();
      case AppIcons.download:
        return _download();
      case AppIcons.upload:
        return _upload();
      case AppIcons.refreshCw:
        return _refreshCw();
      case AppIcons.chevronDown:
        return _chevronDown();
      case AppIcons.tasbih:
        return _tasbih();
      case AppIcons.plus:
        return _plus();
      case AppIcons.x:
        return _x();
      case AppIcons.messageCircle:
        return _messageCircle();
      case AppIcons.coins:
        return _coins();
      case AppIcons.smile:
        return _smile();
      case AppIcons.meh:
        return _meh();
      case AppIcons.frown:
        return _frown();
      case AppIcons.mushaf:
        return _mushaf();
      case AppIcons.khatma:
        return _khatma();
      case AppIcons.position:
        return _position();
  }
}

Path _bell() {
  final p = Path();
  p.moveTo(10.268, 21);
  p.arcToPoint(const Offset(13.732, 21), radius: Radius.elliptical(2, 2), largeArc: false, clockwise: false);
  p.moveTo(3.262, 15.326);
  p.arcToPoint(const Offset(4, 17), radius: Radius.elliptical(1, 1), largeArc: false, clockwise: false);
  p.lineTo(20, 17);
  p.arcToPoint(const Offset(20.74, 15.327), radius: Radius.elliptical(1, 1), largeArc: false, clockwise: false);
  p.cubicTo(19.41, 13.956, 18, 12.499, 18, 8);
  p.arcToPoint(const Offset(6, 8), radius: Radius.elliptical(6, 6), largeArc: false, clockwise: false);
  p.cubicTo(6, 12.499, 4.589, 13.956, 3.262, 15.326);
  return p;
}

Path _play() {
  final p = Path();
  p.moveTo(5, 5);
  p.arcToPoint(const Offset(8.008, 3.272), radius: Radius.elliptical(2, 2), largeArc: false, clockwise: true);
  p.lineTo(20.005, 10.27);
  p.arcToPoint(const Offset(20.008, 13.728), radius: Radius.elliptical(2, 2), largeArc: false, clockwise: true);
  p.lineTo(8.008, 20.728);
  p.arcToPoint(const Offset(5, 19), radius: Radius.elliptical(2, 2), largeArc: false, clockwise: true);
  p.close();
  return p;
}

Path _pause() {
  final p = Path();
  p.addRect(Rect.fromLTWH(14, 3, 5, 18));
  p.addRect(Rect.fromLTWH(5, 3, 5, 18));
  return p;
}

Path _rotateCcw() {
  final p = Path();
  p.moveTo(3, 12);
  p.arcToPoint(const Offset(12, 3), radius: Radius.elliptical(9, 9), largeArc: true, clockwise: false);
  p.arcToPoint(const Offset(5.26, 5.74), radius: Radius.elliptical(9.75, 9.75), largeArc: false, clockwise: false);
  p.lineTo(3, 8);
  p.moveTo(3, 3);
  p.lineTo(3, 8);
  p.lineTo(8, 8);
  return p;
}

Path _sunrise() {
  final p = Path();
  p.moveTo(12, 3);
  p.lineTo(12, 9);
  p.moveTo(16, 17);
  p.arcToPoint(const Offset(8, 17), radius: Radius.elliptical(4, 4), largeArc: false, clockwise: false);
  p.moveTo(19.07, 9.93);
  p.lineTo(17.66, 11.34);
  p.moveTo(2, 17);
  p.lineTo(4, 17);
  p.moveTo(20, 17);
  p.lineTo(22, 17);
  p.moveTo(22, 21);
  p.lineTo(2, 21);
  p.moveTo(4.93, 9.93);
  p.lineTo(6.34, 11.34);
  p.moveTo(9, 6);
  p.lineTo(12, 3);
  p.lineTo(15, 6);
  return p;
}

Path _sun() {
  final p = Path();
  p.addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 4));
  p.moveTo(12, 2);
  p.lineTo(12, 4);
  p.moveTo(12, 20);
  p.lineTo(12, 22);
  p.moveTo(4.93, 4.93);
  p.lineTo(6.34, 6.34);
  p.moveTo(17.66, 17.66);
  p.lineTo(19.07, 19.07);
  p.moveTo(2, 12);
  p.lineTo(4, 12);
  p.moveTo(20, 12);
  p.lineTo(22, 12);
  p.moveTo(6.34, 17.66);
  p.lineTo(4.93, 19.07);
  p.moveTo(19.07, 4.93);
  p.lineTo(17.66, 6.34);
  return p;
}

Path _cloudSun() {
  final p = Path();
  p.moveTo(12, 2);
  p.lineTo(12, 4);
  p.moveTo(4.93, 4.93);
  p.lineTo(6.34, 6.34);
  p.moveTo(20, 12);
  p.lineTo(22, 12);
  p.moveTo(19.07, 4.93);
  p.lineTo(17.66, 6.34);
  p.moveTo(15.947, 12.65);
  p.arcToPoint(const Offset(10.022, 8.522), radius: Radius.elliptical(4, 4), largeArc: false, clockwise: false);
  p.moveTo(13, 22);
  p.lineTo(7, 22);
  p.arcToPoint(const Offset(11.9, 16), radius: Radius.elliptical(5, 5), largeArc: true, clockwise: true);
  p.lineTo(13, 16);
  p.arcToPoint(const Offset(13, 22), radius: Radius.elliptical(3, 3), largeArc: false, clockwise: true);
  return p;
}

Path _sunset() {
  final p = Path();
  p.moveTo(12, 9);
  p.lineTo(12, 3);
  p.moveTo(15, 6);
  p.lineTo(12, 9);
  p.lineTo(9, 6);
  p.moveTo(16, 17);
  p.arcToPoint(const Offset(8, 17), radius: Radius.elliptical(4, 4), largeArc: false, clockwise: false);
  p.moveTo(19.07, 9.93);
  p.lineTo(17.66, 11.34);
  p.moveTo(2, 17);
  p.lineTo(4, 17);
  p.moveTo(20, 17);
  p.lineTo(22, 17);
  p.moveTo(22, 21);
  p.lineTo(2, 21);
  p.moveTo(4.93, 9.93);
  p.lineTo(6.34, 11.34);
  return p;
}

Path _star() {
  final p = Path();
  p.moveTo(11.525, 2.295);
  p.arcToPoint(const Offset(12.475, 2.295), radius: Radius.elliptical(0.53, 0.53), largeArc: false, clockwise: true);
  p.lineTo(14.785, 6.974);
  p.arcToPoint(const Offset(16.38, 8.134), radius: Radius.elliptical(2.12, 2.12), largeArc: false, clockwise: false);
  p.lineTo(21.546, 8.89);
  p.arcToPoint(const Offset(21.84, 9.794), radius: Radius.elliptical(0.53, 0.53), largeArc: false, clockwise: true);
  p.lineTo(18.104, 13.432);
  p.arcToPoint(const Offset(17.493, 15.31), radius: Radius.elliptical(2.12, 2.12), largeArc: false, clockwise: false);
  p.lineTo(18.375, 20.45);
  p.arcToPoint(const Offset(17.604, 21.01), radius: Radius.elliptical(0.53, 0.53), largeArc: false, clockwise: true);
  p.lineTo(12.986, 18.582);
  p.arcToPoint(const Offset(11.013, 18.582), radius: Radius.elliptical(2.12, 2.12), largeArc: false, clockwise: false);
  p.lineTo(6.396, 21.01);
  p.arcToPoint(const Offset(5.626, 20.45), radius: Radius.elliptical(0.53, 0.53), largeArc: false, clockwise: true);
  p.lineTo(6.507, 15.311);
  p.arcToPoint(const Offset(5.896, 13.432), radius: Radius.elliptical(2.12, 2.12), largeArc: false, clockwise: false);
  p.lineTo(2.16, 9.795);
  p.arcToPoint(const Offset(2.454, 8.889), radius: Radius.elliptical(0.53, 0.53), largeArc: false, clockwise: true);
  p.lineTo(7.619, 8.134);
  p.arcToPoint(const Offset(9.216, 6.974), radius: Radius.elliptical(2.12, 2.12), largeArc: false, clockwise: false);
  p.close();
  return p;
}

Path _bookOpen() {
  final p = Path();
  p.moveTo(12, 5);
  p.lineTo(12, 21);
  p.moveTo(20.001, 19);
  p.arcToPoint(const Offset(22, 17), radius: Radius.elliptical(2, 2), largeArc: false, clockwise: false);
  p.lineTo(22, 5);
  p.arcToPoint(const Offset(20.001, 3), radius: Radius.elliptical(2, 2), largeArc: false, clockwise: false);
  p.lineTo(16, 3.002);
  p.arcToPoint(const Offset(12, 5), radius: Radius.elliptical(5, 5), largeArc: false, clockwise: false);
  p.arcToPoint(const Offset(8, 3), radius: Radius.elliptical(5, 5), largeArc: false, clockwise: false);
  p.lineTo(4, 3);
  p.arcToPoint(const Offset(2, 5), radius: Radius.elliptical(2, 2), largeArc: false, clockwise: false);
  p.lineTo(2, 17);
  p.arcToPoint(const Offset(3.999, 19), radius: Radius.elliptical(2, 2), largeArc: false, clockwise: false);
  p.lineTo(8, 19);
  p.arcToPoint(const Offset(12, 21), radius: Radius.elliptical(5, 5), largeArc: false, clockwise: true);
  p.arcToPoint(const Offset(16, 19), radius: Radius.elliptical(5, 5), largeArc: false, clockwise: true);
  p.close();
  return p;
}

Path _check() {
  final p = Path();
  p.moveTo(20, 6);
  p.lineTo(9, 17);
  p.lineTo(4, 12);
  return p;
}

Path _chevronLeft() {
  final p = Path();
  p.moveTo(15, 18);
  p.lineTo(9, 12);
  p.lineTo(15, 6);
  return p;
}

Path _chevronRight() {
  final p = Path();
  p.moveTo(9, 18);
  p.lineTo(15, 12);
  p.lineTo(9, 6);
  return p;
}

Path _timer() {
  final p = Path();
  p.moveTo(10, 2);
  p.lineTo(14, 2);
  p.moveTo(12, 14);
  p.lineTo(15, 11);
  p.addOval(Rect.fromCircle(center: const Offset(12, 14), radius: 8));
  return p;
}

Path _target() {
  final p = Path();
  p.addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 10));
  p.addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 6));
  p.addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 2));
  return p;
}

Path _chartColumn() {
  final p = Path();
  p.moveTo(3, 3);
  p.lineTo(3, 19);
  p.arcToPoint(const Offset(5, 21), radius: Radius.elliptical(2, 2), largeArc: false, clockwise: false);
  p.lineTo(21, 21);
  p.moveTo(18, 17);
  p.lineTo(18, 9);
  p.moveTo(13, 17);
  p.lineTo(13, 5);
  p.moveTo(8, 17);
  p.lineTo(8, 14);
  return p;
}

Path _settings() {
  final p = Path();
  p.moveTo(9.671, 4.136);
  p.arcToPoint(const Offset(14.33, 4.136), radius: Radius.elliptical(2.34, 2.34), largeArc: false, clockwise: true);
  p.arcToPoint(const Offset(17.649, 6.051), radius: Radius.elliptical(2.34, 2.34), largeArc: false, clockwise: false);
  p.arcToPoint(const Offset(19.979, 10.084), radius: Radius.elliptical(2.34, 2.34), largeArc: false, clockwise: true);
  p.arcToPoint(const Offset(19.979, 13.915), radius: Radius.elliptical(2.34, 2.34), largeArc: false, clockwise: false);
  p.arcToPoint(const Offset(17.649, 17.948), radius: Radius.elliptical(2.34, 2.34), largeArc: false, clockwise: true);
  p.arcToPoint(const Offset(14.33, 19.863), radius: Radius.elliptical(2.34, 2.34), largeArc: false, clockwise: false);
  p.arcToPoint(const Offset(9.671, 19.863), radius: Radius.elliptical(2.34, 2.34), largeArc: false, clockwise: true);
  p.arcToPoint(const Offset(6.351, 17.948), radius: Radius.elliptical(2.34, 2.34), largeArc: false, clockwise: false);
  p.arcToPoint(const Offset(4.021, 13.915), radius: Radius.elliptical(2.34, 2.34), largeArc: false, clockwise: true);
  p.arcToPoint(const Offset(4.021, 10.084), radius: Radius.elliptical(2.34, 2.34), largeArc: false, clockwise: false);
  p.arcToPoint(const Offset(6.35, 6.051), radius: Radius.elliptical(2.34, 2.34), largeArc: false, clockwise: true);
  p.arcToPoint(const Offset(9.669, 4.136), radius: Radius.elliptical(2.34, 2.34), largeArc: false, clockwise: false);
  p.addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 3));
  return p;
}

Path _bookmark() {
  final p = Path();
  p.moveTo(17, 3);
  p.arcToPoint(const Offset(19, 5), radius: Radius.elliptical(2, 2), largeArc: false, clockwise: true);
  p.lineTo(19, 20);
  p.arcToPoint(const Offset(17.504, 20.868), radius: Radius.elliptical(1, 1), largeArc: false, clockwise: true);
  p.lineTo(12.992, 18.29);
  p.arcToPoint(const Offset(11.008, 18.29), radius: Radius.elliptical(2, 2), largeArc: false, clockwise: false);
  p.lineTo(6.496, 20.868);
  p.arcToPoint(const Offset(5, 20), radius: Radius.elliptical(1, 1), largeArc: false, clockwise: true);
  p.lineTo(5, 5);
  p.arcToPoint(const Offset(7, 3), radius: Radius.elliptical(2, 2), largeArc: false, clockwise: true);
  p.close();
  return p;
}

Path _flame() {
  final p = Path();
  p.moveTo(12, 3);
  p.quadraticBezierTo(13, 7, 16, 9.5);
  p.quadraticBezierTo(19, 12, 19, 15);
  p.arcToPoint(const Offset(5, 15), radius: Radius.elliptical(1, 1), largeArc: false, clockwise: true);
  p.arcToPoint(const Offset(6, 12), radius: Radius.elliptical(5, 5), largeArc: false, clockwise: true);
  p.arcToPoint(const Offset(11, 12), radius: Radius.elliptical(1, 1), largeArc: false, clockwise: false);
  p.cubicTo(11, 10, 9.5, 9, 9.5, 7);
  p.quadraticBezierTo(9.5, 5, 12, 3);
  return p;
}

Path _crown() {
  final p = Path();
  p.moveTo(11.562, 3.266);
  p.arcToPoint(const Offset(12.438, 3.266), radius: Radius.elliptical(0.5, 0.5), largeArc: false, clockwise: true);
  p.lineTo(15.39, 8.87);
  p.arcToPoint(const Offset(16.906, 9.164), radius: Radius.elliptical(1, 1), largeArc: false, clockwise: false);
  p.lineTo(21.183, 5.5);
  p.arcToPoint(const Offset(21.981, 6.019), radius: Radius.elliptical(0.5, 0.5), largeArc: false, clockwise: true);
  p.lineTo(19.147, 16.265);
  p.arcToPoint(const Offset(18.191, 16.999), radius: Radius.elliptical(1, 1), largeArc: false, clockwise: true);
  p.lineTo(5.81, 16.999);
  p.arcToPoint(const Offset(4.853, 16.265), radius: Radius.elliptical(1, 1), largeArc: false, clockwise: true);
  p.lineTo(2.02, 6.02);
  p.arcToPoint(const Offset(2.818, 5.501), radius: Radius.elliptical(0.5, 0.5), largeArc: false, clockwise: true);
  p.lineTo(7.094, 9.165);
  p.arcToPoint(const Offset(8.61, 8.871), radius: Radius.elliptical(1, 1), largeArc: false, clockwise: false);
  p.close();
  p.moveTo(5, 21);
  p.lineTo(19, 21);
  return p;
}

Path _sprout() {
  final p = Path();
  p.moveTo(14, 9.536);
  p.lineTo(14, 7);
  p.arcToPoint(const Offset(18, 3), radius: Radius.elliptical(4, 4), largeArc: false, clockwise: true);
  p.lineTo(19.5, 3);
  p.arcToPoint(const Offset(20, 3.5), radius: Radius.elliptical(0.5, 0.5), largeArc: false, clockwise: true);
  p.lineTo(20, 5);
  p.arcToPoint(const Offset(16, 9), radius: Radius.elliptical(4, 4), largeArc: false, clockwise: true);
  p.arcToPoint(const Offset(12, 13), radius: Radius.elliptical(4, 4), largeArc: false, clockwise: false);
  p.cubicTo(12, 15, 13, 16, 13, 18);
  p.arcToPoint(const Offset(12, 21), radius: Radius.elliptical(5, 5), largeArc: false, clockwise: true);
  p.moveTo(4, 9);
  p.arcToPoint(const Offset(12, 13), radius: Radius.elliptical(5, 5), largeArc: false, clockwise: true);
  p.arcToPoint(const Offset(4, 9), radius: Radius.elliptical(5, 5), largeArc: false, clockwise: true);
  p.moveTo(5, 21);
  p.lineTo(19, 21);
  return p;
}

Path _trophy() {
  final p = Path();
  p.moveTo(10, 14.66);
  p.lineTo(10, 17);
  p.arcToPoint(const Offset(9, 18), radius: Radius.elliptical(1, 1), largeArc: false, clockwise: true);
  p.arcToPoint(const Offset(7, 20), radius: Radius.elliptical(2, 2), largeArc: false, clockwise: false);
  p.lineTo(7, 22);
  p.moveTo(14, 14.66);
  p.lineTo(14, 17);
  p.arcToPoint(const Offset(15, 18), radius: Radius.elliptical(1, 1), largeArc: false, clockwise: false);
  p.arcToPoint(const Offset(17, 20), radius: Radius.elliptical(2, 2), largeArc: false, clockwise: true);
  p.lineTo(17, 22);
  p.moveTo(17.916, 10);
  p.lineTo(19.5, 10);
  p.arcToPoint(const Offset(22, 7.5), radius: Radius.elliptical(2.5, 2.5), largeArc: false, clockwise: false);
  p.lineTo(22, 5);
  p.arcToPoint(const Offset(21, 4), radius: Radius.elliptical(1, 1), largeArc: false, clockwise: false);
  p.lineTo(18, 4);
  p.moveTo(4, 22);
  p.lineTo(20, 22);
  p.moveTo(6, 9);
  p.arcToPoint(const Offset(18, 9), radius: Radius.elliptical(6, 6), largeArc: false, clockwise: false);
  p.lineTo(18, 3);
  p.arcToPoint(const Offset(17, 2), radius: Radius.elliptical(1, 1), largeArc: false, clockwise: false);
  p.lineTo(7, 2);
  p.arcToPoint(const Offset(6, 3), radius: Radius.elliptical(1, 1), largeArc: false, clockwise: false);
  p.close();
  p.moveTo(6.084, 10);
  p.lineTo(4.5, 10);
  p.arcToPoint(const Offset(2, 7.5), radius: Radius.elliptical(2.5, 2.5), largeArc: false, clockwise: true);
  p.lineTo(2, 5);
  p.arcToPoint(const Offset(3, 4), radius: Radius.elliptical(1, 1), largeArc: false, clockwise: true);
  p.lineTo(6, 4);
  return p;
}

Path _award() {
  final p = Path();
  p.moveTo(15.477, 12.89);
  p.lineTo(16.992, 21.416);
  p.arcToPoint(const Offset(16.182, 21.886), radius: Radius.elliptical(0.5, 0.5), largeArc: false, clockwise: true);
  p.lineTo(12.602, 19.199);
  p.arcToPoint(const Offset(11.405, 19.199), radius: Radius.elliptical(1, 1), largeArc: false, clockwise: false);
  p.lineTo(7.819, 21.885);
  p.arcToPoint(const Offset(7.009, 21.416), radius: Radius.elliptical(0.5, 0.5), largeArc: false, clockwise: true);
  p.lineTo(8.523, 12.89);
  p.addOval(Rect.fromCircle(center: const Offset(12, 8), radius: 6));
  return p;
}

Path _sparkles() {
  final p = Path();
  p.moveTo(11.017, 2.814);
  p.arcToPoint(const Offset(12.983, 2.814), radius: Radius.elliptical(1, 1), largeArc: false, clockwise: true);
  p.lineTo(14.034, 8.372);
  p.arcToPoint(const Offset(15.628, 9.966), radius: Radius.elliptical(2, 2), largeArc: false, clockwise: false);
  p.lineTo(21.186, 11.017);
  p.arcToPoint(const Offset(21.186, 12.983), radius: Radius.elliptical(1, 1), largeArc: false, clockwise: true);
  p.lineTo(15.628, 14.034);
  p.arcToPoint(const Offset(14.034, 15.628), radius: Radius.elliptical(2, 2), largeArc: false, clockwise: false);
  p.lineTo(12.983, 21.186);
  p.arcToPoint(const Offset(11.017, 21.186), radius: Radius.elliptical(1, 1), largeArc: false, clockwise: true);
  p.lineTo(9.966, 15.628);
  p.arcToPoint(const Offset(8.372, 14.034), radius: Radius.elliptical(2, 2), largeArc: false, clockwise: false);
  p.lineTo(2.814, 12.983);
  p.arcToPoint(const Offset(2.814, 11.017), radius: Radius.elliptical(1, 1), largeArc: false, clockwise: true);
  p.lineTo(8.372, 9.966);
  p.arcToPoint(const Offset(9.966, 8.372), radius: Radius.elliptical(2, 2), largeArc: false, clockwise: false);
  p.close();
  p.moveTo(20, 2);
  p.lineTo(20, 6);
  p.moveTo(22, 4);
  p.lineTo(18, 4);
  p.addOval(Rect.fromCircle(center: const Offset(4, 20), radius: 2));
  return p;
}

Path _calendar() {
  final p = Path();
  p.moveTo(8, 2);
  p.lineTo(8, 5);
  p.moveTo(16, 2);
  p.lineTo(16, 5);
  p.addRect(Rect.fromLTWH(3, 3, 18, 18));
  p.moveTo(3, 9);
  p.lineTo(21, 9);
  return p;
}

Path _clock() {
  final p = Path();
  p.addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 10));
  p.moveTo(12, 6);
  p.lineTo(12, 12);
  p.lineTo(16, 14);
  return p;
}

Path _moon() {
  final p = Path();
  p.moveTo(20.985, 12.486);
  p.arcToPoint(const Offset(11.512, 3.014), radius: Radius.elliptical(9, 9), largeArc: true, clockwise: true);
  p.cubicTo(11.917, 2.992, 12.129, 3.474, 11.914, 3.817);
  p.arcToPoint(const Offset(20.182, 12.085), radius: Radius.elliptical(6, 6), largeArc: false, clockwise: false);
  p.cubicTo(20.526, 11.87, 21.007, 12.081, 20.985, 12.486);
  return p;
}

Path _smartphone() {
  final p = Path();
  p.addRect(Rect.fromLTWH(6, 2, 12, 20));
  p.moveTo(12, 18);
  p.lineTo(12.01, 18);
  return p;
}

Path _database() {
  final p = Path();
  p.moveTo(3, 5);
  p.lineTo(3, 19);
  p.arcToPoint(const Offset(21, 19), radius: Radius.elliptical(9, 3), largeArc: false, clockwise: false);
  p.lineTo(21, 5);
  p.moveTo(3, 12);
  p.arcToPoint(const Offset(21, 12), radius: Radius.elliptical(9, 3), largeArc: false, clockwise: false);
  return p;
}

Path _trash2() {
  final p = Path();
  // الغطا، وجسم السلة، وإيدها، وخطين جوه.
  p.moveTo(3, 6);
  p.lineTo(21, 6);
  p.moveTo(5, 6);
  p.lineTo(5, 20);
  p.lineTo(19, 20);
  p.lineTo(19, 6);
  p.moveTo(9, 6);
  p.lineTo(9, 3);
  p.lineTo(15, 3);
  p.lineTo(15, 6);
  p.moveTo(10, 11);
  p.lineTo(10, 17);
  p.moveTo(14, 11);
  p.lineTo(14, 17);
  return p;
}

Path _share2() {
  final p = Path();
  p.addOval(Rect.fromCircle(center: const Offset(18, 5), radius: 3));
  p.addOval(Rect.fromCircle(center: const Offset(6, 12), radius: 3));
  p.addOval(Rect.fromCircle(center: const Offset(18, 19), radius: 3));
  p.moveTo(8.59, 13.51);
  p.lineTo(15.42, 17.49);
  p.moveTo(15.41, 6.51);
  p.lineTo(8.59, 10.49);
  return p;
}

Path _trendingUp() {
  final p = Path();
  p.moveTo(16, 7);
  p.lineTo(22, 7);
  p.lineTo(22, 13);
  p.moveTo(22, 7);
  p.lineTo(13.5, 15.5);
  p.lineTo(8.5, 10.5);
  p.lineTo(2, 17);
  return p;
}

Path _pieChart() {
  final p = Path();
  // دايرة ناقصة ربع، والربع اللي اتشال مرسوم كوتد من المركز.
  p.moveTo(21.21, 15.89);
  p.arcToPoint(const Offset(8, 2.83),
      radius: const Radius.circular(10), largeArc: true, clockwise: false);
  p.moveTo(22, 12);
  p.arcToPoint(const Offset(12, 2),
      radius: const Radius.circular(10), largeArc: false, clockwise: false);
  p.lineTo(12, 12);
  p.close();
  return p;
}

Path _bookMarked() {
  final p = Path();
  // كتاب مفتوح من تحت، وعليه علامة مرجعية.
  p.moveTo(4, 19.5);
  p.arcToPoint(const Offset(6.5, 17),
      radius: const Radius.circular(2.5), largeArc: false, clockwise: true);
  p.lineTo(20, 17);
  p.moveTo(6.5, 2);
  p.lineTo(20, 2);
  p.lineTo(20, 22);
  p.lineTo(6.5, 22);
  p.arcToPoint(const Offset(4, 19.5),
      radius: const Radius.circular(2.5), largeArc: false, clockwise: true);
  p.lineTo(4, 4.5);
  p.arcToPoint(const Offset(6.5, 2),
      radius: const Radius.circular(2.5), largeArc: false, clockwise: true);
  p.moveTo(10, 2);
  p.lineTo(10, 10);
  p.lineTo(13, 7);
  p.lineTo(16, 10);
  p.lineTo(16, 2);
  return p;
}

Path _zap() {
  final p = Path();
  p.moveTo(15.914, 4);
  p.arcToPoint(const Offset(13.44, 2.439), radius: Radius.elliptical(1.5, 1.5), largeArc: false, clockwise: false);
  p.lineTo(4.44, 11.439);
  p.arcToPoint(const Offset(5.5, 14), radius: Radius.elliptical(1.5, 1.5), largeArc: false, clockwise: false);
  p.lineTo(9.502, 14);
  p.arcToPoint(const Offset(9.973, 14.666), radius: Radius.elliptical(0.5, 0.5), largeArc: false, clockwise: true);
  p.lineTo(8.086, 20);
  p.arcToPoint(const Offset(10.561, 21.56), radius: Radius.elliptical(1.5, 1.5), largeArc: false, clockwise: false);
  p.lineTo(19.561, 12.56);
  p.arcToPoint(const Offset(18.5, 10), radius: Radius.elliptical(1.5, 1.5), largeArc: false, clockwise: false);
  p.lineTo(14.503, 10);
  p.arcToPoint(const Offset(14.031, 9.333), radius: Radius.elliptical(0.5, 0.5), largeArc: false, clockwise: true);
  p.close();
  return p;
}

Path _activity() {
  final p = Path();
  p.moveTo(22, 12);
  p.lineTo(19.52, 12);
  p.arcToPoint(const Offset(17.59, 13.46), radius: Radius.elliptical(2, 2), largeArc: false, clockwise: false);
  p.lineTo(15.24, 21.82);
  p.arcToPoint(const Offset(14.76, 21.82), radius: Radius.elliptical(0.25, 0.25), largeArc: false, clockwise: true);
  p.lineTo(9.24, 2.18);
  p.arcToPoint(const Offset(8.76, 2.18), radius: Radius.elliptical(0.25, 0.25), largeArc: false, clockwise: false);
  p.lineTo(6.41, 10.54);
  p.arcToPoint(const Offset(4.49, 12), radius: Radius.elliptical(2, 2), largeArc: false, clockwise: true);
  p.lineTo(2, 12);
  return p;
}

Path _list() {
  final p = Path();
  p.moveTo(8, 6);  p.lineTo(21, 6);
  p.moveTo(8, 12); p.lineTo(21, 12);
  p.moveTo(8, 18); p.lineTo(21, 18);
  p.moveTo(3, 6);  p.lineTo(3.01, 6);
  p.moveTo(3, 12); p.lineTo(3.01, 12);
  p.moveTo(3, 18); p.lineTo(3.01, 18);
  return p;
}

/// عدسة البحث: دايرة ومقبضها، على نفس الشبكة وبنفس سُمك الخط.
Path _search() {
  final p = Path();
  p.addOval(Rect.fromCircle(center: const Offset(10.5, 10.5), radius: 7));
  p.moveTo(15.6, 15.6);
  p.lineTo(21, 21);
  return p;
}

Path _alertTriangle() {
  // كان بيرجع مسار فاضي، فكل مكان في التطبيق بيستخدم المثلث ده كان بيعرض
  // فراغ من غير أي خطأ. الرسم على نفس الشبكة ٢٤×٢٤ وبحدود مدوّرة.
  final p = Path();
  p.moveTo(10.29, 3.86);
  p.lineTo(1.82, 18);
  p.lineTo(22.18, 18);
  p.close();
  p.moveTo(12, 9);
  p.lineTo(12, 13);
  p.moveTo(12, 17);
  p.lineTo(12.01, 17);
  return p;
}

Path _circle() {
  final p = Path();
  p.addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 10));
  return p;
}

Path _circlePlus() {
  final p = Path();
  p.addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 10));
  p.moveTo(8, 12);
  p.lineTo(16, 12);
  p.moveTo(12, 8);
  p.lineTo(12, 16);
  return p;
}

Path _circleMinus() {
  final p = Path();
  p.addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 10));
  p.moveTo(8, 12);
  p.lineTo(16, 12);
  return p;
}

Path _download() {
  final p = Path();
  p.moveTo(12, 15);
  p.lineTo(12, 3);
  p.moveTo(21, 15);
  p.lineTo(21, 19);
  p.arcToPoint(const Offset(19, 21), radius: Radius.elliptical(2, 2), largeArc: false, clockwise: true);
  p.lineTo(5, 21);
  p.arcToPoint(const Offset(3, 19), radius: Radius.elliptical(2, 2), largeArc: false, clockwise: true);
  p.lineTo(3, 15);
  p.moveTo(7, 10);
  p.lineTo(12, 15);
  p.lineTo(17, 10);
  return p;
}

Path _upload() {
  final p = Path();
  p.moveTo(12, 3);
  p.lineTo(12, 15);
  p.moveTo(17, 8);
  p.lineTo(12, 3);
  p.lineTo(7, 8);
  p.moveTo(21, 15);
  p.lineTo(21, 19);
  p.arcToPoint(const Offset(19, 21), radius: Radius.elliptical(2, 2), largeArc: false, clockwise: true);
  p.lineTo(5, 21);
  p.arcToPoint(const Offset(3, 19), radius: Radius.elliptical(2, 2), largeArc: false, clockwise: true);
  p.lineTo(3, 15);
  return p;
}

Path _refreshCw() {
  final p = Path();
  p.moveTo(3, 12);
  p.arcToPoint(const Offset(12, 3), radius: Radius.elliptical(9, 9), largeArc: false, clockwise: true);
  p.arcToPoint(const Offset(18.74, 5.74), radius: Radius.elliptical(9.75, 9.75), largeArc: false, clockwise: true);
  p.lineTo(21, 8);
  p.moveTo(21, 3);
  p.lineTo(21, 8);
  p.lineTo(16, 8);
  p.moveTo(21, 12);
  p.arcToPoint(const Offset(12, 21), radius: Radius.elliptical(9, 9), largeArc: false, clockwise: true);
  p.arcToPoint(const Offset(5.26, 18.26), radius: Radius.elliptical(9.75, 9.75), largeArc: false, clockwise: true);
  p.lineTo(3, 16);
  p.moveTo(8, 16);
  p.lineTo(3, 16);
  p.lineTo(3, 21);
  return p;
}

Path _chevronDown() {
  final p = Path();
  p.moveTo(6, 9);
  p.lineTo(12, 15);
  p.lineTo(18, 9);
  return p;
}

Path _plus() {
  final p = Path();
  p.moveTo(5, 12);
  p.lineTo(19, 12);
  p.moveTo(12, 5);
  p.lineTo(12, 19);
  return p;
}

Path _x() {
  final p = Path();
  p.moveTo(18, 6);
  p.lineTo(6, 18);
  p.moveTo(6, 6);
  p.lineTo(18, 18);
  return p;
}

Path _messageCircle() {
  final p = Path();
  p.moveTo(2.992, 16.342);
  p.arcToPoint(const Offset(3.086, 17.509), radius: Radius.elliptical(2, 2), largeArc: false, clockwise: true);
  p.lineTo(2.021, 20.799);
  p.arcToPoint(const Offset(3.257, 21.967), radius: Radius.elliptical(1, 1), largeArc: false, clockwise: false);
  p.lineTo(6.67, 20.969);
  p.arcToPoint(const Offset(7.769, 21.061), radius: Radius.elliptical(2, 2), largeArc: false, clockwise: true);
  p.arcToPoint(const Offset(2.992, 16.342), radius: Radius.elliptical(10, 10), largeArc: true, clockwise: false);
  return p;
}

Path _coins() {
  final p = Path();
  p.moveTo(13.744, 17.736);
  p.arcToPoint(const Offset(6.264, 10.256), radius: Radius.elliptical(6, 6), largeArc: true, clockwise: true);
  p.moveTo(15, 6);
  p.lineTo(16, 6);
  p.lineTo(16, 10);
  p.moveTo(6.134, 14.768);
  p.lineTo(7, 14.268);
  p.lineTo(9, 17.732);
  p.addOval(Rect.fromCircle(center: const Offset(16, 8), radius: 6));
  return p;
}

Path _khatma() {
  final p = Path();
  p.moveTo(20.684, 15.597);
  p.lineTo(16.243, 16.243);
  p.lineTo(15.597, 20.684);
  p.lineTo(12, 18);
  p.lineTo(8.403, 20.684);
  p.lineTo(7.757, 16.243);
  p.lineTo(3.316, 15.597);
  p.lineTo(6, 12);
  p.lineTo(3.316, 8.403);
  p.lineTo(7.757, 7.757);
  p.lineTo(8.403, 3.316);
  p.lineTo(12, 6);
  p.lineTo(15.597, 3.316);
  p.lineTo(16.243, 7.757);
  p.lineTo(20.684, 8.403);
  p.lineTo(18, 12);
  p.close();
  return p;
}

Path _mushaf() {
  final p = Path();
  p.moveTo(12, 6.2);
  p.cubicTo(9.9, 4.9, 7.4, 4.5, 4.8, 4.7);
  p.lineTo(4.8, 17.4);
  p.cubicTo(7.4, 17.2, 9.9, 17.6, 12, 18.9);
  p.cubicTo(14.1, 17.6, 16.6, 17.2, 19.2, 17.4);
  p.lineTo(19.2, 4.7);
  p.cubicTo(16.6, 4.5, 14.1, 4.9, 12, 6.2);
  p.close();
  p.moveTo(12, 6.2);
  p.lineTo(12, 18.9);
  p.moveTo(6.9, 8.4);
  p.lineTo(9.9, 8.7);
  p.moveTo(6.9, 11.4);
  p.lineTo(9.9, 11.7);
  p.moveTo(14.1, 8.7);
  p.lineTo(17.1, 8.4);
  p.moveTo(14.1, 11.7);
  p.lineTo(17.1, 11.4);
  return p;
}

Path _position() {
  final p = Path();
  p.moveTo(7, 3.5);
  p.lineTo(17, 3.5);
  p.arcToPoint(const Offset(18, 4.5), radius: const Radius.circular(1), clockwise: true);
  p.lineTo(18, 21);
  p.lineTo(12, 17);
  p.lineTo(6, 21);
  p.lineTo(6, 4.5);
  p.arcToPoint(const Offset(7, 3.5), radius: const Radius.circular(1), clockwise: true);
  p.close();
  p.moveTo(9.2, 8.4);
  p.lineTo(14.8, 8.4);
  return p;
}

Path _smile() {
  final p = Path();
  p.addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 9));
  p.addOval(Rect.fromCircle(center: const Offset(9, 10), radius: 0.9));
  p.addOval(Rect.fromCircle(center: const Offset(15, 10), radius: 0.9));
  p.moveTo(8, 14.2);
  p.quadraticBezierTo(12, 18.4, 16, 14.2);
  return p;
}

Path _meh() {
  final p = Path();
  p.addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 9));
  p.addOval(Rect.fromCircle(center: const Offset(9, 10), radius: 0.9));
  p.addOval(Rect.fromCircle(center: const Offset(15, 10), radius: 0.9));
  p.moveTo(8.4, 15.2);
  p.lineTo(15.6, 15.2);
  return p;
}

Path _frown() {
  final p = Path();
  p.addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 9));
  p.addOval(Rect.fromCircle(center: const Offset(9, 10), radius: 0.9));
  p.addOval(Rect.fromCircle(center: const Offset(15, 10), radius: 0.9));
  p.moveTo(8, 16.4);
  p.quadraticBezierTo(12, 12.4, 16, 16.4);
  return p;
}

/// المسبحة: عشرة خرزات على الخيط، والخرزة اللي تحت (خرزة الإمام) أكبر شوية.
/// مفيش أي حاجة نازلة تحت الدايرة، عشان الأيقونة تفضل في وسط المساحة زي
/// باقي أيقونات الشريط وماتلمسش النقطة اللي تحت التبويب المفعّل.
Path _tasbih() {
  final p = Path();
  const beads = <Offset>[
    Offset(12, 4.8),
    Offset(16.23, 6.18),
    Offset(18.85, 9.78),
    Offset(18.85, 14.22),
    Offset(16.23, 17.82),
    Offset(7.77, 17.82),
    Offset(5.15, 14.22),
    Offset(5.15, 9.78),
    Offset(7.77, 6.18),
  ];
  for (final c in beads) {
    p.addOval(Rect.fromCircle(center: c, radius: 1.15));
  }
  // خرزة الإمام: أكبر شوية وفي نص الكوت تحت
  p.addOval(Rect.fromCircle(center: const Offset(12, 19.2), radius: 1.6));
  return p;
}
