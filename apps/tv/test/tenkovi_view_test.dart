import 'dart:math';
import 'dart:ui' as ui;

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

Future<void> _show(WidgetTester t, TenkoviTvMatch m, int n, {String? join}) async {
  t.view.physicalSize = const Size(1920, 1080);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: tvTheme(), home: ValueListenableBuilder<int>(
    valueListenable: _changes,
    builder: (_, _, _) => TenkoviView(match: m, players: _players(n), joinAddress: join),
  )));
}

void main() {
  testWidgets('the join address sits in the top bar, clear of the wind pill and the ready count', (t) async {
    final m = _match(8);
    await _show(t, m, 8, join: '192.168.100.100:8080');
    final a = t.getRect(find.byKey(const ValueKey('tenkovi-join')));
    expect(find.text('Pridruži se: 192.168.100.100:8080'), findsOneWidget);
    expect(a.bottom, lessThan(100), reason: 'in the top bar, not over the field');
    // The slot between the wind pill (ends near 1110 with the real font) and the ready count (starts near 1560).
    // The test font is wider than the real one, so the pill and the count cannot be measured here.
    expect(a.left, greaterThanOrEqualTo(1180));
    expect(a.right, lessThanOrEqualTo(1540));
    expect(a.overlaps(t.getRect(find.byKey(const ValueKey('tenkovi-header')))), isFalse);
    await _show(t, m, 8);
    expect(find.byKey(const ValueKey('tenkovi-join')), findsNothing, reason: 'without a URL there is no line');
    m.dispose();
  });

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

  testWidgets('a tank on a steep wall is drawn tilted at most 30°', (t) async {
    final m = _match(3, map: TenkoviMapPick.moon, drive: false);
    final tank = m.round.tank(1)..fx = 800;
    for (var x = 760; x <= 840; x++) {
      m.round.ground[x] = 300 + (x - 760) * 6; // a 80° slope
    }
    tank.y = m.round.ground[800].toDouble();
    await _show(t, m, 3);
    await _frame(t);
    final angles = <double>[];
    expect(_scene(t), paints..everything((name, args) {
      if (name == #rotate) angles.add(args[0] as double);
      return true;
    }));
    expect(angles, isNotEmpty);
    expect(angles.map((a) => a.abs()).reduce(max), closeTo(pi / 6, 1e-9), reason: 'capped, not the 80° slope');
    m.dispose();
  });

  testWidgets('a tank at a side wall keeps its name, HP bar and ready tick on the screen', (t) async {
    final m = _match(3, map: TenkoviMapPick.moon);
    m.round.tank(1).fx = Tenkovi.tankR;
    m.round.tank(2).fx = Tenkovi.w - Tenkovi.tankR;
    for (final id in [1, 2]) {
      final tk = m.round.tank(id);
      tk.y = m.round.ground[tk.x].toDouble();
      m.onFire(id, TenkoviFire(90, 5, tk.offer.first));
    }
    expect(m.stage, TenkoviStageTv.aim, reason: 'tank 3 still aims, so 1 and 2 show the ready tick');
    await _show(t, m, 3);
    await _frame(t);
    var bars = 0, names = 0, ticks = 0;
    var lastX = 0.0;
    expect(_scene(t), paints..everything((name, args) {
      if (name == #drawRRect && (args[0] as RRect).height == 17) {
        bars++;
        final r = args[0] as RRect;
        expect(r.left, greaterThanOrEqualTo(0));
        expect(r.right, lessThanOrEqualTo(Tenkovi.w));
      }
      if (name == #drawImageRect && (args[2] as Rect).width < Tenkovi.w) {
        names++; // the picture has a margin for the shadow; the letters are inside it
        final to = args[2] as Rect;
        expect(to.left, greaterThanOrEqualTo(-16));
        expect(to.right, lessThanOrEqualTo(Tenkovi.w + 17));
      }
      if (name == #translate) lastX = args[0] as double;
      if (name == #drawCircle && args[1] == 20) {
        ticks++; // drawn at the origin after a translate to its place
        expect(lastX - 20, greaterThanOrEqualTo(0));
        expect(lastX + 20, lessThanOrEqualTo(Tenkovi.w));
      }
      return true;
    }));
    expect(bars, greaterThanOrEqualTo(6), reason: '3 bars, each drawn as back and outline');
    expect(names, 3);
    expect(ticks, greaterThanOrEqualTo(2));
    m.dispose();
  });

  // Task 63: with 16 tanks, blurred name shadows and the ground's paths made each frame too slow.
  testWidgets('a frame stamps the ground, names and damage numbers: no text, layer or ground path redrawn', (t) async {
    for (final dpr in [1.0, 2.0]) {
      final m = _match(8, map: TenkoviMapPick.earth); // wind keeps frames coming, so the hit is picked up
      expect(m.round.wind, isNot(0));
      await _show(t, m, 8);
      t.view
        ..devicePixelRatio = dpr
        ..physicalSize = Size(1920 * dpr, 1080 * dpr);
      await t.pump();
      m.events.add(TkHurt(1, 20, 2));
      _changes.value++;
      await _frame(t);
      await _frame(t);
      final first = _stamps(t);
      await _frame(t);
      expect(_stamps(t), first, reason: 'nothing is made anew on the next frame');
      var paragraphs = 0, layers = 0, paths = 0, stamps = 0;
      expect(_scene(t), paints..everything((name, args) {
        if (name == #drawParagraph) paragraphs++;
        if (name == #saveLayer) layers++;
        if (name == #drawPath) paths++;
        if (name == #drawImageRect) {
          stamps++;
          final from = args[1] as Rect, to = args[2] as Rect;
          expect(from.width / to.width, closeTo(1.2 * dpr, 0.02), reason: 'one picture pixel per screen pixel (1600 units on 1920)');
        }
        return true;
      }));
      expect(paragraphs, 0);
      expect(layers, 0);
      expect(paths, 0);
      expect(stamps, 1 + 8 + 1, reason: 'ground, a name each, the damage number');
      m.dispose();
      await t.pumpWidget(const SizedBox());
    }
  });

  // Review of fdc27fc: a stamp between pixels is resampled and the letters go soft.
  testWidgets('a stamp lands on whole screen pixels: it looks like text painted there directly', (t) async {
    final tp = TextPainter(
      text: const TextSpan(text: 'Maksimilijan −53', style: TextStyle(fontSize: 33, color: Color(0xFFFFB020), shadows: [Shadow(offset: Offset(0, 2), blurRadius: 6)])),
      textDirection: TextDirection.ltr,
    )..layout();
    const size = Size(500, 120);
    await t.runAsync(() async {
      for (final scale in [1.2, 1.5, 2.4]) {
        const at = Offset(20.5, 10.5);
        const margin = Offset(16, 16); // room for the shadow, as the view leaves
        final snapped = Offset((at.dx * scale).roundToDouble() / scale, (at.dy * scale).roundToDouble() / scale);
        final baked = tenkoviBake(Size(tp.width + 32, tp.height + 32), scale, (c) => tp.paint(c, margin));
        Future<List<int>> pixels(void Function(Canvas) draw) async =>
            (await tenkoviBake(size, scale, draw).toByteData())!.buffer.asUint8List();
        final stamped = await pixels((c) => tenkoviStamp(c, baked, at, scale, Paint()));
        final direct = await pixels((c) => tp.paint(c, snapped + margin));
        var worst = 0;
        for (var i = 0; i < direct.length; i++) {
          worst = max(worst, (direct[i] - stamped[i]).abs());
        }
        expect(worst, lessThanOrEqualTo(4), reason: 'scale $scale');
      }
    });
  });

  test('a float hair over a whole size does not add a row and a column of pixels', () {
    final ground = tenkoviBake(const Size(1600, 900), 1.2000000000000002, (_) {});
    expect((ground.width, ground.height), (1920, 1080));
  });

  testWidgets('a crater mid-volley is on the drawn ground on the next frame, made once', (t) async {
    final m = _match(3, map: TenkoviMapPick.moon);
    await _show(t, m, 3);
    await t.pump();
    final before = _stamps(t).first;
    m.onFire(1, const TenkoviFire(85, 20, TenkoviShell.heavy)); // down again at once
    m.onFire(2, const TenkoviFire(80, 80, TenkoviShell.heavy)); // still in the air then
    m.onFire(3, const TenkoviFire(80, 80, TenkoviShell.heavy));
    await t.pump();
    final version = m.round.terrainVersion;
    for (var i = 0; i < 600 && m.round.terrainVersion == version; i++) {
      await _frame(t);
    }
    expect(m.stage, TenkoviStageTv.fly, reason: 'a crater while shells still fly');
    expect(m.round.terrainVersion, isNot(version));
    await _frame(t);
    final after = _stamps(t).first;
    expect(after, isNot(same(before)));
    final now = m.round.terrainVersion;
    expect(_stamps(t).first, same(after), reason: 'not again until the next crater (version $now)');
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

/// The pictures a frame stamps, the ground first.
List<ui.Image> _stamps(WidgetTester t) {
  final images = <ui.Image>[];
  expect(_scene(t), paints..everything((name, args) {
    if (name == #drawImageRect) images.add(args[0] as ui.Image);
    return true;
  }));
  return images;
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
