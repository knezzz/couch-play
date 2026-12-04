import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

// Task 60: the 9 new weapons (Mina, Zračni napad, Laser, Sačmarica, Bušilica,
// Ljepljiva bomba, Teleport, Štit, Popravak).

/// Flat ground at [h], no wind, tanks standing on it in id order (2 tanks: x
/// 400 and 1200).
TenkoviRound _flat({int n = 2, double h = 300, int seed = 1}) {
  final r = TenkoviRound([for (var i = 0; i < n; i++) i], TenkoviMap.earth, Random(seed));
  r.wind = 0;
  r.ground.fillRange(0, Tenkovi.w, h);
  for (final t in r.tanks) {
    t
      ..fx = Tenkovi.w * (t.id + 0.5) / n
      ..y = h;
  }
  return r;
}

/// Pucaj with [a], offered just that weapon.
bool _submit(TenkoviRound r, int id, TenkoviAim a) {
  r.tank(id).offer = [a.shell];
  return r.submit(id, a);
}

/// Ticks until the volley is over (at most 30 s); returns every event.
List<TenkoviEvent> _run(TenkoviRound r) {
  final ev = <TenkoviEvent>[];
  for (var i = 0; i < 30 * 60 && !ev.any((e) => e is TkVolleyDone); i++) {
    ev.addAll(r.tick());
  }
  expect(ev.whereType<TkVolleyDone>(), hasLength(1), reason: 'the volley must end');
  return ev;
}

/// A shot of [shell] released at [x], [y], then the volley run to the end.
List<TenkoviEvent> _drop(TenkoviRound r, TenkoviShell shell, double x, double y,
    {int owner = 0, double vx = 0, double vy = -900}) {
  r.fire({});
  r.projectiles.add(TenkoviShot(owner, shell, x, y, vx, vy));
  return _run(r);
}

/// Everyone in [aims] presses Pucaj; the volley flies to the end.
List<TenkoviEvent> _volley(TenkoviRound r, Map<int, TenkoviAim> aims) {
  for (final e in aims.entries) {
    expect(_submit(r, e.key, e.value), isTrue, reason: '${e.value.shell}');
  }
  return [...r.fire({for (final t in r.tanks) t.id}), ..._run(r)];
}

/// A move phase with [drive] held (id -> -1/1), to the end.
List<TenkoviEvent> _move(TenkoviRound r, Map<int, int> drive) {
  r.startMove();
  drive.forEach(r.drive);
  final ev = <TenkoviEvent>[];
  for (var i = 0; i < 30 * 60 && r.moving; i++) {
    ev.addAll(r.tick());
  }
  expect(r.moving, isFalse);
  return ev;
}

const _new = [
  TenkoviShell.mine,
  TenkoviShell.airstrike,
  TenkoviShell.laser,
  TenkoviShell.shotgun,
  TenkoviShell.drill,
  TenkoviShell.sticky,
  TenkoviShell.teleport,
  TenkoviShell.shield,
  TenkoviShell.repair,
];

void main() {
  group('the arsenal', () {
    test('the 9 new weapons can all be offered; the bombs of a Zračni napad cannot', () {
      expect(Tenkovi.offerable, containsAll(_new));
      expect(Tenkovi.offerable, isNot(contains(TenkoviShell.airbomb)));
      expect(_flat().submit(0, const TenkoviAim(90, 50, TenkoviShell.airbomb)), isFalse);
    });

    test('older weapons keep their index (the phone sends it)', () {
      expect(TenkoviShell.values.indexOf(TenkoviShell.spark), 12);
      expect(TenkoviShell.values.skip(13).take(9), _new);
    });

    test('every tier still has a weapon', () {
      for (final tier in TenkoviRarity.values) {
        expect(Tenkovi.offerable.where((s) => Tenkovi.rarity(s) == tier), isNotEmpty, reason: '$tier');
      }
    });
  });

  group('Mina', () {
    test('lands and waits: no blast, no damage, the volley ends', () {
      final r = _flat();
      final ev = _drop(r, TenkoviShell.mine, 800, 305);
      expect(ev.whereType<TkBlast>(), isEmpty);
      expect(r.mines, hasLength(1));
      expect(r.mines.single.x, closeTo(800, 1));
      expect(r.tanks.every((t) => t.hp == Tenkovi.maxHp), isTrue);
    });

    test('goes off when a tank drives near, credited to who laid it', () {
      final r = _flat();
      _drop(r, TenkoviShell.mine, 1100, 305);
      r
        ..startMove()
        ..drive(1, -1);
      final ev = <TenkoviEvent>[];
      double? at; // tank 1's x when it went off
      while (r.moving) {
        final e = r.tick();
        if (e.any((e) => e is TkBlast)) at = r.tank(1).fx;
        ev.addAll(e);
      }
      expect(ev.whereType<TkBlast>().single.shell, TenkoviShell.mine);
      expect(at, inInclusiveRange(1100 + Tenkovi.mineReach - 2, 1100 + Tenkovi.mineReach));
      expect(r.mines, isEmpty);
      final hurt = ev.whereType<TkHurt>().where((h) => h.id == 1).single;
      expect(hurt.by, 0);
      expect(r.tank(1).hp, lessThan(Tenkovi.maxHp));
    });

    test('stays when no tank comes near', () {
      final r = _flat();
      _drop(r, TenkoviShell.mine, 800, 305);
      final ev = _move(r, {1: 1});
      expect(ev.whereType<TkBlast>(), isEmpty);
      expect(r.mines, hasLength(1));
    });

    test('goes off at once on a direct hit on a tank', () {
      final r = _flat();
      final b = r.tank(1);
      final ev = _drop(r, TenkoviShell.mine, b.fx, b.y + 60);
      expect(ev.whereType<TkBlast>(), hasLength(1));
      expect(r.mines, isEmpty);
      expect(b.hp, lessThan(Tenkovi.maxHp));
    });
  });

  group('Zračni napad', () {
    test('a row of bombs falls from the top of the sky above where it lands', () {
      final r = _flat();
      final ev = _drop(r, TenkoviShell.airstrike, 800, 305);
      final split = ev.whereType<TkSplit>().single;
      expect(split.x, closeTo(800, 1));
      final blasts = ev.whereType<TkBlast>().toList();
      expect(blasts.length, Tenkovi.airstrikeBombs);
      expect(blasts.every((b) => b.shell == TenkoviShell.airbomb), isTrue);
      final xs = blasts.map((b) => b.x).toList()..sort();
      expect(xs.first, lessThan(800));
      expect(xs.last, greaterThan(800));
      expect(xs.last - xs.first, greaterThanOrEqualTo(150), reason: 'a row, not one spot');
      expect(ev.indexOf(split), lessThan(ev.indexOf(blasts.first)));
    });

    test('hurts a tank under it', () {
      final r = _flat();
      final b = r.tank(1);
      _drop(r, TenkoviShell.airstrike, b.fx + 30, 305);
      expect(b.hp, lessThan(Tenkovi.maxHp - 30));
    });
  });

  group('Laser', () {
    test('a straight line: no gravity or wind, at any power, small damage', () {
      final r = _flat()..wind = 10;
      final ev = _volley(r, {0: const TenkoviAim(0, 5, TenkoviShell.laser)});
      final blast = ev.whereType<TkBlast>().single;
      expect(blast.y, closeTo(300 + Tenkovi.turretUp, 1), reason: 'did not drop');
      expect(blast.x, inInclusiveRange(r.tank(1).fx - Tenkovi.tankR, r.tank(1).fx), reason: 'stopped at tank 1');
      final dealt = Tenkovi.maxHp - r.tank(1).hp;
      expect(dealt, inInclusiveRange(1, 30));
    });

    test('straight up leaves the sky quickly; the volley ends', () {
      final r = _flat();
      _submit(r, 0, const TenkoviAim(90, 50, TenkoviShell.laser));
      r.fire({0, 1});
      var n = 0;
      while (r.flying) {
        r.tick();
        n++;
      }
      expect(n, lessThan(2 * 60));
    });
  });

  group('Sačmarica', () {
    test('three small shells in a fan', () {
      final r = _flat();
      final ev = _volley(r, {0: const TenkoviAim(60, 60, TenkoviShell.shotgun)});
      expect(ev.whereType<TkFired>(), hasLength(1));
      final blasts = ev.whereType<TkBlast>().toList();
      expect(blasts, hasLength(3));
      final xs = blasts.map((b) => b.x).toList()..sort();
      expect(xs.last - xs.first, greaterThan(60), reason: 'a fan, not one spot');
      expect(Tenkovi.blast(TenkoviShell.shotgun).$2, lessThan(Tenkovi.blast(TenkoviShell.heavy).$2 ~/ 2));
    });
  });

  group('Bušilica', () {
    test('drills into the ground, then explodes under it', () {
      final r = _flat();
      final ev = _drop(r, TenkoviShell.drill, 800, 305);
      final blast = ev.whereType<TkBlast>().single;
      expect(blast.y, lessThanOrEqualTo(300 - Tenkovi.drillDepth + 1));
      expect(r.ground[800], lessThan(300 - Tenkovi.drillDepth));
    });

    test('goes through a hill and explodes on the far side', () {
      final r = _flat();
      // A hill 40 px wide and 100 high at 780-820; the shell flies flat into it.
      for (var x = 780; x < 820; x++) {
        r.ground[x] = 400;
      }
      final ev = _drop(r, TenkoviShell.drill, 700, 350, vx: 600, vy: 0);
      expect(ev.whereType<TkBlast>().single.x, greaterThan(820));
    });
  });

  group('Ljepljiva bomba', () {
    test('sticks to a tank, rides along, and goes off at the next volley', () {
      final r = _flat();
      final b = r.tank(1);
      final first = _drop(r, TenkoviShell.sticky, b.fx, b.y + 60);
      expect(first.whereType<TkBlast>(), isEmpty);
      expect(b.hp, Tenkovi.maxHp);
      expect(r.stuck, hasLength(1));

      _move(r, {1: -1});
      final next = _volley(r, {0: const TenkoviAim(90, 0, TenkoviShell.shield)});
      final blast = next.whereType<TkBlast>().single;
      expect(blast.shell, TenkoviShell.sticky);
      expect(blast.x, closeTo(b.fx, 1), reason: 'where the tank drove to');
      expect(b.hp, lessThan(Tenkovi.maxHp));
      expect(next.whereType<TkHurt>().firstWhere((h) => h.id == 1).by, 0);
      expect(r.stuck, isEmpty);
    });

    test('sticks to the ground where it hits', () {
      final r = _flat();
      _drop(r, TenkoviShell.sticky, 800, 305);
      _move(r, {});
      final next = _volley(r, {0: const TenkoviAim(90, 0, TenkoviShell.repair)});
      expect(next.whereType<TkBlast>().single.x, closeTo(800, 1));
    });
  });

  group('Teleport', () {
    test('your tank jumps to where it lands; no blast, no damage', () {
      final r = _flat();
      final v = r.terrainVersion;
      final ev = _drop(r, TenkoviShell.teleport, 1000, 305);
      expect(ev.whereType<TkBlast>(), isEmpty);
      expect(r.tank(0).fx, closeTo(1000, 1));
      expect(r.tank(0).y, 300);
      expect(r.tanks.every((t) => t.hp == Tenkovi.maxHp), isTrue);
      expect(r.terrainVersion, v);
    });
  });

  group('Štit', () {
    test('instead of a shot: half damage to you this volley', () {
      int dealt(bool shield) {
        final r = _flat();
        if (shield) expect(_submit(r, 1, const TenkoviAim(90, 0, TenkoviShell.shield)), isTrue);
        final ev = r.fire({0, 1});
        expect(r.projectiles, isEmpty, reason: 'no shot');
        if (shield) expect(ev.whereType<TkFired>().single.shell, TenkoviShell.shield);
        r.projectiles.add(TenkoviShot(0, TenkoviShell.heavy, r.tank(1).fx, 400, 0, -900));
        _run(r);
        expect(r.tank(1).shield, isFalse, reason: 'only for this volley');
        return Tenkovi.maxHp - r.tank(1).hp;
      }

      final full = dealt(false);
      expect(full, greaterThan(20));
      expect(dealt(true), full ~/ 2);
    });
  });

  group('Popravak', () {
    test('instead of a shot: +50 HP, never above the most', () {
      final r = _flat();
      r.tank(0).hp = 100;
      r.tank(1).hp = Tenkovi.maxHp - 20;
      final ev = _volley(r, {
        0: const TenkoviAim(90, 0, TenkoviShell.repair),
        1: const TenkoviAim(90, 0, TenkoviShell.repair),
      });
      expect(r.tank(0).hp, 100 + Tenkovi.repairHp);
      expect(r.tank(1).hp, Tenkovi.maxHp);
      expect(ev.whereType<TkFired>(), hasLength(2));
    });

    test('a volley of only Štit and Popravak still ends (nothing flies)', () {
      final r = _flat();
      _submit(r, 0, const TenkoviAim(90, 0, TenkoviShell.shield));
      _submit(r, 1, const TenkoviAim(90, 0, TenkoviShell.repair));
      r.fire({0, 1});
      expect(r.tick().last, isA<TkVolleyDone>());
    });
  });

  test('determinism: the same seed and inputs give the same events', () {
    List<String> play(int seed) {
      final r = _flat(n: 9, seed: seed)..wind = 3;
      final log = <String>[];
      String s(TenkoviEvent e) => switch (e) {
            TkBlast(:final x, :final y, :final shell) => 'blast $shell ${x.toStringAsFixed(3)} ${y.toStringAsFixed(3)}',
            TkHurt(:final id, :final damage, :final by) => 'hurt $id $damage $by',
            _ => '${e.runtimeType}',
          };
      for (var turn = 0; turn < 2; turn++) {
        log.addAll(_move(r, {for (final t in r.tanks) t.id: t.id.isEven ? 1 : -1}).map(s));
        final aims = {
          for (final t in r.living) t.id: TenkoviAim(40 + t.id * 10, 55, _new[t.id % _new.length]),
        };
        log.addAll(_volley(r, aims).map(s));
      }
      log.add([for (final t in r.tanks) '${t.id}:${t.hp}:${t.fx.toStringAsFixed(3)}'].join(' '));
      log.add(r.ground.map((g) => g.toStringAsFixed(3)).join(','));
      return log;
    }

    final a = play(7);
    expect(a.any((l) => l.startsWith('blast')), isTrue);
    expect(play(7), a);
  });
}
