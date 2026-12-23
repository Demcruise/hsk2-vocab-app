import 'package:flutter/material.dart';
import '../data/app_state.dart';
import '../data/content.dart';
import 'kit.dart';
import 'mascot.dart';
import 'progress_screen.dart' show GoalOptions;
import 'theme.dart';

/// First launch: welcome → level → daily goal → ready. Leaving it through
/// [AppState.finishOnboarding] swaps the app's home, so back cannot return here.
class OnboardingScreen extends StatefulWidget {
  final AppState state;
  final ContentRepository content;
  const OnboardingScreen({super.key, required this.state, required this.content});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _step = 0;
  String? _level;
  int? _goal;

  AppState get S => widget.state;

  Future<void> _next() async {
    if (_step == 1) {
      await S.setLevel(_level!);
      widget.content.setLevel(_level!);
    }
    if (_step == 2) S.setGoal(_goal!);
    if (_step == 3) return S.finishOnboarding();
    if (mounted) setState(() => _step++);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final levelName = widget.content.levelLabel;
    final (mood, title, sub) = switch (_step) {
      0 => (Mood.happy, 'Learn HSK words a little every day', 'I’m Bao. Flashcards, quizzes, stories, and writing practice, all in one place.'),
      1 => (Mood.idle, 'Which level are you studying?', 'You can switch at any time. Each level keeps its own progress.'),
      2 => (Mood.wow, 'How much a day?', 'A correct quiz answer gives 10 XP. You can change this in Profile.'),
      _ => (Mood.happy, 'You’re ready', 'Your first $levelName lesson has ${widget.content.units.first.lessons.first.vocabIdx.length} words.'),
    };
    final ready = switch (_step) { 1 => _level != null, 2 => _goal != null, _ => true };

    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _step--);
      },
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(children: [
                SizedBox(
                  height: 56,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(children: [
                      SizedBox(
                        width: 48,
                        child: _step == 0
                            ? null
                            : IconButton(tooltip: 'Back', onPressed: () => setState(() => _step--), icon: const Icon(Icons.arrow_back_rounded)),
                      ),
                      Expanded(child: AppProgress(pct: (_step + 1) / 4, track: c.card)),
                      if (_step < 3)
                        TextButton(
                          onPressed: S.finishOnboarding,
                          style: TextButton.styleFrom(foregroundColor: c.inkMuted, minimumSize: const Size(56, 44)),
                          child: Text('Skip', style: tx(size: 15, weight: FontWeight.w700)),
                        )
                      else
                        const SizedBox(width: 48),
                    ]),
                  ),
                ),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                      child: Column(children: [
                        Enter(key: ValueKey('m$_step'), pop: true, child: Mascot(size: _step == 0 || _step == 3 ? 200 : 128, mood: mood)),
                        const SizedBox(height: 24),
                        Enter(
                          key: ValueKey('t$_step'),
                          delay: 60,
                          child: Column(children: [
                            Semantics(
                              header: true,
                              child: Text(title, textAlign: TextAlign.center, style: tx(size: 28, weight: FontWeight.w800, height: 1.15)),
                            ),
                            const SizedBox(height: 8),
                            Text(sub, textAlign: TextAlign.center, style: tx(size: 16, color: c.inkMuted, height: 1.4)),
                            if (_step == 1 || _step == 2) const SizedBox(height: 24),
                            if (_step == 1)
                              for (final (key, name, about) in const [
                                ('hsk1', 'HSK 1', 'I’m new to Chinese'),
                                ('hsk2', 'HSK 2', 'I know the basics'),
                              ]) ...[
                                OptionTile(
                                  label: name,
                                  sub: '$about, ${widget.content.levelSize(key)} words',
                                  state: _level == key ? OptionState.selected : OptionState.idle,
                                  onTap: () => setState(() => _level = key),
                                ),
                                const SizedBox(height: 8),
                              ],
                            if (_step == 2) GoalOptions(selected: _goal, onPick: (g) => setState(() => _goal = g)),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                  child: AppButton(
                    label: switch (_step) { 0 => 'Get started', 3 => 'Start learning', _ => 'Continue' },
                    onTap: ready ? _next : null,
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
