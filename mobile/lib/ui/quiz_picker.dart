import 'package:flutter/material.dart';
import '../data/app_state.dart';
import '../data/content.dart';
import '../data/models.dart';
import '../data/services.dart';
import 'kit.dart';
import 'mascot.dart';
import 'quiz_screen.dart';
import 'theme.dart';
import 'widgets.dart';

/// Exercises tab: free practice, skill drills, mistakes, then quizzes by theme.
class QuizPickerScreen extends StatelessWidget {
  final AppState state;
  final ContentRepository content;
  final TtsService tts;
  final SfxService sfx;
  const QuizPickerScreen({super.key, required this.state, required this.content, required this.tts, required this.sfx});

  static void startQuiz(BuildContext context, {required AppState state, required ContentRepository content, required TtsService tts, required SfxService sfx, String? topic, List<VocabWord>? pool, String? forceType}) {
    Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (route) => Scaffold(
        body: SafeArea(
          bottom: false,
          child: QuizScreen(
            state: state, content: content, sfx: sfx, tts: tts,
            topic: topic, pool: pool, forceType: forceType,
            onQuit: () {
              tts.stop();
              Navigator.of(route).pop();
            },
          ),
        ),
      ),
    ));
  }

  void _start(BuildContext context, {String? topic, List<VocabWord>? pool, String? type}) =>
      startQuiz(context, state: state, content: content, tts: tts, sfx: sfx, topic: topic, pool: pool, forceType: type);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          final wrong = state.mistakeIds().toSet();
          final mistakes = content.vocab.where((v) => wrong.contains(v.id)).toList();
          return ListView(
            padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.paddingOf(context).bottom + 16),
            children: [
              _free(context),
              const SectionHeader('Skills'),
              TileGrid(children: [
                _skill(context, Icons.headphones_rounded, 'Listening', 'listen'),
                _skill(context, Icons.mic_rounded, 'Speaking', 'speak'),
                _skill(context, Icons.draw_rounded, 'Writing', 'write'),
                _tile(
                  context,
                  Icons.refresh_rounded,
                  'Mistakes',
                  mistakes.isEmpty ? 'None yet' : '${mistakes.length} to fix',
                  () => mistakes.isEmpty ? toast(context, 'No mistakes yet. Take a quiz first.') : _mistakeSheet(context, mistakes),
                ),
              ]),
              const SectionHeader('Themes'),
              for (final u in content.units) _theme(context, u),
            ],
          );
        },
      );

  Widget _free(BuildContext context) {
    final c = context.c;
    return AppCard(
      color: c.soft,
      child: Column(children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Mixed quiz', style: tx(size: 20, weight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('10 questions from all ${content.vocab.length} ${content.levelLabel} words.', style: tx(size: 14, color: c.inkMuted)),
            ]),
          ),
          const SizedBox(width: 16),
          const Mascot(size: 76, mood: Mood.wow),
        ]),
        const SizedBox(height: 16),
        AppButton(label: 'Start quiz', onTap: () => _start(context)),
      ]),
    );
  }

  Widget _skill(BuildContext context, IconData icon, String name, String type) {
    final misses = state.skillMiss(type);
    return _tile(context, icon, name, misses == 0 ? 'No misses' : '$misses missed', () => _start(context, type: type));
  }

  Widget _tile(BuildContext context, IconData icon, String name, String sub, VoidCallback onTap) => AppCard(
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          IconBadge(icon),
          const SizedBox(height: 12),
          Text(name, style: tx(size: 16, weight: FontWeight.w800)),
          Text(sub, style: tx(size: 13, color: context.c.inkMuted)),
        ]),
      );

  /// Drill only the words answered wrong before, mixed or by one skill.
  void _mistakeSheet(BuildContext context, List<VocabWord> pool) => showAppSheet<void>(
        context,
        (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Practice mistakes', style: tx(size: 20, weight: FontWeight.w800)),
          Text('Words you answered wrong before: ${pool.length}', style: tx(size: 14, color: ctx.c.inkMuted)),
          const SizedBox(height: 16),
          for (final (icon, name, type) in const [
            (Icons.shuffle_rounded, 'Mixed', null),
            (Icons.headphones_rounded, 'Listening', 'listen'),
            (Icons.mic_rounded, 'Speaking', 'speak'),
            (Icons.draw_rounded, 'Writing', 'write'),
          ]) ...[
            OptionTile(
              icon: icon,
              label: name,
              onTap: () {
                Navigator.pop(ctx);
                _start(context, pool: pool, type: type);
              },
            ),
            const SizedBox(height: 8),
          ],
        ]),
      );

  Widget _theme(BuildContext context, Unit u) {
    var mst = 0;
    for (final l in u.lessons) {
      for (final i in l.vocabIdx) {
        if (state.wordLevel(content.vocab[i].id) >= 3) mst++;
      }
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: const EdgeInsets.all(12),
        onTap: () => _start(context, topic: u.key),
        child: Row(children: [
          IconBadge(unitIcon(u.key)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(u.name, style: tx(size: 15, weight: FontWeight.w700)),
              Text('$mst of ${u.wordCount} mastered', style: num_(size: 13, weight: FontWeight.w600, color: context.c.inkMuted)),
              const SizedBox(height: 8),
              AppProgress(pct: u.wordCount == 0 ? 0 : mst / u.wordCount, height: 6),
            ]),
          ),
          const SizedBox(width: 8),
          Icon(Icons.chevron_right_rounded, color: context.c.inkMuted),
        ]),
      ),
    );
  }
}
