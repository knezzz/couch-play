import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

// Task 60: 200 HP, a 5 s move phase every turn, fall damage.

/// Flat ground at [h]; tank i stands at [xs][i]; no wind.
TenkoviRound _flat(
    {List<double> xs = const [400, 1200], double h = 300, int seed = 1, TenkoviMap map = TenkoviMap.earth}) {
  final r = TenkoviRound([for (var i = 0; i < xs.length; i++) i], map, Random(seed));
  r.wind = 0;
  r.ground.fillRange(0, Tenkovi.w, h);
  for (var i = 0; i < xs.length; i++) {
    r.tank(i)
      ..fx = xs[i]
      ..y = h;
  }
  return r;
}

/// [n] ticks; everyone is connected unless [connected] says otherwise.
List<TenkoviEvent> _ticks(TenkoviRound r, int n, [Set<int>? connected]) =>
    [for (var i = 0; i < n; i++) ...r.tick(connected)];

/// The whole move phase from now on, until [TkMoveDone] (at most 20 s).
List<TenkoviEvent> _moveOut(TenkoviRound r) {
  final ev = <TenkoviEvent>[];
  for (var i = 0; i < 20 * 60 && r.moving; i++) {
    ev.addAll(r.tick());
  }
  expect(r.moving, isFalse, reason: 'the move phase must end');
  return ev;
}

/// A cliff: ground [h] left of [x], [h] - [drop] from [x] on.
void _cliff(TenkoviRound r, int x, double h, double drop) {
  r.ground.fillRange(0, x, h);
  r.ground.fillRange(x, Tenkovi.w, h - drop);
}

/// A Zemljana bomba mound on the ground, as the weapon piles it up.
void _mound(TenkoviRound r, double cx, double half, double height) {
  for (var x = (cx - half).floor(); x <= (cx + half).ceil(); x++) {
    final k = (x - cx) / half;
    if (k * k <= 1) r.ground[x] += height * sqrt(1 - k * k);
  }
}

void main() {
  test('a tank has 200 HP', () {
    expect(Tenkovi.maxHp, 200);
    expect(_flat().tanks.every((t) => t.hp == 200), isTrue);
  });

  group('the move phase', () {
    test('lasts 5 s; no aiming while it runs; it ends with TkMoveDone', () {
      final r = _flat()..startMove();
      expect(r.moving, isTrue);
      expect(r.submit(0, const TenkoviAim(45, 50, TenkoviShell.grenade)), isFalse);
      expect(r.shouldFire({0, 1}), isFalse);
      final ev = _ticks(r, 5 * 60);
      expect(ev.whereType<TkMoveDone>().length, 1);
      expect(ev.last, isA<TkMoveDone>());
      expect((ev.last as TkMoveDone).over, isFalse);
      expect(r.moving, isFalse);
      expect(r.submit(0, TenkoviAim(45, 50, r.tank(0).offer.first)), isTrue);
    });

    test('drives at the set speed on flat ground, both ways', () {
      final r = _flat()..startMove();
      r.drive(0, 1);
      r.drive(1, -1);
      _moveOut(r);
      expect(r.tank(0).fx, closeTo(400 + Tenkovi.driveSpeed * 5, 2));
      expect(r.tank(1).fx, closeTo(1200 - Tenkovi.driveSpeed * 5, 2));
      expect(r.tank(0).y, 300);
    });

    test('letting go stops the tank', () {
      final r = _flat()..startMove();
      r.drive(0, 1);
      _ticks(r, 60);
      r.drive(0, 0);
      final x = r.tank(0).fx;
      _moveOut(r);
      expect(r.tank(0).fx, x);
    });

    test('no driving outside the move phase', () {
      final r = _flat();
      r.drive(0, 1);
      r.jump(0);
      r.tick();
      expect(r.tank(0).fx, 400);
      expect(r.tank(0).y, 300);
    });

    test('a disconnected tank does not move', () {
      final r = _flat()..startMove();
      r.drive(0, 1);
      r.drive(1, -1);
      _ticks(r, 60, {0});
      expect(r.tank(0).fx, greaterThan(400));
      expect(r.tank(1).fx, 1200);
    });

    test('a tank that is out does not move', () {
      final r = _flat(xs: [400, 800, 1200])..startMove();
      r.tank(1).hp = 0;
      r.drive(1, 1);
      _ticks(r, 60);
      expect(r.tank(1).fx, 800);
    });

    test('tanks pass through each other', () {
      final r = _flat(xs: [400, 460])..startMove();
      r.drive(0, 1);
      r.drive(1, -1);
      _moveOut(r);
      expect(r.tank(0).fx, greaterThan(600));
      expect(r.tank(1).fx, lessThan(300));
    });

    test('the board edges are walls', () {
      final r = _flat(xs: [100, 1500])..startMove();
      r.drive(0, -1);
      r.drive(1, 1);
      _moveOut(r);
      expect(r.tank(0).fx, Tenkovi.tankR);
      expect(r.tank(1).fx, Tenkovi.w - Tenkovi.tankR);
    });

    test('climbs a gentle slope, following the ground', () {
      final r = _flat()..startMove();
      for (var x = 500; x < Tenkovi.w; x++) {
        r.ground[x] = 300 + 0.6 * (x - 500);
      }
      r.drive(0, 1);
      _moveOut(r);
      final t = r.tank(0);
      expect(t.fx, greaterThan(600));
      expect(t.y, r.ground[t.x]);
      expect(t.hp, 200);
    });

    test('a too steep slope stops it', () {
      final r = _flat()..startMove();
      for (var x = 500; x < Tenkovi.w; x++) {
        r.ground[x] = 300 + 1.5 * (x - 500);
      }
      r.drive(0, 1);
      _moveOut(r);
      expect(r.tank(0).fx, inInclusiveRange(490, 502));
      expect(r.tank(0).y, closeTo(300, 3));
    });

    test('drives down a slope without leaving the ground', () {
      final r = _flat()..startMove();
      for (var x = 500; x < Tenkovi.w; x++) {
        r.ground[x] = 300 - 1.5 * (x - 500);
      }
      r.drive(0, 1);
      for (var i = 0; i < 5 * 60; i++) {
        r.tick();
        expect(r.tank(0).airborne, isFalse);
      }
    });

    test('a jump hops a Zemljana bomba mound that stops driving', () {
      final r = _flat()..startMove();
      _mound(r, 560, 60, 55);
      r.drive(0, 1);
      _ticks(r, 120);
      final t = r.tank(0);
      expect(t.fx, inInclusiveRange(480, 505), reason: 'stopped at the foot of the mound');
      r.jump(0);
      _moveOut(r);
      expect(t.fx, greaterThan(640), reason: 'over the mound and on');
    });

    for (final map in TenkoviMap.values) {
      test('hold right, jump when stuck: climbs a 55 px wall (${map.name})', () {
        final r = _flat(map: map)..startMove();
        r.ground.fillRange(500, 560, 300 + 55);
        r.drive(0, 1);
        _ticks(r, 120);
        final t = r.tank(0);
        expect(t.fx, inInclusiveRange(490, 500), reason: 'stopped at the foot of the wall');
        r.jump(0);
        _moveOut(r);
        expect(t.fx, greaterThan(560), reason: 'up the wall and on, on ${map.name}');
      });
    }

    for (final w in [1, 3, 5]) {
      test('a thin wall ($w px wide, 150 high) stops driving and jumping too', () {
        final r = _flat()..startMove();
        r.ground.fillRange(500, 500 + w, 300 + 150);
        r.drive(0, 1);
        final t = r.tank(0);
        for (var i = 0; i < 5 * 60; i++) {
          if (i == 120 || i == 200) r.jump(0);
          r.tick();
          expect(t.fx, lessThan(500), reason: 'tick $i');
          expect(t.y, lessThan(300 + 100), reason: 'no snap onto the wall, tick $i');
        }
      });
    }

    test('a high wall stops a jump too', () {
      final r = _flat()..startMove();
      r.ground.fillRange(500, 540, 300 + 150);
      r.drive(0, 1);
      _ticks(r, 120);
      r.jump(0);
      _moveOut(r);
      expect(r.tank(0).fx, lessThan(500));
      expect(r.tank(0).hp, 200, reason: 'falling back from a jump costs nothing');
    });

    test('a jump without driving goes the way the tank last drove', () {
      final r = _flat()..startMove();
      r.drive(0, -1);
      r.tick();
      r.drive(0, 0);
      final x = r.tank(0).fx;
      r.jump(0);
      _ticks(r, 120);
      expect(r.tank(0).fx, lessThan(x - 100));
    });

    test('no steering in the air', () {
      final r = _flat()..startMove();
      r.drive(0, 1);
      r.jump(0);
      r.tick();
      expect(r.tank(0).airborne, isTrue);
      r.drive(0, -1);
      var x = r.tank(0).fx;
      while (r.tank(0).airborne) {
        r.tick();
        expect(r.tank(0).fx, greaterThanOrEqualTo(x));
        x = r.tank(0).fx;
      }
    });

    test('a jump that is still in the air when the 5 s end lands before TkMoveDone', () {
      final r = _flat()..startMove();
      _ticks(r, 5 * 60 - 3);
      r.jump(0);
      final ev = _moveOut(r);
      expect(r.tank(0).airborne, isFalse);
      expect(r.tank(0).y, 300);
      expect(ev.whereType<TkMoveDone>().length, 1);
    });

    test('the same seed and the same inputs give the same moves', () {
      List<Object> run() {
        final r = TenkoviRound([0, 1, 2], TenkoviMap.moon, Random(12))..startMove();
        final ev = <TenkoviEvent>[];
        for (var i = 0; i < 5 * 60; i++) {
          if (i == 0) r.drive(0, 1);
          if (i == 10) r.drive(1, -1);
          if (i == 40) r.jump(1);
          if (i == 90) r.drive(2, 1);
          if (i == 100) r.jump(2);
          ev.addAll(r.tick());
        }
        ev.addAll(_moveOut(r));
        return [
          for (final t in r.tanks) ...[t.fx, t.y, t.hp],
          for (final e in ev) e.runtimeType,
        ];
      }

      expect(run(), run());
    });
  });

  group('fall damage', () {
    int fall(double drop) {
      final r = _flat()..startMove();
      _cliff(r, 450, 300 + drop, drop);
      for (final t in r.tanks) {
        t.y = r.ground[t.x];
      }
      r.drive(0, 1);
      _moveOut(r);
      expect(r.tank(0).fx, greaterThan(450));
      return 200 - r.tank(0).hp;
    }

    test('a short drop costs nothing, a high one costs HP, higher costs more', () {
      expect(fall(Tenkovi.safeFall), 0);
      expect(fall(150), greaterThan(0));
      expect(fall(300), greaterThan(fall(150)));
      expect(fall(150), (150 - Tenkovi.safeFall) ~/ 2);
    });

    test('driving off a cliff is your own fall: it hurts only you', () {
      final r = _flat()..startMove();
      _cliff(r, 450, 500, 300);
      r.tank(0).y = 500;
      r.drive(0, 1);
      final ev = _moveOut(r);
      final hurt = ev.whereType<TkHurt>().single;
      expect(hurt.id, 0);
      expect(hurt.by, 0);
    });

    test('ground blown away under a tank: it falls, and the fall is booked to the shooter', () {
      final r = _flat();
      final a = r.tank(0), b = r.tank(1);
      r.projectiles.add(TenkoviShot(a.id, TenkoviShell.nuke, b.fx, b.y + 13, 0, -900));
      final ev = <TenkoviEvent>[];
      var sawAir = false;
      for (var i = 0; i < 20 * 60 && r.flying; i++) {
        ev.addAll(r.tick());
        sawAir |= b.airborne;
      }
      expect(sawAir, isTrue, reason: 'it falls, not snaps down');
      expect(b.y, r.ground[b.x], reason: 'the volley ends after it lands');
      expect(ev.last, isA<TkVolleyDone>());
      final hurts = ev.whereType<TkHurt>().where((e) => e.id == b.id).toList();
      expect(hurts.length, 2, reason: 'the blast, then the fall');
      expect(hurts.every((e) => e.by == a.id), isTrue);
      expect(hurts.last.damage, greaterThan(0));
    });

    test('ground lowered again while the tank falls: the fall is the last shooter\'s', () {
      final r = _flat(xs: [300, 800, 1300]);
      final b = r.tank(1);
      r.projectiles.add(TenkoviShot(0, TenkoviShell.digger, b.fx, b.y + 13, 0, -900));
      final ev = <TenkoviEvent>[];
      while (!b.airborne) {
        ev.addAll(r.tick());
      }
      r.projectiles.add(TenkoviShot(2, TenkoviShell.digger, b.fx, b.y + 13, 0, -900));
      for (var i = 0; i < 20 * 60 && r.flying; i++) {
        ev.addAll(r.tick());
      }
      final fall = ev.whereType<TkHurt>().where((e) => e.id == b.id).last;
      expect(fall.damage, greaterThan(Tenkovi.blast(TenkoviShell.digger).$2), reason: 'a deep fall');
      expect(fall.by, 2);
    });

    test('a tank in its own crater hurts only itself', () {
      final r = _flat();
      final a = r.tank(0);
      r.projectiles.add(TenkoviShot(a.id, TenkoviShell.nuke, a.fx, a.y + 13, 0, -900));
      for (var i = 0; i < 20 * 60 && r.flying; i++) {
        r.tick();
      }
      expect(a.hp, lessThan(200 - Tenkovi.blast(TenkoviShell.nuke).$2), reason: 'blast plus fall');
      expect(r.tank(1).hp, 200);
    });

    test('a Zemljana bomba mound still lifts the tank, without damage', () {
      final r = _flat();
      final b = r.tank(1);
      r.projectiles.add(TenkoviShot(0, TenkoviShell.dirt, b.fx, b.y + 13, 0, -900));
      for (var i = 0; i < 20 * 60 && r.flying; i++) {
        r.tick();
      }
      expect(b.y, greaterThan(340));
      expect(b.y, r.ground[b.x]);
      expect(b.hp, 200);
    });

    test('a deadly fall in the move phase: out after the ones of the volley before', () {
      final r = _flat(xs: [400, 800, 1200]);
      final a = r.tank(0), b = r.tank(1), c = r.tank(2);
      a.hp = 5;
      r.projectiles.add(TenkoviShot(c.id, TenkoviShell.grenade, a.fx, a.y + 13, 0, -900));
      for (var i = 0; i < 600 && r.flying; i++) {
        r.tick();
      }
      expect(a.alive, isFalse);
      _cliff(r, 850, 600, 300);
      b.y = 600;
      c.y = 300;
      b.hp = 5;
      r.startMove();
      r.drive(b.id, 1);
      final ev = _moveOut(r);
      expect(ev.whereType<TkKnockout>().map((e) => e.id), [b.id]);
      expect((ev.last as TkMoveDone).over, isTrue);
      expect(r.points(), {a.id: 0, b.id: 1, c.id: 2});
    });
  });

  group('the pit jump (QA B): out of a hole with straight walls', () {
    /// Real terrain on [map]; [shots] fired straight down at x 800 with the
    /// tank parked away, then the tank put on the lowest column of the hole.
    (TenkoviRound, List<double>) hole(TenkoviMap map, int seed, List<TenkoviShell> shots) {
      final r = TenkoviRound([0, 1], map, Random(seed));
      r.wind = 0;
      r.tank(0).fx = 100;
      r.tank(1).fx = 50;
      for (final t in r.tanks) {
        t.y = r.ground[t.x];
      }
      final before = List<double>.of(r.ground);
      for (final s in shots) {
        r.fire({});
        r.projectiles.add(TenkoviShot(1, s, 800, r.ground[800] + 40, 0, -400));
        for (var i = 0; i < 1200 && r.flying; i++) {
          r.tick();
        }
        r.wind = 0;
      }
      var lo = 650;
      for (var x = 650; x <= 950; x++) {
        if (r.ground[x] < r.ground[lo]) lo = x;
      }
      r.tank(0)
        ..fx = lo.toDouble()
        ..y = r.ground[lo];
      return (r, before);
    }

    /// One move phase of "drive [d], jump when stuck": the tick it got out
    /// (standing outside every lowered column), or null.
    int? escape(TenkoviRound r, List<double> before, int d) {
      final t = r.tank(0);
      final cols = [for (var x = 0; x < Tenkovi.w; x++) if (r.ground[x] < before[x] - 1) x];
      r.startMove();
      var still = 0, last = t.fx;
      for (var i = 0; r.moving; i++) {
        r.drive(0, d);
        if (!t.airborne && (t.fx - last).abs() < 0.01) {
          if (++still >= 3) {
            r.jump(0);
            still = 0;
          }
        } else {
          still = 0;
        }
        last = t.fx;
        r.tick();
        if (!t.airborne && (t.x < cols.first - 2 || t.x > cols.last + 2)) return i + 1;
      }
      return null;
    }

    const stuck = {
      'Rovokopač + Bušilica into it': [TenkoviShell.digger, TenkoviShell.drill],
      '2 Bušilice on the same spot': [TenkoviShell.drill, TenkoviShell.drill],
      'Rovokopač + Bušilica + Rovokopač': [TenkoviShell.digger, TenkoviShell.drill, TenkoviShell.digger],
    };
    for (final map in TenkoviMap.values) {
      for (final e in stuck.entries) {
        test('${map.name}: ${e.key}: out within one move phase, either way', () {
          for (final seed in [1, 2, 3]) {
            for (final d in [-1, 1]) {
              final (r, before) = hole(map, seed, e.value);
              expect(before[800] - r.ground[800], greaterThan(180), reason: 'a deep hole');
              expect(escape(r, before, d), isNotNull, reason: 'seed $seed, driving $d');
            }
          }
        });
      }
    }

    /// The peak of one jump facing [d] from x 800, above where it started.
    double peak(TenkoviRound r, int d) {
      final t = r.tank(0)
        ..fx = 800
        ..facing = d;
      t.y = r.ground[t.x];
      final y0 = t.y;
      r
        ..startMove()
        ..jump(0);
      var top = y0;
      for (var i = 0; i < 300 && r.moving; i++) {
        r.tick();
        top = max(top, t.y);
      }
      return top - y0;
    }

    test('a normal jump is unchanged: about 80 px (77.4 in 60 Hz steps), the same on a hill', () {
      for (final map in TenkoviMap.values) {
        final flat = peak(_flat(xs: [300, 1300], map: map), 1);
        expect(flat, closeTo(Tenkovi.jumpHeight, 3), reason: '$map flat');
        final hill = _flat(xs: [300, 1300], map: map);
        _mound(hill, 800, 200, 120);
        expect(peak(hill, 1), flat, reason: '$map hill');
      }
    });

    group('a pit jump lands without fall damage (review guard a)', () {
      /// Floor 100 at x 770-830; a 300 px wall on the left; on the right a
      /// 40 px wide wall 200 px up, then [beyond] (ground heights from x 870).
      TenkoviRound pit(void Function(TenkoviRound r) beyond) {
        final r = _flat(xs: [800, 100], h: 0);
        r.ground.fillRange(0, 770, 400);
        r.ground.fillRange(770, 830, 100);
        r.ground.fillRange(830, 870, 300);
        beyond(r);
        r.tank(0)
          ..y = 100
          ..facing = 1;
        r.tank(1).y = r.ground[100];
        return r;
      }

      test('over the rim into a deep hole beyond: 0 damage (it cost ~105)', () {
        final r = pit((r) => r.ground.fillRange(870, Tenkovi.w, 0));
        r
          ..startMove()
          ..jump(0);
        final ev = _moveOut(r);
        expect(r.tank(0).x, greaterThan(870), reason: 'over the wall, down the other side');
        expect(r.tank(0).y, 0);
        expect(ev.whereType<TkHurt>(), isEmpty);
        expect(r.tank(0).hp, Tenkovi.maxHp);
      });

      test('after it lands, a later fall in the same move phase still hurts', () {
        final r = pit((r) {
          r.ground.fillRange(870, 1150, 150);
          r.ground.fillRange(1150, Tenkovi.w, 0);
        });
        r
          ..startMove()
          ..jump(0);
        r.tick(); // the jump starts
        while (r.tank(0).airborne) {
          r.tick();
        }
        expect(r.tank(0).y, 150, reason: 'on the platform beyond the wall');
        expect(r.tank(0).hp, Tenkovi.maxHp, reason: 'the pit jump cost nothing');
        r.drive(0, 1);
        _moveOut(r);
        expect(r.tank(0).y, 0, reason: 'drove off the 150 px drop');
        expect(r.tank(0).hp, Tenkovi.maxHp - Tenkovi.fallDamage(150));
      });

      test('a normal jump off a ledge still takes fall damage', () {
        final r = _flat(xs: [790, 100], h: 400);
        r.ground.fillRange(810, Tenkovi.w, 100);
        r.tank(0).facing = 1;
        r
          ..startMove()
          ..jump(0);
        _moveOut(r);
        expect(r.tank(0).y, 100);
        expect(r.tank(0).hp, lessThan(Tenkovi.maxHp - Tenkovi.fallDamage(300) + 1));
        expect(r.tank(0).hp, greaterThan(Tenkovi.maxHp - Tenkovi.fallDamage(400)));
      });
    });

    test('a hole with one low side (50 px) keeps the normal jump, either way', () {
      for (final d in [-1, 1]) {
        final r = _flat(xs: [300, 1300]);
        r.ground.fillRange(650, 750, 350); // the low side: 50 px up
        r.ground.fillRange(750, 850, 300); // the floor
        r.ground.fillRange(850, 950, 500); // the high side: 200 px up
        expect(peak(r, d), peak(_flat(xs: [300, 1300]), d), reason: 'facing $d');
      }
    });
  });
}
