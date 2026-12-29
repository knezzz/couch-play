import 'protocol.dart';

/// Whether a game can start with this group (design spec, "16 players"): Igraj,
/// the TV card and the phone's details all ask here.
enum FitProblem { bots, tooFew, tooMany }

(int, int) playerLimits(GameKind game) => switch (game) {
      GameKind.quiz => (1, 16),
      GameKind.curve || GameKind.koliko || GameKind.sumo || GameKind.tenkovi => (2, 16),
      GameKind.uljez || GameKind.blef || GameKind.tkobi => (3, 16),
      GameKind.objasni => (4, 16),
      GameKind.vukodlak => (5, 16),
      GameKind.postotak || GameKind.skala => (3, 16),
      GameKind.fora || GameKind.jeka => (4, 16),
      GameKind.ideja => (3, 8),
    };

String playersRange(GameKind game) {
  final (least, most) = playerLimits(game);
  return '$least–$most igrača';
}

/// A rough length of one game with the default settings, for the home card ("~10 min").
String gameLength(GameKind game) => '~${switch (game) {
      GameKind.vukodlak || GameKind.objasni => 20,
      GameKind.ideja => 25,
      GameKind.uljez || GameKind.blef || GameKind.tenkovi => 15,
      _ => 10,
    }} min';

/// Null when [game] fits. [group] is everyone in the lobby: dropped phones don't
/// count; bots play Curve, sit out Kviz and stop every other game.
({FitProblem problem, String line})? gameFit(GameKind game, Iterable<PlayerInfo> group) {
  final bots = group.where((p) => p.bot).length;
  if (bots > 0 && game != GameKind.curve && game != GameKind.quiz) {
    return (problem: FitProblem.bots, line: 'Ova igra je bez robota');
  }
  final n = group.where((p) => !p.bot && p.connected).length + (game == GameKind.curve ? bots : 0);
  final (least, most) = playerLimits(game);
  if (n < least) {
    final hint = game == GameKind.curve ? '. Dodaj robota.' : ''; // the one game robots can fill
    return (problem: FitProblem.tooFew, line: 'Treba barem $least ${least == 1 ? 'igrač' : 'igrača'}, vas je $n$hint');
  }
  if (n > most) return (problem: FitProblem.tooMany, line: 'Previše igrača: najviše $most, vas je $n');
  return null;
}
