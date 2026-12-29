import 'dart:math';
import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

/// The award counters of the older games: who gets which award, from a real game.
void main() {
  test('Quiz: the first right answer of a question is the fast one; every right answer counts', () {
    final r = QuizRound(
        QuizPack('p', 'P', [
          for (var i = 0; i < 4; i++) PackQuestion('q$i', null, [for (var c = 0; c < 4; c++) 'q$i-c$c'], i % 4),
        ], <String, Uint8List>{}),
        [1, 2, 3],
        random: Random(1),
        length: 2);
    int right() => r.current.correctIndex;
    r.answer(2, right(), const Duration(seconds: 1));
    r.answer(1, right(), const Duration(seconds: 2));
    r.answer(3, (right() + 1) % 4, const Duration(seconds: 3));
    expect(r.awardStats['fast'], {2: 1});
    expect(r.awardStats['right'], {2: 1, 1: 1});
    final a = pickAwards(GameKind.quiz, r.awardStats, r.totals);
    expect(a.map((x) => (x.id, x.playerId)), [('quiz-fast', 2), ('quiz-right', 1)]);
  });

  test('Tko bi?: votes received over the game; none given for 0', () {
    final g = TkobiGame([1, 2, 3], TkobiPack('t', 'T', [for (var i = 0; i < 30; i++) 'p$i']), prompts: 2, random: Random(1));
    g.vote(1, 3);
    g.vote(2, 3);
    g.vote(3, 1);
    g.reveal();
    g.next();
    g.vote(1, 3);
    g.reveal();
    expect(g.awardStats['votes'], {3: 3, 1: 1});
    expect(pickAwards(GameKind.tkobi, g.awardStats, {}).single, const Award('tkobi-votes', 3, 3));
  });

  test('Objasni: correct words count for the explainer, skips and fouls do not', () {
    final g = ObjasniGame([1, 2, 3, 4], ObjasniPack('p', 'P', [for (var i = 0; i < 120; i++) 'riječ$i']),
        turnSeconds: 60, target: 3, random: Random(1));
    g.begin();
    g.startTurn();
    final e = g.explainer!;
    g.correct(e);
    g.correct(e);
    g.skip(e);
    expect(g.awardStats['explained'], {e: 2});
    expect(pickAwards(GameKind.objasni, g.awardStats, {}).single, Award('objasni-explained', e, 2));
  });

  test('Uljez: a vote for a real impostor counts, a vote by an impostor does not', () {
    final g = UljezGame([1, 2, 3, 4], UljezPack('p', 'P', [for (var i = 0; i < 40; i++) WordPair('a$i', 'b$i')]), random: Random(1));
    final imp = [for (final i in g.ids) if (g.isImpostor(i)) i].single;
    final others = [for (final i in g.ids) if (i != imp) i];
    for (var i = 0; i < g.order.length; i++) {
      g.nextTurn();
    }
    g.startVote();
    for (final v in others) {
      g.vote(v, imp);
    }
    g.vote(imp, others.first);
    g.resolveVote();
    expect(g.awardStats['right'], {for (final v in others) v: 1});
    expect(pickAwards(GameKind.uljez, g.awardStats, {others[1]: 5}).single.playerId, others[1], reason: 'ties go to the higher score');
  });

  test('Ideja: the most millions a player got in one round, not the total', () {
    final g = IdejaGame([1, 2, 3, 4], IdejaProblemPack('p', 'P', [for (var i = 0; i < 60; i++) 'Problem $i.']),
        IdejaWordPack('w', 'W', [for (var i = 0; i < 150; i++) 'rijec$i']),
        krugovi: 1, random: Random(1));
    final best = <int, int>{};
    while (g.phase != IdejaPhase.over) {
      g.closeThinking();
      while (g.phase == IdejaPhase.pitching) {
        g.startPitch();
        g.endPitch();
      }
      final ids = [for (final i in g.ideas) i.id];
      for (var i = 0; i < g.cheques.length; i++) {
        g.place(g.investor, g.cheques[i], ids[i]);
      }
      g.placed.forEach((m, id) => best[id] = max(best[id] ?? 0, m));
      g.confirm(g.investor);
      g.next();
    }
    expect(g.awardStats['millions'], best);
    // the award goes by the best single round, whoever has the higher total
    final a = pickAwards(GameKind.ideja, {'millions': {1: 5, 2: 3}}, {2: 20, 1: 4}).single;
    expect(a, const Award('ideja-millions', 1, 5));
  });

  test('Curve: the longest time alive in one round, in whole seconds of sim time, without the countdown', () {
    final s = CurveSim([0, 1], config: const CurveConfig(countdown: 1), random: Random(1));
    var ticks = 0;
    while (!s.roundOver && ticks < 60 * 120) {
      s.tick();
      ticks++;
    }
    expect(s.roundOver, isTrue);
    final lived = s.awardStats['survival']!;
    expect(lived.values.reduce(max), (ticks - 60) ~/ 60, reason: 'the last one standing lived until the round ended');
    expect(lived.length, 2);
    // the longest survivor wins the award even with the lower game score
    final a = pickAwards(GameKind.curve, {'survival': {0: 9, 1: 4}}, {1: 7, 0: 2}).single;
    expect(a, const Award('curve-survival', 0, 9));
    expect(a.reason, 'Najdulji opstanak u rundi: 9 s');
  });

  test('Sumo: a wrestler pushed out is a knock-out for the one who touched them last', () {
    final s = SumoSim([0, 1], config: const SumoConfig(countdown: 0, powerUps: false), random: Random(1));
    s.place(1, 430, 0); // on the edge
    s.place(0, 380, 0);
    s.setVelocity(0, 300, 0);
    for (var i = 0; i < 400 && !s.roundOver; i++) {
      s.tick();
    }
    expect(s.awardStats['knock'], {0: 1});
    expect(pickAwards(GameKind.sumo, s.awardStats, {}).single, const Award('sumo-knock', 0, 1));
  });
}
