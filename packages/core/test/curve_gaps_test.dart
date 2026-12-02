import 'dart:math';

import 'package:core/src/curve_sim.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every gap is this long on the board (px), at any speed and width.
const _gap = 35.0;

CurveHead _head(CurveSim s, int id) => s.heads.firstWhere((h) => h.id == id);

/// Gaps every 0.5 s (30 ticks) for everyone, power-ups only where a test puts them.
CurveSim _sim({double gapEvery = 0.5}) => CurveSim([0, 1, 2],
    config: CurveConfig(
        countdown: 0, gapEveryMin: gapEvery, gapEveryMax: gapEvery, powerUps: false, effectSeconds: 10),
    random: Random(1));

/// [picker] takes [kind] on the next tick.
void _give(CurveSim s, int picker, PowerUpKind kind) {
  final h = _head(s, picker);
  s.placePowerUp(kind, h.x, h.y);
  s.tick();
}

/// Runs [n] ticks and returns head [id]'s trail segments, in order.
List<TrailSegment> _trail(CurveSim s, int id, int n) {
  s.takeNewSegments();
  final out = <TrailSegment>[];
  for (var i = 0; i < n; i++) {
    s.tick();
    out.addAll(s.takeNewSegments().where((t) => t.id == id));
  }
  return out;
}

/// The first visible gap in a straight trail: (end of the line before it, start of the line after it).
(TrailSegment, TrailSegment) _firstGap(List<TrailSegment> t) {
  for (var i = 1; i < t.length; i++) {
    if ((t[i].x1 - t[i - 1].x2).abs() > 1e-6 || (t[i].y1 - t[i - 1].y2).abs() > 1e-6) return (t[i - 1], t[i]);
  }
  throw StateError('no gap in ${t.length} segments');
}

double _gapLength(List<TrailSegment> t) {
  final (a, b) = _firstGap(t);
  return sqrt(pow(b.x1 - a.x2, 2) + pow(b.y1 - a.y2, 2));
}

void main() {
  group('a gap is the same length on the board', () {
    CurveSim straight() => _sim()
      ..place(0, 200, 450, 0)
      ..place(1, 200, 100, 0)
      ..place(2, 200, 800, 0);

    // Half a tick's travel either way: a gap is whole ticks long.
    test('at normal speed', () {
      expect(_gapLength(_trail(straight(), 0, 60)), closeTo(_gap, 140 / 60 / 2));
    });

    test('sped up', () {
      final s = straight();
      _give(s, 0, PowerUpKind.speed);
      expect(_gapLength(_trail(s, 0, 60)), closeTo(_gap, 1.6 * 140 / 60 / 2));
    });

    test('slowed down', () {
      final s = straight();
      _give(s, 0, PowerUpKind.slow);
      expect(_gapLength(_trail(s, 0, 60)), closeTo(_gap, 0.6 * 140 / 60 / 2));
    });

    test('fat (3 stacks)', () {
      final s = straight();
      for (var i = 0; i < 3; i++) {
        _give(s, 1, PowerUpKind.fatOthers);
      }
      final t = _trail(s, 0, 60);
      expect(t.last.width, 24);
      expect(_gapLength(t), closeTo(_gap, 140 / 60 / 2));
    });
  });

  group('a head in a gap passes over trails, like a ghost', () {
    // Head 1 paints x=500 downwards from y=250; head 0 runs along y=350 and its
    // first gap (ticks 60-74, gaps every 1 s) is centred on x=500.
    CurveSim crossing(double x0) {
      final s = _sim(gapEvery: 1)
        ..place(0, x0, 350, 0)
        ..place(1, 500, 250, pi / 2)
        ..place(2, 100, 800, 0);
      return s;
    }

    test('crossing another trail inside a gap lives', () {
      final s = crossing(343);
      for (var i = 0; i < 90; i++) {
        s.tick();
      }
      expect(_head(s, 0).x, greaterThan(520));
      expect(_head(s, 0).alive, isTrue);
    });

    // Slide head 0's start 1 px at a time across the crossing (the reviewer's
    // measure). 35 px gap - 6 px trail = 29 places where a normal head lives;
    // a fat one must not lose them to its width.
    for (final stacks in [0, 1, 3]) {
      test('${stacks == 0 ? 'a normal' : 'a fat x$stacks'} head lives across most of its gap', () {
        final lived = <int>[];
        for (var x0 = 320; x0 <= 370; x0++) {
          final s = crossing(x0.toDouble());
          for (var i = 0; i < stacks; i++) {
            _give(s, 1, PowerUpKind.fatOthers); // head 0 fat, head 1's trail normal
          }
          for (var i = stacks; i < 90; i++) {
            s.tick();
          }
          if (_head(s, 0).alive) lived.add(x0);
        }
        expect(lived.length, greaterThanOrEqualTo(27), reason: 'lived at $lived');
      });
    }

    test('the wall still kills in a gap', () {
      final s = crossing(1600 - 157);
      var sawGap = false;
      for (var i = 0; i < 70 && _head(s, 0).alive; i++) {
        s.tick();
        sawGap |= _head(s, 0).inGap;
      }
      expect(sawGap, isTrue);
      expect(_head(s, 0).alive, isFalse);
    });
  });

  group('a line crossing the middle of a visible gap lives (square gap ends)', () {
    /// Head 0 draws along y=450 with a gap; head 1 then comes down through the
    /// middle of that gap while it is painting itself (not in a gap of its own).
    void crossesGap({required int fatPicker}) {
      final s = _sim()
        ..place(0, 400, 450, 0)
        ..place(1, 100, 100, 0)
        ..place(2, 100, 800, 0);
      if (fatPicker >= 0) {
        for (var i = 0; i < 3; i++) {
          _give(s, fatPicker, PowerUpKind.fatOthers);
        }
      }
      final (a, b) = _firstGap(_trail(s, 0, 57));
      final mid = (a.x2 + b.x1) / 2;
      s.place(1, mid, 450 - 140 / 60 * 45, pi / 2); // reaches y=450 in 45 ticks
      for (var i = 0; i < 65; i++) {
        s.tick();
        final h = _head(s, 1);
        if ((h.y - 450).abs() < 20) expect(h.inGap, isFalse, reason: 'head 1 must be painting here');
      }
      expect(_head(s, 1).y, greaterThan(480));
      expect(_head(s, 1).alive, isTrue);
    }

    test('normal line, normal crosser', () => crossesGap(fatPicker: -1));
    test('fat line, normal crosser', () => crossesGap(fatPicker: 1));
    test('normal line, fat crosser', () => crossesGap(fatPicker: 0));
    test('fat line, fat crosser', () => crossesGap(fatPicker: 2));
  });
}
