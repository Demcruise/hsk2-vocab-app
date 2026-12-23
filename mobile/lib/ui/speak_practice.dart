import 'package:flutter/material.dart';
import '../data/services.dart';
import 'kit.dart';
import 'theme.dart';

/// Speaking practice panel — ASR (zh-CN) via speech_to_text when available,
/// otherwise a self-check flow (hear model → speak → self-rate).
///
/// [onDone] is called when the user is scored; leave it null to keep practicing.
class SpeakPanel extends StatefulWidget {
  final String target; // hanzi to pronounce
  final AsrService asr;
  final TtsService tts;
  final void Function(bool ok, String heard)? onDone;
  const SpeakPanel({super.key, required this.target, required this.asr, required this.tts, this.onDone});

  @override
  State<SpeakPanel> createState() => _SpeakPanelState();
}

class _SpeakPanelState extends State<SpeakPanel> {
  bool _busy = false;
  bool _selfMode = false;
  bool? _ok;
  String _status = 'Tap the microphone and speak';
  String _heard = '';

  @override
  void dispose() {
    widget.asr.cancel();
    super.dispose();
  }

  Future<void> _listen() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _ok = null;
      _status = 'Listening. Say it now.';
      _heard = '';
    });
    final heard = await widget.asr.listenOnce('zh-CN');
    if (!mounted) return;
    if (heard == null) {
      // ASR unsupported/failed → self-check
      setState(() {
        _busy = false;
        _selfMode = true;
        _status = 'Nothing was recognized. Listen to the example, say it, then rate yourself.';
      });
      widget.tts.speak(widget.target);
      return;
    }
    final ok = AsrService.matchHanzi(heard, widget.target);
    setState(() {
      _busy = false;
      _ok = ok;
      _heard = 'You said: $heard';
      _status = ok ? 'Your pronunciation matches.' : 'That does not match yet. Try again.';
    });
    widget.onDone?.call(ok, heard);
  }

  void _selfScore(bool ok) {
    setState(() {
      _selfMode = false;
      _ok = ok;
      _status = ok ? 'Nice work.' : 'Keep practicing.';
    });
    widget.onDone?.call(ok, '');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Pressable(
        onTap: _busy ? null : _listen,
        label: _busy ? 'Listening' : 'Start speaking',
        radius: Radii.pill,
        child: AnimatedContainer(
          duration: motion(context, 200),
          curve: easeOutStrong,
          width: 112,
          height: 112,
          padding: EdgeInsets.all(_busy ? 4 : 14),
          decoration: BoxDecoration(shape: BoxShape.circle, color: c.soft),
          child: DecoratedBox(
            decoration: BoxDecoration(shape: BoxShape.circle, color: c.accent),
            child: Icon(_busy ? Icons.graphic_eq_rounded : Icons.mic_rounded, size: 40, color: c.onAccent),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Semantics(
        liveRegion: true,
        child: Text(_status,
            textAlign: TextAlign.center,
            style: tx(size: 15, color: switch (_ok) { true => c.good, false => c.bad, null => c.inkMuted })),
      ),
      if (_heard.isNotEmpty) ...[
        const SizedBox(height: 4),
        Text(_heard, textAlign: TextAlign.center, style: tx(size: 16, weight: FontWeight.w700)),
      ],
      if (_selfMode) ...[
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: AppButton.secondary(label: 'Not yet', onTap: () => _selfScore(false))),
          const SizedBox(width: 8),
          Expanded(child: AppButton(label: 'I got it', onTap: () => _selfScore(true))),
        ]),
      ],
    ]);
  }
}

/// Bottom sheet used from flashcard sessions.
abstract final class SpeakSheet {
  static void show(BuildContext context, {required String word, required String pinyin, required String meaning, String sentence = '', required AsrService asr, required TtsService tts}) {
    final target = sentence.isNotEmpty ? sentence : word;
    showAppSheet<void>(
      context,
      (ctx) => SizedBox(
        width: double.infinity,
        child: Column(children: [
          Text(word, style: tx(size: 48, weight: FontWeight.w800, height: 1.15)),
          Text(pinyin, style: tx(size: 17, weight: FontWeight.w700, color: ctx.c.accentText)),
          Text(meaning, textAlign: TextAlign.center, style: tx(size: 14, color: ctx.c.inkMuted)),
          if (sentence.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(sentence, textAlign: TextAlign.center, style: tx(size: 18, weight: FontWeight.w700)),
          ],
          const SizedBox(height: 16),
          AppButton.secondary(label: 'Hear example', icon: Icons.volume_up_rounded, wide: false, onTap: () => tts.speak(target)),
          const SizedBox(height: 16),
          SpeakPanel(target: target, asr: asr, tts: tts),
        ]),
      ),
    );
  }
}
