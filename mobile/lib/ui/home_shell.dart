import 'package:flutter/material.dart';
import '../data/app_state.dart';
import '../data/content.dart';
import '../data/services.dart';
import 'kit.dart';
import 'learn_screen.dart';
import 'mascot.dart';
import 'progress_screen.dart';
import 'quiz_picker.dart';
import 'radicals_screen.dart';
import 'theme.dart';
import 'vocab_screen.dart';

/// App shell: floating status pill + 5-tab floating navigation.
/// On wide screens (>=1024) the bottom bar becomes a left sidebar.
class HomeShell extends StatefulWidget {
  final AppState state;
  final ContentRepository content;
  final TtsService tts;
  final SfxService sfx;
  final BackupService backup;

  const HomeShell({super.key, required this.state, required this.content, required this.tts, required this.sfx, required this.backup});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  // Keys are stored in the backup file shared with the web app; only labels changed.
  static const _tabs = [
    ('learn', Icons.home_outlined, Icons.home_rounded, 'Home'),
    ('quiz', Icons.bolt_outlined, Icons.bolt_rounded, 'Exercises'),
    ('vocab', Icons.menu_book_outlined, Icons.menu_book_rounded, 'Words'),
    ('radicals', Icons.grid_view_outlined, Icons.grid_view_rounded, 'Radicals'),
    ('progress', Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
  ];

  AppState get S => widget.state;
  ContentRepository get R => widget.content;

  int get _idx => _tabs.indexWhere((t) => t.$1 == S.screen).clamp(0, _tabs.length - 1);

  void _go(String s) {
    S.screen = s;
    S.save();
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    S.onToast = () {
      final m = S.consumeToast();
      if (m.isNotEmpty && mounted) toast(context, m);
    };
  }

  void _toggleTheme() => S.saveTheme(Theme.of(context).brightness == Brightness.dark ? 'light' : 'dark');

  Future<void> _pickLevel() async {
    final next = await showAppSheet<String>(
      context,
      (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Choose your level', style: tx(size: 20, weight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('Each level keeps its own progress.', style: tx(size: 14, color: ctx.c.inkMuted)),
        const SizedBox(height: 16),
        for (final lv in ContentRepository.levels.entries) ...[
          OptionTile(
            label: lv.value,
            sub: '${R.levelSize(lv.key)} words',
            state: lv.key == R.level ? OptionState.selected : OptionState.idle,
            onTap: () => Navigator.pop(ctx, lv.key),
          ),
          const SizedBox(height: 8),
        ],
      ]),
    );
    if (next == null || next == R.level) return;
    await S.setLevel(next);
    R.setLevel(next);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 1024;
    final screen = switch (_tabs[_idx].$1) {
      'quiz' => QuizPickerScreen(state: S, content: R, tts: widget.tts, sfx: widget.sfx),
      'vocab' => VocabScreen(state: S, content: R),
      'radicals' => RadicalsScreen(content: R, onJumpWord: _jumpWord),
      'progress' => ProgressScreen(state: S, content: R, backup: widget.backup, tts: widget.tts, sfx: widget.sfx),
      _ => LearnScreen(state: S, content: R, tts: widget.tts, sfx: widget.sfx),
    };
    final feed = AnimatedSwitcher(
      duration: motion(context, 120),
      child: KeyedSubtree(key: ValueKey('${S.level}-$_idx'), child: screen),
    );

    if (wide) {
      return Scaffold(
        body: Row(children: [
          _sidebar(),
          Expanded(
            child: Column(children: [
              Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: _statusPill())),
              Expanded(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: feed))),
            ]),
          ),
          _missions(),
        ]),
      );
    }
    return Scaffold(
      extendBody: true, // content scrolls behind the floating bar
      body: Column(children: [_statusPill(), Expanded(child: feed)]),
      bottomNavigationBar: _bottomNav(),
    );
  }

  void _jumpWord(String hanzi) {
    final i = R.vocab.indexWhere((v) => v.hanzi == hanzi);
    if (i >= 0) LearnScreen.openWord(context, R, S, widget.tts, widget.sfx, i);
  }

  Widget _statusPill() {
    final c = context.c;
    final dark = Theme.of(context).brightness == Brightness.dark;
    Widget stat(IconData icon, int v, String label) => Semantics(
          label: '$label $v',
          excludeSemantics: true,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 20, color: c.accentText),
            const SizedBox(width: 4),
            Text('$v', style: num_(size: 15)),
          ]),
        );
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: DecoratedBox(
          decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(Radii.pill)),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Pressable(
                onTap: _pickLevel,
                radius: Radii.pill,
                label: 'Level ${R.levelLabel}. Change level',
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(R.levelLabel, style: tx(size: 15, weight: FontWeight.w800)),
                    Icon(Icons.expand_more_rounded, size: 20, color: c.inkMuted),
                  ]),
                ),
              ),
              stat(Icons.local_fire_department_rounded, S.streak, 'Day streak'),
              stat(Icons.star_rounded, S.xp, 'Total XP'),
              IconButton(
                tooltip: dark ? 'Use light theme' : 'Use dark theme',
                onPressed: _toggleTheme,
                icon: Icon(dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, size: 20, color: c.inkMuted),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _bottomNav() {
    final c = context.c;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(Radii.pill),
            boxShadow: const [BoxShadow(color: Color(0x1F1F2A23), blurRadius: 24, offset: Offset(0, 8))],
          ),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.15,
            child: Row(children: [
              for (final (key, icon, iconOn, label) in _tabs)
                Expanded(child: _navItem(key == _tabs[_idx].$1, icon, iconOn, label, () => _go(key))),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _navItem(bool on, IconData icon, IconData iconOn, String label, VoidCallback onTap) {
    final c = context.c;
    return Pressable(
      onTap: onTap,
      selected: on,
      radius: Radii.pill,
      child: AnimatedContainer(
        duration: motion(context, 120),
        constraints: const BoxConstraints(minHeight: 52),
        decoration: BoxDecoration(color: on ? c.soft : c.soft.withValues(alpha: 0), borderRadius: BorderRadius.circular(Radii.pill)),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
          Icon(on ? iconOn : icon, size: 22, color: on ? c.accentText : c.inkMuted),
          Text(label, maxLines: 1, style: tx(size: 11, weight: FontWeight.w700, color: on ? c.ink : c.inkMuted)),
        ]),
      ),
    );
  }

  Widget _sidebar() {
    final c = context.c;
    return Container(
      width: 232,
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Mascot(size: 44),
          const SizedBox(width: 8),
          Text('Kunkwan', style: tx(size: 20, weight: FontWeight.w800)),
        ]),
        const SizedBox(height: 24),
        for (final (key, icon, iconOn, label) in _tabs)
          Builder(builder: (_) {
            final on = key == _tabs[_idx].$1;
            return Pressable(
              onTap: () => _go(key),
              selected: on,
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                margin: const EdgeInsets.only(bottom: 4),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: squircle(on ? c.card : c.bg, radius: Radii.control),
                child: Row(children: [
                  Icon(on ? iconOn : icon, size: 22, color: on ? c.accentText : c.inkMuted),
                  const SizedBox(width: 12),
                  Text(label, style: tx(size: 15, weight: FontWeight.w700, color: on ? c.ink : c.inkMuted)),
                ]),
              ),
            );
          }),
      ]),
    );
  }

  Widget _missions() => SizedBox(
        width: 296,
        child: ListView(padding: const EdgeInsets.fromLTRB(0, 8, 16, 16), children: [
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Missions', style: tx(size: 18, weight: FontWeight.w800)),
              for (final q in S.quests) ...[
                const SizedBox(height: 16),
                Row(children: [
                  Expanded(child: Text(q.name, style: tx(size: 14))),
                  Text('${q.cur > q.goal ? q.goal : q.cur}/${q.goal}', style: num_(size: 13, weight: FontWeight.w700, color: context.c.inkMuted)),
                ]),
                const SizedBox(height: 8),
                AppProgress(pct: q.cur / q.goal),
              ],
            ]),
          ),
        ]),
      );
}
