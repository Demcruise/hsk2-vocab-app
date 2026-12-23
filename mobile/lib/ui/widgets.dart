import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../data/app_state.dart';
import '../data/content.dart';
import '../data/models.dart';
import '../data/services.dart';
import 'kit.dart';
import 'theme.dart';
import 'writing.dart';

const _unitIcons = {
  'dasar': Icons.waving_hand_rounded,
  'waktu': Icons.schedule_rounded,
  'orang': Icons.family_restroom_rounded,
  'tubuh': Icons.favorite_rounded,
  'makan': Icons.ramen_dining_rounded,
  'rumah': Icons.home_rounded,
  'sekolah': Icons.school_rounded,
  'jalan': Icons.explore_rounded,
  'belanja': Icons.shopping_bag_rounded,
  'hobi': Icons.sports_esports_rounded,
  'alam': Icons.wb_sunny_rounded,
  'sifat': Icons.emoji_emotions_rounded,
  'umum': Icons.category_rounded,
  'fungsi': Icons.extension_rounded,
};

IconData unitIcon(String topic) => _unitIcons[topic] ?? Icons.menu_book_rounded;

/// Renders a Chinese sentence with tappable hanzi characters.
/// Tapping a character opens its detail sheet.
class HanziText extends StatelessWidget {
  final String text;
  final double fontSize;
  final FontWeight weight;
  const HanziText(this.text, {super.key, this.fontSize = 18, this.weight = FontWeight.w700});

  static bool _isHanzi(String c) => c.runes.every((r) => r >= 0x4E00 && r <= 0x9FFF);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: text,
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final ch in text.split(''))
            if (_isHanzi(ch))
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => HanziTooltip.show(context, ch),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 1),
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: context.c.softStrong, width: 1.5))),
                  child: Text(ch, style: tx(size: fontSize, weight: weight)),
                ),
              )
            else
              Text(ch, style: tx(size: fontSize, weight: weight)),
        ],
      ),
    );
  }
}

/// One example sentence: tappable hanzi, pinyin, translation, audio.
class SentenceCard extends StatelessWidget {
  final Sentence s;
  final VoidCallback onSpeak;
  const SentenceCard(this.s, {super.key, required this.onSpeak});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: AppCard(
          padding: const EdgeInsets.fromLTRB(16, 8, 4, 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                HanziText(s.hanzi),
                const SizedBox(height: 4),
                Text(s.pinyin, style: tx(size: 14, color: context.c.accentText)),
                Text(s.en, style: tx(size: 14, color: context.c.inkMuted)),
              ]),
            ),
            SpeakIcon(onTap: onSpeak),
          ]),
        ),
      );
}

class HanziTooltip {
  /// Detail sheet: pinyin, meaning, radical, strokes, words using it,
  /// audio and a shortcut to writing practice.
  static void show(BuildContext context, String ch) {
    final repo = ContentRepositoryHolder.instance;
    final d = repo.hanzi[ch];
    if (d == null) return;
    String at(int i) => d.length > i ? d[i] : '';
    final strokes = repo.hw[ch];
    final uses = repo.vocab.where((v) => v.hanzi.contains(ch)).take(4).toList();
    final state = AppStateHolder.instance;
    final radical = at(2).isEmpty ? '' : 'Radical ${at(2)}${at(3).isEmpty ? '' : ' (${at(3)})'}${at(4).isEmpty ? '' : ', ${at(4)}'}';
    showAppSheet<void>(context, (ctx) {
      final c = ctx.c;
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(ch, style: tx(size: 56, weight: FontWeight.w800, height: 1.1)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(at(0), style: tx(size: 18, weight: FontWeight.w700, color: c.accentText)),
              Text(at(1), style: tx(size: 15, color: c.inkMuted)),
            ]),
          ),
          SpeakButton(onTap: () => TtsServiceHolder.instance.speak(ch)),
        ]),
        if (radical.isNotEmpty || strokes != null) ...[
          const SizedBox(height: 12),
          Text([if (radical.isNotEmpty) radical, if (strokes != null) '${strokes.strokeCount} strokes'].join('. '),
              style: tx(size: 14, color: c.inkMuted)),
        ],
        if (uses.isNotEmpty) ...[
          const SectionHeader('Used in'),
          AppCard(
            padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
            child: Column(children: [
              for (final v in uses)
                Row(children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text.rich(TextSpan(children: [
                          TextSpan(text: '${v.hanzi}  ', style: tx(size: 17, weight: FontWeight.w700)),
                          TextSpan(text: v.pinyin, style: tx(size: 14, color: c.accentText)),
                        ])),
                        Text(v.meaning, style: tx(size: 14, color: c.inkMuted)),
                      ]),
                    ),
                  ),
                  if (state != null)
                    ListenableBuilder(
                      listenable: state,
                      builder: (_, __) => KnownButton(known: state.isKnown(v.id), word: v.hanzi, onTap: () => state.toggleKnown(v.id)),
                    ),
                ]),
            ]),
          ),
        ],
        if (strokes != null && state != null) ...[
          const SizedBox(height: 16),
          AppButton(
            label: 'Practice writing $ch',
            icon: Icons.draw_rounded,
            onTap: () {
              Navigator.pop(ctx);
              WritingScreen.open(context, state, repo, [ch], title: 'Write $ch');
            },
          ),
        ],
      ]);
    });
  }
}

/// Check toggle for "I know this word".
class KnownButton extends StatelessWidget {
  final bool known;
  final String word;
  final VoidCallback onTap;
  const KnownButton({super.key, required this.known, required this.word, required this.onTap});

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: known ? 'Unmark $word' : 'Mark $word as memorized',
        isSelected: known,
        onPressed: onTap,
        icon: Icon(Icons.check_circle_outline_rounded, color: context.c.inkMuted),
        selectedIcon: Icon(Icons.check_circle_rounded, color: context.c.accent),
      );
}

/// Shared holders for app-wide singletons (set in main).
class ContentRepositoryHolder {
  static late ContentRepository instance;
}

class AppStateHolder {
  static AppState? instance;
}

class TtsServiceHolder {
  static late TtsService instance;
}

/// Full-screen confetti burst for finished sessions. Skipped with reduced motion.
class ConfettiOverlay extends StatefulWidget {
  final VoidCallback onDone;
  const ConfettiOverlay({super.key, required this.onDone});

  static void show(BuildContext context) {
    if (reduceMotion(context)) return;
    late final OverlayEntry entry;
    entry = OverlayEntry(builder: (_) => ConfettiOverlay(onDone: () => entry.remove()));
    Overlay.of(context, rootOverlay: true).insert(entry);
  }

  @override
  State<ConfettiOverlay> createState() => _ConfettiOverlayState();
}

class _ConfettiOverlayState extends State<ConfettiOverlay> with SingleTickerProviderStateMixin {
  static const _colors = [Color(0xFFFF6D5E), Color(0xFFFFD35C), Color(0xFFC3B5F0), Color(0xFF8FC7A2), Color(0xFFFFB3A8)];
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onDone();
    })
    ..forward();
  late final List<_P> _ps;

  @override
  void initState() {
    super.initState();
    final rnd = math.Random();
    _ps = List.generate(110, (i) => _P(
          x: rnd.nextDouble(),
          y: -0.05 - rnd.nextDouble() * .5,
          w: 6 + rnd.nextDouble() * 8,
          h: 8 + rnd.nextDouble() * 8,
          color: _colors[i % _colors.length],
          vy: .25 + rnd.nextDouble() * .4,
          vx: -.08 + rnd.nextDouble() * .16,
          r: rnd.nextDouble() * math.pi,
          vr: -.1 + rnd.nextDouble() * .2,
        ));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => CustomPaint(painter: _ConfettiPainter(_ps, _c.value), size: Size.infinite),
        ),
      );
}

class _P {
  double x, y, w, h, vy, vx, r, vr;
  Color color;
  _P({required this.x, required this.y, required this.w, required this.h, required this.color, required this.vy, required this.vx, required this.r, required this.vr});
}

class _ConfettiPainter extends CustomPainter {
  final List<_P> ps;
  final double t;
  _ConfettiPainter(this.ps, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in ps) {
      final x = (p.x + p.vx * t) * size.width;
      final y = (p.y + p.vy * t * 3) * size.height;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.r + p.vr * t * 20);
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: p.w, height: p.h),
        Paint()..color = p.color,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) => true;
}
