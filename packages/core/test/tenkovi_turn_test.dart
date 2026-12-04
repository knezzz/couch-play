import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

// Task 60 step 3 review: weapons across a whole turn (a volley with nothing in
// the air, mines in the move phase, Štit on everything, Ljepljiva on a wreck).

/// Flat ground at 300, tank 0 at 400 and tank 1 at 1200, no wind.
TenkoviRound _flat() {
  final r = TenkoviRound([0, 1], TenkoviMap.earth, Random(1));
  r.wind = 0;
  r.ground.fillRange(0, Tenkovi.w, 300);
  r.tank(0)
    ..fx = 400
    ..y = 300;
  r.tank(1)
    ..fx = 1200
    ..y = 300;
  return r;
}

/// Ticks until the volley is over (at most 30 s).
List<TenkoviEvent> _run(TenkoviRound r) {
  final ev = <TenkoviEvent>[];
  for (var i = 0; i < 30 * 60 && !ev.any((e) => e is TkVolleyDone); i++) {
    ev.addAll(r.tick());
  }
  expect(ev.whereType<TkVolleyDone>(), hasLength(1), reason: 'the volley must end');
  return ev;
}

/// A shot of [shell] dropped at [x], [y] by tank 0, run to the end of the volley.
List<TenkoviEvent> _drop(TenkoviRound r, TenkoviShell shell, double x, double y) {
  r.fire({});
  r.projectiles.add(TenkoviShot(0, shell, x, y, 0, -900));
  return _run(r);
}

/// A whole move phase; [each] runs before every tick with the tick number.
List<TenkoviEvent> _move(TenkoviRound r, [void Function(int i)? each]) {
  r.startMove();
  final ev = <TenkoviEvent>[];
  for (var i = 0; i < 20 * 60 && r.moving; i++) {
    each?.call(i);
    ev.addAll(r.tick());
  }
  return ev;
}

void main() {
  test('a volley of only Štit: no Pucaj and no move phase until it is over', () {
    final r = _flat();
    r.tank(0).offer = [TenkoviShell.shield];
    r.tank(1).offer = [TenkoviShell.grenade];
    expect(r.submit(0, const TenkoviAim(90, 0, TenkoviShell.shield)), isTrue);
    r.fire({0, 1});
    expect(r.projectiles, isEmpty);
    expect(r.flying, isTrue, reason: 'the volley runs until TkVolleyDone');
    expect(r.submit(1, const TenkoviAim(90, 0, TenkoviShell.grenade)), isFalse);
    r.startMove();
    expect(r.moving, isFalse);
    final ev = _run(r);
    expect(ev.last, isA<TkVolleyDone>());
    expect(r.flying, isFalse);
    expect(r.aims, isEmpty);
  });

  group('a Mina already in reach when the move phase starts', () {
    /// A mine 25 px to the right of tank 1.
    TenkoviRound mined() {
      final r = _flat();
      r.mines.add(TenkoviShot(0, TenkoviShell.mine, 1225, 300, 0, 0));
      return r;
    }

    test('lets the tank drive away', () {
      final r = mined();
      final ev = _move(r, (i) => r.drive(1, -1));
      expect(ev.whereType<TkBlast>(), isEmpty);
      expect(r.tank(1).hp, Tenkovi.maxHp);
      expect(r.mines, hasLength(1));
    });

    test('goes off at the end of the 5 s if the tank stays', () {
      final r = mined();
      int? left; // driving ticks left when it went off
      r.startMove();
      final ev = <TenkoviEvent>[];
      while (r.moving) {
        ev.addAll(r.tick());
        if (left == null && r.mines.isEmpty) left = r.moveLeft;
      }
      expect(ev.whereType<TkBlast>().single.shell, TenkoviShell.mine);
      expect(r.tank(1).hp, lessThan(Tenkovi.maxHp));
      expect(left, 0, reason: 'on the last tick of driving, not before');
    });

    test('goes off when the tank comes back into reach', () {
      final r = mined();
      var boomLeft = -1;
      final ev = _move(r, (i) {
        r.drive(1, i < 60 ? -1 : 1);
        if (boomLeft < 0 && r.mines.isEmpty) boomLeft = r.moveLeft;
      });
      expect(ev.whereType<TkBlast>().single.shell, TenkoviShell.mine);
      expect(boomLeft, greaterThan(0), reason: 'while still driving, on the way back');
    });
  });

  group('Štit halves everything in its volley', () {
    int lost(TenkoviShell s, {required bool shield}) {
      final r = _flat();
      final b = r.tank(1);
      b.shield = shield;
      r.fire({});
      b.shield = shield; // fire() starts the volley; the Štit is for this one
      r.projectiles.add(TenkoviShot(0, s, b.fx, b.y + 13, 0, -900));
      _run(r);
      return Tenkovi.maxHp - b.hp;
    }

    test('a fall into a Rovokopač shaft', () {
      final full = lost(TenkoviShell.digger, shield: false);
      expect(full, Tenkovi.blast(TenkoviShell.digger).$2 + Tenkovi.fallDamage(110));
      expect(lost(TenkoviShell.digger, shield: true),
          Tenkovi.blast(TenkoviShell.digger).$2 ~/ 2 + Tenkovi.fallDamage(110) ~/ 2);
    });

    test('a Napalm burn', () {
      expect(lost(TenkoviShell.napalm, shield: false), Tenkovi.burn);
      expect(lost(TenkoviShell.napalm, shield: true), Tenkovi.burn ~/ 2);
    });
  });

  group('Teleport tells where the tank went (TkTeleport, for the TV ring)', () {
    test('the event has the tank and its new place', () {
      final r = _flat();
      final ev = _drop(r, TenkoviShell.teleport, 1000, 305);
      final tp = ev.whereType<TkTeleport>().single;
      expect(tp.id, 0);
      expect(tp.x, r.tank(0).fx);
      expect(tp.y, r.tank(0).y);
      expect(tp.x, closeTo(1000, 1));
    });

    test('no event for a teleport shell that leaves the board', () {
      final r = _flat();
      r.fire({});
      r.projectiles.add(TenkoviShot(0, TenkoviShell.teleport, 2, 800, -900, 0));
      final ev = _run(r);
      expect(ev.whereType<TkTeleport>(), isEmpty);
      expect(r.tank(0).fx, 400);
    });

    test('no event when the tank is out', () {
      final r = _flat();
      r.tank(0).hp = 0;
      expect(_drop(r, TenkoviShell.teleport, 1000, 305).whereType<TkTeleport>(), isEmpty);
    });

    test('the event comes when the teleport is the last shell to land, before TkVolleyDone', () {
      final r = _flat();
      r.fire({});
      r.projectiles
        ..add(TenkoviShot(1, TenkoviShell.grenade, 800, 305, 0, -900))
        ..add(TenkoviShot(0, TenkoviShell.teleport, 1000, 700, 0, -100));
      final ev = _run(r);
      final i = ev.indexWhere((e) => e is TkTeleport);
      expect(i, greaterThan(ev.indexWhere((e) => e is TkBlast)), reason: 'the grenade landed first');
      expect(i, lessThan(ev.indexWhere((e) => e is TkVolleyDone)));
    });
  });

  test('a Ljepljiva bomba on a tank that is knocked out goes off at the wreck, and the volley ends', () {
    final r = _flat();
    final b = r.tank(1);
    _drop(r, TenkoviShell.sticky, b.fx, b.y + 60);
    expect(r.stuck, hasLength(1));
    b.hp = 0;
    final ev = _drop(r, TenkoviShell.grenade, 800, 2000); // any next volley
    final boom = ev.whereType<TkBlast>().where((e) => e.shell == TenkoviShell.sticky).single;
    expect(boom.x, closeTo(b.fx, 1));
    expect(ev.last, isA<TkVolleyDone>());
    expect(r.stuck, isEmpty);
  });
}
