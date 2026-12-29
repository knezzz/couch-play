import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/session/session.dart';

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
}
