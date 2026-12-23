import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../data/app_state.dart';
import '../data/content.dart';
import '../data/models.dart';
import '../data/services.dart';
import 'fi_sticker.dart';
import 'kit.dart';
import 'mascot.dart';
import 'speak_practice.dart';
import 'theme.dart';
import 'widgets.dart';
import 'writing.dart';

/// Exercise types in a mixed quiz session.
enum QType { hz2py, py2hz, hz2mn, bank, listen, speak, write }

class _Q {
  final VocabWord word;
  final Sentence sent;
  final List<String> answer;
  final List<String> bank;
  final List<int> sel = [];
  final QType type;
  final String? ch; // target char for write
  final List<String> opts; // multiple-choice options (recognition types)
  final int ansIdx; // index of the correct option in [opts]
  int selMc = -1; // picked option index
  bool firstTry = true;
  bool showText = false; // listening hint: reveal hanzi + pinyin
  _Q(this.word, this.sent, this.answer, this.bank,
      {this.type = QType.bank, this.ch, this.opts = const [], this.ansIdx = -1});
}

/// Mixed exercise set: recognition, word bank, listening, speaking, writing.
class QuizScreen extends StatefulWidget {
  final AppState state;
  final ContentRepository content;
  final SfxService sfx;
  final TtsService tts;
  final VoidCallback? onQuit;
  final String? topic; // topic key → filter vocab
  final List<VocabWord>? pool; // explicit word pool (e.g. mistakes)
  final String? forceType; // 'listen'|'speak'|'write' → all questions of that type
  final String? title;
  const QuizScreen({super.key, required this.state, required this.content, required this.sfx, required this.tts, this.onQuit, this.topic, this.pool, this.forceType, this.title});

  @override
  State<QuizScreen> createState() => QuizScreenState();
}

class QuizScreenState extends State<QuizScreen> {
  List<_Q> _qs = [];
  List<VocabWord> _scope = const []; // distractor source (topic-filtered or all vocab)
  int _idx = 0, _right = 0, _row = 0;
  final List<int> _wrongIds = [];
  bool _answered = false;
  bool _lastCorrect = false;
  String _ansText = '';
  bool _done = false;
  bool _showReview = false;
  String _praise = '';

  @visibleForTesting
  List<String> get debugBank => _qs.isEmpty ? const [] : _qs[_idx].bank;
  @visibleForTesting
  List<String> get debugAnswer => _qs.isEmpty ? const [] : _qs[_idx].answer;
  @visibleForTesting
  QType? get debugType => _qs.isEmpty ? null : _qs[_idx].type;
  @visibleForTesting
  List<String> get debugOpts => _qs.isEmpty ? const [] : _qs[_idx].opts;
  @visibleForTesting
  int get debugAnsIdx => _qs.isEmpty ? -1 : _qs[_idx].ansIdx;
  @visibleForTesting
  bool get debugAnswered => _answered;
  @visibleForTesting
  bool get debugDone => _done;

  @override
  void initState() {
    super.initState();
    _start();
  }

  /// Progressive mix: recognition first (hanzi→pinyin, pinyin→hanzi,
  /// hanzi→meaning), then sentence bank, then listening/speaking/writing.
  static const _mix = [
    QType.hz2py, QType.py2hz, QType.hz2mn, QType.bank, QType.listen,
    QType.hz2py, QType.hz2mn, QType.bank, QType.speak, QType.write,
  ];

  static const _mcField = {
    QType.hz2py: 'pinyin',
    QType.py2hz: 'hanzi',
    QType.hz2mn: 'meaning',
  };

  _Q _buildMc(VocabWord v, QType t, math.Random rnd) {
    final field = _mcField[t]!;
    String val(VocabWord w) => switch (field) {
          'pinyin' => w.pinyin,
          'hanzi' => w.hanzi,
          _ => w.meaning,
        };
    final ans = val(v);
    final opts = <String>[ans];
    final seen = <String>{ans};
    var tries = 0;
    while (opts.length < 4 && tries < 80) {
      tries++;
      final w = _scope[rnd.nextInt(_scope.length)];
      final o = val(w);
      if (!seen.contains(o)) { opts.add(o); seen.add(o); }
    }
    opts.shuffle(rnd);
    final s = widget.content.pickExerciseSentence(v, rnd);
    return _Q(v, s, const [], const [],
        type: t, opts: opts, ansIdx: opts.indexOf(ans));
  }

  void _start() {
    var vocab = widget.pool ?? widget.content.vocab;
    if (widget.topic != null) {
      vocab = vocab.where((v) => v.topic == widget.topic).toList();
    }
    _scope = widget.topic != null ? vocab : widget.content.vocab;
    final rnd = math.Random();
    final sh = [...vocab]..shuffle(rnd);
    _qs = sh.take(math.min(10, vocab.length)).toList().asMap().entries.map((e) {
      final v = e.value;
      var t = switch (widget.forceType) {
        'listen' => QType.listen,
        'speak' => QType.speak,
        'write' => QType.write,
        _ => _mix[e.key % _mix.length],
      };
      if (_mcField.containsKey(t)) return _buildMc(v, t, rnd);
      String? ch;
      if (t == QType.write) {
        ch = widget.content.writeCharFor(v);
        if (ch == null) t = QType.bank;
      }
      final s = widget.content.pickExerciseSentence(v, rnd);
      final ans = ContentRepository.enTokens(s.en);
      return _Q(v, s, ans, widget.content.buildBank(ans, rnd, scope: _scope), type: t, ch: ch);
    }).toList();
    setState(() {
      _idx = 0;
      _right = 0;
      _row = 0;
      _wrongIds.clear();
      _answered = false;
      _done = false;
      _showReview = false;
    });
    _speakCurrent();
  }

  void _speakCurrent() {
    if (_idx >= _qs.length) return;
    final q = _qs[_idx];
    widget.tts.speak(_mcField.containsKey(q.type) ? q.word.hanzi : q.sent.hanzi);
  }

  void _tapBank(int i) {
    if (_answered) return;
    setState(() => _qs[_idx].sel.add(i));
  }

  void _tapAns(int j) {
    if (_answered) return;
    setState(() => _qs[_idx].sel.removeAt(j));
  }

  void _check() {
    if (_answered || _done) return;
    final q = _qs[_idx];
    if (_mcField.containsKey(q.type)) {
      if (q.selMc < 0) return;
      _resolve(q.selMc == q.ansIdx, answerText: q.opts[q.ansIdx]);
      return;
    }
    if (q.type != QType.bank && q.type != QType.listen) return;
    if (q.sel.isEmpty) return;
    final mine = q.sel.map((i) => q.bank[i]).join(' ');
    final ok = ContentRepository.normAnswer(mine) == ContentRepository.normAnswer(q.answer.join(' '));
    _resolve(ok);
  }

  void _pickMc(int i) {
    if (_answered) return;
    setState(() => _qs[_idx].selMc = i);
  }

  /// Explains the level pinyin rule.
  void _openSettings() => showAppSheet<void>(
        context,
        (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Pinyin hints', style: tx(size: 20, weight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text('Pinyin is always shown in HSK 1–2 quizzes. It is never shown when pinyin is the answer.',
              style: tx(size: 15, color: ctx.c.inkMuted)),
          const SizedBox(height: 20),
          AppButton(label: 'Done', onTap: () => Navigator.of(ctx).pop()),
        ]),
      );

  /// Unified grading for all exercise types — band, XP, re-queue,
  /// per-skill mistake tracking.
  void _resolve(bool ok, {String? answerText}) {
    if (_answered || _done) return;
    final q = _qs[_idx];
    setState(() {
      _answered = true;
      _lastCorrect = ok;
      _ansText = answerText ?? q.answer.join(' ');
      if (ok) {
        _right++;
        _row++;
        widget.sfx.play('correct.wav');
        _praise = const ['Nice!', 'Awesome!', 'Great job!', 'Well done!'][math.Random().nextInt(4)];
      } else {
        _row = 0;
        _wrongIds.add(q.word.id);
        widget.sfx.play('incorrect.wav');
        // ask again at the end
        _qs.add(_Q(q.word, q.sent, q.answer, q.bank,
            type: q.type, ch: q.ch, opts: q.opts, ansIdx: q.ansIdx)
          ..firstTry = false);
      }
    });
    widget.state.recordQuizAnswer(q.word, ok, skill: switch (q.type) {
      QType.listen => 'listen',
      QType.speak => 'speak',
      QType.write => 'write',
      _ => null,
    });
  }

  void _next() {
    if (_idx + 1 >= _qs.length) { _finish(); return; }
    setState(() { _idx++; _answered = false; });
    _speakCurrent();
  }

  void _finish() {
    final pct = _qs.isEmpty ? 0 : (_right / _qs.length * 100).round();
    widget.state.finishQuizXp(pct);
    if (pct >= 50) {
      widget.sfx.play('finish.mp3');
      ConfettiOverlay.show(context);
    }
    setState(() => _done = true);
  }

  void _quit() {
    if (widget.onQuit case final quit?) {
      quit();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) => _done ? _doneView() : _exerciseView();

  // ---------- exercise view ----------
  Widget _exerciseView() {
    if (_qs.isEmpty) return const SizedBox.shrink();
    final q = _qs[_idx];
    final c = context.c;
    final isMc = _mcField.containsKey(q.type);

    return Column(children: [
      SessionHeader(
        onClose: _quit,
        pct: (_idx + (_answered ? 1 : 0)) / _qs.length,
        trailing: Row(children: [
          IconButton(tooltip: 'Quiz settings', onPressed: _openSettings, icon: const Icon(Icons.settings_rounded), color: c.inkMuted),
          Icon(Icons.bolt_rounded, size: 20, color: c.accentText),
          Text('∞', semanticsLabel: 'Unlimited tries', style: tx(size: 16, weight: FontWeight.w800, color: c.accentText)),
        ]),
      ),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), children: [
          _badge(q),
          Semantics(
            header: true,
            child: Text(switch (q.type) {
              QType.hz2py => 'Choose the correct pinyin',
              QType.py2hz => 'Choose the correct hanzi',
              QType.hz2mn => 'What does this word mean?',
              QType.bank => 'Translate this sentence',
              QType.listen => 'Listen and translate',
              QType.speak => 'Say this sentence',
              QType.write => 'Write this character',
            }, style: tx(size: 22, weight: FontWeight.w800, height: 1.2)),
          ),
          const SizedBox(height: 16),
          switch (q.type) {
            QType.bank || QType.listen => _bankBody(q),
            QType.speak => _speakBody(q),
            QType.write => _writeBody(q),
            _ => _mcBody(q),
          },
        ]),
      ),
      if (_answered)
        _band(q)
      else
        SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 16),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: q.type == QType.speak || q.type == QType.write
                ? AppButton.secondary(
                    label: 'Skip',
                    onTap: () => _resolve(false, answerText: q.type == QType.write ? (q.ch ?? '') : q.sent.hanzi),
                  )
                : AppButton(label: 'Check', onTap: (isMc ? q.selMc < 0 : q.sel.isEmpty) ? null : _check),
          ),
        ),
    ]);
  }

  // ---------- per-type bodies ----------
  Widget _bankBody(_Q q) {
    final c = context.c;
    final listening = q.type == QType.listen && !_answered;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (listening) ...[
        Center(child: SpeakButton(size: 96, label: 'Play sentence', onTap: () => widget.tts.speak(q.sent.hanzi))),
        const SizedBox(height: 8),
        Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
          _textAction(Icons.slow_motion_video_rounded, 'Play slowly', () => widget.tts.speakSlow(q.sent.hanzi)),
          _textAction(q.showText ? Icons.visibility_off_rounded : Icons.visibility_rounded, q.showText ? 'Hide text' : 'Show text',
              () => setState(() => q.showText = !q.showText)),
        ]),
        if (q.showText)
          AppCard(
            child: Column(children: [
              _sentenceText(q),
              const SizedBox(height: 4),
              Text(q.sent.pinyin, textAlign: TextAlign.center, style: tx(size: 14, color: c.accentText)),
            ]),
          ),
      ] else
        _bubbleRow(q),
      const SizedBox(height: 16),
      // answer line
      Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.softStrong, width: 2))),
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          for (var j = 0; j < q.sel.length; j++) _chip(q.bank[q.sel[j]], key: Key('chip-ans-$j'), onTap: () => _tapAns(j)),
        ]),
      ),
      const SizedBox(height: 16),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (var i = 0; i < q.bank.length; i++)
          _chip(q.bank[i], key: Key('chip-bank-$i'), used: q.sel.contains(i), onTap: () => _tapBank(i)),
      ]),
    ]);
  }

  Widget _textAction(IconData icon, String label, VoidCallback onTap) => TextButton.icon(
        onPressed: onTap,
        style: TextButton.styleFrom(foregroundColor: context.c.ink, minimumSize: const Size(44, 44)),
        icon: Icon(icon, size: 20),
        label: Text(label, style: tx(size: 14, weight: FontWeight.w700)),
      );

  /// Recognition body: prompt + 4 options.
  Widget _mcBody(_Q q) {
    final isPy = q.type == QType.py2hz;
    return Column(children: [
      AppCard(
        child: SizedBox(
          width: double.infinity,
          child: Column(children: [
            Text(isPy ? q.word.pinyin : q.word.hanzi,
                textAlign: TextAlign.center, style: tx(size: isPy ? 32 : 52, weight: FontWeight.w800, height: 1.2)),
            if (q.type == QType.hz2mn) Text(q.word.pinyin, style: tx(size: 16, weight: FontWeight.w700, color: context.c.accentText)),
            const SizedBox(height: 12),
            SpeakButton(onTap: () => widget.tts.speak(q.word.hanzi)),
          ]),
        ),
      ),
      const SizedBox(height: 16),
      for (var i = 0; i < q.opts.length; i++) ...[
        if (i > 0) const SizedBox(height: 8),
        OptionTile(
          label: q.opts[i],
          labelSize: isPy ? 22 : 16,
          center: true,
          state: switch (_answered) {
            true when i == q.ansIdx => OptionState.right,
            true when i == q.selMc => OptionState.wrong,
            true => OptionState.dim,
            false => i == q.selMc ? OptionState.selected : OptionState.idle,
          },
          onTap: _answered ? null : () => _pickMc(i),
        ),
      ],
    ]);
  }

  Widget _speakBody(_Q q) => Column(children: [
        _bubbleRow(q),
        if (!_answered) ...[
          const SizedBox(height: 24),
          SpeakPanel(
            key: ObjectKey(q),
            target: q.sent.hanzi,
            tts: widget.tts,
            asr: asrService,
            onDone: (ok, heard) => _resolve(ok, answerText: q.sent.hanzi),
          ),
        ],
      ]);

  Widget _writeBody(_Q q) {
    final v = q.word;
    final c = context.c;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text(q.ch ?? v.hanzi, style: tx(size: 44, weight: FontWeight.w800, height: 1.2)),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(v.pinyin, style: tx(size: 16, weight: FontWeight.w700, color: c.accentText)),
            Text(v.meaning, style: tx(size: 14, color: c.inkMuted)),
          ]),
        ),
      ]),
      const SizedBox(height: 12),
      Center(
        child: DecoratedBox(
          decoration: squircle(c.card),
          child: StrokeTraceView(
            key: ObjectKey(q), // a new question starts with a blank canvas
            ch: widget.content.strokesFor(q.ch ?? '')!,
            size: math.min(MediaQuery.sizeOf(context).width * .7, 280.0),
            onComplete: _answered ? (_) {} : (m) => _resolve(m == 0, answerText: q.ch ?? ''),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Center(
        child: Text('Trace the darker stroke', textAlign: TextAlign.center, style: tx(size: 14, color: c.inkMuted)),
      ),
    ]);
  }

  /// Mascot + speech bubble (shared by bank & speak).
  Widget _bubbleRow(_Q q) {
    final c = context.c;
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Mascot(size: 76, mood: !_answered ? Mood.idle : (_lastCorrect ? Mood.happy : Mood.sad)),
      const SizedBox(width: 8),
      Expanded(
        child: Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.fromLTRB(16, 8, 4, 12),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: const BorderRadius.all(Radius.circular(Radii.card)).copyWith(bottomLeft: const Radius.circular(4)),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _sentenceText(q),
                const SizedBox(height: 4),
                Text(q.sent.pinyin, style: tx(size: 14, color: c.accentText)),
              ]),
            ),
            SpeakIcon(onTap: () => widget.tts.speak(q.sent.hanzi)),
          ]),
        ),
      ),
    ]);
  }

  Widget _badge(_Q q) {
    final c = context.c;
    final p = widget.state.prog[q.word.id];
    final isHard = p != null && p.w > 0;
    final isNew = !isHard && (p == null || (p.l == 0 && p.c == 0));
    final label = isHard ? 'Hard word' : (isNew ? 'New word' : '');
    return SizedBox(
      height: MediaQuery.textScalerOf(context).scale(24),
      child: Row(children: [
        if (label.isNotEmpty) ...[
          Icon(isNew ? Icons.auto_awesome_rounded : Icons.flag_rounded, size: 16, color: c.accentText),
          const SizedBox(width: 4),
        ],
        Expanded(child: Text(label, style: tx(size: 14, weight: FontWeight.w700, color: c.accentText))),
        if (_row >= 3) Text('$_row in a row', style: num_(size: 14, weight: FontWeight.w700, color: c.good)),
      ]),
    );
  }

  Widget _sentenceText(_Q q) {
    final c = context.c;
    return Text.rich(TextSpan(children: [
      for (final s in widget.content.segmentHanzi(q.sent.hanzi))
        if (s.word == null)
          TextSpan(text: s.text)
        else
          TextSpan(
            text: s.text,
            style: TextStyle(
              color: _isNewWord(s.word!) ? c.accentText : null,
              decoration: TextDecoration.underline,
              decorationStyle: TextDecorationStyle.dotted,
              decorationColor: _isNewWord(s.word!) ? c.accentText : c.inkMuted,
            ),
          ),
    ], style: tx(size: 20, weight: FontWeight.w700, height: 1.5)));
  }

  bool _isNewWord(VocabWord w) {
    final p = widget.state.prog[w.id];
    return p == null || (p.l == 0 && p.c == 0 && p.w == 0);
  }

  Widget _chip(String t, {required Key key, bool used = false, required VoidCallback onTap}) {
    final c = context.c;
    return Pressable(
      key: key,
      onTap: used || _answered ? null : onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        decoration: squircle(used ? c.soft : c.card, radius: Radii.control),
        // A used word keeps its slot so the others do not move.
        child: Text(t, textAlign: TextAlign.center, style: tx(size: 16, weight: FontWeight.w700, color: used ? c.softStrong : c.ink)),
      ),
    );
  }

  /// Result panel; rises over the footer.
  Widget _band(_Q q) {
    final c = context.c;
    final (bg, fg) = _lastCorrect ? (c.goodSoft, c.good) : (c.badSoft, c.bad);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1, end: 0),
      duration: motion(context, 220),
      curve: easeOutStrong,
      builder: (_, v, child) => FractionalTranslation(translation: Offset(0, v), child: child),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        decoration: BoxDecoration(color: bg, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 16),
          child: Column(children: [
            Semantics(
              liveRegion: true,
              child: Row(children: [
                Icon(_lastCorrect ? Icons.check_circle_rounded : Icons.cancel_rounded, color: fg, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: _lastCorrect
                      ? Text('$_praise +10 XP', style: tx(size: 17, weight: FontWeight.w800, color: fg))
                      : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Correct answer', style: tx(size: 14, color: fg)),
                          Text(_ansText.isNotEmpty ? _ansText : q.answer.join(' '), style: tx(size: 17, weight: FontWeight.w800, color: fg)),
                        ]),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            AppButton(label: 'Continue', onTap: _next),
          ]),
        ),
      ),
    );
  }

  // ---------- done view ----------
  Widget _doneView() {
    final pct = _qs.isEmpty ? 0 : (_right / _qs.length * 100).round();
    final win = pct >= 50;
    final bonus = pct >= 80 ? 20 : (pct >= 60 ? 10 : 5);
    final wrong = widget.content.vocab.where((v) => _wrongIds.contains(v.id));
    return Center(
      child: ListView(
        shrinkWrap: true,
        padding: EdgeInsets.fromLTRB(16, 24, 16, MediaQuery.paddingOf(context).bottom + 24),
        children: [
          ResultView(
            hero: pct >= 90 ? const FiSticker.medal() : Mascot(size: 140, mood: win ? Mood.happy : Mood.sad),
            title: win ? 'Practice complete' : 'Don’t give up',
            sub: pct >= 90
                ? 'Almost every answer was right.'
                : pct >= 70
                    ? 'Good work. Keep it up.'
                    : pct >= 50
                        ? 'Not bad. A bit more practice helps.'
                        : 'These words need another round.',
            stats: [
              (value: bonus, prefix: '+', suffix: '', label: 'Bonus XP'),
              (value: _right, prefix: '', suffix: '/${_qs.length}', label: 'Correct'),
            ],
            actions: [
              AppButton(label: 'Done', onTap: _quit),
              AppButton.secondary(label: 'Retry quiz', icon: Icons.refresh_rounded, onTap: _start),
              if (wrong.isNotEmpty)
                AppButton.secondary(
                  label: _showReview ? 'Hide mistakes' : 'Review mistakes',
                  icon: Icons.list_alt_rounded,
                  onTap: () => setState(() => _showReview = !_showReview),
                ),
            ],
          ),
          if (_showReview) ...[
            const SizedBox(height: 16),
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final v in wrong)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(children: [
                      Text(v.hanzi, style: tx(size: 20, weight: FontWeight.w700)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(v.pinyin, style: tx(size: 14, color: context.c.accentText)),
                          Text(v.meaning, style: tx(size: 14, color: context.c.inkMuted)),
                        ]),
                      ),
                    ]),
                  ),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}
