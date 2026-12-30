import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/session/skala_match.dart';

SkalaPack pack() => SkalaPack('p', 'P', [for (var i = 0; i < 10; i++) SkalaScale('l$i', 'r$i')]);

class Rig {
  Rig({int n = 4, int seed = 1}) {
    match = SkalaMatch(
      ids: [for (var i = 1; i <= n; i++) i],
      pack: pack(),
      send: (id, m) => (sent[id] ??= []).add(m),
      clock: () => at,
      random: Random(seed),
      onOver: (s) => result = s,
    )..start();
  }
  late final SkalaMatch match;
  final sent = <int, List<Message>>{};
  Map<int, int>? result;
  Duration at = Duration.zero;

  int get giver => match.giverId;
  List<int> get guessers => [for (final id in match.ids) if (id != giver) id];

  /// The target, read the only way a phone can: from the giver's own message.
  int get target => sent[giver]!.whereType<SkalaAsk>().last.target!;

  Future<void> wait(WidgetTester t, int seconds) async {
    for (var i = 0; i < seconds; i++) {
      await t.pump(const Duration(seconds: 1));
      at += const Duration(seconds: 1);
    }
  }
}

void main() {
  test('the bundled Skala pack parses', () {
    final p = SkalaPack.fromJson(jsonDecode(File('assets/skala/skala-osnovno.json').readAsStringSync()) as Map<String, dynamic>);
    expect(p.scales.length, greaterThanOrEqualTo(12));
  });

  testWidgets('only the giver gets the target while the round is open', (t) async {
    final r = Rig();
    final tgt = r.target;
    for (final id in r.match.ids) {
      final a = r.sent[id]!.whereType<SkalaAsk>().single;
      expect([a.number, a.total, a.seconds, a.giverId, a.clue], [1, 4, 45, r.giver, '']);
      expect(a.target, id == r.giver ? tgt : isNull);
    }
    // The JSON that left for a guesser has no "target" value at all.
    for (final id in r.guessers) {
      expect((jsonDecode(r.sent[id]!.single.encode()) as Map)['target'], isNull);
    }
    r.match.onClue(r.giver, const SkalaClue('toplo'));
    r.match.onGuess(r.guessers[0], SkalaGuess(tgt));
    expect(r.match.guessed, {r.guessers[0]});
    expect(r.match.reveal, isNull);
    // Still nobody but the giver has the target or any guess: scan every message sent so far.
    for (final id in r.guessers) {
      for (final m in r.sent[id]!) {
        expect(m, isNot(isA<SkalaResult>()), reason: 'no result before the reveal');
        expect((m as SkalaAsk).target, isNull, reason: m.encode());
      }
    }
    r.match.dispose();
  });

  testWidgets('the clue opens the guessing for everybody', (t) async {
    final r = Rig();
    r.match.onGuess(r.guessers[0], const SkalaGuess(50)); // too early
    expect(r.match.guessed, isEmpty);
    r.match.onClue(r.guessers[0], const SkalaClue('nije on')); // not the giver
    expect(r.match.stage, SkalaStageTv.clue);
    r.match.onClue(r.giver, const SkalaClue('toplo'));
    expect(r.match.stage, SkalaStageTv.guess);
    expect(r.match.clue, 'toplo');
    for (final id in r.match.ids) {
      final a = r.sent[id]!.whereType<SkalaAsk>().last;
      expect([a.clue, a.seconds], ['toplo', 30]);
      expect(a.target, id == r.giver ? r.target : isNull);
    }
    r.match.dispose();
  });

  testWidgets('all guessed: reveal at once; each phone gets only its own guess and points', (t) async {
    final r = Rig();
    final tgt = r.target;
    r.match.onClue(r.giver, const SkalaClue('toplo'));
    r.match.onGuess(r.guessers[0], SkalaGuess(tgt));
    r.match.onGuess(r.guessers[1], SkalaGuess((tgt + 50) % 101));
    expect(r.match.stage, SkalaStageTv.guess);
    r.match.onGuess(r.guessers[2], SkalaGuess(tgt));
    expect(r.match.stage, SkalaStageTv.reveal);
    expect(r.match.reveal!.target, tgt);
    final res = {for (final id in r.match.ids) id: r.sent[id]!.whereType<SkalaResult>().single};
    expect(res[r.guessers[0]]!.points, 3);
    expect(res[r.guessers[0]]!.guess, tgt);
    expect(res[r.guessers[2]]!.points, 3);
    expect(res[r.giver]!.guess, isNull);
    final sum = [for (final id in r.guessers) res[id]!.points].fold(0, (a, b) => a + b);
    expect(res[r.giver]!.points, (2 * sum + 3) ~/ 6); // average of three, .5 up
    // A phone's result holds its own guess only (the other two differ from it).
    expect({for (final id in r.guessers) res[id]!.guess}.length, 2);
    r.match.dispose();
  });

  testWidgets('no clue in 45 s: nothing scores, the target is shown', (t) async {
    final r = Rig();
    final tgt = r.target;
    await r.wait(t, 45);
    expect(r.match.stage, SkalaStageTv.reveal);
    for (final id in r.match.ids) {
      final x = r.sent[id]!.whereType<SkalaResult>().single;
      expect([x.target, x.points, x.clue], [tgt, 0, '']);
    }
    r.match.dispose();
  });

  testWidgets('guess time runs out: reveal; the game goes on and ends with the totals', (t) async {
    final r = Rig(n: 3);
    for (var round = 0; round < 3; round++) {
      r.match.onClue(r.giver, const SkalaClue('toplo'));
      for (final id in r.guessers) {
        r.match.onGuess(id, SkalaGuess(r.target));
      }
      expect(r.match.stage, SkalaStageTv.reveal);
      await r.wait(t, 8);
    }
    expect(r.match.stage, SkalaStageTv.over);
    expect(r.result!.values, everyElement(9));
  });

  testWidgets('a reload gets the open round again (the giver the target, a guesser its own guess)', (t) async {
    final r = Rig();
    r.match.onClue(r.giver, const SkalaClue('toplo'));
    r.match.onGuess(r.guessers[0], const SkalaGuess(33));
    r.match.rejoin(r.giver);
    r.match.rejoin(r.guessers[0]);
    expect((r.sent[r.giver]!.last as SkalaAsk).target, r.target);
    final g = r.sent[r.guessers[0]]!.last as SkalaAsk;
    expect([g.sent, g.target], [33, isNull]);
    r.match.dispose();
  });

  testWidgets('a guesser who leaves is not waited for', (t) async {
    final r = Rig();
    r.match.onClue(r.giver, const SkalaClue('toplo'));
    r.match.onGuess(r.guessers[0], const SkalaGuess(10));
    r.match.onGuess(r.guessers[1], const SkalaGuess(10));
    r.match.setAway(r.guessers[2], true);
    expect(r.match.stage, SkalaStageTv.reveal);
    r.match.dispose();
  });

  group('a kick and a drop', () {
    testWidgets('a kicked giver ends the round at once, in the clue step and in the guess step', (t) async {
      final r = Rig();
      final g = r.giver;
      r.match.setAway(g, true, kicked: true);
      expect(r.match.stage, SkalaStageTv.reveal, reason: 'no 45 s wait for a clue that will not come');
      final r2 = Rig();
      r2.match.onClue(r2.giver, const SkalaClue('toplo'));
      expect(r2.match.stage, SkalaStageTv.guess);
      r2.match.setAway(r2.giver, true, kicked: true);
      expect(r2.match.stage, SkalaStageTv.reveal);
      r.match.dispose();
      r2.match.dispose();
    });

    testWidgets('a kicked guesser: the round reveals once everyone still in has guessed', (t) async {
      final r = Rig();
      r.match.onClue(r.giver, const SkalaClue('toplo'));
      final [a, b, c] = r.guessers;
      r.match.onGuess(a, const SkalaGuess(50));
      r.match.setAway(c, true, kicked: true);
      expect(r.match.stage, SkalaStageTv.guess, reason: 'b has not guessed yet');
      r.match.onGuess(b, const SkalaGuess(40));
      expect(r.match.stage, SkalaStageTv.reveal);
      r.match.dispose();
    });

    testWidgets('a dropped giver keeps the round and can still send the clue after coming back', (t) async {
      final r = Rig();
      r.match.setAway(r.giver, true);
      expect(r.match.stage, SkalaStageTv.clue);
      await r.wait(t, 10);
      r.match.setAway(r.giver, false);
      r.match.onClue(r.giver, const SkalaClue('toplo'));
      expect(r.match.stage, SkalaStageTv.guess);
      r.match.dispose();
    });

    testWidgets('a giver kicked earlier loses their turn: no round, no reveal, the count shrinks', (t) async {
      final r = Rig();
      final later = r.guessers.first; // not the giver of round 1; their turn comes later
      r.match.setAway(later, true, kicked: true);
      expect(r.match.total, 3);
      final numbers = <int>[];
      for (var round = 0; round < 3; round++) {
        expect(r.giver, isNot(later));
        numbers.add(r.match.number);
        r.match.onClue(r.giver, const SkalaClue('toplo'));
        for (final id in r.guessers.where((id) => id != later)) {
          r.match.onGuess(id, const SkalaGuess(50));
        }
        expect(r.match.stage, SkalaStageTv.reveal);
        await r.wait(t, 9);
      }
      expect(numbers, [1, 2, 3]);
      expect(r.match.stage, SkalaStageTv.over, reason: 'the game ends after the last real round');
      expect(r.result, isNotNull);
    });

    testWidgets('a kicked player who had the last turn: the game ends after the previous round', (t) async {
      final r = Rig();
      final order = <int>[];
      // Learn the order on a twin game with the same seed.
      final twin = Rig();
      for (var i = 0; i < 4; i++) {
        order.add(twin.giver);
        twin.match.onClue(twin.giver, const SkalaClue('x'));
        for (final id in twin.guessers) {
          twin.match.onGuess(id, const SkalaGuess(50));
        }
        await twin.wait(t, 9);
      }
      r.match.setAway(order.last, true, kicked: true);
      expect(r.match.total, 3);
      for (var i = 0; i < 3; i++) {
        r.match.onClue(r.giver, const SkalaClue('x'));
        for (final id in r.guessers.where((id) => id != order.last)) {
          r.match.onGuess(id, const SkalaGuess(50));
        }
        await r.wait(t, 9);
      }
      expect(r.match.stage, SkalaStageTv.over);
    });
  });
}
