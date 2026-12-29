import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/session/session.dart';
import 'package:tv/session/tenkovi_match.dart';
import 'package:tv/sound/sfx.dart';

import 'session_test.dart' show FakePeer, join;

void main() {
  test('a player kicked during the game wins no award; the next best does', () {
    final s = Session(random: Random(1), clock: () => Duration.zero);
    final ps = <FakePeer>[for (var i = 0; i < 3; i++) join(s, 'P$i', token: 't$i')];
    int idOf(FakePeer p) => p.sent.whereType<Welcome>().first.playerId;
    final a = idOf(ps[0]), b = idOf(ps[1]), c = idOf(ps[2]);
    ps[0].say(Kick(c));
    s.finishGame({a: 10, b: 20, c: 30}, game: 'Koliko?', kind: GameKind.koliko, stats: {
      'exact': {a: 1, b: 2, c: 5}, // c is the best but was kicked
      'closest': {a: 4, c: 9},
    });
    expect(s.awards.map((x) => (x.id, x.playerId)), [('koliko-exact', b), ('koliko-closest', a)]);
    expect(ps[0].last<Results>()!.awards, s.awards);
    s.dispose();
  });

  testWidgets('Curve: the longest time alive in a round reaches a player who is not first by score', (t) async {
    final s = Session(random: Random(1));
    final ps = [join(s, 'Ana', token: 'ta'), join(s, 'Ben', token: 'tb'), join(s, 'Cva', token: 'tc')];
    ps[0].say(const StartGame(GameKind.curve, null));
    await t.pump();
    final id = [for (final p in ps) p.sent.whereType<Welcome>().first.playerId];
    final sim = s.sim!;
    for (var i = 0; i < 60 * 300 && !sim.roundOver; i++) {
      sim.tick();
    }
    final lived = sim.awardStats['survival']!; // by colour 0..2, same order as ps
    final most = lived.values.reduce((x, y) => x > y ? x : y);
    final first = lived.entries.firstWhere((e) => e.value < most, orElse: () => fail('all lived equally long: $lived')).key;
    s.finishGame({for (var c = 0; c < 3; c++) id[c]: c == first ? 9 : 1}); // the shortest-lived is first by score
    expect(s.placements.first.playerId, id[first]);
    final award = s.awards.where((x) => x.id == 'curve-survival').single;
    expect(award.playerId, isNot(id[first]));
    expect(award.value, most);
    s.dispose();
  });

  test('Ideja: the best single round wins the award, not the one first by score', () {
    final s = Session(random: Random(1));
    final ps = <FakePeer>[for (var i = 0; i < 3; i++) join(s, 'P$i', token: 't$i')];
    final id = [for (final p in ps) p.sent.whereType<Welcome>().first.playerId];
    s.finishGame({id[0]: 20, id[1]: 9, id[2]: 8}, game: 'Ideja', kind: GameKind.ideja, stats: {
      'millions': {id[0]: 3, id[1]: 5},
    });
    expect(s.placements.first.playerId, id[0]);
    expect(s.awards.single, Award('ideja-millions', id[1], 5));
    s.dispose();
  });

  testWidgets('Sumo: knock-outs by sim id reach the right player', (t) async {
    final s = Session(random: Random(1));
    final a = join(s, 'Ana', token: 'ta'), b = join(s, 'Ben', token: 'tb');
    a.say(const StartGame(GameKind.sumo, null));
    await t.pump();
    final aid = a.sent.whereType<Welcome>().first.playerId, bid = b.sent.whereType<Welcome>().first.playerId;
    final sim = s.sumo!;
    sim.place(1, 430, 0);
    sim.place(0, 380, 0);
    sim.setVelocity(0, 300, 0);
    for (var i = 0; i < 400 && !sim.roundOver; i++) {
      sim.tick();
    }
    s.finishGame({aid: 2, bid: 1});
    expect(s.awards.map((x) => (x.id, x.playerId, x.value)), [('sumo-knock', aid, 1)]);
    s.dispose();
  });

  test('Tenkovi: hits on others and hits taken; hitting yourself counts for neither', () {
    final m = TenkoviTvMatch(
      ids: [1, 2, 3],
      settings: const GameSettings(),
      send: (_, __) {},
      random: Random(1),
      sfx: _Quiet(),
      breakTime: const Duration(seconds: 2),
    )..start();
    m.countHurts([TkHurt(2, 30, 1), TkHurt(3, 20, 1), TkHurt(3, 20, 2), TkHurt(1, 10, 1)]);
    expect(m.awardStats['hits'], {1: 2, 2: 1});
    expect(m.awardStats['taken'], {2: 1, 3: 2});
    final a = pickAwards(GameKind.tenkovi, m.awardStats, {1: 5, 2: 9, 3: 1});
    expect(a.map((x) => (x.id, x.playerId)), [('tenkovi-hits', 1), ('tenkovi-taken', 3)]);
    m.dispose();
  });
}

class _Quiet implements Sfx {
  @override
  void play(Sound s) {}
}
