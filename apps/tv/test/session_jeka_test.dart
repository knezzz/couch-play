import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/packs/party_packs.dart';
import 'package:tv/session/party_text.dart';
import 'package:tv/session/session.dart';
import 'package:tv/strings.dart';

import 'session_test.dart' show FakePeer, join;

JekaPack pack() => JekaPack('p', 'P', [for (var i = 0; i < 12; i++) 'Zvjezdarnica$i']);

/// Task 72: Jeka inside the Session.
void main() {
  late Session s;
  late List<FakePeer> ps;
  var at = Duration.zero;

  void setUpSession(int n, {bool packs = true}) {
    at = Duration.zero;
    s = Session(random: Random(1), clock: () => at);
    if (packs) s.jekaPacks = [pack()];
    ps = [for (var i = 0; i < n; i++) join(s, 'P$i', token: 't$i')];
  }

  int idOf(FakePeer p) => p.sent.whereType<Welcome>().first.playerId;
  FakePeer peerOf(int id) => ps.firstWhere((p) => idOf(p) == id);

  testWidgets('the bundled Jeka pack loads', (t) async {
    final packs = await loadJekaPacks(rootBundle);
    expect(packs.single.words.length, greaterThanOrEqualTo(12));
  });

  test('4 to 16 humans, no bots, only the host, a pack', () {
    setUpSession(3);
    ps[0].say(const StartGame(GameKind.jeka, null));
    expect(ps[0].last<ErrorMsg>()!.message, gameFit(GameKind.jeka, s.playerInfos)!.line);
    s.dispose();
    setUpSession(4);
    ps[1].say(const StartGame(GameKind.jeka, null));
    expect(s.phase, Phase.lobby);
    ps[0].say(const StartGame(GameKind.jeka, null));
    expect(s.phase, Phase.jeka);
    s.dispose();
    setUpSession(4, packs: false);
    ps[0].say(const StartGame(GameKind.jeka, null));
    expect(ps[0].last<ErrorMsg>()!.message, Strings.packUnavailable);
    s.dispose();
  });

  test('clues and guesses are the sender\'s own; the word reaches writers only', () {
    setUpSession(4);
    ps[0].say(const StartGame(GameKind.jeka, null));
    final m = s.jeka!;
    final guesser = peerOf(m.guesserId);
    expect(guesser.sent.whereType<JekaWrite>().single.word, isNull);
    for (final p in ps.where((p) => p != guesser)) {
      expect(p.sent.whereType<JekaWrite>().single.word, startsWith('Zvjezdarnica'));
    }
    guesser.say(const JekaClue('varam')); // the guesser writes no clue
    expect(m.written, isEmpty);
    final writers = ps.where((p) => p != guesser).toList();
    writers[0].say(const JekaClue('nebo'));
    expect(m.written, {idOf(writers[0])});
    s.dispose();
  });

  testWidgets('a full game gives placement points and goes to the results', (t) async {
    setUpSession(4);
    ps[0].say(const StartGame(GameKind.jeka, null));
    final m = s.jeka!;
    for (var r = 0; r < 4; r++) {
      final guesser = peerOf(m.guesserId);
      final word = ps.firstWhere((p) => p != guesser).sent.whereType<JekaWrite>().last.word!;
      var i = 0;
      for (final p in ps.where((p) => p != guesser)) {
        p.say(JekaClue('clue$r${i++}'));
      }
      at += const Duration(seconds: 15);
      await t.pump(const Duration(seconds: 15));
      guesser.say(JekaGuess(word));
      at += const Duration(seconds: 8);
      await t.pump(const Duration(seconds: 8));
    }
    expect(s.phase, Phase.results);
    expect(s.lastGameLabel, PartyText.jekaName);
    s.returnToLobby();
    expect(s.jeka, isNull);
    s.dispose();
  });

  test('a reload gets the open step with its own clue; a late joiner waits', () async {
    setUpSession(4);
    ps[0].say(const StartGame(GameKind.jeka, null));
    final m = s.jeka!;
    final w = ps.where((p) => idOf(p) != m.guesserId && p != ps[0]).first;
    w.say(const JekaClue('moj trag'));
    final i = ps.indexOf(w);
    await w.drop();
    final again = join(s, 'P$i', token: 't$i');
    expect(again.sent.whereType<JekaWrite>().last.sent, 'moj trag');
    final late = join(s, 'late', token: 'tl');
    expect(late.sent.whereType<JekaWrite>(), isEmpty);
    s.dispose();
  });
}
