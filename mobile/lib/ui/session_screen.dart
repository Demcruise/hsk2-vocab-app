import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../data/app_state.dart';
import '../data/content.dart';
import '../data/models.dart';
import '../data/services.dart';
import 'kit.dart';
import 'mascot.dart';
import 'speak_practice.dart';
import 'theme.dart';
import 'widgets.dart';
import 'writing.dart';

/// Full-screen flashcard lesson: flip a card, read examples, rate it.
class SessionScreen extends StatefulWidget {
  final AppState state;
  final ContentRepository content;
  final TtsService tts;
  final SfxService sfx;
  final List<int> cardIdx;
  final int startAt;
  final String title;
  final String? lessonKey; // 'ui_li' — marks the path node done on completion

  const SessionScreen({
    super.key,
    required this.state,
    required this.content,
    required this.tts,
    required this.sfx,
    required this.cardIdx,
    required this.title,
    this.startAt = 0,
    this.lessonKey,
  });

  @override
  State<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends State<SessionScreen> {
  late int _idx;
  bool _flipped = false;
  bool _done = false;

  AppState get S => widget.state;
  ContentRepository get R => widget.content;
  List<int> get cards => widget.cardIdx;
  VocabWord get word => R.vocab[cards[_idx]];

  @override
  void initState() {
    super.initState();
    _idx = widget.startAt.clamp(0, cards.length - 1);
    S.wid = word.id;
    S.save();
  }

  void _show(int n) {
    if (cards.isEmpty) return;
    setState(() {
      _idx = n.clamp(0, cards.length - 1);
      _flipped = false;
      S.wid = word.id;
      S.save();
    });
  }

  void _rate(int rating) {
    S.rateCard(word.id, rating);
    if (rating >= 2) widget.sfx.play('correct.wav');
    if (_idx < cards.length - 1) {
      _show(_idx + 1);
    } else {
      // lesson finished — celebrate + mark the path node done
      final key = widget.lessonKey;
      if (key != null) S.finishLesson(key);
      widget.sfx.play('finish.mp3');
      ConfettiOverlay.show(context);
      setState(() => _done = true);
    }
  }

  void _close() {
    widget.tts.stop();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return _doneView();
    final c = context.c;
    final v = word;

    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          SessionHeader(
            onClose: _close,
            pct: (_idx + 1) / cards.length,
            trailing: Text('${_idx + 1}/${cards.length}', style: num_(size: 14, weight: FontWeight.w700, color: c.inkMuted)),
          ),
          Expanded(
            child: ListView(
              // A new card starts at the top, not where the last one was scrolled.
              key: ValueKey(_idx),
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                Row(children: [
                  Expanded(child: Text(widget.title, style: tx(size: 14, weight: FontWeight.w700, color: c.inkMuted))),
                  _speedToggle(),
                ]),
                const SizedBox(height: 4),
                _flipCard(v),
                const SizedBox(height: 8),
                Row(children: [
                  _quick(S.isKnown(v.id) ? Icons.check_circle_rounded : Icons.check_circle_outline_rounded, S.isKnown(v.id) ? 'Known' : 'Know it', () {
                    if (S.isKnown(v.id)) {
                      toast(context, 'Already marked as known');
                    } else {
                      setState(() => S.markKnown(v.id));
                      toast(context, 'Marked as known');
                    }
                  }),
                  const SizedBox(width: 8),
                  _quick(Icons.mic_rounded, 'Speak', () {
                    SpeakSheet.show(context,
                        word: v.hanzi,
                        pinyin: v.pinyin,
                        meaning: v.meaning,
                        sentence: v.sentences.isNotEmpty ? v.sentences.first.hanzi : '',
                        asr: asrService,
                        tts: widget.tts);
                  }),
                  const SizedBox(width: 8),
                  _quick(Icons.draw_rounded, 'Write', () {
                    WritingScreen.open(context, S, R, v.hanzi.split(''), title: 'Write ${v.hanzi}');
                  }),
                ]),
                if (_flipped && v.sentences.isNotEmpty) ...[
                  const SectionHeader('Examples'),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text('Tap a character for details.', style: tx(size: 14, color: c.inkMuted)),
                  ),
                  for (final s in v.sentences) SentenceCard(s, onSpeak: () => widget.tts.speak(s.hanzi)),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(children: [
              if (_flipped)
                Row(children: [
                  Expanded(child: AppButton.secondary(label: 'Hard', onTap: () => _rate(1))),
                  const SizedBox(width: 8),
                  Expanded(child: AppButton(label: 'Good', onTap: () => _rate(2))),
                  const SizedBox(width: 8),
                  Expanded(child: AppButton.secondary(label: 'Easy', onTap: () => _rate(3))),
                ])
              else
                AppButton(label: 'Flip card', onTap: () => setState(() => _flipped = true)),
              const SizedBox(height: 4),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                _nav('Previous', _idx > 0 ? () => _show(_idx - 1) : null),
                _nav('Next', () => _show((_idx + 1) % cards.length)),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _nav(String label, VoidCallback? onTap) => TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          foregroundColor: context.c.ink,
          disabledForegroundColor: context.c.softStrong,
          minimumSize: const Size(88, 44),
        ),
        child: Text(label, style: tx(size: 15, weight: FontWeight.w700)),
      );

  Widget _speedToggle() {
    final slow = widget.tts.speed == 'slow';
    return TextButton.icon(
      onPressed: () => setState(() {
        widget.tts.speed = slow ? 'normal' : 'slow';
        S.speed = widget.tts.speed;
      }),
      style: TextButton.styleFrom(foregroundColor: slow ? context.c.accentText : context.c.inkMuted, minimumSize: const Size(44, 44)),
      icon: Icon(slow ? Icons.slow_motion_video_rounded : Icons.speed_rounded, size: 20),
      label: Text(slow ? 'Slow audio' : 'Normal audio', style: tx(size: 14, weight: FontWeight.w700)),
    );
  }

  Widget _quick(IconData icon, String label, VoidCallback onTap) => Expanded(
        child: AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          onTap: onTap,
          child: Column(children: [
            Icon(icon, size: 22, color: context.c.accentText),
            const SizedBox(height: 4),
            Text(label, textAlign: TextAlign.center, style: tx(size: 14, weight: FontWeight.w700)),
          ]),
        ),
      );

  Widget _flipCard(VocabWord v) => TweenAnimationBuilder<double>(
        key: ValueKey(v.id), // the next card starts face up instead of flipping back
        tween: Tween(begin: 0, end: _flipped ? 1 : 0),
        duration: motion(context, 320),
        curve: Curves.easeInOut,
        builder: (_, t, __) {
          final back = t >= .5;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, .0012)
              ..rotateY((back ? t - 1 : t) * math.pi),
            child: _face(v, back),
          );
        },
      );

  Widget _face(VocabWord v, bool back) {
    final c = context.c;
    final rad = R.radicalFor(v.hanzi);
    return AppCard(
      padding: const EdgeInsets.all(20),
      onTap: () => setState(() => _flipped = !_flipped),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 230, minWidth: double.infinity),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(v.hanzi, textAlign: TextAlign.center, style: tx(size: 60, weight: FontWeight.w800, height: 1.15)),
          Text(v.pinyin, textAlign: TextAlign.center, style: tx(size: 20, weight: FontWeight.w700, color: c.accentText)),
          const SizedBox(height: 12),
          if (back) ...[
            Text(v.meaning, textAlign: TextAlign.center, style: tx(size: 18, weight: FontWeight.w700)),
            if (v.traditional != v.hanzi) Text('Traditional: ${v.traditional}', style: tx(size: 14, color: c.inkMuted)),
            if (rad != null)
              Text('Radical ${rad.radical} (${rad.pinyin}), ${rad.meaning}',
                  textAlign: TextAlign.center, style: tx(size: 14, color: c.inkMuted)),
          ] else
            Text('Tap to see the meaning', textAlign: TextAlign.center, style: tx(size: 14, color: c.inkMuted)),
          const SizedBox(height: 16),
          SpeakButton(onTap: () => widget.tts.speak(v.hanzi)),
        ]),
      ),
    );
  }

  Widget _doneView() {
    final lesson = widget.lessonKey != null;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ResultView(
              hero: const Mascot(size: 160, mood: Mood.happy),
              title: lesson ? 'Lesson complete' : 'All cards done',
              sub: lesson ? 'You finished ${widget.title}.' : widget.title,
              stats: [
                (value: cards.length, prefix: '', suffix: '', label: 'Cards'),
                (value: S.todayXp, prefix: '', suffix: '/${S.goal}', label: 'XP today'),
              ],
              actions: [AppButton(label: 'Continue', onTap: _close)],
            ),
          ),
        ),
      ),
    );
  }
}
