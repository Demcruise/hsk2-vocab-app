import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../data/app_state.dart';
import '../data/content.dart';
import '../data/models.dart';
import 'kit.dart';
import 'theme.dart';

/// Tracing surface for one hanzi character, validated stroke-by-stroke
/// against the bundled hanzi-writer median data (offline).
///
/// Coordinate space: hanzi-writer uses a 1024 box with raw y flipped —
/// display y = 900 - rawY.
class StrokeTraceView extends StatefulWidget {
  final StrokeChar ch;
  final double size;
  final void Function(int mistakes) onComplete;
  final void Function(int mistakes)? onMistake;
  const StrokeTraceView({super.key, required this.ch, required this.size, required this.onComplete, this.onMistake});

  @override
  State<StrokeTraceView> createState() => StrokeTraceViewState();
}

class StrokeTraceViewState extends State<StrokeTraceView> {
  int _done = 0;
  int _mistakes = 0;
  int _missOnCur = 0;
  List<Offset> _cur = [];
  bool _finished = false;
  bool _replaying = false;
  int? _pointer;

  static const _rawBox = 1024.0;
  double get _scale => widget.size / _rawBox;
  Offset _m(double x, double y) => Offset(x * _scale, (900 - y) * _scale);

  List<Offset> _medianPts(int i) => widget.ch.medians[i].map((p) => _m(p.$1, p.$2)).toList();

  List<Offset> _resample(List<Offset> pts, int n) {
    if (pts.isEmpty) return const [];
    if (pts.length == 1) return List.filled(n, pts.first);
    final seg = <double>[0];
    var total = 0.0;
    for (var i = 1; i < pts.length; i++) {
      total += (pts[i] - pts[i - 1]).distance;
      seg.add(total);
    }
    if (total < 1) return List.filled(n, pts.first);
    final out = <Offset>[];
    var j = 0;
    for (var k = 0; k < n; k++) {
      final t = total * k / (n - 1);
      while (j < seg.length - 2 && seg[j + 1] < t) { j++; }
      final f = (t - seg[j]) / (seg[j + 1] - seg[j] + 1e-9);
      out.add(Offset.lerp(pts[j], pts[j + 1], f.clamp(0.0, 1.0))!);
    }
    return out;
  }

  double _meanDist(List<Offset> a, List<Offset> b) {
    var s = 0.0;
    for (var i = 0; i < a.length; i++) { s += (a[i] - b[i]).distance; }
    return s / a.length;
  }

  bool _judge(List<Offset> drawn) {
    if (drawn.length < 2) return false;
    final med = _medianPts(_done);
    final rU = _resample(drawn, 24), rM = _resample(med, 24);
    final box = widget.size;
    final startOk = (rU.first - rM.first).distance < box * .26;
    final endOk = (rU.last - rM.last).distance < box * .26;
    final devOk = _meanDist(rU, rM) < box * .17;
    return startOk && endOk && devOk;
  }

  void _endStroke() {
    if (_finished || _replaying || _done >= widget.ch.strokeCount) return;
    final ok = _judge(_cur);
    setState(() {
      _cur = [];
      if (ok) {
        _done++;
        _missOnCur = 0;
        if (_done >= widget.ch.strokeCount) {
          _finished = true;
          widget.onComplete(_mistakes);
        }
      } else {
        _mistakes++;
        _missOnCur++;
        widget.onMistake?.call(_mistakes);
      }
    });
  }

  /// Reveal strokes one-by-one, then hand the canvas back.
  Future<void> replay() async {
    if (_replaying) return;
    setState(() { _done = 0; _cur = []; _finished = false; _replaying = true; });
    for (var i = 0; i < widget.ch.strokeCount; i++) {
      await Future.delayed(const Duration(milliseconds: 650));
      if (!mounted) return;
      setState(() => _done = i + 1);
    }
    await Future.delayed(const Duration(milliseconds: 300));
    if (mounted) setState(() { _done = 0; _replaying = false; });
  }

  @override
  Widget build(BuildContext context) {
    // Raw pointer events plus an eager recognizer: a drag recognizer would lose
    // the first pixels of a stroke, and vertical strokes would scroll the page.
    return RawGestureDetector(
      gestures: {
        EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(EagerGestureRecognizer.new, (_) {}),
      },
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) {
          if (_pointer != null) return;
          _pointer = e.pointer;
          setState(() => _cur = [e.localPosition]);
        },
        onPointerMove: (e) {
          if (e.pointer == _pointer) setState(() => _cur = [..._cur, e.localPosition]);
        },
        onPointerUp: (e) {
          if (e.pointer != _pointer) return;
          _pointer = null;
          // A plain tap is not a stroke.
          if (_cur.length > 1) { _endStroke(); } else { setState(() => _cur = []); }
        },
        onPointerCancel: (e) {
          if (e.pointer != _pointer) return;
          _pointer = null;
          setState(() => _cur = []);
        },
        child: CustomPaint(
          size: Size.square(widget.size),
          painter: _TracePainter(
            ch: widget.ch,
            toDisp: _m,
            done: _done,
            cur: _cur,
            c: context.c,
            hint: _missOnCur >= 2,
            showGhost: !_finished,
          ),
        ),
      ),
    );
  }
}

class _TracePainter extends CustomPainter {
  final StrokeChar ch;
  final Offset Function(double x, double y) toDisp;
  final int done;
  final List<Offset> cur;
  final AppColors c;
  final bool hint;
  final bool showGhost;
  _TracePainter({required this.ch, required this.toDisp, required this.done, required this.cur, required this.c, required this.hint, required this.showGhost});

  Paint _line(Color c, double w) => Paint()
    ..color = c
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..style = PaintingStyle.stroke;

  Path _med(List<(double, double)> pts) {
    final p = Path();
    for (var i = 0; i < pts.length; i++) {
      final o = toDisp(pts[i].$1, pts[i].$2);
      if (i == 0) { p.moveTo(o.dx, o.dy); } else { p.lineTo(o.dx, o.dy); }
    }
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()..color = c.line;
    canvas.drawLine(Offset(size.width / 2, 0), Offset(size.width / 2, size.height), grid);
    canvas.drawLine(Offset(0, size.height / 2), Offset(size.width, size.height / 2), grid);

    // ghost = all remaining strokes as fat translucent centerlines
    if (showGhost) {
      final gp = _line(c.soft, size.width * .09);
      for (var i = done + 1; i < ch.strokeCount; i++) {
        canvas.drawPath(_med(ch.medians[i]), gp);
      }
      // the stroke to write next is darker
      if (done < ch.strokeCount) canvas.drawPath(_med(ch.medians[done]), _line(c.softStrong, size.width * .09));
    }
    // done strokes — solid
    final dp = _line(c.ink, size.width * .085);
    for (var i = 0; i < done && i < ch.strokeCount; i++) {
      canvas.drawPath(_med(ch.medians[i]), dp);
    }
    // hint arrow on current stroke after 2 misses
    if (hint && done < ch.strokeCount) {
      final m = ch.medians[done];
      final a = toDisp(m[0].$1, m[0].$2);
      final hp = _line(c.accent, size.width * .05);
      canvas.drawPath(_med(m), hp);
      final b = toDisp(m[1].$1, m[1].$2);
      final dir = (b - a).direction;
      canvas.drawCircle(a, 9, Paint()..color = c.accent);
      canvas.drawCircle(b + Offset(math.cos(dir), math.sin(dir)) * 6, 5, Paint()..color = c.accent);
    }
    // in-progress user stroke
    if (cur.length > 1) {
      final up = _line(c.accent, size.width * .055);
      final p = Path()..moveTo(cur.first.dx, cur.first.dy);
      for (final o in cur.skip(1)) { p.lineTo(o.dx, o.dy); }
      canvas.drawPath(p, up);
    }
  }

  @override
  bool shouldRepaint(covariant _TracePainter old) =>
      old.done != done || old.cur != cur || old.hint != hint || old.showGhost != showGhost || old.c != c;
}

/// Full-screen "Writing Practice" — step-by-step tutorial + tracing per char.
class WritingScreen extends StatefulWidget {
  final AppState state;
  final ContentRepository content;
  final List<String> chars; // characters to practice
  final String title;
  const WritingScreen({super.key, required this.state, required this.content, required this.chars, this.title = 'Writing Practice'});

  static void open(BuildContext context, AppState state, ContentRepository content, List<String> chars, {String title = 'Writing Practice'}) {
    final ok = chars.where((c) => content.hw.containsKey(c)).toSet().toList().take(20).toList();
    if (ok.isEmpty) {
      toast(context, 'No stroke data available');
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => WritingScreen(state: state, content: content, chars: ok, title: title),
    ));
  }

  @override
  State<WritingScreen> createState() => _WritingScreenState();
}

class _WritingScreenState extends State<WritingScreen> {
  int _i = 0;
  GlobalKey<StrokeTraceViewState> _key = GlobalKey<StrokeTraceViewState>();
  static const _hint = 'Watch first, then write it yourself';
  String _info = _hint;

  void _go(int i) => setState(() {
        _i = i;
        _reset(_hint);
      });

  void _reset(String info) {
    _key = GlobalKey<StrokeTraceViewState>(); // a new key clears the canvas
    _info = info;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ch = widget.chars[_i];
    final data = widget.content.hw[ch]!;
    final whole = widget.chars.join(); // prefer the word being practiced over any word with this character
    final vocab = widget.content.vocab;
    final word = vocab.where((v) => v.hanzi == whole).firstOrNull ?? vocab.where((v) => v.hanzi.contains(ch)).firstOrNull;
    final size = math.min(MediaQuery.sizeOf(context).width * .8, 320.0);
    final last = _i == widget.chars.length - 1;

    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          SessionHeader(
            onClose: () => Navigator.pop(context),
            pct: (_i + 1) / widget.chars.length,
            trailing: Text('${_i + 1}/${widget.chars.length}', style: num_(size: 14, weight: FontWeight.w700, color: c.inkMuted)),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), children: [
              Text(widget.title, style: tx(size: 22, weight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text([if (word != null) '${word.hanzi} ${word.pinyin}, ${word.meaning}', '${data.strokeCount} strokes'].join('. '),
                  style: tx(size: 15, color: c.inkMuted)),
              const SizedBox(height: 16),
              Center(
                child: DecoratedBox(
                  decoration: squircle(c.card),
                  child: StrokeTraceView(
                    key: _key,
                    ch: data,
                    size: size,
                    onMistake: (m) => setState(() => _info = 'Try that stroke again. $m missed.'),
                    onComplete: (m) {
                      setState(() => _info = m == 0 ? 'Perfect. +2 XP' : 'Done. $m strokes missed.');
                      if (m == 0) {
                        widget.state.addXP(2);
                      }
                      if (word != null && m > 0) {
                        widget.state.recordQuizAnswer(word, false, skill: 'write');
                      }
                    },
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Text(_info, textAlign: TextAlign.center, style: tx(size: 15, weight: FontWeight.w700)),
              ),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(
                  child: AppButton.secondary(
                    label: 'Watch',
                    icon: Icons.play_arrow_rounded,
                    onTap: () {
                      setState(() => _info = 'Watch the stroke order');
                      _key.currentState?.replay();
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AppButton.secondary(
                    label: 'Redo',
                    icon: Icons.refresh_rounded,
                    onTap: () => setState(() => _reset('Trace the darker stroke')),
                  ),
                ),
              ]),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Row(children: [
              Expanded(child: AppButton.secondary(label: 'Previous', onTap: _i > 0 ? () => _go(_i - 1) : null)),
              const SizedBox(width: 8),
              Expanded(child: AppButton(label: last ? 'Done' : 'Next', onTap: () => last ? Navigator.pop(context) : _go(_i + 1))),
            ]),
          ),
        ]),
      ),
    );
  }
}
