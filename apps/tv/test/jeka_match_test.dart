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
    expect(to(c).whereType<JekaCheck>().last.clues, ['pas']);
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

  testWidgets('a dropped guesser keeps the turn; a kicked one ends the step', (t) async {
    setUpMatch();
    final w = writers();
    for (var i = 0; i < 3; i++) {
      m.onClue(w[i], JekaClue('c$i'));
    }
    at += const Duration(seconds: 15);
    await t.pump(const Duration(seconds: 15));
    m.setAway(m.guesserId, true);
    expect(m.stage, JekaStageTv.guess);
    m.setAway(m.guesserId, false);
    m.setAway(m.guesserId, true, kicked: true);
    expect(m.stage, JekaStageTv.reveal);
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
}
