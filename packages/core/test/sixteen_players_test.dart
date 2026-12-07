import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

/// Task 63: a group of up to 16 can play every game.
List<int> ids(int n) => [for (var i = 1; i <= n; i++) i];

void main() {
  final words = ObjasniPack('o', 'O', [for (var i = 0; i < 100; i++) 'r$i']);
  final uljez = UljezPack('u', 'U', [for (var i = 0; i < 4; i++) WordPair('a$i', 'b$i')]);
  final blef = BlefPack('b', 'B', [for (var i = 0; i < 10; i++) BlefQuestion('q$i', 'a$i', 's')]);
  final tkobi = TkobiPack('t', 'T', [for (var i = 0; i < 30; i++) 'p$i']);
  final koliko = KolikoPack('k', 'K', [for (var i = 0; i < 15; i++) KolikoQuestion('q$i', i + 1.0, '', null, 's')]);
  final problems = IdejaProblemPack('p', 'P', [for (var i = 0; i < 60; i++) 'p$i']);
  final ideaWords = IdejaWordPack('w', 'W', [for (var i = 0; i < 150; i++) 'w$i']);

  test('every game takes 16 players and refuses 17', () {
    final games = <String, Object Function(int)>{
      'Objasni': (n) => ObjasniGame(ids(n), words),
      'Uljez': (n) => UljezGame(ids(n), uljez),
      'Blef': (n) => BlefGame(ids(n), blef),
      'Tko bi?': (n) => TkobiGame(ids(n), tkobi),
      'Koliko?': (n) => KolikoGame(ids(n), koliko),
      'Ideja': (n) => IdejaGame(ids(n), problems, ideaWords),
    };
    games.forEach((name, make) {
      expect(() => make(16), returnsNormally, reason: name);
      expect(() => make(17), throwsArgumentError, reason: name);
    });
  });

  test('16 colours, the first 8 unchanged, then the board\'s 8', () {
    expect([for (final c in playerColors) c.toARGB32()], [
      0xFFFF4D6D, 0xFFFFB020, 0xFF2ECC71, 0xFF22B8F0, 0xFF9B5CFF, 0xFFFF7AD9, 0xFFF5E94B, 0xFFFF7A2F, //
      0xFFF4F4F8, 0xFFA8E03A, 0xFF12C9B0, 0xFFC8935A, 0xFFC3B1FF, 0xFF8A96B4, 0xFFD7263D, 0xFF3D6BFF,
    ]);
  });

  test('Vukodlak: 1 werewolf for 5-6, 2 for 7-10, 3 for 11-16, the special cap holds', () {
    expect([for (var n = 5; n <= 16; n++) wolfCount(n)], [1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 3, 3]);
    for (var seed = 0; seed < 50; seed++) {
      for (var n = 11; n <= 16; n++) {
        final r = drawRoles(n, WolfRole.values.toSet(), Random(seed));
        expect(r.length, n);
        expect(r.where((x) => x.isWolf).length, 3);
        final special = r.where(wolfSpecials.contains).toList();
        expect(special.length, min(n - 5, wolfSpecials.length));
        expect(special.toSet().length, special.length);
        expect(r.where((x) => x == WolfRole.alpha).length, lessThan(2));
        expect(r.where((x) => x == WolfRole.lone).length, lessThan(2));
      }
    }
    // the night sum is as long as the player list
    for (var seed = 0; seed < 200; seed++) {
      expect(NightSum.draw(Random(seed), count: 16).answers.toSet().length, 16);
    }
  });

  test('Uljez: 1 impostor for 3-6; 1 or 2 for 7-10; 2 or 3 for 11-16', () {
    for (var n = 3; n <= 16; n++) {
      final (lo, hi) = n <= 6 ? (1, 1) : (n <= 10 ? (1, 2) : (2, 3));
      for (var wanted = 0; wanted <= 4; wanted++) {
        final want = wanted.clamp(lo, hi);
        expect(uljezImpostorCount(n, wanted), want, reason: '$n players, $wanted asked');
        final g = UljezGame(ids(n), uljez, impostors: wanted, random: Random(1));
        expect(g.impostorCount, want);
        expect(ids(n).where(g.isImpostor).length, want);
        expect(g.votesLeft, want);
      }
    }
    expect(const GameSettings(uljezImpostors: 3).clamped().uljezImpostors, 3);
  });

  test('Objasni: two teams of 8', () {
    final g = ObjasniGame(ids(16), words, random: Random(1));
    expect([g.teamMembers(0).length, g.teamMembers(1).length], [8, 8]);
  });

  test('16 start without touching: Sumo, Curve, Tenkovi', () {
    for (var seed = 0; seed < 100; seed++) {
      for (var n = 2; n <= 16; n++) {
        final sumo = SumoSim(ids(n), random: Random(seed));
        final curve = CurveSim(ids(n), random: Random(seed));
        final tanks = TenkoviRound(ids(n), TenkoviMap.earth, Random(seed)).tanks;
        double closest(List<(double, double)> at) => [
              for (var i = 0; i < at.length; i++)
                for (var j = i + 1; j < at.length; j++)
                  sqrt(pow(at[i].$1 - at[j].$1, 2) + pow(at[i].$2 - at[j].$2, 2))
            ].reduce(min);
        expect(closest([for (final w in sumo.heads) (w.x, w.y)]),
            greaterThanOrEqualTo(2 * sumo.config.wrestlerRadius), reason: 'sumo $n seed $seed');
        expect(closest([for (final h in curve.heads) (h.x, h.y)]), greaterThanOrEqualTo(100), reason: 'curve $n seed $seed');
        expect(closest([for (final t in tanks) (t.fx, t.y)]), greaterThanOrEqualTo(2 * Tenkovi.tankR), reason: 'tanks $n');
      }
    }
  });
}
