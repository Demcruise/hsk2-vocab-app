import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kunkwan_hsk2/data/app_state.dart';
import 'package:kunkwan_hsk2/data/content.dart';
import 'package:kunkwan_hsk2/data/services.dart';
import 'package:kunkwan_hsk2/main.dart';
import 'package:kunkwan_hsk2/ui/home_shell.dart';
import 'package:kunkwan_hsk2/ui/kit.dart';
import 'package:kunkwan_hsk2/ui/onboarding_screen.dart';
import 'package:kunkwan_hsk2/ui/quiz_screen.dart';
import 'package:kunkwan_hsk2/ui/session_screen.dart';
import 'package:kunkwan_hsk2/ui/story_screen.dart';
import 'package:kunkwan_hsk2/ui/theme.dart';
import 'package:kunkwan_hsk2/ui/vocab_screen.dart';
import 'package:kunkwan_hsk2/ui/widgets.dart';
import 'package:kunkwan_hsk2/ui/writing.dart';

final tts = TtsService();
final sfx = SfxService();
late ContentRepository repo;

Future<AppState> newState([Map<String, Object> prefs = const {'khsk2': '{}'}]) async {
  SharedPreferences.setMockInitialValues(prefs);
  final s = AppState();
  await s.load(await SharedPreferences.getInstance());
  repo.setLevel(s.level);
  AppStateHolder.instance = s;
  return s;
}

Future<void> frames(WidgetTester t, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

Widget app(AppState s) => Hsk2App(state: s, content: repo, tts: tts, sfx: sfx, backup: BackupService());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    repo = ContentRepository();
    await repo.load();
    ContentRepositoryHolder.instance = repo;
    TtsServiceHolder.instance = tts;
    // Real glyph widths; the default test font is about twice as wide.
    final font = FontLoader('Nunito');
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    for (final a in manifest.listAssets().where((a) => a.contains('Nunito'))) {
      font.addFont(rootBundle.load(a));
    }
    await font.load();
  });

  group('daily goal', () {
    test('counts XP earned since the day started and resets on a new day', () async {
      final s = await newState({'khsk2': '{"x":100}'});
      expect(s.todayXp, 0);
      s.addXP(30);
      expect(s.todayXp, 30);

      final prefs = await SharedPreferences.getInstance();
      final again = AppState();
      await again.load(prefs);
      expect(again.todayXp, 30, reason: 'survives a restart');

      await prefs.setString('khsk2-day', '2020-01-01|0');
      final nextDay = AppState();
      await nextDay.load(prefs);
      expect(nextDay.todayXp, 0);
    });

    test('import and reset do not count as XP earned today', () async {
      final s = await newState();
      s.addXP(20);
      expect(s.importPayload({...s.payload(), 'x': 900}), true);
      expect(s.xp, 900);
      expect(s.todayXp, 0);
      s.addXP(10);
      s.resetProgress();
      expect(s.todayXp, 0);
    });

    test('goal and onboarding stay out of the backup', () async {
      final s = await newState();
      final keys = s.payload().keys.toSet();
      s.setGoal(120);
      s.finishOnboarding();
      expect(s.payload().keys.toSet(), keys);
      final again = AppState();
      await again.load(await SharedPreferences.getInstance());
      expect(again.goal, 120);
    });
  });

  test('a finished story is reported as read for its topic, per level', () async {
    final s = await newState();
    final story = repo.stories.first;
    expect(s.isStoryRead(story.topic), false);
    s.finishStory(story.id);
    expect(s.isStoryRead(story.topic), true);
    await s.setLevel('hsk1');
    expect(s.isStoryRead(story.topic), false);
  });

  testWidgets('new user goes through onboarding once', (t) async {
    final s = await newState({});
    expect(s.onboarded, false);
    await t.pumpWidget(app(s));
    await frames(t);
    await t.tap(find.text('Get started'));
    await frames(t);

    AppButton button() => t.widget<AppButton>(find.byType(AppButton));
    expect(button().onTap, isNull, reason: 'needs a level first');
    await t.tap(find.text('HSK 1'));
    await frames(t);
    await t.tap(find.text('Continue'));
    await frames(t);
    expect(s.level, 'hsk1');
    expect(repo.level, 'hsk1');

    // system back returns one step instead of leaving the app
    await t.binding.handlePopRoute();
    await frames(t);
    expect(find.text('Which level are you studying?'), findsOneWidget);
    await t.tap(find.text('Continue'));
    await frames(t);

    await t.tap(find.text('Serious'));
    await frames(t);
    await t.tap(find.text('Continue'));
    await frames(t);
    expect(s.goal, 120);
    await t.tap(find.text('Start learning'));
    await frames(t);
    expect(find.byType(HomeShell), findsOneWidget);

    final again = AppState();
    await again.load(await SharedPreferences.getInstance());
    expect(again.onboarded, true);
    await t.pumpWidget(const SizedBox());
  });

  test('quitting during onboarding shows it again', () async {
    await newState({});
    final again = AppState();
    await again.load(await SharedPreferences.getInstance());
    expect(again.onboarded, false);
  });

  testWidgets('existing user skips onboarding; old Known tab opens Words', (t) async {
    final s = await newState({'khsk2': '{"sc":"known"}'});
    expect(s.onboarded, true);
    expect(s.screen, 'vocab');
    expect(s.vf, 'sudah');
    await t.pumpWidget(app(s));
    await frames(t);
    expect(find.byType(OnboardingScreen), findsNothing);
    expect(find.byType(VocabScreen), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('story answers keep their color after a rebuild and lock', (t) async {
    final s = await newState();
    final story = repo.stories.firstWhere((x) => x.beats.any((b) => b.t == 'check'));
    await t.pumpWidget(MaterialApp(theme: appTheme(false), home: StoryScreen(state: s, content: repo, tts: tts, sfx: sfx, story: story)));
    await frames(t);
    final st = t.state<StoryScreenState>(find.byType(StoryScreen));
    while (story.beats[st.beatIdx].t != 'check') {
      final b = story.beats[st.beatIdx];
      if (b.t == 'blank') {
        await t.ensureVisible(find.text(b.opts[b.ansIdx].$1).last);
        await t.tap(find.text(b.opts[b.ansIdx].$1).last);
      } else if (b.t == 'pick') {
        await t.ensureVisible(find.text(b.target).last);
        await t.tap(find.text(b.target).last);
      }
      await frames(t);
      await t.tap(find.text('Continue'));
      await frames(t);
    }
    final ans = story.beats[st.beatIdx].ans;
    OptionState look(bool v) => t.widget<OptionTile>(find.widgetWithText(OptionTile, v ? 'True' : 'False').last).state;
    await t.tap(find.widgetWithText(OptionTile, ans ? 'False' : 'True').last);
    await frames(t);
    expect(look(!ans), OptionState.wrong);
    await t.tap(find.widgetWithText(OptionTile, ans ? 'True' : 'False').last);
    await frames(t);
    t.element(find.byType(StoryScreen)).markNeedsBuild();
    await frames(t);
    expect(look(!ans), OptionState.wrong);
    expect(look(ans), OptionState.right);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('writing: a traced stroke counts, Redo clears the canvas', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = await newState();
    const ch = '十';
    final data = repo.hw[ch]!;
    await t.pumpWidget(MaterialApp(theme: appTheme(false), home: WritingScreen(state: s, content: repo, chars: const [ch])));
    await frames(t);

    Future<void> trace(int i) async {
      final box = t.getRect(find.byType(StrokeTraceView));
      Offset at((double, double) p) => box.topLeft + Offset(p.$1, 900 - p.$2) * (box.width / 1024);
      final m = data.medians[i];
      final g = await t.startGesture(at(m.first));
      for (final p in m.skip(1)) {
        await g.moveTo(at(p));
      }
      await g.up();
      await frames(t, 2);
    }

    await trace(0);
    await t.tap(find.text('Redo'));
    await frames(t);
    // Without a real reset, one more stroke would already finish the character.
    await trace(0);
    expect(find.text('Perfect. +2 XP'), findsNothing);
    await trace(1);
    expect(find.text('Perfect. +2 XP'), findsOneWidget);

    // Redo while the demo is playing must not touch the removed canvas.
    await t.tap(find.text('Watch'));
    await frames(t, 4);
    await t.tap(find.text('Redo'));
    await frames(t, 40);
    await t.pumpWidget(const SizedBox());
  });

  // Overflow is reported as an exception, which fails the test.
  group('layout', () {
    for (final size in const [Size(360, 640), Size(390, 844)]) {
      for (final scale in const [1.0, 1.3]) {
        for (final dark in const [false, true]) {
          testWidgets('${size.width.round()}x${size.height.round()} text x$scale ${dark ? 'dark' : 'light'}', (t) async {
            t.view.physicalSize = size;
            t.view.devicePixelRatio = 1;
            t.platformDispatcher.textScaleFactorTestValue = scale;
            addTearDown(t.view.reset);
            addTearDown(t.platformDispatcher.clearAllTestValues);
            final s = await newState({'khsk2': '{}', 'khsk2-theme': dark ? 'dark' : 'light'});

            Future<void> show(Widget w) async {
              await t.pumpWidget(const SizedBox());
              await t.pumpWidget(w);
              await frames(t);
            }

            Future<void> scroll() async {
              for (final p in t.stateList<ScrollableState>(find.byType(Scrollable)).toList()) {
                if (!p.mounted || p.position.axis != Axis.vertical) continue;
                for (var y = 0.0; y < p.position.maxScrollExtent && y < 6000; y += 400) {
                  p.position.jumpTo(y);
                  await t.pump();
                }
              }
            }

            Widget page(Widget w) => MaterialApp(theme: appTheme(dark), home: w);

            for (final tab in const ['learn', 'quiz', 'vocab', 'radicals', 'progress']) {
              s.screen = tab;
              await show(app(s));
              await scroll();
            }
            await show(page(OnboardingScreen(state: s, content: repo)));
            for (final l in const ['Get started', 'HSK 2', 'Continue', 'Easy', 'Continue']) {
              await t.ensureVisible(find.text(l));
              await t.tap(find.text(l));
              await frames(t);
            }

            await show(page(SessionScreen(state: s, content: repo, tts: tts, sfx: sfx, cardIdx: const [0, 1], title: 'Greetings and basic phrases, lesson 1', lessonKey: '0_0')));
            await t.tap(find.text('Flip card'));
            await frames(t);
            await scroll();
            await t.tap(find.text('Easy'));
            await frames(t);
            await t.tap(find.text('Flip card'));
            await frames(t);
            await t.tap(find.text('Easy'));
            await frames(t, 80);
            expect(find.text('Lesson complete'), findsOneWidget);

            for (final type in const [null, 'listen', 'speak', 'write']) {
              await show(page(Scaffold(body: SafeArea(child: QuizScreen(state: s, content: repo, sfx: sfx, tts: tts, forceType: type)))));
              await scroll();
              if (type == 'speak' || type == 'write') {
                await t.tap(find.text('Skip'));
                await frames(t);
                await scroll();
              }
            }
            await show(page(StoryScreen(state: s, content: repo, tts: tts, sfx: sfx, story: repo.stories.first)));
            await frames(t);
            await show(page(WritingScreen(state: s, content: repo, chars: const ['我', '你'])));
            await scroll();
            await t.pumpWidget(const SizedBox());
          });
        }
      }
    }
  });
}
