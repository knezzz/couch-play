import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/session/fora_match.dart';

ForaPack pack() => ForaPack('t', 'T', [for (var i = 0; i < 24; i++) 'Prompt $i']);

/// Task 71: one Fora game on the TV.
void main() {
  late ForaMatch m;
  late List<(int, Message)> sent;
  Map<int, int>? over;
  var at = Duration.zero;

  void setUpMatch({int rounds = 2}) {
    sent = [];
    over = null;
    at = Duration.zero;
    m = ForaMatch(
      ids: [1, 2, 3, 4],
      pack: pack(),
      rounds: rounds,
      send: (id, msg) => sent.add((id, msg)),
      clock: () => at,
      random: Random(1),
      onOver: (s) => over = s,
    )..start();
  }

  List<Message> to(int id) => [for (final e in sent) if (e.$1 == id) e.$2];

  void writeAll() {
    for (final id in [1, 2, 3, 4]) {
      m.onAnswer(id, ForaAnswer('odgovor $id'));
    }
  }

  testWidgets('each phone gets its own group\'s prompt; all answered goes to voting', (t) async {
    setUpMatch();
    final prompts = {for (final id in [1, 2, 3, 4]) id: to(id).whereType<ForaWrite>().single.prompt};
    expect(prompts.values.toSet().length, 2);
    writeAll();
    expect(m.stage, ForaStageTv.vote);
    m.dispose();
  });

  testWidgets('the ballot has no names and only the others vote; names come with the reveal', (t) async {
    setUpMatch();
    writeAll();
    expect(m.reveal, isNull);
    expect(m.ballot.length, 2);
    final group = m.group, voters = m.voters;
    expect(voters.length, 2);
    for (final id in group) {
      final b = to(id).whereType<ForaBallot>().last;
      expect(b.canVote, isFalse);
    }
    for (final id in voters) {
      final b = to(id).whereType<ForaBallot>().last;
      expect(b.canVote, isTrue);
      expect(b.fields.keys.toSet(), {'seconds', 'prompt', 'answers', 'canVote', 'picked'});
    }
    expect(to(group[0]).whereType<ForaResult>(), isEmpty);
    for (final id in voters) {
      m.onVote(id, const ForaVote(0));
    }
    expect(m.stage, ForaStageTv.reveal);
    expect(m.reveal!.entries.map((e) => e.authorId).toSet(), group.toSet());
    final r = sent.map((e) => e.$2).whereType<ForaResult>().toList();
    expect(r.length, 4);
    m.dispose();
  });

  testWidgets('the buzz goes only to who can act', (t) async {
    setUpMatch();
    writeAll();
    final buzzed = {for (final e in sent.reversed.takeWhile((e) => e.$2 is! ForaResult)) if (e.$2 is YourMove) e.$1};
    // the last buzzes sent are for the voting step
    expect(m.voters.every(buzzed.contains), isTrue);
    expect(m.group.any((g) => to(g).whereType<YourMove>().length > 1), isFalse);
    m.dispose();
  });

  testWidgets('a drop while writing keeps the place: the step stays open and the pair is still voted on', (t) async {
    setUpMatch();
    m.setAway(1, true);
    for (final id in [2, 3, 4]) {
      m.onAnswer(id, ForaAnswer('odgovor $id'));
    }
    expect(m.stage, ForaStageTv.write);
    m.setAway(1, false);
    m.onAnswer(1, const ForaAnswer('odgovor 1'));
    expect(m.stage, ForaStageTv.vote);
    final seen = <int>{...m.group};
    for (final id in m.voters.toList()) {
      m.onVote(id, const ForaVote(0));
    }
    await t.pump(ForaMatch.revealTime);
    seen.addAll(m.group);
    expect(seen, {1, 2, 3, 4});
    expect(m.ballot.length, 2);
    m.dispose();
  });

  testWidgets('a kicked player during writing closes the step once the others answered', (t) async {
    setUpMatch();
    for (final id in [2, 3, 4]) {
      m.onAnswer(id, ForaAnswer('odgovor $id'));
    }
    expect(m.stage, ForaStageTv.write);
    m.setAway(1, true, kicked: true);
    expect(m.stage, ForaStageTv.vote);
    m.dispose();
  });

  testWidgets('writing has 60 s, voting 15 s', (t) async {
    setUpMatch();
    expect(m.secondsLeft, 60);
    await t.pump(const Duration(seconds: 60));
    // nobody wrote: every group is skipped, the next round opens
    expect(m.round, 2);
    expect(m.stage, ForaStageTv.write);
    writeAll();
    expect(m.secondsLeft, 15);
    m.dispose();
  });

  testWidgets('a reload gets the open step with its own answer or vote', (t) async {
    setUpMatch();
    m.onAnswer(1, const ForaAnswer('moj'));
    sent.clear();
    m.rejoin(1);
    expect((sent.single.$2 as ForaWrite).sent, 'moj');
    m.dispose();
  });

  testWidgets('a reload during the reveal gets the ballot and then the result', (t) async {
    setUpMatch();
    writeAll();
    for (final id in m.voters.toList()) {
      m.onVote(id, const ForaVote(0));
    }
    expect(m.stage, ForaStageTv.reveal);
    sent.clear();
    m.rejoin(3);
    final got = to(3);
    expect(got.map((x) => x.runtimeType), [ForaBallot, ForaResult]);
    expect((got.last as ForaResult).authors, isNotEmpty);
    await t.pump(ForaMatch.revealTime);
    m.dispose();
  });

  testWidgets('two rounds, then the scores go out', (t) async {
    setUpMatch();
    for (var round = 0; round < 2; round++) {
      writeAll();
      for (var g = 0; g < 2; g++) {
        for (final id in m.voters.toList()) {
          m.onVote(id, const ForaVote(0));
        }
        await t.pump(ForaMatch.revealTime);
      }
    }
    expect(m.stage, ForaStageTv.over);
    expect(over!.values.fold(0, (a, b) => a + b), greaterThan(0));
  });
}
