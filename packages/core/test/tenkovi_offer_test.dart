import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

// Task 60 step 2: 3 random weapons offered per turn, 4 rarity tiers, the Granata burst.

/// Flat ground at 300, tank i at [xs][i], no wind.
TenkoviRound _flat({List<double> xs = const [400, 1200], int seed = 1}) {
  final r = TenkoviRound([for (var i = 0; i < xs.length; i++) i], TenkoviMap.earth, Random(seed));
  r.wind = 0;
  r.ground.fillRange(0, Tenkovi.w, 300);
  for (var i = 0; i < xs.length; i++) {
    r.tank(i)
      ..fx = xs[i]
      ..y = 300;
  }
  return r;
}

/// A whole move phase without driving: the firing round starts after it.
void _toFiring(TenkoviRound r) {
  r.startMove();
  for (var i = 0; i < 20 * 60 && r.moving; i++) {
    r.tick();
  }
}

List<TenkoviEvent> _run(TenkoviRound r) => [for (var i = 0; i < 30 * 60 && r.flying; i++) ...r.tick()];

/// A tank's offer with [s] in it, for tests that need a given weapon.
void _offer(TenkoviRound r, int id, TenkoviShell s) => r.tank(id).offer = [s, ...Tenkovi.offerable.where((x) => x != s).take(2)];

void main() {
  group('the offer', () {
    test('the firing round deals every living tank 3 different weapons; none before it', () {
      final r = _flat(xs: [300, 800, 1300]);
      r.tank(2).hp = 0;
      r.startMove();
      expect(r.tank(0).offer, isEmpty);
      _toFiring(r);
      for (final id in [0, 1]) {
        final o = r.tank(id).offer;
        expect(o.length, 3);
        expect(o.toSet().length, 3, reason: '$o');
        expect(Tenkovi.offerable.toSet().containsAll(o), isTrue, reason: '$o');
      }
      expect(r.tank(2).offer, isEmpty, reason: 'a tank that is out gets none');
    });

    test('no offer, no Pucaj: after the volley and before the next move phase nothing fires', () {
      final r = _flat();
      expect(r.submit(0, const TenkoviAim(90, 0, TenkoviShell.nuke)), isFalse, reason: 'before any move phase');
      _toFiring(r);
      r.submit(0, TenkoviAim(90, 0, r.tank(0).offer.first));
      r.fire({0, 1});
      final ev = _run(r);
      expect(ev.last, isA<TkVolleyDone>());
      for (final s in Tenkovi.offerable) {
        expect(r.submit(0, TenkoviAim(90, 0, s)), isFalse, reason: '$s');
      }
    });

    test('the wind does not depend on the offers (they have their own Random)', () {
      List<int> winds(bool twoOut) {
        final r = TenkoviRound([0, 1, 2, 3], TenkoviMap.mars, Random(4));
        if (twoOut) {
          r.tank(2).hp = 0;
          r.tank(3).hp = 0;
        }
        final w = <int>[r.wind];
        for (var turn = 0; turn < 5; turn++) {
          _toFiring(r);
          r.fire({});
          // A shell that leaves the board at once: the volley ends, nothing else changes.
          r.projectiles.add(TenkoviShot(0, TenkoviShell.grenade, 2, 800, -900, 0));
          _run(r);
          w.add(r.wind);
        }
        return w;
      }

      // 4 living tanks deal 4 offers a turn, 2 deal 2: the winds stay the same.
      final w = winds(false);
      expect(w.toSet().length, greaterThan(1), reason: 'the wind does change: $w');
      expect(winds(true), w);
    });

    test('only an offered weapon can be fired', () {
      final r = _flat();
      _toFiring(r);
      final o = r.tank(0).offer;
      final not = Tenkovi.offerable.firstWhere((s) => !o.contains(s));
      expect(r.submit(0, TenkoviAim(45, 50, not)), isFalse);
      expect(r.submit(0, TenkoviAim(45, 50, o[2])), isTrue);
    });

    test('nothing is kept: the next turn deals a new offer', () {
      final r = _flat(seed: 3);
      final seen = <String>[];
      for (var turn = 0; turn < 4; turn++) {
        _toFiring(r);
        seen.add('${r.tank(0).offer}');
        for (final t in r.living) {
          r.submit(t.id, TenkoviAim(90, 0, t.offer.firstWhere((s) => s != TenkoviShell.nuke, orElse: () => t.offer.first)));
        }
        r.fire({0, 1});
        expect(r.tank(0).offer, isEmpty, reason: 'used up with the volley');
        _run(r);
        for (final t in r.tanks) {
          t.hp = Tenkovi.maxHp; // keep both in: only the offers are under test
        }
      }
      expect(seen.toSet().length, greaterThan(1));
    });

    test('the same seed deals the same offers', () {
      List<String> run(int seed) {
        final r = _flat(xs: [300, 800, 1300], seed: seed);
        _toFiring(r);
        return [for (final t in r.tanks) '${t.offer}'];
      }

      expect(run(6), run(6));
      expect(run(6), isNot(run(7)));
    });

    test('the Granata comes only when it is rolled', () {
      var with_ = 0, without = 0;
      final rng = Random(2);
      for (var i = 0; i < 400; i++) {
        Tenkovi.offer(rng).contains(TenkoviShell.grenade) ? with_++ : without++;
      }
      expect(with_, greaterThan(0));
      expect(without, greaterThan(with_));
    });

    test('bomblets and sparks are never offered', () {
      expect(Tenkovi.offerable, isNot(contains(TenkoviShell.bomblet)));
      expect(Tenkovi.offerable, isNot(contains(TenkoviShell.spark)));
    });
  });

  group('rarity', () {
    test('Atomska is legendary; every tier has a weapon', () {
      expect(Tenkovi.rarity(TenkoviShell.nuke), TenkoviRarity.legendary);
      expect({for (final s in Tenkovi.offerable) Tenkovi.rarity(s)}, TenkoviRarity.values.toSet());
    });

    test('cards come at about the tier odds (55 / 28 / 14 / 3 %)', () {
      final n = <TenkoviRarity, int>{};
      final rng = Random(5);
      for (var i = 0; i < 10000; i++) {
        for (final s in Tenkovi.offer(rng)) {
          n.update(Tenkovi.rarity(s), (v) => v + 1, ifAbsent: () => 1);
        }
      }
      for (final tier in TenkoviRarity.values) {
        // Three different cards: a tier with few weapons can't fill an offer twice,
        // so the shares bend a little from the odds.
        expect(n[tier]! / 30000 * 100, closeTo(Tenkovi.rarityOdds[tier]!, 4), reason: '$tier: $n');
      }
    });
  });

  group('Granata burst', () {
    test('3 weak grenades, one right after another, landing in a short row', () {
      final r = _flat();
      _offer(r, 0, TenkoviShell.grenade);
      r.submit(0, const TenkoviAim(45, 60, TenkoviShell.grenade));
      final ev = r.fire({0});
      expect(ev.whereType<TkFired>().length, 1, reason: 'one Pucaj, one sound');
      expect(r.projectiles.length, 3);
      final blasts = _run(r).whereType<TkBlast>().toList();
      expect(blasts.length, 3);
      final xs = [for (final b in blasts) b.x]..sort();
      expect(xs.last - xs.first, inInclusiveRange(20, 150), reason: 'a short row: $xs');
      expect(Tenkovi.blast(TenkoviShell.grenade).$2, lessThanOrEqualTo(25), reason: 'well under the old 50');
    });

    test('the three leave one after another, not at once', () {
      final r = _flat();
      _offer(r, 0, TenkoviShell.grenade);
      r.submit(0, const TenkoviAim(45, 60, TenkoviShell.grenade));
      r.fire({0});
      final start = [for (final p in r.projectiles) (p.x, p.y)];
      expect(start.toSet().length, 1, reason: 'all at the barrel');
      r.tick();
      final moved = r.projectiles.where((p) => (p.x, p.y) != start.first).length;
      expect(moved, 1);
    });

    test('three direct hits together are still about one old Granata', () {
      final r = _flat(xs: [400, 1200]);
      final b = r.tank(1);
      for (var i = 0; i < 3; i++) {
        r.projectiles.add(TenkoviShot(0, TenkoviShell.grenade, b.fx, b.y + 13, 0, -900));
      }
      _run(r);
      expect(Tenkovi.maxHp - b.hp, 3 * Tenkovi.blast(TenkoviShell.grenade).$2);
      expect(Tenkovi.maxHp - b.hp, lessThanOrEqualTo(75));
    });
  });
}
