import 'protocol.dart' show GameKind;

/// Awards on the results screen (Task 73, item 7): up to 3 per game, from the
/// game's own numbers.
///
/// A game keeps a few counters per player ([AwardStats]: stat name -> player id
/// -> count, higher is better). Its list in [awardDefs] says, in priority order,
/// which counter earns which award. [pickAwards] walks that list: the best
/// player for each counter, never one with 0, never a player who already has an
/// award, until 3 are given. A tie goes to the higher game score, then the lower
/// player id. A game with too few numbers simply shows fewer awards.
class Award {
  const Award(this.id, this.playerId, this.value);
  final String id;
  final int playerId, value;

  factory Award.fromJson(Map<String, dynamic> j) => Award(j['id'] as String, j['playerId'] as int, j['value'] as int);
  Map<String, Object?> toJson() => {'id': id, 'playerId': playerId, 'value': value};

  /// The award's name and its one-line reason (Croatian), from [awardDefs].
  /// An id this build does not know (a newer TV) shows the id and the number.
  String get name => _def(id)?.name ?? id;
  String get reason => _def(id)?.reason.replaceAll('{n}', '$value') ?? '$value';

  @override
  bool operator ==(Object other) => other is Award && other.id == id && other.playerId == playerId && other.value == value;
  @override
  int get hashCode => Object.hash(id, playerId, value);
  @override
  String toString() => 'Award($id, $playerId, $value)';
}

typedef AwardStats = Map<String, Map<int, int>>;

class AwardDef {
  const AwardDef(this.id, this.stat, this.name, this.reason);

  /// Unique over all games (a stable key on the wire).
  final String id;

  /// The counter this award is given for.
  final String stat;

  /// A noun in the nominative, no gender. The reason is a noun phrase and a
  /// number, so it is right for any count: no verb forms to agree.
  final String name, reason;
}

/// Every game's awards, most wanted first. Games that keep no counters yet are
/// not listed and show none.
const Map<GameKind, List<AwardDef>> awardDefs = {
  GameKind.quiz: [
    AwardDef('quiz-fast', 'fast', 'Munja', 'Najbržih točnih odgovora: {n}'),
    AwardDef('quiz-right', 'right', 'Enciklopedija', 'Točnih odgovora: {n}'),
  ],
  GameKind.curve: [
    AwardDef('curve-survival', 'survival', 'Žilavost', 'Najdulji opstanak u rundi: {n} s'),
  ],
  GameKind.sumo: [
    AwardDef('sumo-knock', 'knock', 'Buldožer', 'Izbačenih protivnika: {n}'),
  ],
  GameKind.tenkovi: [
    AwardDef('tenkovi-hits', 'hits', 'Snajper', 'Pogodaka: {n}'),
    AwardDef('tenkovi-taken', 'taken', 'Živi zid', 'Izdržanih pogodaka: {n}'),
  ],
  GameKind.uljez: [
    AwardDef('uljez-right', 'right', 'Detektiv', 'Glasova za pravog uljeza: {n}'),
  ],
  GameKind.tkobi: [
    AwardDef('tkobi-votes', 'votes', 'Miljenik', 'Dobivenih glasova: {n}'),
  ],
  GameKind.objasni: [
    AwardDef('objasni-explained', 'explained', 'Govornik', 'Objašnjenih riječi: {n}'),
  ],
  GameKind.ideja: [
    AwardDef('ideja-millions', 'millions', 'Zlatna ideja', 'Najviše milijuna u jednoj rundi: {n}'),
  ],
  GameKind.koliko: [
    AwardDef('koliko-exact', 'exact', 'Snajper', 'Točnih pogodaka: {n}'),
    AwardDef('koliko-closest', 'closest', 'Preciznost', 'Najbližih odgovora: {n}'),
  ],
  GameKind.blef: [
    AwardDef('blef-truth', 'truth', 'Detektiv', 'Pronađenih pravih odgovora: {n}'),
    AwardDef('blef-fooled', 'fooled', 'Iluzija', 'Uspjelih nasamarivanja: {n}'),
  ],
  GameKind.postotak: [
    AwardDef('postotak-right', 'right', 'Njuh', 'Ispravnih smjerova: {n}'),
    AwardDef('postotak-setter', 'setter', 'Procjena', 'Bodova za pogođene postotke: {n}'),
  ],
  GameKind.fora: [
    AwardDef('fora-room', 'room', 'Cijela soba', 'Odgovora koje bira cijela soba: {n}'),
    AwardDef('fora-votes', 'votes', 'Duhovitost', 'Dobivenih glasova: {n}'),
  ],
  GameKind.skala: [
    AwardDef('skala-bullseye', 'bullseye', 'Meta', 'Pogodaka u metu: {n}'),
    AwardDef('skala-giver', 'giver', 'Jasnoća', 'Bodova za tragove: {n}'),
  ],
  GameKind.jeka: [
    AwardDef('jeka-guess', 'guess', 'Telepatija', 'Pogođenih riječi: {n}'),
    AwardDef('jeka-trail', 'trail', 'Trag', 'Tragova koji su doveli do riječi: {n}'),
  ],
};

AwardDef? _def(String id) => [for (final l in awardDefs.values) ...l].where((d) => d.id == id).firstOrNull;

/// Up to [max] awards for [game] from its [stats]; [gameScores] only breaks ties.
List<Award> pickAwards(GameKind game, AwardStats stats, Map<int, int> gameScores, {int max = 3}) {
  final out = <Award>[];
  final given = <int>{};
  for (final d in awardDefs[game] ?? const <AwardDef>[]) {
    if (out.length >= max) break;
    final candidates = [
      for (final e in (stats[d.stat] ?? const <int, int>{}).entries)
        if (e.value > 0 && !given.contains(e.key)) e
    ]..sort((a, b) {
        final byValue = b.value.compareTo(a.value);
        if (byValue != 0) return byValue;
        final byScore = (gameScores[b.key] ?? 0).compareTo(gameScores[a.key] ?? 0);
        return byScore != 0 ? byScore : a.key.compareTo(b.key);
      });
    if (candidates.isEmpty) continue;
    given.add(candidates.first.key);
    out.add(Award(d.id, candidates.first.key, candidates.first.value));
  }
  return out;
}
