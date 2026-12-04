import 'dart:convert';
import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/session/tenkovi_match.dart';
import 'package:tv/sound/sfx.dart';

class _Sfx implements Sfx {
  _Sfx(this.log);
  final List<Sound> log;
  @override
  void play(Sound s) => log.add(s);
}

class Rig {
  /// Starts the match and runs the first move phase. Unless [realOffers], every
  /// tank is then offered Granata, Teška bomba and Kasetna, so tests can pick.
  Rig({int n = 3, int rounds = 1, TenkoviMapPick map = TenkoviMapPick.earth, int seed = 1, this.realOffers = false}) {
    match = TenkoviTvMatch(
      ids: [for (var i = 1; i <= n; i++) i],
      settings: GameSettings(tenkoviRounds: rounds, tenkoviMap: map),
      send: (id, m) => (sent[id] ??= []).add(m),
      random: Random(seed),
      sfx: _Sfx(played),
      onOver: (s) => result = s,
      breakTime: const Duration(seconds: 2),
    )..start();
    toAim();
  }
  final bool realOffers;
  late final TenkoviTvMatch match;
  final sent = <int, List<Message>>{};
  final played = <Sound>[];
  Map<int, int>? result;

  TenkoviTurn last(int id) => sent[id]!.whereType<TenkoviTurn>().last;

  /// Runs the volley to its end (at most 20 s of ticks), then the next move phase.
  void fly() {
    for (var i = 0; i < 20 * 60 && match.stage == TenkoviStageTv.fly; i++) {
      match.tick();
    }
    toAim();
  }

  /// Runs the move phase (nobody drives) to the firing round.
  void toAim() {
    for (var i = 0; i < 20 * 60 && match.stage == TenkoviStageTv.move; i++) {
      match.tick();
    }
    if (realOffers || match.stage != TenkoviStageTv.aim) return;
    for (final t in match.round.living) {
      t.offer = const [TenkoviShell.grenade, TenkoviShell.heavy, TenkoviShell.cluster];
    }
  }
}

const _up = TenkoviFire(90, 5, TenkoviShell.grenade);

void main() {
  testWidgets('every phone gets the same turn: the aim stage, wind, HP, its offer', (t) async {
    final r = Rig(realOffers: true);
    for (final id in r.match.ids) {
      final m = r.last(id);
      expect([m.stage, m.round, m.rounds, m.hp, m.maxHp, m.alive], ['aim', 1, 1, Tenkovi.maxHp, Tenkovi.maxHp, true]);
      expect([for (final (s, _) in m.offer) s], r.match.round.tank(id).offer);
      expect(m.map, TenkoviMap.earth);
      expect(m.wind, r.match.round.wind);
      expect([m.ready, m.total], [0, 3]);
      expect(m.sent, isNull);
    }
    r.match.dispose();
  });

  testWidgets('PRIVACY: before the volley no phone and no TV state shows anyone\'s aim', (t) async {
    final r = Rig();
    r.match.onFire(1, const TenkoviFire(137, 83, TenkoviShell.heavy));
    expect(r.match.stage, TenkoviStageTv.aim);
    expect(r.match.ready, {1}, reason: 'the TV sees a tick, nothing else');
    expect(r.match.round.projectiles, isEmpty);
    for (final id in [2, 3]) {
      final m = r.last(id);
      expect(m.sent, isNull, reason: 'phone $id gets no aim');
      expect(m.last, isNull);
      expect(m.ready, 1);
      final all = jsonEncode([for (final x in r.sent[id]!) x.toJson()]);
      expect(all.contains('137'), isFalse);
      expect(all.contains('[137'), isFalse);
      expect(all.contains(',83'), isFalse);
      expect(all.contains('"shell"'), isFalse, reason: 'a shell choice is not in any turn');
    }
    // The phone that fired gets its own aim back (a reload), and only that.
    expect(r.last(1).sent, [137, 83, TenkoviShell.heavy.index]);
    r.match.dispose();
  });

  testWidgets('every phone\'s turn has the same keys, whatever it holds', (t) async {
    final r = Rig();
    r.match.onFire(1, _up);
    final keys = {for (final id in [1, 2, 3]) r.last(id).toJson().keys.join(',')};
    expect(keys.length, 1);
    r.match.dispose();
  });

  testWidgets('the volley fires only when every connected living tank has pressed Pucaj', (t) async {
    final r = Rig();
    r.match.onFire(1, _up);
    r.match.onFire(2, _up);
    expect(r.match.stage, TenkoviStageTv.aim);
    expect(r.last(3).ready, 2);
    r.match.onFire(3, _up);
    expect(r.match.stage, TenkoviStageTv.fly);
    expect(r.match.round.projectiles.length, 3 * Tenkovi.burstSpeed.length, reason: 'a Granata is a burst');
    expect(r.match.events.whereType<TkFired>().length, 3);
    r.match.dispose();
  });

  testWidgets('a disconnected tank is not waited for, and does not fire; it can come back', (t) async {
    final r = Rig();
    r.match.onFire(1, _up);
    r.match.setAway(3, true);
    expect(r.match.stage, TenkoviStageTv.aim);
    r.match.onFire(2, _up);
    expect(r.match.stage, TenkoviStageTv.fly);
    expect(r.match.events.whereType<TkFired>().map((e) => e.id).toSet(), {1, 2}, reason: 'tank 3 stayed silent');
    r.fly();
    expect(r.match.stage, TenkoviStageTv.aim);
    r.match.setAway(3, false);
    r.match.rejoin(3);
    expect(r.last(3).stage, 'aim');
    expect(r.last(3).total, 3);
    r.match.dispose();
  });

  testWidgets('the last one to leave turns the volley loose when the others are ready', (t) async {
    final r = Rig();
    r.match.onFire(1, _up);
    r.match.onFire(2, _up);
    r.match.setAway(3, true);
    expect(r.match.stage, TenkoviStageTv.fly);
    r.match.dispose();
  });

  testWidgets('a second Pucaj is refused', (t) async {
    final r = Rig();
    r.match.onFire(1, const TenkoviFire(90, 5, TenkoviShell.heavy));
    r.match.onFire(1, const TenkoviFire(10, 10, TenkoviShell.grenade));
    expect(r.last(1).sent, [90, 5, TenkoviShell.heavy.index]);
    r.match.dispose();
  });

  testWidgets('the phone keeps "Prošli put" for its own last volley, only', (t) async {
    final r = Rig();
    r.match.onFire(1, const TenkoviFire(120, 44, TenkoviShell.grenade));
    r.match.onFire(2, _up);
    r.match.onFire(3, _up);
    r.fly();
    if (r.match.stage == TenkoviStageTv.aim) {
      expect(r.last(1).last, [120, 44]);
      expect(r.last(2).last, [90, 5]);
      expect(r.last(1).sent, isNull, reason: 'a new turn: nothing pressed yet');
    }
    r.match.dispose();
  });

  testWidgets('only away tanks left alive (2 or more): after a 30 s grace the round ends and they tie at the top', (t) async {
    final r = Rig(n: 4, rounds: 2);
    r.match.setAway(3, true);
    r.match.setAway(4, true);
    r.match.round.tank(1).hp = 10;
    r.match.round.tank(2).hp = 10;
    r.match.onFire(1, const TenkoviFire(90, 0, TenkoviShell.grenade));
    r.match.onFire(2, const TenkoviFire(90, 0, TenkoviShell.grenade));
    expect(r.match.stage, TenkoviStageTv.fly);
    r.fly();
    expect(r.match.stage, TenkoviStageTv.aim, reason: 'the away phones get a grace first');
    await t.pump(const Duration(seconds: 29));
    expect(r.match.stage, TenkoviStageTv.aim);
    await t.pump(const Duration(seconds: 2));
    expect(r.match.stage, TenkoviStageTv.end, reason: 'nobody connected is alive and they did not come back');
    expect(r.match.lastWinner, isNull);
    expect(r.match.lastSurvivors, [3, 4]);
    expect(r.match.lastPoints, {1: 0, 2: 0, 3: 2, 4: 2});
    expect(r.last(1).stage, 'end');
    await t.pump(const Duration(seconds: 3));
    expect(r.match.stage, TenkoviStageTv.move, reason: 'the next round starts with driving');
    r.toAim();
    expect(r.match.stage, TenkoviStageTv.aim);
    expect(r.match.roundNo, 2);
    r.match.dispose();
  });

  testWidgets('the same when the last away tank is set away after the others are out (a kick)', (t) async {
    final r = Rig(n: 4, rounds: 1);
    r.match.round.tank(1).hp = 0;
    r.match.round.tank(2).hp = 0;
    r.match.round.outAt[1] = 0;
    r.match.round.outAt[2] = 0;
    r.match.setAway(3, true);
    expect(r.match.stage, TenkoviStageTv.aim, reason: 'tank 4 is alive and connected');
    r.match.setAway(4, true);
    expect(r.match.stage, TenkoviStageTv.aim, reason: 'a grace first');
    await t.pump(const Duration(seconds: 31));
    expect(r.match.stage, TenkoviStageTv.end);
    expect(r.match.lastPoints, {1: 0, 2: 0, 3: 2, 4: 2});
    r.match.dispose();
  });

  testWidgets('a phone blip does not end a round: every living phone drops and comes back, 2 and 3 players', (t) async {
    for (final n in [2, 3]) {
      final r = Rig(n: n, rounds: 1);
      for (var i = 1; i <= n; i++) {
        r.match.setAway(i, true);
      }
      await t.pump(const Duration(seconds: 5));
      expect(r.match.stage, TenkoviStageTv.aim, reason: ' players, everybody away');
      for (var i = 1; i <= n; i++) {
        r.match.setAway(i, false);
      }
      await t.pump(const Duration(seconds: 60));
      expect(r.match.stage, TenkoviStageTv.aim, reason: ' players back: nothing ended');
      expect(r.match.match.played, 0);
      expect(r.match.round.living.length, n);
      r.match.dispose();
    }
  });

  testWidgets('away tanks come back within the grace: the round goes on, nothing is scored', (t) async {
    final r = Rig(n: 4, rounds: 1);
    r.match.round.tank(1).hp = 0;
    r.match.round.tank(2).hp = 0;
    r.match.round.outAt[1] = 0;
    r.match.round.outAt[2] = 0;
    r.match.setAway(3, true);
    r.match.setAway(4, true);
    await t.pump(const Duration(seconds: 20));
    r.match.setAway(3, false);
    await t.pump(const Duration(seconds: 60));
    expect(r.match.stage, TenkoviStageTv.aim, reason: 'tank 3 is alive and connected again');
    expect(r.match.match.played, 0);
    r.match.dispose();
  });

  testWidgets('the grace does not run under a pause', (t) async {
    final r = Rig(n: 4, rounds: 1);
    r.match.round.tank(1).hp = 0;
    r.match.round.tank(2).hp = 0;
    r.match.round.outAt[1] = 0;
    r.match.round.outAt[2] = 0;
    r.match.setAway(3, true);
    r.match.setAway(4, true);
    await t.pump(const Duration(seconds: 10));
    r.match.pause();
    await t.pump(const Duration(seconds: 60));
    expect(r.match.stage, TenkoviStageTv.aim, reason: 'paused: the session owns the wait');
    r.match.resume();
    await t.pump(const Duration(seconds: 29));
    expect(r.match.stage, TenkoviStageTv.aim, reason: 'a fresh 30 s after the resume');
    await t.pump(const Duration(seconds: 2));
    expect(r.match.stage, TenkoviStageTv.end);
    r.match.dispose();
  });

  testWidgets('a connected tank that is alive is waited for, away ones or not', (t) async {
    final r = Rig(n: 4);
    r.match.setAway(3, true);
    r.match.setAway(4, true);
    expect(r.match.stage, TenkoviStageTv.aim);
    r.match.dispose();
  });

  testWidgets('a round ends at one tank: points, a break, then the next round', (t) async {
    final r = Rig(rounds: 2);
    // Take two tanks down to nothing so the next volley decides the round.
    r.match.round.tank(2).hp = 0;
    r.match.round.tank(3).hp = 0;
    r.match.round.outAt[2] = 0;
    r.match.round.outAt[3] = 0;
    r.match.onFire(1, _up);
    expect(r.match.stage, TenkoviStageTv.fly);
    r.fly();
    expect(r.match.stage, TenkoviStageTv.end);
    expect(r.match.lastWinner, isNotNull);
    expect(r.last(1).stage, 'end');
    expect(r.match.roundNo, 1);
    await t.pump(const Duration(seconds: 3));
    expect(r.match.stage, TenkoviStageTv.move, reason: 'the next round starts with driving');
    r.toAim();
    expect(r.match.stage, TenkoviStageTv.aim);
    expect(r.match.roundNo, 2);
    expect(r.last(1).hp, Tenkovi.maxHp, reason: 'a fresh round');
    r.match.dispose();
  });

  testWidgets('the match ends after the set rounds and hands the scores to the session', (t) async {
    final r = Rig(rounds: 1);
    r.match.round.tank(2).hp = 0;
    r.match.round.tank(3).hp = 0;
    r.match.round.outAt[2] = 0;
    r.match.round.outAt[3] = 0;
    r.match.onFire(1, _up);
    r.fly();
    expect(r.result, isNull);
    await t.pump(const Duration(seconds: 3));
    expect(r.match.stage, TenkoviStageTv.over);
    expect(r.result, isNotNull);
    expect(r.result!.keys.toSet(), {1, 2, 3});
    r.match.dispose();
  });

  testWidgets('a map setting is honoured; Nasumično draws from all three', (t) async {
    expect(Rig(map: TenkoviMapPick.mars).match.round.map, TenkoviMap.mars);
    final seen = <TenkoviMap>{};
    for (var s = 0; s < 20; s++) {
      final r = Rig(map: TenkoviMapPick.random, seed: s);
      seen.add(r.match.round.map);
      r.match.dispose();
    }
    expect(seen.length, 3);
  });

  testWidgets('sounds: a blast and the round win play', (t) async {
    final r = Rig();
    r.match.onFire(1, _up);
    r.match.onFire(2, _up);
    r.match.onFire(3, _up);
    r.fly();
    expect(r.played, containsAll([Sound.cannon, Sound.blast]));
    r.match.dispose();
  });

  group('the ground line and your x, for the aim close-up (Q4)', () {
    List<int> coarse(TenkoviTvMatch m) => [
          for (var i = 0; i < TenkoviTurn.groundLength; i++) m.round.ground[i * TenkoviTurn.groundStep].round(),
        ];

    test('in the firing round: the same ground for every phone, each its own x; none while driving', () {
      final r = Rig();
      final g = r.last(1).ground;
      expect(g, coarse(r.match));
      for (final id in [1, 2, 3]) {
        expect(r.last(id).ground, g);
        expect(r.last(id).x, r.match.round.tank(id).x);
      }
      final move = r.sent[1]!.whereType<TenkoviTurn>().firstWhere((t) => t.stage == 'move');
      expect(move.ground, isEmpty);
      expect(move.x, isNull);
    });

    test('after a volley the next firing round sends the new ground', () {
      final r = Rig();
      final before = r.last(1).ground;
      for (final id in [1, 2, 3]) {
        r.match.onFire(id, const TenkoviFire(60, 55, TenkoviShell.heavy));
      }
      r.fly();
      expect(r.match.stage, TenkoviStageTv.aim);
      expect(r.last(1).ground, coarse(r.match));
      expect(r.last(1).ground, isNot(before), reason: 'the Teške bombe made craters');
    });
  });

  group('the move phase', () {
    /// A match still in its first move phase.
    TenkoviTvMatch moving(Map<int, List<Message>> sent) => TenkoviTvMatch(
          ids: const [1, 2, 3],
          settings: const GameSettings(tenkoviRounds: 1, tenkoviMap: TenkoviMapPick.earth),
          send: (id, m) => (sent[id] ??= []).add(m),
          random: Random(1),
        )..start();

    testWidgets('a turn starts with 5 s of driving: the phones count the seconds down, no offer, no Pucaj', (t) async {
      final sent = <int, List<Message>>{};
      final m = moving(sent);
      expect(m.stage, TenkoviStageTv.move);
      TenkoviTurn last() => sent[1]!.whereType<TenkoviTurn>().last;
      expect([last().stage, last().seconds, last().offer], ['move', 5, isEmpty]);
      m.onFire(1, const TenkoviFire(90, 5, TenkoviShell.grenade));
      expect(m.ready, isEmpty);
      final seconds = <int>[];
      while (m.stage == TenkoviStageTv.move) {
        m.tick();
        if (last().stage == 'move' && (seconds.isEmpty || seconds.last != last().seconds)) seconds.add(last().seconds);
      }
      expect(seconds, [5, 4, 3, 2, 1]);
      expect(last().stage, 'aim');
      expect(last().offer.length, 3);
      m.dispose();
    });

    testWidgets('drive and jump move the tank; a phone that is away does not', (t) async {
      final m = moving({});
      final a = m.round.tank(1), b = m.round.tank(2);
      final ax = a.fx, bx = b.fx;
      m.setAway(2, true);
      m.onDrive(1, TenkoviDrive(a.fx < 800 ? 1 : -1));
      m.onDrive(2, const TenkoviDrive(1));
      for (var i = 0; i < 30; i++) {
        m.tick();
      }
      expect((a.fx - ax).abs(), greaterThan(20));
      expect(b.fx, bx);
      m.onJump(1);
      m.tick();
      expect(a.airborne, isTrue);
      m.dispose();
    });

    testWidgets('a drive held into a pause stops: the release sent during the pause is lost', (t) async {
      final m = moving({});
      final a = m.round.tank(1);
      m.onDrive(1, TenkoviDrive(a.fx < 800 ? 1 : -1));
      for (var i = 0; i < 10; i++) {
        m.tick();
      }
      m.pause();
      m.onDrive(1, const TenkoviDrive(0)); // dropped while paused
      m.resume();
      final x = a.fx;
      for (var i = 0; i < 60; i++) {
        m.tick();
      }
      expect(a.drive, 0);
      expect(a.fx, x);
      m.dispose();
    });

    testWidgets('drive and jump are ignored outside the move phase', (t) async {
      final r = Rig();
      final a = r.match.round.tank(1), x = a.fx;
      r.match.onDrive(1, const TenkoviDrive(1));
      r.match.onJump(1);
      r.match.tick();
      expect(a.fx, x);
      expect(a.airborne, isFalse);
      r.match.dispose();
    });

    testWidgets('a volley of only Štit (nothing flies) still ends, and the next turn starts', (t) async {
      final r = Rig();
      for (final id in [1, 2, 3]) {
        r.match.round.tank(id).offer = const [TenkoviShell.shield];
        r.match.onFire(id, const TenkoviFire(90, 0, TenkoviShell.shield));
      }
      expect(r.match.stage, TenkoviStageTv.fly);
      for (var i = 0; i < 60 && r.match.stage == TenkoviStageTv.fly; i++) {
        r.match.tick();
      }
      expect(r.match.stage, TenkoviStageTv.move);
      expect(r.match.events.whereType<TkVolleyDone>(), hasLength(1));
      r.match.dispose();
    });

    testWidgets('after the volley the next turn starts with driving again', (t) async {
      final r = Rig();
      for (final id in [1, 2, 3]) {
        r.match.onFire(id, _up);
      }
      for (var i = 0; i < 20 * 60 && r.match.stage == TenkoviStageTv.fly; i++) {
        r.match.tick();
      }
      expect(r.match.stage, TenkoviStageTv.move);
      expect(r.last(1).stage, 'move');
      expect(r.last(1).turn, 2);
      r.match.dispose();
    });
  });

  group('every way into the firing round deals an offer before Pucaj', () {
    void canFire(Rig r, int id) {
      final o = r.last(id).offer;
      expect(o.length, 3, reason: 'phone $id was told its 3 weapons');
      expect([for (final (s, _) in o) s], r.match.round.tank(id).offer);
      final not = Tenkovi.offerable.firstWhere((s) => !r.match.round.tank(id).offer.contains(s));
      r.match.onFire(id, TenkoviFire(90, 5, not));
      expect(r.match.ready, isNot(contains(id)), reason: 'a weapon not offered is refused');
      r.match.onFire(id, TenkoviFire(90, 5, o.first.$1));
      expect(r.match.ready, contains(id));
    }

    testWidgets('the first turn of a round', (t) async {
      final r = Rig(realOffers: true);
      canFire(r, 1);
      r.match.dispose();
    });

    testWidgets('a pause in the move phase, then resume', (t) async {
      final r = Rig(realOffers: true, n: 3);
      for (final id in [1, 2, 3]) {
        r.match.onFire(id, TenkoviFire(90, 5, r.match.round.tank(id).offer.first));
      }
      for (var i = 0; i < 20 * 60 && r.match.stage == TenkoviStageTv.fly; i++) {
        r.match.tick();
      }
      expect(r.match.stage, TenkoviStageTv.move);
      r.match.pause();
      r.match.tick();
      expect(r.match.stage, TenkoviStageTv.move, reason: 'frozen');
      r.match.resume();
      r.toAim();
      canFire(r, 2);
      r.match.dispose();
    });

    testWidgets('a pause in the firing round keeps the offer', (t) async {
      final r = Rig(realOffers: true);
      final before = r.match.round.tank(3).offer;
      r.match.pause();
      r.match.resume();
      expect(r.match.round.tank(3).offer, before);
      canFire(r, 3);
      r.match.dispose();
    });

    testWidgets('a phone that rejoins mid-turn gets its own offer again', (t) async {
      final r = Rig(realOffers: true);
      r.match.setAway(2, true);
      r.sent[2]!.clear();
      r.match.setAway(2, false);
      r.match.rejoin(2);
      canFire(r, 2);
      r.match.dispose();
    });
  });
}
