import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/session/jeka_match.dart';

/// Task 72: one Jeka game on the TV. Every word is 'Zvjezdarnica9' + index so
/// a leak is easy to grep for.
JekaPack pack() => JekaPack('t', 'T', [for (var i = 0; i < 12; i++) 'Zvjezdarnica$i']);

void main() {
  late JekaMatch m;
  late List<(int, Message)> sent;
  Map<int, int>? over;
  var at = Duration.zero;

  void setUpMatch({int host = 1}) {
    sent = [];
    over = null;
    at = Duration.zero;
    m = JekaMatch(
      ids: [1, 2, 3, 4],
      pack: pack(),
      hostId: host,
      send: (id, msg) => sent.add((id, msg)),
      clock: () => at,
      random: Random(1),
      onOver: (s) => over = s,
    )..start();
  }

  List<Message> to(int id) => [for (final e in sent) if (e.$1 == id) e.$2];
  List<int> writers() => [1, 2, 3, 4].where((i) => i != m.guesserId).toList();

  testWidgets('the word goes to the writers only, never to the guesser, before the reveal', (t) async {
    setUpMatch();
    final g = m.guesserId;
    expect(to(g).whereType<JekaWrite>().single.word, isNull);
    for (final id in writers()) {
      expect(to(id).whereType<JekaWrite>().single.word, startsWith('Zvjezdarnica'));
    }
    expect(m.reveal, isNull);
    m.dispose();
  });

  testWidgets('clues reach the TV and the guesser only after the cancelling; the word not before the result', (t) async {
    setUpMatch();
    final w = writers();
    m.onClue(w[0], const JekaClue('nebo'));
    expect(m.clues, isEmpty);
    m.onClue(w[1], const JekaClue('NEBO'));
    m.onClue(w[2], const JekaClue('teleskop'));
    expect(m.stage, JekaStageTv.cross);
    expect(m.clues, isEmpty, reason: 'still cancelling');
    // only the checker's phone got clue texts, and not the crossed-out ones
    for (final e in sent.where((e) => e.$2 is JekaCheck)) {
      final c = e.$2 as JekaCheck;
      expect(c.clues, e.$1 == m.checkerId ? ['teleskop'] : isEmpty);
    }
    m.onGuess(m.guesserId, const JekaGuess('too early'));
    expect(m.stage, JekaStageTv.cross);
    at += const Duration(seconds: 15);
    await t.pump(const Duration(seconds: 15));
    expect(m.stage, JekaStageTv.guess);
    expect(m.clues, ['teleskop']);
    for (final e in sent) {
      if (e.$2 is JekaResult || e.$2 is JekaWrite) continue;
      expect(e.$2.encode(), isNot(contains('Zvjezdarnica')), reason: e.$2.encode());
    }
    m.dispose();
  });

  testWidgets('a right guess scores; the result goes to every phone with the word', (t) async {
    setUpMatch();
    final w = writers();
    for (var i = 0; i < 3; i++) {
      m.onClue(w[i], JekaClue('c$i'));
    }
    at += const Duration(seconds: 15);
    await t.pump(const Duration(seconds: 15));
    final word = to(w[0]).whereType<JekaWrite>().first.word!;
    m.onGuess(m.guesserId, JekaGuess(word.toLowerCase()));
    expect(m.stage, JekaStageTv.reveal);
    expect(m.reveal!.word, word);
    final r = {for (final e in sent) if (e.$2 is JekaResult) e.$1: e.$2 as JekaResult};
    expect(r[m.guesserId]!.points, 2);
    expect(r[w[0]]!.points, 1);
    expect(r.values.every((x) => x.word == word && x.right), isTrue);
    m.dispose();
  });

  testWidgets('the checker crosses out two clues by position', (t) async {
    setUpMatch();
    final w = writers();
    m.onClue(w[0], const JekaClue('kuća'));
    m.onClue(w[1], const JekaClue('kuce'));
    m.onClue(w[2], const JekaClue('pas'));
    final c = m.checkerId;
    final list = to(c).whereType<JekaCheck>().last.clues;
    expect(list.length, 3);
    final other = [1, 2, 3, 4].firstWhere((i) => i != c);
    m.onCross(other, const JekaCross(0, 1));
    expect(to(c).whereType<JekaCheck>().last.clues.length, 3, reason: 'not the checker');
    m.onCross(c, const JekaCross(0, 1));
    expect(to(c).whereType<JekaCheck>().last.clues, list, reason: 'the list the phone holds does not change during the step');
    expect(m.survivorCount, 1);
    m.onCross(c, const JekaCross(0, 5)); // out of range: ignored
    m.dispose();
  });

  testWidgets('timers 45 / 15 / 30; a silent round has no guess step', (t) async {
    setUpMatch();
    expect(m.secondsLeft, 45);
    await t.pump(const Duration(seconds: 45));
    // nobody wrote: straight to the reveal
    expect(m.stage, JekaStageTv.reveal);
    expect(m.reveal!.right, isFalse);
    m.dispose();
  });

  testWidgets('a dropped guesser keeps the turn; a kicked one loses the round', (t) async {
    setUpMatch();
    final w = writers();
    for (var i = 0; i < 3; i++) {
      m.onClue(w[i], JekaClue('c$i'));
    }
    at += const Duration(seconds: 15);
    await t.pump(const Duration(seconds: 15));
    m.setAway(m.guesserId, true);
    expect(m.stage, JekaStageTv.guess);
    final g = m.guesserId;
    m.setAway(g, false);
    m.setAway(g, true, kicked: true);
    expect(m.stage, JekaStageTv.clue, reason: 'the kicked guesser\'s round is skipped');
    expect(m.guesserId, isNot(g));
    expect(m.totals.values.every((v) => v == 0), isTrue, reason: 'a skipped round scores nothing');
    m.dispose();
  });

  testWidgets('a dropped writer keeps the step open; coming back they can still write', (t) async {
    setUpMatch();
    final w = writers();
    m.setAway(w[0], true);
    m.onClue(w[1], const JekaClue('a'));
    m.onClue(w[2], const JekaClue('b'));
    expect(m.stage, JekaStageTv.clue);
    m.setAway(w[0], false);
    m.onClue(w[0], const JekaClue('c'));
    expect(m.stage, JekaStageTv.cross);
    m.dispose();
  });

  testWidgets('a kicked writer lets the step close once the others wrote', (t) async {
    setUpMatch();
    final w = writers();
    final gone = w.firstWhere((i) => i != m.checkerId);
    final rest = w.where((i) => i != gone).toList();
    m.onClue(rest[0], const JekaClue('a'));
    m.onClue(rest[1], const JekaClue('b'));
    expect(m.stage, JekaStageTv.clue);
    m.setAway(gone, true, kicked: true);
    expect(m.stage, JekaStageTv.cross);
    m.dispose();
  });

  testWidgets('a kicked future guesser\'s round is skipped', (t) async {
    setUpMatch();
    final x = [1, 2, 3, 4].firstWhere((i) => i != m.guesserId);
    m.setAway(x, true, kicked: true);
    final seen = <int>[];
    while (m.stage != JekaStageTv.over) {
      seen.add(m.guesserId);
      for (final id in writers().where((i) => i != x)) {
        m.onClue(id, JekaClue('c$id${seen.length}'));
      }
      await t.pump(const Duration(seconds: 15));
      await t.pump(const Duration(seconds: 30));
      await t.pump(JekaMatch.revealTime);
    }
    expect(seen.contains(x), isFalse);
    expect(seen.length, 3);
    m.dispose();
  });

  testWidgets('a kicked checker\'s cross step closes at once in every later round', (t) async {
    setUpMatch(host: 2);
    m.setAway(2, true, kicked: true); // the host checks, and is gone
    for (var round = 0; round < 2; round++) {
      final w = writers().where((i) => i != 2).toList();
      for (final id in w) {
        m.onClue(id, JekaClue('clue$round$id'));
      }
      expect(m.stage, JekaStageTv.guess, reason: 'round $round: no 15 s wait for a checker who is gone');
      await t.pump(const Duration(seconds: 30));
      await t.pump(JekaMatch.revealTime);
    }
    m.dispose();
  });

  testWidgets('a kicked current guesser ends the round at once', (t) async {
    setUpMatch();
    final g = m.guesserId;
    m.setAway(g, true, kicked: true);
    expect(m.guesserId, isNot(g));
    expect(m.stage, JekaStageTv.clue);
    m.dispose();
  });

  testWidgets('every player guesses once, then the scores go out', (t) async {
    setUpMatch();
    final seen = <int>[];
    for (var r = 0; r < 4; r++) {
      seen.add(m.guesserId);
      final w = writers();
      for (var i = 0; i < 3; i++) {
        m.onClue(w[i], JekaClue('c$r$i'));
      }
      await t.pump(const Duration(seconds: 15));
      await t.pump(const Duration(seconds: 30));
      await t.pump(JekaMatch.revealTime);
    }
    expect(seen.toSet().length, 4);
    expect(m.stage, JekaStageTv.over);
    expect(over, isNotNull);
  });

  testWidgets('a reload gets the round\'s JekaWrite first, then the open step (check, guess, reveal)', (t) async {
    setUpMatch();
    final w = writers();
    for (final id in w) {
      m.onClue(id, JekaClue('trag$id'));
    }
    expect(m.stage, JekaStageTv.cross);
    sent.clear();
    m.rejoin(w[0]);
    expect(to(w[0]).map((x) => x.runtimeType), [JekaWrite, JekaCheck]);
    await t.pump(const Duration(seconds: JekaGame.crossSeconds));
    expect(m.stage, JekaStageTv.guess);
    sent.clear();
    m.rejoin(m.guesserId);
    expect(to(m.guesserId).map((x) => x.runtimeType), [JekaWrite, JekaGuessAsk]);
    expect((to(m.guesserId).first as JekaWrite).word, isNull, reason: 'the guesser still gets no word');
    m.onGuess(m.guesserId, const JekaGuess('x'));
    expect(m.stage, JekaStageTv.reveal);
    sent.clear();
    m.rejoin(m.guesserId);
    expect(to(m.guesserId).map((x) => x.runtimeType), [JekaWrite, JekaResult]);
    await t.pump(JekaMatch.revealTime);
    m.dispose();
  });

  testWidgets('the cross list stays fixed: (0,1) then (2,3) before any re-send cross the clues the phone showed', (t) async {
    sent = [];
    m = JekaMatch(
      ids: [1, 2, 3, 4, 5, 6, 7, 8],
      pack: pack(),
      hostId: 1,
      send: (id, msg) => sent.add((id, msg)),
      clock: () => at,
      random: Random(1),
    )..start();
    final w = [for (final i in [1, 2, 3, 4, 5, 6, 7, 8]) if (i != m.guesserId) i];
    for (var k = 0; k < w.length; k++) {
      m.onClue(w[k], JekaClue('trag${'ABCDEFG'[k]}'));
    }
    expect(m.stage, JekaStageTv.cross);
    final shown = [for (final c in to(m.checkerId).whereType<JekaCheck>().last.clues) c];
    expect(shown.length, 7);
    m.onCross(m.checkerId, const JekaCross(0, 1));
    m.onCross(m.checkerId, const JekaCross(2, 3));
    expect(m.survivorCount, 3);
    await t.pump(const Duration(seconds: JekaGame.crossSeconds));
    expect(m.stage, JekaStageTv.guess);
    expect(m.clues.toSet(), shown.sublist(4).toSet());
    await t.pump(const Duration(seconds: JekaGame.guessSeconds));
    await t.pump(JekaMatch.revealTime);
    m.dispose();
  });

  testWidgets('Gotovo from the checker ends the cross step at once; the crossed clues are gone from the guess', (t) async {
    setUpMatch();
    final w = writers();
    m.onClue(w[0], const JekaClue('kuća'));
    m.onClue(w[1], const JekaClue('kuce'));
    m.onClue(w[2], const JekaClue('pas'));
    expect(m.stage, JekaStageTv.cross);
    m.onCross(m.checkerId, const JekaCross(0, 1));
    m.onDone(m.checkerId);
    expect(m.stage, JekaStageTv.guess);
    expect(m.clues, ['pas']);
    await t.pump(const Duration(seconds: JekaGame.guessSeconds));
    await t.pump(JekaMatch.revealTime);
    m.dispose();
  });

  testWidgets('Gotovo from anyone else, or out of the cross stage, does nothing', (t) async {
    setUpMatch();
    final w = writers();
    m.onDone(m.checkerId); // still writing
    expect(m.stage, JekaStageTv.clue);
    for (final id in w) {
      m.onClue(id, JekaClue('trag$id'));
    }
    expect(m.stage, JekaStageTv.cross);
    final other = [1, 2, 3, 4].firstWhere((i) => i != m.checkerId);
    m.onDone(other);
    expect(m.stage, JekaStageTv.cross, reason: 'not the checker');
    m.onDone(m.checkerId);
    expect(m.stage, JekaStageTv.guess);
    m.onDone(m.checkerId); // a second one in the guess step
    expect(m.stage, JekaStageTv.guess);
    await t.pump(const Duration(seconds: JekaGame.guessSeconds));
    await t.pump(JekaMatch.revealTime);
    m.dispose();
  });

  testWidgets('with nobody tapping Gotovo the 15 s timer still ends the cross step', (t) async {
    setUpMatch();
    for (final id in writers()) {
      m.onClue(id, JekaClue('trag$id'));
    }
    expect(m.stage, JekaStageTv.cross);
    await t.pump(const Duration(seconds: JekaGame.crossSeconds));
    expect(m.stage, JekaStageTv.guess);
    await t.pump(const Duration(seconds: JekaGame.guessSeconds));
    await t.pump(JekaMatch.revealTime);
    m.dispose();
  });
}
