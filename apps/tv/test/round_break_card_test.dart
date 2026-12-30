import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/main.dart';
import 'package:tv/session/session.dart';
import 'package:tv/strings.dart';
import 'package:tv/ui/curve/round_break_card.dart';
import 'package:tv/ui/tv_theme.dart';

import 'corner_room.dart';

import 'session_test.dart' show join;

/// Task 37: no bar during play; after each round the scores show for a few seconds
/// (UiProgress: one bar, every player's face at their score, the target at the end) before the next countdown.
List<BreakPlayer> _four() => const [
      BreakPlayer(name: 'Ana', colorIndex: 1, character: 'owl', score: 9),
      BreakPlayer(name: 'Luka', colorIndex: 0, character: 'fox', score: 12),
      BreakPlayer(name: 'Marko', colorIndex: 2, character: 'frog', score: 7),
      BreakPlayer(name: 'Robot 1', colorIndex: 4, character: 'panda', score: 4),
    ];

Future<void> _pump(WidgetTester t, Widget w) async {
  await t.runAsync(loadFonts); // real widths: a 2-digit target is a 64 px disc, not a wider pill
  t.view
    ..physicalSize = const Size(1920, 1080)
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  return t.pumpWidget(MaterialApp(theme: tvTheme(), home: w));
}

Finder _face(String id) => find.byWidgetPredicate((w) => w is CharacterFace && w.id == id);

void main() {
  Rect _at(WidgetTester t, int ci) => t.getRect(find.byKey(ValueKey('progress-$ci')));

  testWidgets('the card: the round, the target, the countdown, and the bar with every player at their score (one shape badge each)', (t) async {
    await _pump(t, RoundBreakCard(round: 3, target: 30, players: _four(), remaining: () => const Duration(seconds: 3, milliseconds: 200)));
    expect(find.text(Strings.curveBreakTitle(3)), findsOneWidget);
    expect(find.text(Strings.curveBreakTarget(30)), findsOneWidget);
    expect(find.text(Strings.curveBreakNext(4)), findsOneWidget, reason: '3.2 s left rounds up to 4');
    expect(find.byKey(const ValueKey('progress-target')), findsOneWidget);
    for (final (id, ci) in [('fox', 0), ('owl', 1), ('frog', 2), ('panda', 4)]) {
      expect(find.descendant(of: find.byKey(ValueKey('progress-$ci')), matching: _face(id)), findsOneWidget);
    }
    // Further right is a higher score: Luka 12 > Ana 9 > Marko 7 > Robot 4.
    expect(_at(t, 0).left, greaterThan(_at(t, 1).left));
    expect(_at(t, 1).left, greaterThan(_at(t, 2).left));
    expect(_at(t, 2).left, greaterThan(_at(t, 4).left));
  });

  testWidgets('a face sits at score / target of the bar', (t) async {
    await _pump(t, RoundBreakCard(round: 1, target: 30, players: _four(), remaining: () => const Duration(seconds: 4)));
    final track = t.getSize(find.byKey(const ValueKey('progress-target'))).width; // 64: the end marker
    expect(track, 64);
    final w = 1920 - 192.0; // the bar's width at 1920x1080
    for (final (ci, score) in [(0, 12), (1, 9), (2, 7), (4, 4)]) {
      expect((_at(t, ci).left - 96) / (w - 64), closeTo(score / 30, 0.01), reason: 'player $ci');
    }
  });

  testWidgets('a score past the target stops at the end; 0 is at the start', (t) async {
    await _pump(
        t,
        RoundBreakCard(round: 2, target: 10, remaining: () => Duration.zero, players: const [
          BreakPlayer(name: 'A', colorIndex: 0, character: 'fox', score: 13),
          BreakPlayer(name: 'B', colorIndex: 1, character: 'owl', score: 0),
        ]));
    expect(_at(t, 0).right, lessThanOrEqualTo(1920 - 96 + 0.5));
    expect(_at(t, 1).left, closeTo(96, 0.5));
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('players on the same score stack: none is hidden completely, with 2 and with 16', (t) async {
    await _pump(
        t,
        RoundBreakCard(round: 1, target: 30, remaining: () => Duration.zero, players: [
          for (var i = 0; i < 16; i++) BreakPlayer(name: 'P$i', colorIndex: i, character: characterIds[i], score: 14),
        ]));
    final tops = [for (var i = 0; i < 16; i++) _at(t, i).top];
    expect({...tops.map((y) => y.round())}.length, 16, reason: 'every face at its own height');
    for (final r in [for (var i = 0; i < 16; i++) _at(t, i)]) {
      expect(r.top, greaterThanOrEqualTo(0));
      expect(r.bottom, lessThanOrEqualTo(1030));
    }
    // The faces are 64 px: a step of at least 12 px shows each one's top edge.
    final sorted = [...tops]..sort();
    for (var i = 1; i < sorted.length; i++) {
      expect(sorted[i] - sorted[i - 1], greaterThanOrEqualTo(12));
    }
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('the bar does not cover the title or the countdown, at 16 players', (t) async {
    await _pump(
        t,
        RoundBreakCard(round: 12, target: 70, remaining: () => const Duration(seconds: 2), tiedAtTop: true, players: [
          for (var i = 0; i < 16; i++) BreakPlayer(name: 'Abcdefghijklmnop', colorIndex: i, character: characterIds[i], score: 70 - i),
        ]));
    final head = t.getRect(find.text(Strings.curveTopTie));
    final next = t.getRect(find.text(Strings.curveBreakNext(2)));
    expect(next.bottom, lessThanOrEqualTo(1030), reason: 'clear of the overscan');
    for (var i = 0; i < 16; i++) {
      expect(_at(t, i).overlaps(head), isFalse, reason: 'face $i vs the header');
      expect(_at(t, i).overlaps(next), isFalse, reason: 'face $i vs the countdown');
    }
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('the target pulses only when someone is within 3 points', (t) async {
    await _pump(t, RoundBreakCard(round: 1, target: 30, players: _four(), remaining: () => Duration.zero));
    await t.pump(const Duration(milliseconds: 350));
    final far = t.getSize(find.byKey(const ValueKey('progress-target')));
    expect(t.hasRunningAnimations, isFalse, reason: 'nobody is close: nothing pulses');
    await _pump(
        t,
        RoundBreakCard(round: 1, target: 30, remaining: () => Duration.zero, players: const [
          BreakPlayer(name: 'A', colorIndex: 0, character: 'fox', score: 28),
        ]));
    await t.pump(const Duration(milliseconds: 350));
    expect(t.hasRunningAnimations, isTrue, reason: 'within 3: the target pulses');
    expect(far, const Size(64, 64));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('the seconds tick down by themselves', (t) async {
    var left = const Duration(seconds: 3);
    await _pump(t, RoundBreakCard(round: 1, target: 10, players: _four(), remaining: () => left));
    expect(find.text(Strings.curveBreakNext(3)), findsOneWidget);
    left = const Duration(seconds: 1);
    await t.pump(const Duration(seconds: 1));
    expect(find.text(Strings.curveBreakNext(1)), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('in the real app: no bar during play; when a round ends the scores card shows, and goes when the next round starts', (t) async {
    t.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    var at = Duration.zero;
    final s = Session(random: Random(1), clock: () => at);
    await t.pumpWidget(TvApp(session: s, serve: false));
    final a = join(s, 'Ana', token: 'ta');
    join(s, 'Ben', token: 'tb');
    a.say(const StartGame(GameKind.curve, null));
    await t.pump();
    expect(find.byKey(const ValueKey('round-break')), findsNothing, reason: 'nothing on the field during play');
    s.sim!.scores[0] = 4;
    s.sim!.roundOver = true;
    s.curveEvents([RoundOver(0)]);
    await t.pump();
    expect(find.byKey(const ValueKey('winner-banner')), findsOneWidget, reason: 'the winner first');
    expect(find.byKey(const ValueKey('round-break')), findsNothing);
    at += Session.momentTime;
    await t.pump(Session.momentTime);
    expect(s.roundBreak, isTrue);
    expect(find.byKey(const ValueKey('round-break')), findsOneWidget);
    expect(find.text(Strings.curveBreakTitle(1)), findsOneWidget);
    expect(find.byKey(const ValueKey('progress-0')), findsOneWidget, reason: 'Ana on the bar');
    for (var i = 0; i < 5; i++) {
      at += const Duration(seconds: 1);
      await t.pump(const Duration(seconds: 1));
    }
    expect(s.roundBreak, isFalse);
    expect(find.byKey(const ValueKey('round-break')), findsNothing, reason: 'the next round runs');
    await t.pumpWidget(const SizedBox());
    s.dispose();
  });

  testWidgets('the title never truncates, even a long round number on a small window', (t) async {
    for (final size in [const Size(1280, 720), const Size(1920, 1080)]) {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
          theme: tvTheme(),
          home: RoundBreakCard(round: 12, target: 30, players: _four(), remaining: () => const Duration(seconds: 3))));
      final p = t.renderObject<RenderParagraph>(find.byKey(const ValueKey('break-title')));
      expect(p.didExceedMaxLines, isFalse, reason: 'no ellipsis at $size');
      expect(find.text(Strings.curveBreakTitle(12)), findsOneWidget);
      expect(t.takeException(), isNull);
    }
  });
}
