import 'dart:math';
import 'dart:ui';

import 'package:core/core.dart';
import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/ui/curve/curve_game.dart';

void main() {
  test('trail is one subpath unless a gap breaks it', () {
    final sim = CurveSim(
      [0],
      config: const CurveConfig(
        countdown: 0,
        gapEveryMin: 1,
        gapEveryMax: 1,
        gapLength: 70, // board px since Task 59
      ),
      random: Random(1),
    );
    sim.place(0, 400, 450, 0);
    final game = CurveGame(sim, const [Color(0xFFFF0000)]);
    for (var i = 0; i < 60 * 2; i++) {
      game.update(1 / 60);
    }
    // ~2 s with one 70 px gap: 2 subpaths, not ~90.
    final n = game.debugSubpathCount(0);
    expect(n, 2);
  });

  // Task 59: a gap is cut square, so nothing of the line pokes into it, at normal and fat width.
  for (final stacks in [1, 4]) {
    test('gap ends are square at x$stacks width', () async {
      const cfg = CurveConfig(countdown: 0);
      final w = cfg.lineWidth * stacks;
      final sim = _FixedSegments([0], [
        TrailSegment(0, 100, 200, 150, 200, w),
        TrailSegment(0, 150, 200, 200, 200, w), // continuous: one subpath
        TrailSegment(0, 300, 200, 400, 200, w), // after a 100-unit gap
      ], config: cfg, random: Random(1));
      sim.place(0, 1000, 800, 0); // head far from the trail
      final game = CurveGame(sim, const [Color(0xFFFF0000)])
        ..onGameResize(Vector2(cfg.arenaW.toDouble(), cfg.arenaH.toDouble())); // scale 1
      game.update(0); // drains the segments without a tick
      final rec = PictureRecorder();
      game.render(Canvas(rec));
      final img = rec.endRecording().toImageSync(cfg.arenaW, cfg.arenaH);
      addTearDown(img.dispose);
      final bytes = (await img.toByteData())!;
      int red(int x, int y) => bytes.getUint8((y * cfg.arenaW + x) * 4);
      expect(red(198, 200), 0xFF, reason: 'trail reaches the gap');
      expect(red(202, 200), 0x14, reason: 'no round cap past the gap start');
      expect(red(298, 200), 0x14, reason: 'no round cap before the gap end');
      expect(red(302, 200), 0xFF, reason: 'trail starts at the gap end');
    });
  }

  // Task 59 review: butt ends of two width buckets meeting off the pixel grid left a darker seam.
  for (final turn in [0.0, 3.0]) {
    test('no seam where a line changes width (turn $turn deg)', () async {
      const cfg = CurveConfig(countdown: 0);
      final a = turn * pi / 180;
      const jx = 400.5, jy = 200.0;
      final ex = jx + 300 * cos(a), ey = jy + 300 * sin(a);
      final sim = _FixedSegments([0], [
        TrailSegment(0, 100.5, jy, jx, jy, cfg.lineWidth * 3),
        TrailSegment(0, jx, jy, ex, ey, cfg.lineWidth * 4), // fat starts: another bucket
      ], config: cfg, random: Random(1));
      sim.place(0, 1000, 800, 0);
      final game = CurveGame(sim, const [Color(0xFFFF0000)])
        ..onGameResize(Vector2(cfg.arenaW.toDouble(), cfg.arenaH.toDouble()));
      game.update(0);
      final rec = PictureRecorder();
      game.render(Canvas(rec));
      final img = rec.endRecording().toImageSync(cfg.arenaW, cfg.arenaH);
      addTearDown(img.dispose);
      final bytes = (await img.toByteData())!;
      for (var x = 396; x <= 404; x++) {
        expect(bytes.getUint8((200 * cfg.arenaW + x) * 4), 0xFF, reason: 'full red at x=$x');
      }
    });
  }

  // Task 59 review: the sim kills a step (and up to a grid cell) before the drawn edge; a dead
  // line's end reaches its death point with a round end of the normal half width.
  for (final (label, deathX, reaches) in [('just past the line end', 200 + 140 / 60, true), ('after a gap', 240.0, false)]) {
    test('a dead line ends at its death point: $label', () async {
      const cfg = CurveConfig(countdown: 0);
      final sim = _FixedSegments([0], [TrailSegment(0, 100, 200, 200, 200, cfg.lineWidth)],
          config: cfg, random: Random(1), fixedHeads: [CurveHead(0, deathX, 200, 0, false, false)]);
      final game = CurveGame(sim, const [Color(0xFFFF0000)])
        ..onGameResize(Vector2(cfg.arenaW.toDouble(), cfg.arenaH.toDouble()));
      game.update(0);
      final rec = PictureRecorder();
      game.render(Canvas(rec));
      final img = rec.endRecording().toImageSync(cfg.arenaW, cfg.arenaH);
      addTearDown(img.dispose);
      final bytes = (await img.toByteData())!;
      int red(int x, int y) => bytes.getUint8((y * cfg.arenaW + x) * 4);
      if (reaches) {
        expect(red(204, 200), 0xFF, reason: 'the deadly step and a round end are drawn');
        expect(red(207, 200), 0x14, reason: 'no more than the normal half width past the death point');
      } else {
        expect(red(203, 200), 0x14, reason: 'a gap end stays square');
        expect(red(240, 200), 0x14, reason: 'nothing drawn across the gap');
      }
    });
  }

  test('a paused game does not tick the sim', () {
    final sim = CurveSim([0, 1], config: const CurveConfig(countdown: 0), random: Random(1));
    var paused = true;
    final game = CurveGame(sim, const [Color(0xFFFF0000), Color(0xFF00FF00)],
        holdWhen: () => paused);
    double x() => sim.heads.first.x;
    final x0 = x();
    for (var i = 0; i < 30; i++) {
      game.update(1 / 60);
    }
    expect(x(), x0);
    paused = false;
    for (var i = 0; i < 30; i++) {
      game.update(1 / 60);
    }
    expect(x(), isNot(x0));
  });

  test('clear signal resets trail paths and ends', () {
    final sim = _ClearOnce(
      [0],
      config: const CurveConfig(countdown: 0),
      random: Random(1),
    );
    sim.place(0, 400, 450, 0);
    final game = CurveGame(sim, const [Color(0xFFFF0000)]);
    for (var i = 0; i < 10; i++) {
      game.update(1 / 60);
    }
    expect(game.debugPathCount, 1);
    sim.clearNext = true;
    game.update(1 / 60); // clear, then this tick's new segment only
    expect(game.debugPathCount, 1);
    expect(game.debugSubpathCount(0), 1);
    // Only one tick of trail remains: the path is a single short segment.
    final m = game.debugTrailLength(0);
    expect(m, lessThan(3));
  });

  test('renders countdown names, power-ups and trails without throwing', () {
    final sim = CurveSim(
      [0, 1],
      names: {0: 'Ana', 1: 'Luka'},
      random: Random(1),
    );
    sim.placePowerUp(PowerUpKind.clear, 800, 450);
    final game = CurveGame(sim, const [Color(0xFFFF0000), Color(0xFF00FF00)])
      ..onGameResize(Vector2(1920, 1080));
    final canvas = Canvas(PictureRecorder());
    game.render(canvas); // countdown
    for (var i = 0; i < 200; i++) {
      game.update(1 / 60);
    }
    game.render(canvas); // running
  });

  test('name sits above the dot, or below when the arrow points up', () {
    expect(CurveGame.nameTop(450, 12, 50, 0, 900), 450 - 12 - 50); // right: above
    expect(CurveGame.nameTop(450, 12, 50, -pi / 2, 900), 450 + 12); // up: below
    expect(CurveGame.nameTop(450, 12, 50, pi / 2, 900), 450 - 12 - 50); // down: above
    expect(CurveGame.nameTop(880, 12, 50, -pi / 2, 900), 850); // clamped in arena
  });

  test('a very wide name does not throw in render', () {
    final sim = CurveSim([0], names: {0: 'W' * 300}, random: Random(1));
    final game = CurveGame(sim, const [Color(0xFFFF0000)])
      ..onGameResize(Vector2(1920, 1080));
    game.render(Canvas(PictureRecorder())); // countdown
  });
}

/// Feeds [segments] once, so a test controls exactly where the trail and its gap are.
class _FixedSegments extends CurveSim {
  _FixedSegments(super.ids, this.segments, {super.config, super.random, this.fixedHeads});
  List<TrailSegment> segments;
  final List<CurveHead>? fixedHeads;
  @override
  Iterable<CurveHead> get heads => fixedHeads ?? super.heads;
  @override
  List<TrailSegment> takeNewSegments() {
    final s = segments;
    segments = const [];
    return s;
  }
}

class _ClearOnce extends CurveSim {
  _ClearOnce(super.ids, {super.config, super.random});
  bool clearNext = false;
  @override
  bool takeCleared() {
    final c = clearNext;
    clearNext = false;
    return c;
  }
}
