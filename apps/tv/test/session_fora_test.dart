import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/packs/party_packs.dart';
import 'package:tv/session/party_text.dart';
import 'package:tv/session/session.dart';
import 'package:tv/strings.dart';

import 'session_test.dart' show FakePeer, join;

ForaPack pack() => ForaPack('p', 'P', [for (var i = 0; i < 24; i++) 'Prompt $i']);

/// Task 71: Fora inside the Session.
void main() {
  late Session s;
  late List<FakePeer> ps;
  var at = Duration.zero;

  void setUpSession(int n, {bool packs = true}) {
    at = Duration.zero;
    s = Session(random: Random(1), clock: () => at);
    if (packs) s.foraPacks = [pack()];
    ps = [for (var i = 0; i < n; i++) join(s, 'P$i', token: 't$i')];
  }

  int idOf(FakePeer p) => p.sent.whereType<Welcome>().first.playerId;

  testWidgets('the bundled Fora pack loads', (t) async {
    final packs = await loadForaPacks(rootBundle);
    expect(packs.single.prompts.length, greaterThanOrEqualTo(24));
  });

  test('4 to 16 humans, no bots, only the host, a pack', () {
    setUpSession(3);
    ps[0].say(const StartGame(GameKind.fora, null));
    expect(ps[0].last<ErrorMsg>()!.message, gameFit(GameKind.fora, s.playerInfos)!.line);
    s.dispose();
    setUpSession(4);
    ps[1].say(const StartGame(GameKind.fora, null));
    expect(s.phase, Phase.lobby);
    ps[0].say(const StartGame(GameKind.fora, null));
    expect(s.phase, Phase.fora);
    s.dispose();
    setUpSession(4, packs: false);
    ps[0].say(const StartGame(GameKind.fora, null));
    expect(ps[0].last<ErrorMsg>()!.message, Strings.packUnavailable);
    s.dispose();
  });

  test('answers and votes are the sender\'s own; names stay off the phones until the result', () {
    setUpSession(4);
    ps[0].say(const StartGame(GameKind.fora, null));
    final m = s.fora!;
    for (var i = 0; i < 4; i++) {
      ps[i].say(ForaAnswer('odgovor-${idOf(ps[i])}'));
    }
    expect(m.stage.name, 'vote');
    for (final p in ps) {
      for (final msg in p.sent.whereType<ForaBallot>()) {
        expect(msg.encode(), isNot(contains('"id"')));
      }
    }
    for (final p in ps.where((p) => m.voters.contains(idOf(p)))) {
      p.say(const ForaVote(0));
    }
    expect(m.stage.name, 'reveal');
    s.dispose();
  });

  testWidgets('a full game gives placement points and goes to the results', (t) async {
    setUpSession(4);
    ps[0].say(const StartGame(GameKind.fora, null));
    final m = s.fora!;
    for (var round = 0; round < 2; round++) {
      for (var i = 0; i < 4; i++) {
        ps[i].say(ForaAnswer('odgovor-$round-$i'));
      }
      for (var g = 0; g < 2; g++) {
        for (final p in ps.where((p) => m.voters.contains(idOf(p)))) {
          p.say(const ForaVote(0));
        }
        at += const Duration(seconds: 8);
        await t.pump(const Duration(seconds: 8));
      }
    }
    expect(s.phase, Phase.results);
    expect(s.lastGameLabel, PartyText.foraName);
    expect(s.awards, isNotEmpty, reason: 'every vote went to the first answer: room bonuses and votes');
    expect(ps[0].last<Results>()!.awards, s.awards);
    s.returnToLobby();
    expect(s.fora, isNull);
    s.dispose();
  });

  test('a reload gets the open step with its own answer; a late joiner waits', () async {
    setUpSession(4);
    ps[0].say(const StartGame(GameKind.fora, null));
    ps[2].say(const ForaAnswer('moj odgovor'));
    await ps[2].drop();
    final again = join(s, 'P2', token: 't2');
    expect(again.sent.whereType<ForaWrite>().last.sent, 'moj odgovor');
    final late = join(s, 'late', token: 'tl');
    expect(late.sent.whereType<ForaWrite>(), isEmpty);
    s.dispose();
  });
}
