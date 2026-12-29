import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

/// Task 64: one rule for "can this game start with this group".
List<PlayerInfo> group(int humans, {int bots = 0, int away = 0}) => [
      for (var i = 0; i < humans + away + bots; i++)
        PlayerInfo(i, 'p$i', i, i < humans || i >= humans + away, 0, bot: i >= humans + away),
    ];

const limits = {
  GameKind.quiz: (1, 16),
  GameKind.curve: (2, 16),
  GameKind.vukodlak: (5, 16),
  GameKind.uljez: (3, 16),
  GameKind.objasni: (4, 16),
  GameKind.koliko: (2, 16),
  GameKind.blef: (3, 16),
  GameKind.tkobi: (3, 16),
  GameKind.sumo: (2, 16),
  GameKind.tenkovi: (2, 16),
  GameKind.ideja: (3, 8),
  GameKind.postotak: (3, 16),
  GameKind.skala: (3, 16),
  GameKind.fora: (4, 16),
  GameKind.jeka: (4, 16),
};

void main() {
  test('every game at and just outside its limits', () {
    expect(limits.keys, unorderedEquals(GameKind.values));
    limits.forEach((game, l) {
      final (least, most) = l;
      expect(playersRange(game), '$least–$most igrača', reason: game.name);
      expect(gameFit(game, group(least)), isNull, reason: game.name);
      expect(gameFit(game, group(most)), isNull, reason: game.name);
      expect(gameFit(game, group(least - 1))?.problem, FitProblem.tooFew, reason: game.name);
      expect(gameFit(game, group(most + 1))?.problem, FitProblem.tooMany, reason: game.name);
    });
  });

  test('the lines', () {
    expect(gameFit(GameKind.ideja, group(16))?.line, 'Previše igrača: najviše 8, vas je 16');
    expect(gameFit(GameKind.blef, group(2))?.line, 'Treba barem 3 igrača, vas je 2');
    expect(gameFit(GameKind.quiz, group(0))?.line, 'Treba barem 1 igrač, vas je 0');
    // Curve is the one game short of players that robots can fill.
    expect(gameFit(GameKind.curve, group(1))?.line, 'Treba barem 2 igrača, vas je 1. Dodaj robota.');
    expect(gameFit(GameKind.sumo, group(1))?.line, 'Treba barem 2 igrača, vas je 1');
    expect(gameFit(GameKind.blef, group(3, bots: 1))?.line, 'Ova igra je bez robota');
  });

  test('a phone that dropped does not count', () {
    expect(gameFit(GameKind.blef, group(2, away: 1))?.problem, FitProblem.tooFew);
    expect(gameFit(GameKind.ideja, group(8, away: 8)), isNull);
  });

  test('bots play Curve, sit out Kviz and stop every other game', () {
    expect(gameFit(GameKind.curve, group(1, bots: 1)), isNull);
    expect(gameFit(GameKind.quiz, group(1, bots: 3)), isNull);
    expect(gameFit(GameKind.quiz, group(0, bots: 3))?.problem, FitProblem.tooFew);
    for (final game in GameKind.values.where((g) => g != GameKind.curve && g != GameKind.quiz)) {
      // Said first, even when the head count is also wrong.
      expect(gameFit(game, group(1, bots: 1))?.problem, FitProblem.bots, reason: game.name);
    }
  });
}
