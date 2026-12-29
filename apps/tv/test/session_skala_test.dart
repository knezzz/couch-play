import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/packs/party_packs.dart';
import 'package:tv/session/session.dart';
import 'package:tv/session/skala_match.dart';
import 'package:tv/strings.dart';

import 'session_test.dart' show FakePeer, join;

/// Task 70: Skala inside the Session.
void main() {
  late Session s;
  late List<FakePeer> ps;

  void setUpSession(int n, {bool packs = true}) {
    s = Session(random: Random(1), clock: () => Duration.zero);
    if (packs) s.skalaPacks = [SkalaPack('one', 'T', [for (var i = 0; i < 10; i++) SkalaScale('l$i', 'r$i')])];
    ps = [for (var i = 0; i < n; i++) join(s, 'P$i', token: 't$i')];
  }

  int idOf(FakePeer p) => p.sent.whereType<Welcome>().first.playerId;

  FakePeer giverPeer() => ps.firstWhere((p) => idOf(p) == s.skala!.giverId);

  testWidgets('the bundled packs load', (t) async {
    final packs = await loadSkalaPacks(rootBundle);
    expect(packs, isNotEmpty);
    expect(packs.every((p) => p.scales.length >= 12), isTrue);
  });

  test('3 players, a pack; 2 is refused', () {
    setUpSession(2);
    ps[0].say(const StartGame(GameKind.skala, null));
    expect(s.phase, Phase.lobby);
    s.dispose();
    setUpSession(3, packs: false);
    ps[0].say(const StartGame(GameKind.skala, null));
    expect(ps[0].last<ErrorMsg>()!.message, Strings.packUnavailable);
    s.dispose();
    setUpSession(3);
    ps[0].say(const StartGame(GameKind.skala, null));
    expect(s.phase, Phase.skala);
    s.dispose();
  });

  test('a clue and guesses from phones reach the match; only the giver\'s phone got the target', () {
    setUpSession(3);
    ps[0].say(const StartGame(GameKind.skala, null));
    final m = s.skala!;
    final g = giverPeer();
    final target = g.sent.whereType<SkalaAsk>().last.target!;
    for (final p in ps.where((p) => p != g)) {
      expect(p.sent.whereType<SkalaAsk>().every((a) => a.target == null), isTrue);
    }
    ps.firstWhere((p) => p != g).say(const SkalaClue('nije on')); // not the giver
    expect(m.stage.name, 'clue');
    g.say(const SkalaClue('toplo'));
    expect(m.stage.name, 'guess');
    expect(m.clue, 'toplo');
    final o = ps.where((p) => p != g).toList();
    o[0].say(SkalaGuess(target));
    expect(m.guessed, {idOf(o[0])});
    o[1].say(SkalaGuess(target));
    expect(m.stage.name, 'reveal');
    expect(o[0].sent.whereType<SkalaResult>().single.points, 3);
    s.dispose();
  });

  test('a reload gets the open round again, the giver with the target', () async {
    setUpSession(3);
    ps[0].say(const StartGame(GameKind.skala, null));
    final g = giverPeer();
    final target = g.sent.whereType<SkalaAsk>().last.target!;
    final gi = ps.indexOf(g);
    await g.drop();
    final again = join(s, 'P$gi', token: 't$gi');
    expect(again.sent.whereType<SkalaAsk>().last.target, target);
    s.dispose();
  });

  test('the host kicking the giver ends the round at once; the guesser kick does not', () {
    setUpSession(4);
    ps[0].say(const StartGame(GameKind.skala, null));
    final giver = s.skala!.giverId;
    final host = ps.first;
    final other = ps.firstWhere((p) => idOf(p) != giver && idOf(p) != idOf(host));
    host.say(Kick(idOf(other)));
    expect(s.skala!.stage, SkalaStageTv.clue, reason: 'a kicked guesser does not end the clue step');
    expect(giver, isNot(idOf(host)), reason: 'the host cannot kick themself; pick another seed if this ever fails');
    host.say(Kick(giver));
    expect(s.skala!.stage, SkalaStageTv.reveal);
    s.dispose();
  });
}
