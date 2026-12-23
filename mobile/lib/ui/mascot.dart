import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'theme.dart';

enum Mood { idle, happy, sleep, sad, wow }

/// Bao, the app mascot: a steamed bun drawn in code so it can change mood,
/// blink and breathe without image assets.
class Mascot extends StatefulWidget {
  final Mood mood;
  final double size;
  final Color? color; // body; defaults to the accent
  final bool animate;
  final bool crown;
  const Mascot({super.key, this.mood = Mood.idle, this.size = 96, this.color, this.animate = true, this.crown = false});

  @override
  State<Mascot> createState() => _MascotState();
}

class _MascotState extends State<Mascot> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 4));

  void _sync() {
    if (widget.animate && !reduceMotion(context)) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(Mascot old) {
    super.didUpdateWidget(old);
    if (old.animate != widget.animate) _sync();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.square(widget.size),
            painter: MascotPainter(mood: widget.mood, body: widget.color ?? context.c.accent, crown: widget.crown, t: _c),
          ),
        ),
      );
}

/// Draws in a 100x100 box. Public so the launcher icon can reuse it.
class MascotPainter extends CustomPainter {
  final Mood mood;
  final Color body;
  final bool crown;
  final Animation<double> t;
  MascotPainter({required this.mood, required this.body, this.crown = false, this.t = kAlwaysDismissedAnimation}) : super(repaint: t);

  static const _face = Color(0xFF1F2A23);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100);

    final shade = Color.lerp(body, _face, .2)!;
    final light = Color.lerp(body, Colors.white, .32)!;

    // steamer paper
    canvas.drawPath(
      Path()..addPolygon(const [Offset(20, 83), Offset(80, 83), Offset(87, 93), Offset(13, 93)], true),
      Paint()
        ..color = Color.lerp(body, Colors.white, .72)!
        ..strokeJoin = StrokeJoin.round,
    );

    // breathe from the base up
    final b = math.sin(t.value * 2 * math.pi) * .018;
    canvas.translate(50, 90);
    canvas.scale(1 - b * .6, 1 + b);
    canvas.translate(-50, -90);

    final bun = Path()
      ..moveTo(7, 65)
      ..cubicTo(7, 41, 27, 25, 50, 23)
      ..cubicTo(73, 25, 93, 41, 93, 65)
      ..cubicTo(93, 84, 77, 90, 50, 90)
      ..cubicTo(23, 90, 7, 84, 7, 65)
      ..close();
    canvas.drawPath(bun, Paint()..color = body);

    // twisted pleats
    final pleat = Paint()
      ..color = shade
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.6;
    for (final (cx, cy, x, y) in const [(33.0, 25.0, 23.0, 40.0), (45.0, 30.0, 38.0, 42.0), (59.0, 32.0, 56.0, 42.0), (72.0, 31.0, 75.0, 41.0)]) {
      canvas.drawPath(Path()..moveTo(51, 24)..quadraticBezierTo(cx, cy, x, y), pleat);
    }
    // top knot, swirled to one side
    canvas.drawPath(
      Path()
        ..moveTo(39, 25)
        ..cubicTo(38, 14, 48, 9, 58, 8)
        ..cubicTo(55, 13, 62, 15, 61, 25)
        ..cubicTo(54, 29, 45, 29, 39, 25)
        ..close(),
      Paint()..color = body,
    );
    canvas.drawPath(Path()..moveTo(45, 24)..quadraticBezierTo(46, 16, 54, 13), pleat);

    if (mood == Mood.happy || mood == Mood.wow) {
      final cheek = Paint()..color = light;
      canvas.drawOval(Rect.fromCenter(center: const Offset(24, 68), width: 12, height: 8), cheek);
      canvas.drawOval(Rect.fromCenter(center: const Offset(76, 68), width: 12, height: 8), cheek);
    }
    _drawFace(canvas);
    if (crown) _drawCrown(canvas);
    canvas.restore();
  }

  void _drawFace(Canvas canvas) {
    final fill = Paint()..color = _face;
    final line = Paint()
      ..color = _face
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.4;
    const l = Offset(36, 59), r = Offset(64, 59);
    void arc(Offset o, double w, double h) =>
        canvas.drawPath(Path()..moveTo(o.dx - w, o.dy)..quadraticBezierTo(o.dx, o.dy + h, o.dx + w, o.dy), line);
    void eye(Offset o, double w, double h) {
      canvas.drawOval(Rect.fromCenter(center: o, width: w, height: h), fill);
      canvas.drawCircle(o + Offset(w * .16, -h * .2), w * .19, Paint()..color = Colors.white);
    }

    final blink = t.value > .93 && t.value < .97;
    switch (mood) {
      case Mood.idle:
        for (final o in const [l, r]) {
          blink ? arc(o, 4.5, 2) : eye(o, 8.5, 11);
        }
        arc(const Offset(50, 67), 5.5, 7);
      case Mood.happy:
        arc(l + const Offset(0, 2), 6, -10);
        arc(r + const Offset(0, 2), 6, -10);
        canvas.drawPath(
          Path()
            ..moveTo(42, 66)
            ..quadraticBezierTo(50, 68, 58, 66)
            ..quadraticBezierTo(57, 77, 50, 77)
            ..quadraticBezierTo(43, 77, 42, 66)
            ..close(),
          fill,
        );
      case Mood.sleep:
        arc(l, 5.5, 6);
        arc(r, 5.5, 6);
        arc(const Offset(50, 69), 3, 3);
      case Mood.sad:
        blink ? arc(l, 4.5, 2) : eye(l, 8, 10);
        blink ? arc(r, 4.5, 2) : eye(r, 8, 10);
        canvas.drawLine(const Offset(29, 51), const Offset(38, 47), line);
        canvas.drawLine(const Offset(71, 51), const Offset(62, 47), line);
        arc(const Offset(50, 74), 6, -8);
      case Mood.wow:
        eye(l, 11, 14);
        eye(r, 11, 14);
        canvas.drawOval(Rect.fromCenter(center: const Offset(50, 73), width: 9, height: 11), fill);
    }
  }

  void _drawCrown(Canvas canvas) {
    canvas.drawPath(
      Path()..addPolygon(const [Offset(33, 21), Offset(30, 3), Offset(41, 11), Offset(50, 0), Offset(59, 11), Offset(70, 3), Offset(67, 21)], true),
      Paint()..color = const Color(0xFFFFD35C),
    );
  }

  @override
  bool shouldRepaint(MascotPainter old) => old.mood != mood || old.body != body || old.crown != crown;
}
