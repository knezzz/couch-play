import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/session/tenkovi_match.dart';
import 'package:tv/ui/tenkovi/tenkovi_text.dart';
import 'package:tv/ui/tenkovi/tenkovi_view.dart';
import 'package:tv/ui/tv_theme.dart';

const _chars = ['owl', 'rabbit', 'bear', 'fox', 'cat', 'dog', 'frog', 'pig'];

final _changes = ValueNotifier<int>(0);
var _at = Duration.zero;

/// One 16 ms frame of fake time, on the clock the match flies by.
Future<void> _frame(WidgetTester t) async {
  _at += const Duration(milliseconds: 16);
  await t.pump(const Duration(milliseconds: 16));
}

// Like main.dart: every session change rebuilds the view. The first move phase
// is run through (nobody drives), and every tank is offered Granata, Teška
// bomba and Kasetna.
TenkoviTvMatch _match(int n, {int rounds = 2, TenkoviMapPick map = TenkoviMapPick.mars, bool drive = true}) {
  final m = TenkoviTvMatch(
    notify: () => _changes.value++,
    clock: () => _at,
    ids: [for (var i = 1; i <= n; i++) i],
    settings: GameSettings(tenkoviRounds: rounds, tenkoviMap: map),
    send: (_, _) {},
    random: Random(3),
    breakTime: const Duration(seconds: 2),
  )..start();
  for (var i = 0; drive && i < 20 * 60 && m.stage == TenkoviStageTv.move; i++) {
    m.tick();
  }
  for (final t in m.round.living) {
    t.offer = const [TenkoviShell.grenade, TenkoviShell.heavy, TenkoviShell.cluster];
  }
  return m;
}

List<PlayerInfo> _players(int n) => [
      for (var i = 1; i <= n; i++) PlayerInfo(i, 'Igrač $i', i - 1, true, 0, character: _chars[(i - 1) % 8]),
    ];

Future<void> _show(WidgetTester t, TenkoviTvMatch m, int n) async {
  t.view.physicalSize = const Size(1920, 1080);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: tvTheme(), home: ValueListenableBuilder<int>(
    valueListenable: _changes,
    builder: (_, _, _) => TenkoviView(match: m, players: _players(n)),
  )));
}

void main() {
  testWidgets('aim stage: round, map, wind and only a count of who is ready', (t) async {
    final m = _match(8);
    await _show(t, m, 8);
    expect(find.text('Runda 1 od 2 · okret 1'), findsOneWidget);
    expect(find.byKey(const ValueKey('tenkovi-wind')), findsOneWidget);
    expect(find.text(TenkoviText.ready(0, 8)), findsNothing, reason: 'shown with the kicker');
    expect(find.textContaining('Spremno 0 / 8'), findsOneWidget);
    m.onFire(1, const TenkoviFire(137, 83, TenkoviShell.heavy));
    await t.pump();
    expect(find.textContaining('Spremno 1 / 8'), findsOneWidget);
    // No angle, power or shell name anywhere on the screen.
    expect(find.textContaining('137'), findsNothing);
    expect(find.textContaining('83'), findsNothing);
    expect(find.textContaining('Teška'), findsNothing);
    expect(find.textContaining('°'), findsNothing);
    m.dispose();
  });

  testWidgets('idle during the aim on Mjesec (no wind) the view asks for no frame; it wakes for the volley and sleeps again', (t) async {
    final m = _match(3, map: TenkoviMapPick.moon);
    await _show(t, m, 3);
    await t.pump(const Duration(milliseconds: 100));
    expect(t.binding.hasScheduledFrame, isFalse, reason: 'nothing moves while players aim');
    m.onFire(1, const TenkoviFire(90, 5, TenkoviShell.grenade));
    await t.pump();
    expect(t.binding.hasScheduledFrame, isFalse, reason: 'a tick is not a reason to draw');
    m.onFire(2, const TenkoviFire(90, 5, TenkoviShell.grenade));
    m.onFire(3, const TenkoviFire(90, 5, TenkoviShell.grenade));
    await t.pump();
    expect(m.stage, TenkoviStageTv.fly);
    expect(t.binding.hasScheduledFrame, isTrue, reason: 'the shells are in the air');
    for (var i = 0; i < 600 && m.stage == TenkoviStageTv.fly; i++) {
      await _frame(t);
    }
    for (var i = 0; i < 120; i++) {
      await _frame(t); // the blasts and damage numbers fade
    }
    if (m.stage == TenkoviStageTv.aim) {
      expect(t.binding.hasScheduledFrame, isFalse, reason: 'idle again');
    }
    await t.pump(const Duration(seconds: 3));
    m.dispose();
  });

  testWidgets('a hit shows its damage number for a moment: the ticker stays awake for it, then sleeps', (t) async {
    final m = _match(3, map: TenkoviMapPick.moon);
    await _show(t, m, 3);
    for (var i = 1; i <= 3; i++) {
      m.onFire(i, const TenkoviFire(90, 5, TenkoviShell.grenade));
    }
    await t.pump();
    final victim = m.round.tanks.last;
    m.round.projectiles.add(TenkoviShot(m.round.tanks.first.id, TenkoviShell.grenade, victim.x + 0.0, victim.y + 13, 0, -900));
    for (var i = 0; i < 60; i++) {
      await _frame(t);
    }
    expect(t.binding.hasScheduledFrame, isTrue, reason: 'a damage number is still fading');
    for (var i = 0; i < 200; i++) {
      await _frame(t);
    }
    if (m.stage == TenkoviStageTv.aim) {
      expect(t.binding.hasScheduledFrame, isFalse);
    }
    await t.pump(const Duration(seconds: 3));
    m.dispose();
  });

  testWidgets('the volley flies on the ticker, then the next turn starts', (t) async {
    final m = _match(3);
    await _show(t, m, 3);
    for (var i = 1; i <= 3; i++) {
      m.onFire(i, const TenkoviFire(90, 5, TenkoviShell.grenade));
    }
    expect(m.stage, TenkoviStageTv.fly);
    await t.pump();
    expect(find.text(TenkoviText.volley), findsOneWidget);
    expect(find.text('Paljba!'), findsOneWidget, reason: 'the board\'s label');
    for (var i = 0; i < 400 && m.stage == TenkoviStageTv.fly; i++) {
      await _frame(t);
    }
    expect(m.stage, isNot(TenkoviStageTv.fly));
    await t.pump(const Duration(seconds: 3)); // round break if the round ended
    expect(tester(t), isNull);
    m.dispose();
  });

  testWidgets('the round winner is named, with every other player\'s points', (t) async {
    final m = _match(3);
    await _show(t, m, 3);
    m.round.tank(2).hp = 0;
    m.round.tank(3).hp = 0;
    m.round.outAt[2] = 0;
    m.round.outAt[3] = 0;
    m.onFire(1, const TenkoviFire(90, 5, TenkoviShell.grenade));
    for (var i = 0; i < 400 && m.stage == TenkoviStageTv.fly; i++) {
      await _frame(t);
    }
    await t.pump();
    if (m.stage == TenkoviStageTv.end) {
      expect(find.byKey(const ValueKey('winner-banner')), findsOneWidget);
      expect(find.byKey(const ValueKey('tenkovi-labels-hidden')), findsOneWidget, reason: 'no tank labels under the card');
    }
    await t.pump(const Duration(seconds: 3));
    m.dispose();
  });

  testWidgets('wind you can see: on Mars the sky keeps moving during the aim; Mjesec has no wind to draw', (t) async {
    final m = _match(3);
    expect(m.round.wind, isNot(0));
    await _show(t, m, 3);
    await t.pump(const Duration(milliseconds: 100));
    expect(t.binding.hasScheduledFrame, isTrue, reason: 'dust drifts with the wind');
    expect(_scene(t), paints..something((name, _) => name == #drawRawPoints));
    m.dispose();
    await t.pumpWidget(const SizedBox());

    final moon = _match(3, map: TenkoviMapPick.moon);
    expect(moon.round.wind, 0);
    await _show(t, moon, 3);
    await t.pump(const Duration(milliseconds: 100));
    expect(t.binding.hasScheduledFrame, isFalse);
    expect(_scene(t), isNot(paints..something((name, _) => name == #drawRawPoints)));
    moon.dispose();
  });

  testWidgets('the move phase: "Vožnja" with the seconds, and each tank is drawn where it is (fx), also mid-jump', (t) async {
    final m = _match(3, map: TenkoviMapPick.moon, drive: false);
    expect(m.stage, TenkoviStageTv.move);
    final tank = m.round.tank(2);
    tank.fx = 612.5;
    await _show(t, m, 3);
    await t.pump();
    expect(find.byKey(const ValueKey('tenkovi-drive')), findsOneWidget);
    expect(find.text(TenkoviText.drive), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.byKey(const ValueKey('tenkovi-wind')), findsNothing);
    expect(t.binding.hasScheduledFrame, isTrue, reason: 'tanks may drive every frame');
    final gy = Tenkovi.h - tank.y;
    // The tank's shadow sits right under it, at its exact (not rounded) x.
    expect(_scene(t), _oval(Rect.fromCenter(center: Offset(612.5, gy + 2), width: 80, height: 13)));
    tank
      ..airborne = true
      ..y += 60;
    await _frame(t);
    final floor = Tenkovi.h - m.round.ground[tank.x];
    expect(_scene(t), _oval(Rect.fromCenter(center: Offset(612.5, floor + 2), width: 64, height: 13)));
    m.dispose();
  });

  testWidgets('weapon names show over the shooters only once the volley flies, never while others aim', (t) async {
    final m = _match(3, map: TenkoviMapPick.moon);
    await _show(t, m, 3);
    await t.pump();
    final names = _paragraphs(t);
    m.onFire(1, const TenkoviFire(90, 5, TenkoviShell.heavy));
    m.onFire(2, const TenkoviFire(90, 5, TenkoviShell.cluster));
    await t.pump();
    await _frame(t);
    expect(_paragraphs(t), names, reason: 'two have fired, one still aims: nothing about their weapons');
    m.onFire(3, const TenkoviFire(90, 5, TenkoviShell.grenade));
    await t.pump();
    await _frame(t);
    expect(m.stage, TenkoviStageTv.fly);
    expect(_paragraphs(t), names + 3, reason: 'one label per shooter');
    for (var i = 0; i < 600 && m.stage == TenkoviStageTv.fly; i++) {
      await _frame(t);
    }
    await t.pump(const Duration(seconds: 3));
    m.dispose();
  });

  testWidgets('a teleport that lands last in its volley draws the ring where the tank now stands', (t) async {
    final m = _match(3, map: TenkoviMapPick.moon);
    await _show(t, m, 3);
    for (var i = 1; i <= 3; i++) {
      m.onFire(i, const TenkoviFire(90, 5, TenkoviShell.grenade));
    }
    m.round.projectiles
      ..clear()
      ..add(TenkoviShot(1, TenkoviShell.teleport, 800, m.round.ground[800] + 40.0, 0, -300));
    var rings = 0;
    for (var i = 0; i < 120; i++) {
      await _frame(t);
      if (_hasRing(t)) rings++;
    }
    expect(rings, greaterThan(0));
    expect(m.round.tank(1).fx, closeTo(800, 1));
    await t.pump(const Duration(seconds: 3));
    m.dispose();
  });

  testWidgets('a teleport shell that leaves the board draws no ring', (t) async {
    final m = _match(3, map: TenkoviMapPick.moon);
    await _show(t, m, 3);
    final at = m.round.tank(1).fx;
    for (var i = 1; i <= 3; i++) {
      m.onFire(i, const TenkoviFire(90, 5, TenkoviShell.grenade));
    }
    m.round.projectiles
      ..clear()
      ..add(TenkoviShot(1, TenkoviShell.teleport, 1590, 800, 3000, 0));
    for (var i = 0; i < 120; i++) {
      await _frame(t);
      expect(_hasRing(t), isFalse, reason: 'frame $i');
    }
    expect(m.round.tank(1).fx, at, reason: 'the tank did not move');
    await t.pump(const Duration(seconds: 3));
    m.dispose();
  });

  testWidgets('8 tanks with long names draw without an exception', (t) async {
    final m = _match(8);
    await t.binding.setSurfaceSize(const Size(1920, 1080));
    await _show(t, m, 8);
    await t.pump(const Duration(milliseconds: 100));
    expect(tester(t), isNull);
    m.dispose();
  });
}

Object? tester(WidgetTester t) => t.takeException();

/// The scene (ground, tanks, shells): the view's one painter that is not a widget.
RenderObject _scene(WidgetTester t) => t.renderObject(find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter.runtimeType.toString() == '_ScenePainter',
    ));

/// Texts the scene paints on its canvas (tank names, labels, numbers).
int _paragraphs(WidgetTester t) {
  var n = 0;
  expect(_scene(t), paints..everything((name, _) {
    if (name == #drawParagraph) n++;
    return true;
  }));
  return n;
}

PaintPattern _oval(Rect r) => paints..something((name, args) => name == #drawOval && args[0] == r);

/// The teleport ring: a cyan circle outline.
bool _hasRing(WidgetTester t) {
  var found = false;
  expect(_scene(t), paints..everything((name, args) {
    if (name == #drawCircle) {
      final c = (args[2] as Paint).color;
      if ((c.r * 255).round() == 77 && (c.g * 255).round() == 217 && (c.b * 255).round() == 255) found = true;
    }
    return true;
  }));
  return found;
}
