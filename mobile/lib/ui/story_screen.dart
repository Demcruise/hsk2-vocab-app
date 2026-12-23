import 'package:flutter/material.dart';
import '../data/app_state.dart';
import '../data/content.dart';
import '../data/models.dart';
import '../data/services.dart';
import 'kit.dart';
import 'mascot.dart';
import 'theme.dart';
import 'widgets.dart';

/// A beat already on screen, with the answers given so far. Kept in the screen
/// state so answers survive rebuilds and scrolling out of view.
class _Shown {
  final StoryBeat beat;
  final Map<int, bool> marks = {}; // option index → right / wrong
  _Shown(this.beat);

  bool get solved => marks.containsValue(true);
}

/// Interactive story player. Beats: narrate / say (bubble + audio + tappable
/// hanzi) / check (true or false) / blank (fill phrase) / pick (tap the word).
class StoryScreen extends StatefulWidget {
  final AppState state;
  final ContentRepository content;
  final TtsService tts;
  final SfxService sfx;
  final Story story;
  const StoryScreen({super.key, required this.state, required this.content, required this.tts, required this.sfx, required this.story});

  static void open(BuildContext context, {required AppState state, required ContentRepository content, required TtsService tts, required SfxService sfx, required String topicOrId}) {
    final s = content.storyFor(topicOrId);
    if (s == null) {
      toast(context, 'No story for this topic yet');
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => StoryScreen(state: state, content: content, tts: tts, sfx: sfx, story: s),
    ));
  }

  @override
  State<StoryScreen> createState() => StoryScreenState();
}

class StoryScreenState extends State<StoryScreen> {
  final _scroll = ScrollController();
  final List<_Shown> _shown = [];
  int _idx = 0;
  int _right = 0, _wrong = 0;
  bool _busy = false;
  bool _finished = false;
  String _bandMsg = '';
  bool _bandOk = true;
  late final _t0 = DateTime.now();

  Story get s => widget.story;
  StoryBeat? get beat => _idx < s.beats.length ? s.beats[_idx] : null;

  @visibleForTesting
  int get shownCount => _shown.length;
  @visibleForTesting
  int get beatIdx => _idx;

  @override
  void initState() {
    super.initState();
    _t0; // starts the clock
    _emit();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _scrollEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      final d = motion(context, 250);
      d == Duration.zero ? _scroll.jumpTo(end) : _scroll.animateTo(end, duration: d, curve: easeOutStrong);
    });
  }

  /// Puts the current beat on screen, skipping types this version cannot show.
  void _emit() {
    while (beat != null && !const {'narrate', 'say', 'check', 'blank', 'pick'}.contains(beat!.t)) {
      _idx++;
    }
    final b = beat;
    if (b == null) {
      _finished = true;
      _busy = false;
    } else {
      _shown.add(_Shown(b));
      _busy = b.t != 'narrate' && b.t != 'say';
      if (b.t == 'say') widget.tts.speak(b.hz);
    }
    _scrollEnd();
  }

  void _next() {
    if (_busy) return;
    setState(() {
      _idx++;
      _bandMsg = '';
      _emit();
    });
  }

  void _answer(_Shown x, int i, bool ok) {
    if (x.marks.containsKey(i) || x.solved) return;
    setState(() {
      x.marks[i] = ok;
      _bandOk = ok;
      _bandMsg = ok ? 'Correct' : 'Not quite. Try again.';
      if (ok) {
        _right++;
        _busy = false;
        final b = x.beat;
        if (b.t == 'blank') {
          // show the completed line as a bubble
          final full = b.hz.replaceAll('___', b.opts[i].$1);
          _shown.add(_Shown(StoryBeat(t: 'say', who: b.who, hz: full, py: b.py.replaceAll('___', b.opts[i].$2))));
          widget.tts.speak(full);
          _scrollEnd();
        }
      } else {
        _wrong++;
      }
    });
    widget.sfx.play(ok ? 'correct.wav' : 'incorrect.wav');
  }

  void _claim() {
    widget.state.finishStory(s.id);
    widget.sfx.play('finish.mp3');
    ConfettiOverlay.show(context);
    Navigator.of(context).pop();
  }

  // ---------- beats ----------
  Widget _beatView(_Shown x) => switch (x.beat.t) {
        'narrate' => Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(x.beat.en, style: tx(size: 16, color: context.c.inkMuted, height: 1.45)),
          ),
        'say' => _sayLine(x.beat),
        'check' => _checkCard(x),
        'blank' => _blankCard(x),
        _ => _pickCard(x),
      };

  Widget _sayLine(StoryBeat b) {
    final c = context.c;
    final cast = s.castOf(b.who);
    final mine = b.who == 'lin';
    const r = Radius.circular(Radii.card), tail = Radius.circular(4);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        textDirection: mine ? TextDirection.rtl : TextDirection.ltr,
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: c.softStrong, shape: BoxShape.circle),
            child: Text(cast.emoji, textScaler: TextScaler.noScaling, style: const TextStyle(fontSize: 22)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 4, 12),
              decoration: BoxDecoration(
                color: mine ? c.soft : c.card,
                borderRadius: BorderRadius.only(topLeft: r, topRight: r, bottomLeft: mine ? r : tail, bottomRight: mine ? tail : r),
              ),
              child: Row(textDirection: TextDirection.ltr, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(cast.name, style: tx(size: 13, weight: FontWeight.w700, color: c.inkMuted)),
                    HanziText(b.hz),
                    const SizedBox(height: 4),
                    Text(b.py, style: tx(size: 14, color: c.accentText)),
                  ]),
                ),
                SpeakIcon(onTap: () => widget.tts.speak(b.hz)),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _qCard(String title, List<Widget> body) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: squircle(context.c.soft),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: tx(size: 17, weight: FontWeight.w800)),
            const SizedBox(height: 8),
            ...body,
          ]),
        ),
      );

  Widget _opt(_Shown x, int i, String label, bool ok, {String? sub}) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: OptionTile(
          label: label,
          sub: sub,
          center: true,
          state: switch (x.marks[i]) {
            true => OptionState.right,
            false => OptionState.wrong,
            null => x.solved ? OptionState.dim : OptionState.idle,
          },
          onTap: x.solved || x.marks.containsKey(i) ? null : () => _answer(x, i, ok),
        ),
      );

  Widget _checkCard(_Shown x) => _qCard('True or false?', [
        Text(x.beat.en, style: tx(size: 16)),
        const SizedBox(height: 4),
        _opt(x, 1, 'True', x.beat.ans),
        _opt(x, 0, 'False', !x.beat.ans),
      ]);

  Widget _blankCard(_Shown x) {
    final b = x.beat;
    return _qCard('Complete ${s.castOf(b.who).name}’s line', [
      Text(b.hz, style: tx(size: 20, weight: FontWeight.w700, height: 1.4)),
      Text(b.py, style: tx(size: 14, color: context.c.accentText)),
      const SizedBox(height: 4),
      for (final (i, o) in b.opts.indexed) _opt(x, i, o.$1, i == b.ansIdx, sub: o.$2),
    ]);
  }

  Widget _pickCard(_Shown x) {
    final c = context.c;
    final b = x.beat;
    return _qCard(b.en, [
      Wrap(spacing: 4, runSpacing: 4, children: [
        for (final (i, seg) in _segPick(b.hz).indexed)
          Pressable(
            onTap: x.solved || x.marks.containsKey(i) ? null : () => _answer(x, i, seg == b.target),
            child: AnimatedContainer(
              duration: motion(context, 150),
              constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: squircle(switch (x.marks[i]) { true => c.goodSoft, false => c.badSoft, null => c.card }, radius: Radii.control),
              child: Text(seg,
                  textAlign: TextAlign.center,
                  style: tx(size: 20, weight: FontWeight.w700, color: switch (x.marks[i]) { true => c.good, false => c.bad, null => c.ink })),
            ),
          ),
      ]),
      const SizedBox(height: 8),
      Text(b.py, style: tx(size: 14, color: c.accentText)),
    ]);
  }

  late final _words = widget.content.vocab.map((v) => v.hanzi).where((w) => w.isNotEmpty).toList()
    ..sort((a, b) => b.length - a.length);

  List<String> _segPick(String hz) {
    final out = <String>[];
    var i = 0;
    while (i < hz.length) {
      final m = _words.where((w) => hz.startsWith(w, i)).firstOrNull ?? hz[i];
      out.add(m);
      i += m.length;
    }
    return out;
  }

  Widget _result() {
    final mins = (DateTime.now().difference(_t0).inSeconds / 60).ceil().clamp(1, 99);
    final acc = _right + _wrong == 0 ? 100 : (_right / (_right + _wrong) * 100).round();
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: ResultView(
        hero: const Mascot(size: 140, mood: Mood.happy),
        title: 'Story complete',
        sub: s.title,
        stats: [
          (value: 20, prefix: '+', suffix: '', label: 'XP'),
          (value: acc, prefix: '', suffix: '%', label: 'Accuracy'),
          (value: mins, prefix: '', suffix: ' min', label: 'Time'),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          SessionHeader(
            onClose: () {
              widget.tts.stop();
              Navigator.pop(context);
            },
            pct: s.beats.isEmpty ? 0 : _idx / s.beats.length,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Semantics(header: true, child: Text(s.title, style: tx(size: 22, weight: FontWeight.w800, height: 1.2))),
            ),
          ),
          Expanded(
            child: ListView(controller: _scroll, padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
              for (final x in _shown) KeyedSubtree(key: ObjectKey(x), child: Enter(child: _beatView(x))),
              if (_finished) _result(),
            ]),
          ),
          if (_bandMsg.isNotEmpty)
            Semantics(
              liveRegion: true,
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: squircle(_bandOk ? c.goodSoft : c.badSoft, radius: Radii.control),
                child: Row(children: [
                  Icon(_bandOk ? Icons.check_circle_rounded : Icons.cancel_rounded, size: 22, color: _bandOk ? c.good : c.bad),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_bandMsg, style: tx(size: 15, weight: FontWeight.w700, color: _bandOk ? c.good : c.bad))),
                ]),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: AppButton(
              label: _finished ? 'Claim XP' : 'Continue',
              onTap: _finished ? _claim : (_busy ? null : _next),
            ),
          ),
        ]),
      ),
    );
  }
}
