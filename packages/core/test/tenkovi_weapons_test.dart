import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

// Task 58: eight new projectiles and weapons earned by damage.

TenkoviRound _round({int n = 2, TenkoviMap map = TenkoviMap.earth, int seed = 1}) {
  final r = TenkoviRound([for (var i = 0; i < n; i++) i], map, Random(seed));
  r.wind = 0;
  return r;
}

/// Flat ground at [h] and tanks standing on it.
TenkoviRound _flat({int n = 2, double h = 300, int seed = 1}) {
  final r = _round(n: n, seed: seed);
  r.ground.fillRange(0, Tenkovi.w, h);
  for (final t in r.tanks) {
    t.y = h;
  }
  return r;
}

/// Ticks until the volley is over (at most 30 s); returns every event.
List<TenkoviEvent> _run(TenkoviRound r) {
  final ev = <TenkoviEvent>[];
  for (var i = 0; i < 30 * 60 && r.flying; i++) {
    ev.addAll(r.tick());
  }
  expect(r.flying, isFalse, reason: 'the volley must end');
  return ev;
}

/// A shot of [shell] released at [x], [y] with a velocity, then run to the end.
List<TenkoviEvent> _drop(
  TenkoviRound r,
  TenkoviShell shell,
  double x,
  double y, {
  int owner = 0,
  double vx = 0,
  double vy = -900,
}) {
  r.projectiles.add(TenkoviShot(owner, shell, x, y, vx, vy));
  return _run(r);
}

List<TenkoviEvent> _fireVolley(TenkoviRound r, Map<int, TenkoviAim> aims) {
  for (final e in aims.entries) {
    expect(r.submit(e.key, e.value), isTrue);
  }
  final ev = <TenkoviEvent>[...r.fire({for (final t in r.tanks) t.id})];
  return ev..addAll(_run(r));
}

int _specials(TenkoviTank t) => [
      for (final e in t.stock.entries)
        if (e.key != TenkoviShell.grenade && e.key != TenkoviShell.heavy && e.key != TenkoviShell.cluster) e.value,
    ].fold<int>(0, (a, b) => a + b);

void main() {
  group('stock', () {
    test('a round starts with Granata, 1 Teška bomba and 1 Kasetna and nothing else', () {
      final t = _round().tank(0);
      expect(t.has(TenkoviShell.grenade), isTrue);
      expect(t.has(TenkoviShell.heavy), isTrue);
      expect(t.has(TenkoviShell.cluster), isTrue);
      expect(_specials(t), 0);
    });

    test('a weapon you do not have is refused; one you have is used up', () {
      final r = _flat();
      const aim = TenkoviAim(90, 0, TenkoviShell.napalm);
      expect(r.submit(0, aim), isFalse);
      r.tank(0).give(TenkoviShell.napalm);
      expect(r.submit(0, aim), isTrue);
      r.fire({0});
      expect(r.tank(0).has(TenkoviShell.napalm), isFalse);
    });

    test('two of a weapon can be used in two turns', () {
      final r = _flat();
      r.tank(0).give(TenkoviShell.dirt);
      r.tank(0).give(TenkoviShell.dirt);
      expect(r.tank(0).stock[TenkoviShell.dirt], 2);
      r.submit(0, const TenkoviAim(90, 0, TenkoviShell.dirt));
      r.fire({0});
      _run(r);
      expect(r.tank(0).stock[TenkoviShell.dirt], 1);
    });

    test('bomblets and sparks cannot be chosen', () {
      final r = _flat();
      expect(r.submit(0, const TenkoviAim(90, 0, TenkoviShell.bomblet)), isFalse);
      expect(r.submit(0, const TenkoviAim(90, 0, TenkoviShell.spark)), isFalse);
    });

    test('the weapon indexes of the first four are unchanged (the phone sends the index)', () {
      expect(TenkoviShell.values.take(4), [
        TenkoviShell.grenade,
        TenkoviShell.heavy,
        TenkoviShell.cluster,
        TenkoviShell.bomblet,
      ]);
    });
  });

  group('Rovokopač', () {
    test('digs a deep tunnel and does little damage', () {
      final r = _flat(h: 300);
      final b = r.tank(1);
      _drop(r, TenkoviShell.digger, b.x + 0.0, b.y + 13);
      expect(r.ground[b.x], lessThanOrEqualTo(300 - 80));
      expect(b.y, r.ground[b.x], reason: 'the tank drops into it');
      // The blast is small; most of the rest is the fall into the tunnel.
      expect(Tenkovi.maxHp - b.hp, inInclusiveRange(1, 15 + Tenkovi.fallDamage(110)));
    });
  });

  group('Zemljana bomba', () {
    test('piles up a mound and does no damage', () {
      final r = _flat(h: 300);
      _drop(r, TenkoviShell.dirt, 800, 305);
      expect(r.ground[800], greaterThanOrEqualTo(300 + 40));
      expect(r.ground[800 + 90], 300, reason: 'only a mound, not a plain');
      expect(r.tanks.every((t) => t.hp == Tenkovi.maxHp), isTrue);
    });

    test('buries a tank without hurting it; it still fires', () {
      final r = _flat(h: 300);
      final b = r.tank(1);
      _drop(r, TenkoviShell.dirt, b.x + 0.0, b.y + 13);
      expect(b.hp, Tenkovi.maxHp);
      expect(b.y, greaterThan(300 + 40), reason: 'lifted with the earth');
      expect(r.submit(b.id, const TenkoviAim(45, 50, TenkoviShell.grenade)), isTrue);
    });

    test('a mound stops a shell like a wall', () {
      final r = _flat(h: 300);
      _drop(r, TenkoviShell.dirt, 800, 305);
      // Without the mound this falls to the ground near x=858.
      final blast = _drop(r, TenkoviShell.grenade, 700, 330, vx: 500, vy: 0).whereType<TkBlast>().single;
      expect(blast.x, lessThan(800));
      expect(blast.y, greaterThan(310), reason: 'it hit the side of the mound');
    });

    test('a mound never grows past the top of the screen', () {
      final r = _flat(h: Tenkovi.h - 20.0);
      _drop(r, TenkoviShell.dirt, 800, Tenkovi.h - 15.0);
      expect(r.ground.every((g) => g <= Tenkovi.h), isTrue);
    });
  });

  group('Odskočna', () {
    test('bounces twice off the ground, then explodes further on', () {
      final r = _flat(h: 300);
      final ev = _drop(r, TenkoviShell.bouncer, 100, 500, vx: 300, vy: -100);
      final bounces = ev.whereType<TkBounce>().toList();
      final blast = ev.whereType<TkBlast>().single;
      expect(bounces.length, 2);
      expect(bounces.first.x, lessThan(bounces.last.x));
      expect(blast.x, greaterThan(bounces.last.x));
      expect(ev.indexOf(blast), greaterThan(ev.indexOf(bounces.last)));
    });

    // The shell reaches the hill at x=900 going right and down; the tanks
    // stand at 400 and 1200, out of its way.
    for (final s in [0.5, 1.0, 1.2]) {
      test('bounces twice on a slope of $s too, both bounces in the air for a while', () {
        final r = _round();
        for (var x = 0; x < Tenkovi.w; x++) {
          r.ground[x] = x < 900 ? 300 : 300 + s * (x - 900);
        }
        r.projectiles.add(TenkoviShot(0, TenkoviShell.bouncer, 850, 340, 600, -200));
        final at = <Type, List<int>>{};
        for (var i = 0; i < 30 * 60 && r.flying; i++) {
          for (final e in r.tick()) {
            (at[e.runtimeType] ??= []).add(i);
          }
        }
        final bounces = at[TkBounce]!, blast = at[TkBlast]!.single;
        expect(bounces.length, 2, reason: 'ticks $at');
        expect(bounces[1] - bounces[0], greaterThanOrEqualTo(10), reason: 'ticks $at');
        expect(blast - bounces[1], greaterThanOrEqualTo(10), reason: 'ticks $at');
      });
    }

    test('explodes at once on a tank', () {
      final r = _flat(h: 300);
      final b = r.tank(1);
      final ev = _drop(r, TenkoviShell.bouncer, b.x + 0.0, b.y + 80);
      expect(ev.whereType<TkBounce>(), isEmpty);
      expect(r.tank(1).hp, lessThan(Tenkovi.maxHp));
    });
  });

  group('Kotrljajuća', () {
    // A steady slope down to the right.
    TenkoviRound slope() {
      final r = _round();
      for (var x = 0; x < Tenkovi.w; x++) {
        r.ground[x] = 700 - 0.25 * x;
      }
      for (final t in r.tanks) {
        t.y = r.ground[t.x];
      }
      return r;
    }

    test('rolls downhill after landing and explodes where it stops', () {
      final r = slope();
      final ev = _drop(r, TenkoviShell.roller, 620, r.ground[620].toDouble() + 60);
      final blast = ev.whereType<TkBlast>().single;
      expect(blast.x, greaterThan(640), reason: 'it rolled to the right, downhill');
    });

    test('rolls the other way on the other slope', () {
      final r = _round();
      for (var x = 0; x < Tenkovi.w; x++) {
        r.ground[x] = 100 + 0.25 * x;
      }
      for (final t in r.tanks) {
        t.y = r.ground[t.x];
      }
      final ev = _drop(r, TenkoviShell.roller, 900, r.ground[900].toDouble() + 60);
      expect(ev.whereType<TkBlast>().single.x, lessThan(880));
    });

    test('on flat ground it stops quickly and explodes (never rolls forever)', () {
      final r = _flat(h: 300);
      final ev = _drop(r, TenkoviShell.roller, 800, 400);
      expect(ev.whereType<TkBlast>().length, 1);
      expect((ev.whereType<TkBlast>().single.x - 800).abs(), lessThan(120));
    });

    test('explodes when it touches a tank on the way', () {
      final r = slope();
      final b = r.tanks[1]; // x = 1200, further down the slope
      final ev = _drop(r, TenkoviShell.roller, 900, r.ground[900].toDouble() + 60);
      final blast = ev.whereType<TkBlast>().single;
      expect(blast.x, lessThan(b.x + 1.0));
      expect(blast.x, greaterThan(b.x - 60));
      expect(b.hp, lessThan(Tenkovi.maxHp));
    });
  });

  group('Napalm', () {
    test('burns tanks in it now and once more at the next volley, then goes out', () {
      final r = _flat(h: 300);
      final a = r.tank(0), b = r.tank(1);
      final ev = _drop(r, TenkoviShell.napalm, b.x + 30.0, 305);
      expect(ev.whereType<TkFlame>(), isNotEmpty);
      final first = Tenkovi.maxHp - b.hp;
      expect(first, greaterThan(0));
      expect(a.hp, Tenkovi.maxHp, reason: 'far away');
      expect(r.fires, isNotEmpty);

      // The next volley: a shoots straight up with no power, away from the fire.
      _fireVolley(r, {a.id: const TenkoviAim(90, 0, TenkoviShell.grenade)});
      final second = Tenkovi.maxHp - b.hp;
      expect(second, first * 2);
      expect(r.fires, isEmpty);

      // And no more after that.
      _fireVolley(r, {a.id: const TenkoviAim(90, 0, TenkoviShell.grenade)});
      expect(Tenkovi.maxHp - b.hp, second);
    });

    test('a tank outside the fire is not burned', () {
      final r = _flat(h: 300);
      final b = r.tank(1);
      _drop(r, TenkoviShell.napalm, b.x + 300.0, 305);
      expect(b.hp, Tenkovi.maxHp);
    });

    test('a tank that is already out is not burned again', () {
      final r = _flat(h: 300);
      final b = r.tank(1)..hp = 0;
      final ev = _drop(r, TenkoviShell.napalm, b.x + 0.0, 305);
      expect(ev.whereType<TkHurt>().where((e) => e.id == b.id), isEmpty);
    });

    test('a tank on a ledge high above the fire is not burned', () {
      final r = _flat(h: 300);
      final b = r.tank(1);
      for (var x = b.x - 20; x <= b.x + 20; x++) {
        r.ground[x] = 500;
      }
      b.y = 500;
      _drop(r, TenkoviShell.napalm, b.x + 40.0, 305);
      expect(r.fires, isNotEmpty);
      expect(b.hp, Tenkovi.maxHp);
    });

    test('the burn is the shooter\'s damage (it earns weapons)', () {
      final r = _flat(h: 300);
      final b = r.tank(1);
      _drop(r, TenkoviShell.napalm, b.x + 0.0, 305);
      expect(r.tank(0).dealt, Tenkovi.maxHp - b.hp);
    });
  });

  group('Atomska', () {
    test('one huge blast: far bigger and stronger than a Teška bomba', () {
      expect(Tenkovi.blast(TenkoviShell.nuke).$1, greaterThanOrEqualTo(2 * Tenkovi.blast(TenkoviShell.heavy).$1));
      final r = _flat(h: 300);
      final b = r.tank(1);
      _drop(r, TenkoviShell.nuke, b.x + 0.0, b.y + 13);
      expect(b.hp, lessThan(Tenkovi.maxHp ~/ 2), reason: 'the blast and the fall into its crater');
      expect(r.ground[b.x + 130], lessThan(300), reason: 'a wide crater');
    });

    test('hurts a tank 100 px away more than a Teška bomba does', () {
      int lost(TenkoviShell s) {
        final r = _flat(h: 300);
        final b = r.tank(1);
        _drop(r, s, b.x + 100.0, 305);
        return Tenkovi.maxHp - b.hp;
      }

      expect(lost(TenkoviShell.nuke), greaterThan(lost(TenkoviShell.heavy)));
    });
  });

  group('Navođena', () {
    test('is weaker than a Granata', () {
      expect(Tenkovi.blast(TenkoviShell.homing).$2, lessThan(Tenkovi.blast(TenkoviShell.grenade).$2));
    });

    test('turns after the top of its arc and lands nearer the other tank than a Granata', () {
      double miss(TenkoviShell s) {
        final r = _flat(h: 300, seed: 4);
        final a = r.tank(0), b = r.tank(1);
        a.give(s);
        // Aims short of b: a Granata falls well before it.
        r.submit(a.id, TenkoviAim(a.x < b.x ? 60 : 120, 55, s));
        r.fire({a.id});
        double? lx;
        for (var i = 0; i < 30 * 60 && r.flying; i++) {
          if (r.projectiles.isNotEmpty) lx = r.projectiles.first.x;
          r.tick();
        }
        return (lx! - b.x).abs();
      }

      expect(miss(TenkoviShell.homing), lessThan(miss(TenkoviShell.grenade)));
    });

    test('does not steer on the way up', () {
      final r = _flat(h: 300);
      final p = TenkoviShot(0, TenkoviShell.homing, 400, 400, 100, 600);
      r.projectiles.add(p);
      while (p.vy > 0) {
        r.tick();
        if (p.vy > 0) {
          expect(p.vx, 100);
          expect(p.target, isNull);
        }
      }
    });

    test('homes on the nearest OTHER tank, never on its own (3 tanks)', () {
      final r = _flat(n: 3, h: 300); // tanks at x 267, 800, 1333
      final near = r.tanks[1], own = r.tanks[2];
      final p = TenkoviShot(own.id, TenkoviShell.homing, 1300, 700, 0, 0);
      r.projectiles.add(p);
      r.tick();
      expect(p.target, near.id);
    });

    test('never homes on its own tank, and still ends with nobody else to chase', () {
      final r = _flat(h: 300);
      r.tank(1).hp = 0;
      final ev = _drop(r, TenkoviShell.homing, 400, 800, vx: 50, vy: 0);
      expect(ev.whereType<TkBlast>().length, lessThanOrEqualTo(1));
      expect(r.flying, isFalse);
    });
  });

  group('Vatromet', () {
    test('splits at the top into a wide spray of small sparks', () {
      final r = _flat(h: 300);
      r.tank(0).give(TenkoviShell.firework);
      r.submit(0, TenkoviAim(r.tank(0).x < 800 ? 70 : 110, 60, TenkoviShell.firework));
      r.fire({0});
      final ev = <TenkoviEvent>[];
      var sparks = 0;
      for (var i = 0; i < 30 * 60 && r.flying; i++) {
        ev.addAll(r.tick());
        if (ev.whereType<TkSplit>().isNotEmpty && sparks == 0) {
          sparks = r.projectiles.length;
          expect(r.projectiles.every((p) => p.shell == TenkoviShell.spark), isTrue);
          final xs = r.projectiles.map((p) => p.vx);
          expect(xs.reduce(max) - xs.reduce(min), greaterThan(500), reason: 'a wide spray');
        }
      }
      expect(sparks, greaterThanOrEqualTo(9));
      expect(ev.whereType<TkSplit>().length, 1);
    });

    test('each spark does only a little damage', () {
      expect(Tenkovi.blast(TenkoviShell.spark).$2, lessThanOrEqualTo(12));
    });

    test('a spark that lands on a tank hurts it', () {
      final r = _flat(h: 300);
      final b = r.tank(1);
      // Splits at once right above b; the middle spark falls straight onto it.
      final ev = _drop(r, TenkoviShell.firework, b.x + 0.0, b.y + 300, vy: -1);
      expect(ev.whereType<TkHurt>().where((e) => e.id == b.id && e.by == 0), isNotEmpty);
      expect(Tenkovi.maxHp - b.hp, inInclusiveRange(Tenkovi.blast(TenkoviShell.spark).$2, 30));
    });
  });

  group('rewards: one random special weapon per 50 damage dealt to others', () {
    test('a direct Granata hit (50) earns one weapon, shown with the end of the volley', () {
      final r = _flat();
      final a = r.tank(0), b = r.tank(1);
      r.projectiles.add(TenkoviShot(a.id, TenkoviShell.grenade, b.x + 0.0, b.y + 13, 0, -900));
      final mid = <TenkoviEvent>[];
      final all = <TenkoviEvent>[];
      while (r.flying) {
        final ev = r.tick();
        all.addAll(ev);
        if (r.flying) mid.addAll(ev);
      }
      expect(Tenkovi.maxHp - b.hp, 50);
      final rewards = all.whereType<TkReward>().toList();
      expect(rewards.length, 1);
      expect(rewards.single.id, a.id);
      expect(_specials(a) + (a.has(TenkoviShell.heavy) ? 0 : 0), greaterThanOrEqualTo(1));
      expect(all.last, isA<TkVolleyDone>());
      expect(all.indexOf(rewards.single), lessThan(all.indexOf(all.last)));
      expect(rewards.single.shell, isNot(TenkoviShell.grenade));
    });

    test('nothing is added to the stock while shells are still in the air', () {
      final r = _flat();
      final a = r.tank(0), b = r.tank(1);
      r.projectiles
        ..add(TenkoviShot(a.id, TenkoviShell.grenade, b.x + 0.0, b.y + 13, 0, -900))
        ..add(TenkoviShot(a.id, TenkoviShell.grenade, 100, 3000, 0, 0));
      final before = Map.of(a.stock);
      r.tick();
      expect(r.flying, isTrue);
      expect(a.stock, before);
      expect(r.tick().whereType<TkReward>(), isEmpty);
    });

    test('damage adds up over volleys: two 30s earn one weapon at the second', () {
      final r = _flat();
      final a = r.tank(0), b = r.tank(1);
      a.dealt = 30;
      r.projectiles.add(TenkoviShot(a.id, TenkoviShell.grenade, b.x + 40.0, b.y + 13, 0, -900));
      final ev = _run(r);
      final got = Tenkovi.maxHp - b.hp;
      expect(got, greaterThan(0));
      expect(a.dealt, 30 + got);
      expect(ev.whereType<TkReward>().length, (30 + got) ~/ 50);
    });

    test('a near miss under 50 earns nothing; 50 earns one; 100 earns two', () {
      for (final (dist, hits, rewards) in [(40.0, 1, 0), (0.0, 1, 1), (0.0, 2, 2)]) {
        final r = _flat();
        final a = r.tank(0), b = r.tank(1);
        for (var i = 0; i < hits; i++) {
          r.projectiles.add(TenkoviShot(a.id, TenkoviShell.grenade, b.x + dist, b.y + 13, 0, -900));
        }
        final ev = _run(r);
        expect(ev.whereType<TkReward>().length, rewards, reason: '$hits hit(s) at $dist: dealt ${a.dealt}');
        expect(a.dealt, lessThanOrEqualTo(Tenkovi.maxHp));
      }
    });

    test('your own damage earns nothing', () {
      final r = _flat();
      final a = r.tank(0);
      _fireVolley(r, {a.id: const TenkoviAim(90, 0, TenkoviShell.heavy)});
      expect(a.hp, lessThan(Tenkovi.maxHp));
      expect(a.dealt, 0);
      expect(_specials(a), 0);
    });

    test('a kill counts only the HP that was left (10 left: 10, not 75)', () {
      final r = _flat();
      final a = r.tank(0), b = r.tank(1);
      b.hp = 10;
      r.projectiles.add(TenkoviShot(a.id, TenkoviShell.heavy, b.x + 0.0, b.y + 13, 0, -900));
      final ev = _run(r);
      expect(b.hp, 0);
      expect(a.dealt, 10);
      expect(ev.whereType<TkReward>(), isEmpty);
    });

    test('a kill still earns the damage it did (50 HP left, a direct 75: 50 dealt)', () {
      final r = _flat();
      final a = r.tank(0), b = r.tank(1);
      b.hp = 50;
      r.projectiles.add(TenkoviShot(a.id, TenkoviShell.heavy, b.x + 0.0, b.y + 13, 0, -900));
      final ev = _run(r);
      expect(a.dealt, 50);
      expect(ev.whereType<TkReward>().length, 1);
    });

    test('two shooters hitting one tank are credited each', () {
      final r = _flat(n: 3);
      final t = r.tank(2);
      r.projectiles
        ..add(TenkoviShot(0, TenkoviShell.grenade, t.x + 0.0, t.y + 13, 0, -900))
        ..add(TenkoviShot(1, TenkoviShell.grenade, t.x + 0.0, t.y + 13, 0, -900));
      final ev = _run(r);
      expect(r.tank(0).dealt, greaterThan(0));
      expect(r.tank(1).dealt, greaterThan(0));
      expect(r.tank(0).dealt + r.tank(1).dealt, Tenkovi.maxHp - t.hp);
      expect(ev.whereType<TkReward>(), isNotEmpty);
    });

    test('hits in the same tick share the HP that was left (50 left, two direct 50s: 25 each)', () {
      final r = _flat(n: 3);
      final b = r.tank(1)..hp = 50;
      r.projectiles
        ..add(TenkoviShot(0, TenkoviShell.grenade, b.x + 0.0, b.y + 13, 0, -900))
        ..add(TenkoviShot(2, TenkoviShell.grenade, b.x + 0.0, b.y + 13, 0, -900));
      _run(r);
      expect(b.hp, 0);
      expect(r.tank(0).dealt, 25);
      expect(r.tank(2).dealt, 25);
    });

    test('your own shell in the same tick takes its share but earns nothing', () {
      final r = _flat();
      final b = r.tank(1)..hp = 50;
      r.projectiles
        ..add(TenkoviShot(b.id, TenkoviShell.grenade, b.x + 0.0, b.y + 13, 0, -900))
        ..add(TenkoviShot(0, TenkoviShell.grenade, b.x + 0.0, b.y + 13, 0, -900));
      _run(r);
      expect(b.hp, 0);
      expect(r.tank(0).dealt, 25);
      expect(b.dealt, 0);
    });

    test('a tank that is out gets nothing', () {
      final r = _flat(n: 3);
      final a = r.tank(0);
      a.hp = 0;
      a.dealt = 49;
      r.projectiles.add(TenkoviShot(a.id, TenkoviShell.grenade, r.tank(1).x + 0.0, r.tank(1).y + 13, 0, -900));
      final ev = _run(r);
      expect(ev.whereType<TkReward>(), isEmpty);
    });

    test('Atomska is rarer than every other special, and every other special can come', () {
      final rng = Random(11);
      final count = <TenkoviShell, int>{};
      for (var i = 0; i < 4000; i++) {
        count.update(Tenkovi.reward(rng), (v) => v + 1, ifAbsent: () => 1);
      }
      final specials = [
        TenkoviShell.heavy,
        TenkoviShell.cluster,
        TenkoviShell.digger,
        TenkoviShell.dirt,
        TenkoviShell.bouncer,
        TenkoviShell.roller,
        TenkoviShell.napalm,
        TenkoviShell.nuke,
        TenkoviShell.homing,
        TenkoviShell.firework,
      ];
      expect(count.keys.toSet(), specials.toSet());
      final nuke = count[TenkoviShell.nuke]!;
      for (final s in specials.where((s) => s != TenkoviShell.nuke)) {
        expect(nuke, lessThan(count[s]!), reason: '$s');
      }
    });

    test('the same seed and aims give the same rewards', () {
      List<TenkoviShell> run() {
        final r = _flat(seed: 9);
        r.projectiles.add(TenkoviShot(0, TenkoviShell.heavy, r.tank(1).x + 0.0, r.tank(1).y + 13, 0, -900));
        r.projectiles.add(TenkoviShot(0, TenkoviShell.heavy, r.tank(1).x + 0.0, r.tank(1).y + 13, 0, -900));
        return [for (final e in _run(r).whereType<TkReward>()) e.shell];
      }

      expect(run(), isNotEmpty);
      expect(run(), run());
    });

    test('the same seed and aims give the same volley for roller, homing and bouncer', () {
      List<Object> run() {
        final r = _round(n: 3, seed: 5);
        final aims = <int, TenkoviAim>{};
        for (final (i, s) in [(0, TenkoviShell.roller), (1, TenkoviShell.homing), (2, TenkoviShell.bouncer)]) {
          final t = r.tanks[i]..give(s);
          aims[t.id] = TenkoviAim(t.x < 800 ? 50 : 130, 60, s);
        }
        return [
          for (final e in _fireVolley(r, aims))
            switch (e) {
              TkBlast(:final x, :final y) => (x, y),
              TkBounce(:final x, :final y) => ('bounce', x, y),
              TkHurt(:final id, :final damage, :final by) => (id, damage, by),
              _ => e.runtimeType,
            },
          for (final t in r.tanks) t.hp,
          ...r.ground,
        ];
      }

      final a = run();
      expect(a.whereType<(double, double)>().length, 3, reason: 'three blasts');
      expect(run(), a);
    });

    test('every round starts again: leftovers and damage dealt do not carry over', () {
      final m = TenkoviMatch([0, 1], rounds: 3, seed: 3);
      final r = m.start();
      r.tank(0).give(TenkoviShell.nuke);
      r.tank(0).dealt = 40;
      r.tank(0).heavyLeft = false;
      m.finish();
      final next = m.start();
      expect(_specials(next.tank(0)), 0);
      expect(next.tank(0).dealt, 0);
      expect(next.tank(0).heavyLeft, isTrue);
    });
  });
}
