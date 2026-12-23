import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../data/app_state.dart';
import '../data/content.dart';
import '../data/models.dart';
import '../data/services.dart';
import 'kit.dart';
import 'mascot.dart';
import 'quiz_picker.dart';
import 'session_screen.dart';
import 'story_screen.dart';
import 'theme.dart';
import 'writing.dart';

/// Home tab: today's goal, flashcard sets, then the lesson path per unit.
class LearnScreen extends StatelessWidget {
  final AppState state;
  final ContentRepository content;
  final TtsService tts;
  final SfxService sfx;

  const LearnScreen({super.key, required this.state, required this.content, required this.tts, required this.sfx});

  static const modeLabels = {
    'unmem': 'Not memorized',
    'all': 'All',
    'new': 'New',
    'learning': 'Learning',
    'review': 'Review',
    'mastered': 'Mastered',
  };

  /// Open flashcard session jumped to a specific vocab index.
  static void openWord(BuildContext context, ContentRepository content, AppState state, TtsService tts, SfxService sfx, int vocabIdx) {
    state.mode = 'all';
    final list = state.cardList(content.vocab);
    final j = list.indexOf(vocabIdx);
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SessionScreen(
        state: state,
        content: content,
        tts: tts,
        sfx: sfx,
        cardIdx: list,
        startAt: j >= 0 ? j : 0,
        title: 'Card #${content.vocab[vocabIdx].id}',
      ),
      fullscreenDialog: true,
    ));
  }

  void _openLesson(BuildContext context, Lesson l) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SessionScreen(
        state: state,
        content: content,
        tts: tts,
        sfx: sfx,
        cardIdx: l.vocabIdx,
        title: '${l.unitName}, lesson ${l.lessonIndex + 1}',
        lessonKey: '${l.unitIndex}_${l.lessonIndex}',
      ),
      fullscreenDialog: true,
    ));
  }

  void _openPractice(BuildContext context, String mode) {
    state.mode = mode;
    final list = state.cardList(content.vocab); // falls back to 'all' when empty
    state.save();
    if (list.isEmpty) {
      toast(context, 'No cards');
      return;
    }
    if (state.mode != mode) toast(context, 'No ${modeLabels[mode]!.toLowerCase()} words yet. Showing all.');
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SessionScreen(
        state: state,
        content: content,
        tts: tts,
        sfx: sfx,
        cardIdx: list,
        title: 'Flashcards: ${modeLabels[state.mode] ?? state.mode}',
      ),
      fullscreenDialog: true,
    ));
  }

  void _openStory(BuildContext context, String topic) =>
      StoryScreen.open(context, state: state, content: content, topicOrId: topic, tts: tts, sfx: sfx);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          Lesson? current;
          for (final l in content.units.expand((u) => u.lessons)) {
            if (!_lessonState(l).done) {
              current = l;
              break;
            }
          }
          return ListView.builder(
            padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.paddingOf(context).bottom + 16),
            itemCount: content.units.length + 1,
            itemBuilder: (context, i) => i == 0 ? _top(context, current) : _unit(context, i - 1, current),
          );
        },
      );

  Widget _top(BuildContext context, Lesson? current) {
    final c = context.c;
    final hit = state.todayXp >= state.goal;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      AppCard(
        color: c.soft,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(hit ? 'Goal reached' : 'Today’s goal', style: tx(size: 20, weight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text('${state.todayXp} of ${state.goal} XP', style: num_(size: 14, weight: FontWeight.w600, color: c.inkMuted)),
                const SizedBox(height: 12),
                AppProgress(pct: state.todayXp / state.goal, track: c.card),
              ]),
            ),
            const SizedBox(width: 16),
            Mascot(size: 76, mood: hit ? Mood.happy : Mood.idle),
          ]),
          if (current != null) ...[
            const SizedBox(height: 16),
            AppButton(label: 'Continue: ${current.unitName}', onTap: () => _openLesson(context, current)),
          ],
        ]),
      ),
      const SectionHeader('Flashcards'),
      SizedBox(
        height: 44 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0),
        child: ListView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          children: [
            for (final m in modeLabels.entries)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: AppChip(label: m.value, selected: m.key == state.mode, onTap: () => _openPractice(context, m.key)),
              ),
          ],
        ),
      ),
    ]);
  }

  Widget _unit(BuildContext context, int ui, Lesson? current) {
    final c = context.c;
    final u = content.units[ui];
    final storyRead = state.isStoryRead(u.key);
    return Column(children: [
      Container(
        margin: const EdgeInsets.only(top: 24),
        padding: const EdgeInsets.fromLTRB(24, 12, 8, 12),
        decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(32)),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Unit ${ui + 1}, ${u.wordCount} words', style: tx(size: 13, color: c.onAccent)),
              Text(u.name, style: tx(size: 17, weight: FontWeight.w800, color: c.onAccent, height: 1.2)),
            ]),
          ),
          IconButton(
            tooltip: 'Quiz: ${u.name}',
            onPressed: () => QuizPickerScreen.startQuiz(context, state: state, content: content, tts: tts, sfx: sfx, topic: u.key),
            icon: Icon(Icons.bolt_rounded, color: c.onAccent),
          ),
          IconButton(
            tooltip: 'Story: ${u.name}${storyRead ? ' (read)' : ''}',
            onPressed: () => _openStory(context, u.key),
            icon: Icon(storyRead ? Icons.auto_stories_rounded : Icons.auto_stories_outlined, color: c.onAccent),
          ),
        ]),
      ),
      LayoutBuilder(builder: (context, box) => _path(context, u, ui, box.maxWidth, current)),
    ]);
  }

  static const _rowH = 104.0;
  static const _node = 68.0;

  /// Mascot nodes along a dashed trail; the unit's story closes the trail.
  Widget _path(BuildContext context, Unit u, int ui, double width, Lesson? current) {
    final c = context.c;
    final waves = ContentRepository.waveOffsets;
    final amp = math.min((width - _node) / 2 - 24, 128.0) / 80;
    Offset at(int i) => Offset(width / 2 + waves[(i + 1 + ui * 4) % waves.length] * amp, _rowH * (i + .5));
    final n = u.lessons.length + 1;
    final storyRead = state.isStoryRead(u.key);

    return SizedBox(
      height: _rowH * n + 8,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: CustomPaint(painter: _TrailPainter([for (var i = 0; i < n; i++) at(i)], c.softStrong)),
        ),
        for (var i = 0; i < u.lessons.length; i++)
          _place(at(i), Builder(builder: (context) {
            final l = u.lessons[i];
            final st = _lessonState(l);
            final isCurrent = identical(l, current);
            return Pressable(
              radius: Radii.pill,
              label: 'Lesson ${i + 1}, ${u.name}, ${st.gold ? 'mastered' : st.done ? 'done' : '${st.att} of ${l.vocabIdx.length} words seen'}',
              onTap: () => _openLesson(context, l),
              onLongPress: () => _nodeSheet(context, l),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Mascot(
                  size: _node,
                  animate: isCurrent,
                  crown: st.gold,
                  mood: st.done ? Mood.happy : (isCurrent ? Mood.idle : Mood.sleep),
                  color: st.done || isCurrent ? c.accent : c.softStrong,
                ),
                _nodeLabel(context, isCurrent ? 'Start' : '${i + 1}', isCurrent),
              ]),
            );
          })),
        _place(
          at(n - 1),
          Pressable(
            radius: Radii.pill,
            label: 'Story: ${u.name}${storyRead ? ', read' : ''}',
            onTap: () => _openStory(context, u.key),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: _node - 8,
                height: _node - 8,
                margin: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: storyRead ? c.accent : c.card, shape: BoxShape.circle),
                child: Icon(Icons.auto_stories_rounded, size: 28, color: storyRead ? c.onAccent : c.accentText),
              ),
              _nodeLabel(context, 'Story', false),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _place(Offset center, Widget child) => Positioned(
        left: center.dx - 48,
        top: center.dy - _node / 2,
        width: 96,
        child: Center(child: child),
      );

  Widget _nodeLabel(BuildContext context, String text, bool strong) {
    final c = context.c;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        decoration: BoxDecoration(color: strong ? c.cta : c.bg, borderRadius: BorderRadius.circular(Radii.pill)),
        child: Text(text, style: num_(size: 13, weight: FontWeight.w700, color: strong ? c.onCta : c.inkMuted)),
      ),
    );
  }

  ({int att, bool done, bool gold}) _lessonState(Lesson l) {
    var att = 0, mst = 0;
    for (final i in l.vocabIdx) {
      final lv = state.wordLevel(content.vocab[i].id);
      if (lv >= 1) att++;
      if (lv >= 3) mst++;
    }
    return (
      att: att,
      done: att == l.vocabIdx.length || state.isLessonDone('${l.unitIndex}_${l.lessonIndex}'),
      gold: mst == l.vocabIdx.length,
    );
  }

  /// Long-press sheet: quick actions without entering the lesson.
  void _nodeSheet(BuildContext context, Lesson l) {
    final words = l.vocabIdx.map((i) => content.vocab[i]).toList();
    showAppSheet<void>(
      context,
      (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Lesson ${l.lessonIndex + 1}', style: tx(size: 20, weight: FontWeight.w800)),
        Text('${l.unitName}, ${words.length} words', style: tx(size: 14, color: ctx.c.inkMuted)),
        const SizedBox(height: 16),
        AppButton(
          label: 'Quiz this lesson',
          icon: Icons.bolt_rounded,
          onTap: () {
            Navigator.pop(ctx);
            QuizPickerScreen.startQuiz(context, state: state, content: content, tts: tts, sfx: sfx, pool: words);
          },
        ),
        const SizedBox(height: 8),
        AppButton.secondary(
          label: 'Practice writing',
          icon: Icons.draw_rounded,
          onTap: () {
            Navigator.pop(ctx);
            WritingScreen.open(context, state, content, words.map((v) => v.hanzi).join('').split(''));
          },
        ),
        const SizedBox(height: 8),
        AppButton.secondary(
          label: 'I know all of these',
          icon: Icons.check_rounded,
          onTap: () {
            for (final v in words) {
              state.markKnown(v.id);
            }
            Navigator.pop(ctx);
            toast(context, '${words.length} words marked as known');
          },
        ),
      ]),
    );
  }
}

class _TrailPainter extends CustomPainter {
  final List<Offset> pts;
  final Color color;
  _TrailPainter(this.pts, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final a = pts[i - 1], b = pts[i], h = (b.dy - a.dy) * .55;
      path.cubicTo(a.dx, a.dy + h, b.dx, b.dy - h, b.dx, b.dy);
    }
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 13) {
        canvas.drawPath(m.extractPath(d, d + 6), pen);
      }
    }
  }

  @override
  bool shouldRepaint(_TrailPainter old) => old.color != color || old.pts.length != pts.length || old.pts.first != pts.first;
}
