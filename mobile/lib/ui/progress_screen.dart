import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/app_state.dart';
import '../data/content.dart';
import '../data/services.dart';
import 'kit.dart';
import 'mascot.dart';
import 'story_screen.dart';
import 'theme.dart';
import 'widgets.dart';

/// Profile tab: streak, daily goal, statistics, stories, achievements, backup.
class ProgressScreen extends StatelessWidget {
  final AppState state;
  final ContentRepository content;
  final BackupService backup;
  final TtsService tts;
  final SfxService sfx;
  const ProgressScreen({super.key, required this.state, required this.content, required this.backup, required this.tts, required this.sfx});

  static const appVersion = 'v1.0.0';

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          final total = content.vocab.length;
          final fresh = total - state.masteredCount - state.learningCount;
          final ach = state.achievements(total);
          final stories = content.stories;
          return ListView(
            padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.paddingOf(context).bottom + 16),
            children: [
              _streak(context),
              const SizedBox(height: 8),
              _goal(context),
              const SectionHeader('Statistics'),
              TileGrid(children: [
                StatTile(icon: Icons.workspace_premium_rounded, value: state.masteredCount, label: 'Mastered'),
                StatTile(icon: Icons.trending_up_rounded, value: state.learningCount, label: 'Learning'),
                StatTile(icon: Icons.fiber_new_rounded, value: fresh < 0 ? 0 : fresh, label: 'New'),
                StatTile(icon: Icons.menu_book_rounded, value: total, label: 'Total words'),
                StatTile(icon: Icons.star_rounded, value: state.xp, label: 'Total XP'),
                StatTile(icon: Icons.bolt_rounded, value: state.quizzes, label: 'Quizzes'),
              ]),
              if (stories.isNotEmpty) ...[
                SectionHeader('Stories', trailing: '${stories.where((s) => state.isStoryRead(s.topic)).length}/${stories.length}'),
                SizedBox(
                  height: 76 + MediaQuery.textScalerOf(context).scale(66),
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    itemCount: stories.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, i) {
                      final s = stories[i];
                      final done = state.isStoryRead(s.topic);
                      return SizedBox(
                        width: 148,
                        child: AppCard(
                          padding: const EdgeInsets.all(12),
                          onTap: () => StoryScreen.open(context, state: state, content: content, topicOrId: s.topic, tts: tts, sfx: sfx),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            IconBadge(unitIcon(s.topic)),
                            const Spacer(),
                            Text(s.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: tx(size: 14, weight: FontWeight.w700, height: 1.2)),
                            Text(done ? 'Read' : '${s.beats.length} scenes', style: tx(size: 13, color: done ? context.c.good : context.c.inkMuted)),
                          ]),
                        ),
                      );
                    },
                  ),
                ),
              ],
              SectionHeader('Achievements', trailing: '${ach.where((a) => a.unlocked).length}/${ach.length}'),
              AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Column(children: [
                  for (final a in ach)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(children: [
                        Opacity(opacity: a.unlocked ? 1 : .4, child: Text(a.emoji, style: const TextStyle(fontSize: 26))),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(a.name, style: tx(size: 15, weight: FontWeight.w700, color: a.unlocked ? null : context.c.inkMuted)),
                            Text(a.desc, style: tx(size: 13, color: context.c.inkMuted)),
                          ]),
                        ),
                        Icon(a.unlocked ? Icons.check_circle_rounded : Icons.lock_outline_rounded,
                            semanticLabel: a.unlocked ? 'Unlocked' : 'Locked',
                            size: 22,
                            color: a.unlocked ? context.c.accent : context.c.inkMuted),
                      ]),
                    ),
                ]),
              ),
              const SectionHeader('Backup'),
              _backup(context),
              const SizedBox(height: 24),
              AppButton(label: 'Reset progress', kind: ButtonKind.danger, onTap: () => _confirmReset(context)),
              const SizedBox(height: 12),
              Center(child: Text('Kunkwan HSK $appVersion', style: tx(size: 13, color: context.c.inkMuted))),
            ],
          );
        },
      );

  Widget _streak(BuildContext context) {
    final c = context.c;
    return AppCard(
      color: c.soft,
      child: Row(children: [
        const Mascot(size: 92, mood: Mood.happy),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CountUp(state.streak, style: num_(size: 44, height: 1, color: c.accentText)),
            const SizedBox(height: 4),
            Text('day streak', style: tx(size: 18, weight: FontWeight.w800)),
            Text('Study every day to keep it.', style: tx(size: 14, color: c.inkMuted)),
          ]),
        ),
      ]),
    );
  }

  Widget _goal(BuildContext context) => AppCard(
        onTap: () => showAppSheet<void>(
          context,
          (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Daily goal', style: tx(size: 20, weight: FontWeight.w800)),
            const SizedBox(height: 16),
            GoalOptions(
              selected: state.goal,
              onPick: (g) {
                state.setGoal(g);
                Navigator.pop(ctx);
              },
            ),
          ]),
        ),
        child: Row(children: [
          const IconBadge(Icons.flag_rounded),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Daily goal', style: tx(size: 15, weight: FontWeight.w700)),
              Text('${state.todayXp} of ${state.goal} XP today', style: num_(size: 13, weight: FontWeight.w600, color: context.c.inkMuted)),
            ]),
          ),
          Text('Change', style: tx(size: 14, weight: FontWeight.w700, color: context.c.accentText)),
        ]),
      );

  Widget _backup(BuildContext context) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${state.recordedCount} words logged on ${content.levelLabel}', style: tx(size: 15, weight: FontWeight.w700)),
          Text(state.savedAt.isEmpty ? 'Save a file to move your progress to another device.' : 'Last change ${state.savedAt}',
              style: tx(size: 13, color: context.c.inkMuted)),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: AppButton(
                label: 'Save file',
                icon: Icons.download_rounded,
                onTap: () async {
                  final ok = await backup.exportJson(state.payload(), level: state.level);
                  if (context.mounted) toast(context, ok ? 'Progress saved' : 'Could not save the file');
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: AppButton.secondary(
                label: 'Load file',
                icon: Icons.upload_rounded,
                onTap: () async {
                  final p = await backup.importJson();
                  if (context.mounted) toast(context, p != null && state.importPayload(p) ? 'Progress loaded' : 'That file could not be read');
                },
              ),
            ),
          ]),
          const SizedBox(height: 8),
          AppButton.secondary(
            label: 'Copy backup text',
            icon: Icons.copy_rounded,
            onTap: () {
              Clipboard.setData(ClipboardData(text: const JsonEncoder.withIndent('  ').convert(state.payload())));
              toast(context, 'Backup copied');
            },
          ),
        ]),
      );

  void _confirmReset(BuildContext context) => showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Reset ${content.levelLabel} progress?', style: tx(size: 20, weight: FontWeight.w800)),
          content: Text('This deletes word levels, XP, streak, and memorized marks. It cannot be undone.', style: tx(size: 15)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel', style: tx(size: 15, weight: FontWeight.w700, color: ctx.c.ink)),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                state.resetProgress();
              },
              child: Text('Reset', style: tx(size: 15, weight: FontWeight.w800, color: ctx.c.bad)),
            ),
          ],
        ),
      );
}

/// Daily goal choices, shared by the profile sheet and onboarding.
class GoalOptions extends StatelessWidget {
  final int? selected;
  final ValueChanged<int> onPick;
  const GoalOptions({super.key, required this.selected, required this.onPick});

  static const _names = ['Easy', 'Regular', 'Serious'];
  static const _icons = [Icons.signal_cellular_alt_1_bar_rounded, Icons.signal_cellular_alt_2_bar_rounded, Icons.signal_cellular_alt_rounded];

  @override
  Widget build(BuildContext context) => Column(children: [
        for (final (i, g) in AppState.goals.indexed) ...[
          OptionTile(
            icon: _icons[i],
            label: _names[i],
            sub: '$g XP a day',
            state: g == selected ? OptionState.selected : OptionState.idle,
            onTap: () => onPick(g),
          ),
          const SizedBox(height: 8),
        ],
      ]);
}
