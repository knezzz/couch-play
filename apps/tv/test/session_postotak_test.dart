import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/packs/party_packs.dart';
import 'package:tv/session/party_text.dart';
import 'package:tv/session/session.dart';
import 'package:tv/strings.dart';

import 'session_test.dart' show FakePeer, join;

PostotakPack pack() =>
    PostotakPack('p', 'P', [for (var i = 0; i < 12; i++) PostotakSurvey('q$i', 73, '100 ljudi', 2025, 's')]);

/// Task 69: Postotak inside the Session.
void main() {
  late Session s;
  late List<FakePeer> ps;
  var at = Duration.zero;

  void setUpSession(int n, {bool packs = true}) {
    at = Duration.zero;
    s = Session(random: Random(1), clock: () => at);
    if (packs) s.postotakPacks = [pack()];
    ps = [for (var i = 0; i < n; i++) join(s, 'P$i', token: 't$i')];
  }

  int idOf(FakePeer p) => p.sent.whereType<Welcome>().first.playerId;
  FakePeer peerOf(int id) => ps.firstWhere((p) => idOf(p) == id);

  testWidgets('only the real pack is bundled', (t) async {
    final packs = await loadPostotakPacks(rootBundle);
    expect(packs.single.id, 'postotak-osnovno');
    expect(packs.single.surveys.length, greaterThanOrEqualTo(60));
  });

  test('3 to 16 humans, no bots, only the host, a pack', () {
    setUpSession(2);
    ps[0].say(const StartGame(GameKind.postotak, null));
    expect(ps[0].last<ErrorMsg>()!.message, gameFit(GameKind.postotak, s.playerInfos)!.line);
    s.dispose();
    setUpSession(3);
    ps[1].say(const StartGame(GameKind.postotak, null));
    expect(s.phase, Phase.lobby);
    ps[0].say(const StartGame(GameKind.postotak, null));
    expect(s.phase, Phase.postotak);
    s.dispose();
    setUpSession(3, packs: false);
    ps[0].say(const StartGame(GameKind.postotak, null));
    expect(ps[0].last<ErrorMsg>()!.message, Strings.packUnavailable);
    s.dispose();
  });

  test('a phone\'s number and guess are its own player\'s; the true percent stays off every phone until the result', () {
    setUpSession(3);
    ps[0].say(const StartGame(GameKind.postotak, null));
    final m = s.postotak!;
    final setter = peerOf(m.setterId), guesser = ps.firstWhere((p) => p != setter);
    guesser.say(const PostotakSet(50)); // not the setter
    expect(m.stage.name, 'set');
    setter.say(const PostotakSet(50));
    guesser.say(const PostotakGuess(false));
    expect(m.answered, {idOf(guesser)});
    for (final p in ps) {
      for (final msg in p.sent) {
        if (msg is PostotakResult) continue;
        expect(msg.encode(), isNot(contains('73')), reason: msg.encode());
      }
    }
    s.dispose();
  });

  testWidgets('every player sets once; placement points; results', (t) async {
    setUpSession(3);
    ps[0].say(const StartGame(GameKind.postotak, null));
    final m = s.postotak!;
    for (var r = 0; r < 3; r++) {
      peerOf(m.setterId).say(const PostotakSet(73));
      at += const Duration(seconds: 23);
      await t.pump(const Duration(seconds: 15));
      await t.pump(const Duration(seconds: 8));
    }
    expect(s.phase, Phase.results);
    expect(s.lastGameLabel, PartyText.postotakName);
    // every setter was exact (3 points each): one award, by the tie rule, and it reaches the phones
    expect(s.awards.map((a) => a.id), ['postotak-setter']);
    expect(ps[0].last<Results>()!.awards, s.awards);
    s.returnToLobby();
    expect(s.postotak, isNull);
    s.dispose();
  });

  test('a reload gets the open round with its own guess; a late joiner waits', () async {
    setUpSession(4);
    ps[0].say(const StartGame(GameKind.postotak, null));
    final m = s.postotak!;
    final setter = peerOf(m.setterId);
    final guesser = ps.firstWhere((p) => p != setter && p != ps[0]);
    setter.say(const PostotakSet(10));
    guesser.say(const PostotakGuess(true));
    final gi = ps.indexOf(guesser);
    await guesser.drop();
    final again = join(s, 'P$gi', token: 't$gi');
    expect(again.sent.whereType<PostotakAsk>().last.mine, isTrue);
    final late = join(s, 'late', token: 'tl');
    expect(late.sent.whereType<PostotakAsk>(), isEmpty);
    s.dispose();
  });

  test('a setter\'s socket closing keeps the turn; a kick skips the round', () async {
    setUpSession(4);
    ps[0].say(const StartGame(GameKind.postotak, null));
    final m = s.postotak!;
    final setter = peerOf(m.setterId);
    expect(setter, isNot(ps[0]), reason: 'seed 1 picks a non-host setter; keep it so the test is not empty');
    final i = ps.indexOf(setter);
    await setter.drop();
    expect(m.stage.name, 'set');
    final again = join(s, 'P$i', token: 't$i');
    again.say(const PostotakSet(40));
    expect(m.stage.name, 'guess');
    s.dispose();
    setUpSession(4);
    ps[0].say(const StartGame(GameKind.postotak, null));
    final target = peerOf(s.postotak!.setterId);
    expect(target, isNot(ps[0]));
    ps[0].say(Kick(idOf(target)));
    expect(s.postotak!.stage.name, 'reveal');
    s.dispose();
  });
}
