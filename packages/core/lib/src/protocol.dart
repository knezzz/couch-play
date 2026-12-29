import 'dart:convert';

import 'awards.dart';
import 'ideja.dart';
import 'tenkovi.dart';
import 'uljez.dart';
import 'wolf.dart';

enum GameKind { quiz, curve, vukodlak, uljez, objasni, koliko, blef, tkobi, sumo, tenkovi, ideja, postotak, skala, fora, jeka }

/// Value equality from the JSON form, so every wire type compares by content.
mixin _JsonEq {
  Map<String, Object?> toJson();
  @override
  bool operator ==(Object other) =>
      other.runtimeType == runtimeType &&
      jsonEncode(toJson()) == jsonEncode((other as _JsonEq).toJson());
  @override
  int get hashCode => jsonEncode(toJson()).hashCode;
}

class PlayerInfo with _JsonEq {
  final int id, colorIndex, sessionScore;
  final String name;
  final bool connected, bot;

  /// An id from `characterIds`; '' while none is chosen.
  final String character;
  const PlayerInfo(
      this.id, this.name, this.colorIndex, this.connected, this.sessionScore,
      {this.bot = false, this.character = ''});
  factory PlayerInfo.fromJson(Map<String, dynamic> j) => PlayerInfo(
      j['id'] as int,
      j['name'] as String,
      j['colorIndex'] as int,
      j['connected'] as bool,
      j['sessionScore'] as int,
      bot: (j['bot'] as bool?) ?? false,
      character: (j['character'] as String?) ?? '');
  @override
  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'colorIndex': colorIndex,
        'connected': connected,
        'sessionScore': sessionScore,
        'bot': bot,
        'character': character,
      };
}

/// How power-ups behave in a Curve match (the TV turns it into CurveConfig
/// values): chaos = many, balanced = today's, peaceful = none, onlyYou = only
/// the green (helpful) kinds.
enum CurveMode { chaos, balanced, peaceful, onlyYou }

/// The choices of "Bodova do pobjede" (Curve and Sumo); 0 is Automatski: 10 x (players - 1).
const winPointsChoices = [0, 10, 20, 30, 50, 70, 100];

/// Sumo's maps: normal grip, ice (sliding), or one of them at random each round.
enum SumoMap { classic, ice, random }

/// What the host can set in the lobby. Seconds, or a count of questions.
class GameSettings with _JsonEq {
  /// Time to answer a question: 10-60 in steps of 5.
  final int quizSeconds;

  /// Questions per game: 5-30 in steps of 5 (never more than the pack has).
  final int quizQuestions;

  /// How long the answer shows between questions: 2-15.
  final int revealSeconds;

  /// Curve pause before each round: 1-10.
  final int curveCountdown;

  /// Curve power-up mode.
  final CurveMode curveMode;

  /// Vukodlak: the roles that may be drawn (Vukodlak and Seljanin are always
  /// in) and whether a player who is out stays unrevealed until the end. (The
  /// day has no clock; old settings messages with a discussion time still decode.)
  final Set<WolfRole> wolfRoles;
  final bool wolfHideRoles;

  /// Uljez: the word pack (null = the TV's first pack) and the impostors the
  /// host asks for, 1-3 (what plays: [uljezImpostorCount]).
  final int uljezImpostors;

  /// Objasni: seconds per turn (45 / 60 / 90), target score (20 / 30 / 50).
  final int objasniSeconds, objasniTarget;

  /// Koliko?: seconds per question (20 / 30 / 45), questions (5 / 10 / 15).
  final int kolikoSeconds, kolikoQuestions;

  /// Blef: questions (5 / 7 / 10).
  final int blefQuestions;

  /// Tko bi?: prompts (5 / 10 / 15).
  final int tkobiPrompts;

  /// Sumo: the map and whether power-ups appear on the ring.
  final SumoMap sumoMap;
  final bool sumoPowerUps;

  /// Points that win a Curve or a Sumo match: 0 = Automatski (10 x (players - 1)), else one of [winPointsChoices].
  final int curveTarget, sumoTarget;
  /// Tenkovi: the map (or a new one every round) and the rounds (1 / 3 / 5).
  final TenkoviMapPick tenkoviMap;
  final int tenkoviRounds;

  /// Ideja za milijun: krugovi (1 / 2), seconds to think (60 / 90 / 120) and to pitch (30 / 45 / 60).
  final int idejaRounds, idejaThink, idejaPitch;

  /// Packs are multi-select in every game: the ids of the packs that are
  /// switched OFF, per game. Empty (the default) = every pack is ticked, so a
  /// pack that appears later starts ticked. The session keeps at least one
  /// pack ticked. (The old single `<game>PackId` is gone; a message carrying
  /// one still decodes, the key is ignored and every pack stays ticked.)
  final Set<String> quizOffPacks, uljezOffPacks, objasniOffPacks, kolikoOffPacks, blefOffPacks, tkobiOffPacks;

  /// Ideja's problem and word packs share one set (their ids differ).
  final Set<String> idejaOffPacks;

  /// The off-set of [game] (empty for a game without packs).
  Set<String> offPacks(GameKind game) => switch (game) {
        GameKind.quiz => quizOffPacks,
        GameKind.uljez => uljezOffPacks,
        GameKind.objasni => objasniOffPacks,
        GameKind.koliko => kolikoOffPacks,
        GameKind.blef => blefOffPacks,
        GameKind.tkobi => tkobiOffPacks,
        GameKind.ideja => idejaOffPacks,
        _ => const {},
      };

  static const defaultWolfRoles = {
    WolfRole.wolf,
    WolfRole.villager,
    WolfRole.seer,
    WolfRole.doc,
    WolfRole.hunter,
    WolfRole.herb,
  };
  const GameSettings({
    this.quizSeconds = 20,
    this.quizQuestions = 10,
    this.revealSeconds = 4,
    this.curveCountdown = 2,
    this.curveMode = CurveMode.balanced,
    this.wolfRoles = defaultWolfRoles,
    this.wolfHideRoles = true,
    this.uljezImpostors = 1,
    this.objasniSeconds = 60,
    this.objasniTarget = 30,
    this.kolikoSeconds = 30,
    this.kolikoQuestions = 10,
    this.blefQuestions = 7,
    this.tkobiPrompts = 10,
    this.sumoMap = SumoMap.classic,
    this.sumoPowerUps = true,
    this.curveTarget = 0,
    this.sumoTarget = 0,
    this.tenkoviMap = TenkoviMapPick.random,
    this.tenkoviRounds = 3,
    this.quizOffPacks = const {},
    this.uljezOffPacks = const {},
    this.objasniOffPacks = const {},
    this.kolikoOffPacks = const {},
    this.blefOffPacks = const {},
    this.tkobiOffPacks = const {},
    this.idejaRounds = 1,
    this.idejaThink = 90,
    this.idejaPitch = 45,
    this.idejaOffPacks = const {},
  });
  factory GameSettings.fromJson(Map<String, dynamic> j) => GameSettings(
      quizSeconds: j['quizSeconds'] as int,
      quizQuestions: j['quizQuestions'] as int,
      revealSeconds: j['revealSeconds'] as int,
      curveCountdown: j['curveCountdown'] as int,
      curveMode: j['curveMode'] == null
          ? CurveMode.balanced
          : CurveMode.values.byName(j['curveMode'] as String),
      wolfRoles: j['wolfRoles'] == null
          ? defaultWolfRoles
          : {for (final n in j['wolfRoles'] as List) WolfRole.values.byName(n as String)},
      wolfHideRoles: (j['wolfHideRoles'] as bool?) ?? true,
      uljezImpostors: (j['uljezImpostors'] as int?) ?? 1,
      objasniSeconds: (j['objasniSeconds'] as int?) ?? 60,
      objasniTarget: (j['objasniTarget'] as int?) ?? 30,
      kolikoSeconds: (j['kolikoSeconds'] as int?) ?? 30,
      kolikoQuestions: (j['kolikoQuestions'] as int?) ?? 10,
      blefQuestions: (j['blefQuestions'] as int?) ?? 7,
      tkobiPrompts: (j['tkobiPrompts'] as int?) ?? 10,
      sumoMap: SumoMap.values.asNameMap()[j['sumoMap']] ?? SumoMap.classic,
      sumoPowerUps: (j['sumoPowerUps'] as bool?) ?? true,
      curveTarget: _winPoints(j['curveTarget']),
      sumoTarget: _winPoints(j['sumoTarget']),
      tenkoviMap: j['tenkoviMap'] == null
          ? TenkoviMapPick.random
          : (TenkoviMapPick.values.asNameMap()[j['tenkoviMap']] ?? TenkoviMapPick.random),
      tenkoviRounds: (j['tenkoviRounds'] as int?) ?? 3,
      quizOffPacks: _ids(j['quizOffPacks']),
      uljezOffPacks: _ids(j['uljezOffPacks']),
      objasniOffPacks: _ids(j['objasniOffPacks']),
      kolikoOffPacks: _ids(j['kolikoOffPacks']),
      blefOffPacks: _ids(j['blefOffPacks']),
      tkobiOffPacks: _ids(j['tkobiOffPacks']),
      idejaRounds: (j['idejaRounds'] as int?) ?? 1,
      idejaThink: (j['idejaThink'] as int?) ?? 90,
      idejaPitch: (j['idejaPitch'] as int?) ?? 45,
      idejaOffPacks: _ids(j['idejaOffPacks']));

  /// A win-points value from JSON or from a caller: one of the choices, else Automatski (0).
  static int _winPoints(Object? v) => v is int && winPointsChoices.contains(v) ? v : 0;

  static Set<String> _ids(Object? v) => v == null ? const {} : {for (final e in v as List) e as String};

  /// The same settings with the off-sets of the games in [off] replaced.
  GameSettings withOffPacks(Map<GameKind, Set<String>> off) => GameSettings(
      quizSeconds: quizSeconds,
      quizQuestions: quizQuestions,
      revealSeconds: revealSeconds,
      curveCountdown: curveCountdown,
      curveMode: curveMode,
      wolfRoles: wolfRoles,
      wolfHideRoles: wolfHideRoles,
      uljezImpostors: uljezImpostors,
      objasniSeconds: objasniSeconds,
      objasniTarget: objasniTarget,
      kolikoSeconds: kolikoSeconds,
      kolikoQuestions: kolikoQuestions,
      blefQuestions: blefQuestions,
      tkobiPrompts: tkobiPrompts,
      sumoMap: sumoMap,
      sumoPowerUps: sumoPowerUps,
      curveTarget: curveTarget,
      sumoTarget: sumoTarget,
      tenkoviMap: tenkoviMap,
      tenkoviRounds: tenkoviRounds,
      quizOffPacks: off[GameKind.quiz] ?? quizOffPacks,
      uljezOffPacks: off[GameKind.uljez] ?? uljezOffPacks,
      objasniOffPacks: off[GameKind.objasni] ?? objasniOffPacks,
      kolikoOffPacks: off[GameKind.koliko] ?? kolikoOffPacks,
      blefOffPacks: off[GameKind.blef] ?? blefOffPacks,
      tkobiOffPacks: off[GameKind.tkobi] ?? tkobiOffPacks,
      idejaRounds: idejaRounds,
      idejaThink: idejaThink,
      idejaPitch: idejaPitch,
      idejaOffPacks: off[GameKind.ideja] ?? idejaOffPacks);

  /// The same values pulled into range and onto their steps.
  GameSettings clamped() {
    // The allowed value nearest to v (the lower one on a tie).
    int oneOf(int v, List<int> allowed) =>
        allowed.reduce((a, b) => (a - v).abs() <= (b - v).abs() ? a : b);
    int snap(int v, int lo, int hi, int step) =>
        ((v / step).round() * step).clamp(lo, hi);
    return GameSettings(
      quizSeconds: snap(quizSeconds, 10, 60, 5),
      quizQuestions: snap(quizQuestions, 5, 30, 5),
      revealSeconds: snap(revealSeconds, 2, 15, 1),
      curveCountdown: snap(curveCountdown, 1, 10, 1),
      curveMode: curveMode,
      wolfRoles: {...wolfRoles, ...wolfAlwaysOn},
      wolfHideRoles: wolfHideRoles,
      uljezImpostors: uljezImpostors.clamp(1, 3),
      objasniSeconds: oneOf(objasniSeconds, const [45, 60, 90]),
      objasniTarget: oneOf(objasniTarget, const [20, 30, 50]),
      kolikoSeconds: oneOf(kolikoSeconds, const [20, 30, 45]),
      kolikoQuestions: oneOf(kolikoQuestions, const [5, 10, 15]),
      blefQuestions: oneOf(blefQuestions, const [5, 7, 10]),
      tkobiPrompts: oneOf(tkobiPrompts, const [5, 10, 15]),
      sumoMap: sumoMap,
      sumoPowerUps: sumoPowerUps,
      curveTarget: _winPoints(curveTarget),
      sumoTarget: _winPoints(sumoTarget),
      tenkoviMap: tenkoviMap,
      tenkoviRounds: oneOf(tenkoviRounds, const [1, 3, 5]),
      quizOffPacks: quizOffPacks,
      uljezOffPacks: uljezOffPacks,
      objasniOffPacks: objasniOffPacks,
      kolikoOffPacks: kolikoOffPacks,
      blefOffPacks: blefOffPacks,
      tkobiOffPacks: tkobiOffPacks,
      idejaRounds: idejaRounds.clamp(1, 2),
      idejaThink: oneOf(idejaThink, const [60, 90, 120]),
      idejaPitch: oneOf(idejaPitch, const [30, 45, 60]),
      idejaOffPacks: idejaOffPacks,
    );
  }

  @override
  Map<String, Object?> toJson() => {
        'quizSeconds': quizSeconds,
        'quizQuestions': quizQuestions,
        'revealSeconds': revealSeconds,
        'curveCountdown': curveCountdown,
        'curveMode': curveMode.name,
        'wolfRoles': [for (final r in WolfRole.values) if (wolfRoles.contains(r)) r.name],
        'wolfHideRoles': wolfHideRoles,
        'uljezImpostors': uljezImpostors,
        'objasniSeconds': objasniSeconds,
        'objasniTarget': objasniTarget,
        'kolikoSeconds': kolikoSeconds,
        'kolikoQuestions': kolikoQuestions,
        'blefQuestions': blefQuestions,
        'tkobiPrompts': tkobiPrompts,
        'sumoMap': sumoMap.name,
        'sumoPowerUps': sumoPowerUps,
        'curveTarget': curveTarget,
        'sumoTarget': sumoTarget,
        'tenkoviMap': tenkoviMap.name,
        'tenkoviRounds': tenkoviRounds,
        'quizOffPacks': (quizOffPacks.toList()..sort()),
        'uljezOffPacks': (uljezOffPacks.toList()..sort()),
        'objasniOffPacks': (objasniOffPacks.toList()..sort()),
        'kolikoOffPacks': (kolikoOffPacks.toList()..sort()),
        'blefOffPacks': (blefOffPacks.toList()..sort()),
        'tkobiOffPacks': (tkobiOffPacks.toList()..sort()),
        'idejaRounds': idejaRounds,
        'idejaThink': idejaThink,
        'idejaPitch': idejaPitch,
        'idejaOffPacks': (idejaOffPacks.toList()..sort()),
      };
}

class PackInfo with _JsonEq {
  final String id, title;
  final int questionCount;

  /// The pack has questions with a picture (a tag on the pack grid).
  final bool pictures;

  /// A pack added recently: the six packs of Task 28, or one the host
  /// uploaded since the TV app started (a tag on the pack grid).
  final bool isNew;

  /// Ideja za milijun only: 'problems' or 'words', what [questionCount] counts.
  final String? group;
  const PackInfo(this.id, this.title, this.questionCount, {this.pictures = false, this.isNew = false, this.group});
  factory PackInfo.fromJson(Map<String, dynamic> j) => PackInfo(
      j['id'] as String, j['title'] as String, j['questionCount'] as int,
      pictures: (j['pictures'] as bool?) ?? false, isNew: (j['isNew'] as bool?) ?? false, group: j['group'] as String?);
  @override
  Map<String, Object?> toJson() =>
      {'id': id, 'title': title, 'questionCount': questionCount, 'pictures': pictures, 'isNew': isNew, if (group != null) 'group': group};
}

class Placement with _JsonEq {
  final int playerId, place, gameScore, sessionPoints;
  const Placement(this.playerId, this.place, this.gameScore, this.sessionPoints);
  factory Placement.fromJson(Map<String, dynamic> j) => Placement(
      j['playerId'] as int,
      j['place'] as int,
      j['gameScore'] as int,
      j['sessionPoints'] as int);
  @override
  Map<String, Object?> toJson() => {
        'playerId': playerId,
        'place': place,
        'gameScore': gameScore,
        'sessionPoints': sessionPoints,
      };
}

sealed class Message with _JsonEq {
  const Message();
  String get type;
  Map<String, Object?> get fields => const {};

  @override
  Map<String, Object?> toJson() => {'type': type, ...fields};

  String encode() => jsonEncode(toJson());

  /// Returns null for malformed JSON, an unknown type or wrong field types.
  static Message? decode(String raw) {
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      List<T> list<T>(String k, T Function(Map<String, dynamic>) f) =>
          [for (final e in m[k] as List) f(e as Map<String, dynamic>)];
      return switch (m['type']) {
        'join' => Join(m['name'] as String, m['token'] as String,
            character: m['character'] as String?),
        'character' => SetCharacter(m['id'] as String),
        'steer' =>
          Steer(left: m['left'] as bool, right: m['right'] as bool),
        'sumoMove' => SumoMove(m['dir'] as int, m['force'] as int),
        'sumoDash' => const SumoDash(),
        'answer' => Answer(m['index'] as int),
        'start' => StartGame(
            GameKind.values.byName(m['game'] as String), m['packId'] as String?),
        'kick' => Kick(m['playerId'] as int),
        'bots' => SetBots(m['count'] as int),
        'settings' => SetSettings(GameSettings.fromJson(m)),
        'select' => SelectGame(m['game'] == null ? null : GameKind.values.byName(m['game'] as String)),
        'nightPick' => NightPick(m['target'] as int?, special: m['special'] as bool),
        'vote' => Vote(m['target'] as int?),
        'uljezDone' => const UljezDone(),
        'hostIs' => HostIs(m['host'] as int),
        'gamePlayers' => GamePlayers([for (final x in m['players'] as List) PlayerInfo.fromJson(x as Map<String, dynamic>)]),
        'readyToVote' => ReadyToVote(m['on'] as bool),
        'readyToPlay' => const ReadyToPlay(),
        'guess' => Guess(m['index'] as int),
        'postotakSet' => PostotakSet(m['value'] as int),
        'postotakGuess' => PostotakGuess(m['higher'] as bool),
        'postotakAsk' => PostotakAsk(
            number: m['number'] as int,
            total: m['total'] as int,
            seconds: m['seconds'] as int,
            q: m['q'] as String,
            who: m['who'] as String,
            year: m['year'] as int,
            setterId: m['setterId'] as int,
            said: m['said'] as int?,
            mine: m['mine'] as bool?,
            source: (m['source'] as String?) ?? ''),
        'postotakResult' => PostotakResult(
            percent: m['percent'] as int,
            setterId: m['setterId'] as int,
            said: m['said'] as int?,
            mine: m['mine'] as bool?,
            points: m['points'] as int,
            total: m['total'] as int,
            standings: [for (final x in (m['standings'] as List? ?? const [])) [for (final v in x as List) v as int]],
            next: (m['next'] as int?) ?? 0),
        'skalaClue' => SkalaClue(m['text'] as String),
        'skalaGuess' => SkalaGuess(m['value'] as int),
        'skalaAsk' => SkalaAsk(
            number: m['number'] as int,
            total: m['total'] as int,
            seconds: m['seconds'] as int,
            left: m['left'] as String,
            right: m['right'] as String,
            giverId: m['giverId'] as int,
            clue: m['clue'] as String,
            target: m['target'] as int?,
            sent: m['sent'] as int?),
        'skalaResult' => SkalaResult(
            target: m['target'] as int,
            giverId: m['giverId'] as int,
            clue: m['clue'] as String,
            guess: m['guess'] as int?,
            points: m['points'] as int,
            total: m['total'] as int),
        'foraAnswer' => ForaAnswer(m['text'] as String),
        'foraVote' => ForaVote(m['index'] as int),
        'foraWrite' => ForaWrite(
            round: m['round'] as int,
            rounds: m['rounds'] as int,
            seconds: m['seconds'] as int,
            prompt: m['prompt'] as String,
            sent: m['sent'] as String?),
        'foraBallot' => ForaBallot(
            seconds: m['seconds'] as int,
            prompt: m['prompt'] as String,
            answers: [for (final e in m['answers'] as List) e as String],
            canVote: m['canVote'] as bool,
            picked: m['picked'] as int?),
        'foraResult' => ForaResult(
            points: m['points'] as int,
            total: m['total'] as int,
            authors: [for (final x in (m['authors'] as List? ?? const [])) x as int],
            scores: [for (final x in (m['scores'] as List? ?? const [])) x as int],
            bonus: (m['bonus'] as int?) ?? -1,
            standings: [for (final x in (m['standings'] as List? ?? const [])) [for (final v in x as List) v as int]]),
        'jekaClue' => JekaClue(m['text'] as String),
        'jekaCross' => JekaCross(m['a'] as int, m['b'] as int),
        'jekaDone' => const JekaDone(),
        'jekaGuess' => JekaGuess(m['text'] as String),
        'jekaWrite' => JekaWrite(
            number: m['number'] as int,
            total: m['total'] as int,
            seconds: m['seconds'] as int,
            guesserId: m['guesserId'] as int,
            word: m['word'] as String?,
            sent: m['sent'] as String?),
        'jekaCheck' => JekaCheck(
            seconds: m['seconds'] as int,
            canCheck: m['canCheck'] as bool,
            clues: [for (final e in m['clues'] as List) e as String]),
        'jekaGuessAsk' => JekaGuessAsk(
            seconds: m['seconds'] as int,
            canGuess: m['canGuess'] as bool,
            clues: [for (final e in m['clues'] as List) e as String],
            sent: m['sent'] as String?),
        'jekaResult' => JekaResult(
            word: m['word'] as String,
            guess: m['guess'] as String?,
            right: m['right'] as bool,
            points: m['points'] as int,
            total: m['total'] as int),
        'number' => NumberAnswer((m['value'] as num).toDouble()),
        'blefFake' => BlefFake(m['text'] as String),
        'blefPick' => BlefPick(m['index'] as int),
        'idejaSwap' => IdejaSwap(m['index'] as int),
        'idejaName' => IdejaName(m['text'] as String),
        'idejaDone' => const IdejaDone(),
        'idejaPlace' => IdejaPlace(m['cheque'] as int, m['idea'] as int),
        'idejaConfirm' => const IdejaConfirm(),
        'idejaGo' => const IdejaGo(),
        'idejaState' => IdejaState._fromJson(m),
        'packScreen' => PackScreen(m['open'] as bool),
        'reshuffle' => const Reshuffle(),
        'go' => const Go(),
        'objasniAction' => ObjasniAction(ObjasniAct.values.byName(m['act'] as String), wordNo: m['wordNo'] as int?),
        'shoot' => Shoot(m['target'] as int?),
        'ping' => Ping(m['t'] as int),
        'welcome' =>
          Welcome(m['playerId'] as int, m['colorIndex'] as int, m['token'] as String,
              character: (m['character'] as String?) ?? ''),
        'lobby' => LobbyState(
            players: list('players', PlayerInfo.fromJson),
            packs: list('packs', PackInfo.fromJson),
            hostId: m['hostId'] as int,
            uljezPacks: m['uljezPacks'] == null ? const [] : list('uljezPacks', PackInfo.fromJson),
            objasniPacks: m['objasniPacks'] == null ? const [] : list('objasniPacks', PackInfo.fromJson),
            kolikoPacks: m['kolikoPacks'] == null ? const [] : list('kolikoPacks', PackInfo.fromJson),
            blefPacks: m['blefPacks'] == null ? const [] : list('blefPacks', PackInfo.fromJson),
            tkobiPacks: m['tkobiPacks'] == null ? const [] : list('tkobiPacks', PackInfo.fromJson),
            idejaPacks: m['idejaPacks'] == null ? const [] : list('idejaPacks', PackInfo.fromJson),
            selected: m['selected'] == null
                ? null
                : GameKind.values.byName(m['selected'] as String),
            changes: _changes(m['changes']),
            changed: _change(m['changed']),
            hostView: HostView.values.asNameMap()[m['hostView']] ?? HostView.home,
            settings: m['settings'] == null
                ? const GameSettings()
                : GameSettings.fromJson(m['settings'] as Map<String, dynamic>)),
        'quizQ' => QuizQuestion(m['number'] as int, m['total'] as int,
            [for (final c in m['choices'] as List) c as String], m['seconds'] as int),
        'quizReveal' => QuizReveal(
            m['correctIndex'] as int, m['yourPoints'] as int, m['yourTotal'] as int),
        'curve' => CurveStatus(
            alive: m['alive'] as bool,
            score: m['score'] as int,
            target: m['target'] as int,
            round: m['round'] as int?,
            end: m['end'] == null ? null : RoundEnd.values.byName(m['end'] as String),
            sumo: (m['sumo'] as bool?) ?? false),
        'results' => Results(list('placements', Placement.fromJson),
            awards: m['awards'] == null ? const [] : list('awards', Award.fromJson)),
        'effect' => Effect(m['name'] as String),
        'role' => RoleMsg(WolfRole.values.byName(m['role'] as String),
            [for (final e in m['mates'] as List) e as int],
            [for (final e in m['possible'] as List) WolfRole.values.byName(e as String)],
            hide: m['hide'] as bool),
        'night' => NightPrompt(
            night: m['night'] as int,
            text: m['text'] as String,
            choices: [for (final e in m['choices'] as List) e as String],
            ids: [for (final e in m['ids'] as List) e as int],
            picked: m['picked'] as int?,
            picked2: m['picked2'] as int?,
            special: m['special'] as bool,
            out: [for (final e in (m['out'] as List?) ?? const []) e as int],
            power: (m['power'] as bool?) ?? false,
            done: (m['done'] as bool?) ?? false),
        'morning' => Morning(m['day'] as int, m['text'] as String),
        'votePrompt' => VotePrompt(
            day: m['day'] as int,
            seconds: m['seconds'] as int,
            ids: [for (final e in m['ids'] as List) e as int],
            canVote: m['canVote'] as bool,
            picked: m['picked'] as int?),
        'farewell' => Farewell(
            seconds: m['seconds'] as int, ids: [for (final e in m['ids'] as List) e as int]),
        'wolfEnd' => WolfEnd(WolfWinner.values.byName(m['winner'] as String), {
            for (final e in (m['roles'] as Map<String, dynamic>).entries)
              int.parse(e.key): WolfRole.values.byName(e.value as String)
          }),
        'uljezWord' => UljezWord(m['word'] as String),
        'playWait' => PlayWait(ready: m['ready'] as bool, count: m['count'] as int, total: m['total'] as int),
        'voteWish' => VoteWish(
            open: m['open'] as bool, ready: m['ready'] as bool, want: m['want'] as int, needed: m['needed'] as int),
        'uljezTurn' => UljezTurn(
            round: m['round'] as int,
            speaker: m['speaker'] as int?,
            seconds: m['seconds'] as int,
            stage: m['stage'] as String),
        'uljezGuess' => UljezGuess(
            seconds: m['seconds'] as int, options: [for (final e in m['options'] as List) e as String]),
        'uljezEnd' => UljezEnd(UljezWinner.values.byName(m['winner'] as String), m['village'] as String,
            m['impostor'] as String, [for (final e in m['impostors'] as List) e as int]),
        'tkobiAsk' => TkobiAsk(
            number: m['number'] as int,
            total: m['total'] as int,
            seconds: m['seconds'] as int,
            text: m['text'] as String,
            ids: [for (final e in m['ids'] as List) e as int],
            picked: m['picked'] as int?),
        'tkobiResult' => TkobiResult(
            counts: {
              for (final e in (m['counts'] as Map<String, dynamic>).entries) int.parse(e.key): e.value as int
            },
            crowned: [for (final e in m['crowned'] as List) e as int],
            votedRight: m['votedRight'] as bool,
            points: m['points'] as int,
            total: m['total'] as int),
        'blefWrite' => BlefWrite(
            number: m['number'] as int,
            total: m['total'] as int,
            seconds: m['seconds'] as int,
            q: m['q'] as String,
            sent: m['sent'] as String?),
        'blefList' => BlefList(
            seconds: m['seconds'] as int,
            options: [for (final e in m['options'] as List) e as String],
            ids: [for (final e in m['ids'] as List) e as int],
            picked: m['picked'] as int?),
        'blefResult' => BlefResult(
            points: m['points'] as int,
            total: m['total'] as int,
            foundTruth: m['foundTruth'] as bool,
            fooled: m['fooled'] as int),
        'kolikoAsk' => KolikoAsk(
            number: m['number'] as int,
            total: m['total'] as int,
            seconds: m['seconds'] as int,
            q: m['q'] as String,
            unit: m['unit'] as String,
            sent: (m['sent'] as num?)?.toDouble()),
        'kolikoResult' => KolikoResult(
            answer: (m['answer'] as num).toDouble(),
            value: (m['value'] as num?)?.toDouble(),
            rank: m['rank'] as int?,
            points: m['points'] as int,
            total: m['total'] as int,
            unit: (m['unit'] as String?) ?? ''),
        'objasniTeams' => ObjasniTeams(
            team: m['team'] as int,
            teams: [
              for (final t in m['teams'] as List) [for (final e in t as List) e as int]
            ]),
        'objasniTurn' => ObjasniTurn(
            stage: ObjasniStage.values.byName(m['stage'] as String),
            role: ObjasniRole.values.byName(m['role'] as String),
            team: m['team'] as int,
            explainer: m['explainer'] as int,
            word: m['word'] as String?,
            wordNo: (m['wordNo'] as int?) ?? 0,
            seconds: m['seconds'] as int,
            scores: [for (final e in m['scores'] as List) e as int]),
        'tkFire' => TenkoviFire(m['angle'] as int, m['power'] as int,
            TenkoviShell.values.byName(m['shell'] as String)),
        'tkDrive' => TenkoviDrive.valid(m['dir'] as int),
        'tkJump' => const TenkoviJump(),
        'tkTurn' => TenkoviTurn(
            stage: m['stage'] as String,
            round: m['round'] as int,
            rounds: m['rounds'] as int,
            turn: (m['turn'] as int?) ?? 1,
            map: TenkoviMap.values.byName(m['map'] as String),
            wind: m['wind'] as int,
            alive: m['alive'] as bool,
            hp: m['hp'] as int,
            maxHp: (m['maxHp'] as int?) ?? Tenkovi.maxHp,
            seconds: (m['seconds'] as int?) ?? 0,
            offer: [
              for (final c in (m['offer'] as List?) ?? const [])
                (TenkoviShell.values.byName((c as List)[0] as String), TenkoviRarity.values.byName(c[1] as String)),
            ],
            ready: m['ready'] as int,
            total: m['total'] as int,
            sent: m['sent'] == null ? null : [for (final e in m['sent'] as List) e as int],
            last: m['last'] == null ? null : [for (final e in m['last'] as List) e as int],
            points: (m['points'] as int?) ?? 0,
            score: (m['score'] as int?) ?? 0,
            winner: m['winner'] as int?,
            waiting: [for (final e in (m['waiting'] as List?) ?? const []) e as int],
            ground: _tkGround(m['ground'] as List?),
            x: _tkX(m['x'] as int?)),
        'pong' => Pong(m['t'] as int),
        'yourMove' => YourMove(next: m['next'] as bool),
        'waiting' => Waiting(m['reason'] as String),
        'error' => ErrorMsg(m['message'] as String),
        'kicked' => const Kicked(),
        _ => null,
      };
    } catch (_) {
      return null;
    }
  }
}

/// Empty, or exactly [TenkoviTurn.groundLength] heights on the board; else throws.
List<int> _tkGround(List? g) {
  final l = [for (final e in g ?? const []) e as int];
  if (l.isNotEmpty && (l.length != TenkoviTurn.groundLength || l.any((h) => h < 0 || h > Tenkovi.h))) {
    throw const FormatException('tkTurn ground');
  }
  return l;
}

int? _tkX(int? x) => x == null || (x >= 0 && x < Tenkovi.w) ? x : throw const FormatException('tkTurn x');

// Phone -> TV

class Join extends Message {
  final String name, token;

  /// A character the phone proposes; the TV may give another if it is taken.
  final String? character;
  const Join(this.name, this.token, {this.character});
  @override
  String get type => 'join';
  @override
  Map<String, Object?> get fields =>
      {'name': name, 'token': token, 'character': character};
}

/// Lobby only: change my character. A taken one is refused with an ErrorMsg.
class SetCharacter extends Message {
  final String id;
  const SetCharacter(this.id);
  @override
  String get type => 'character';
  @override
  Map<String, Object?> get fields => {'id': id};
}

class Steer extends Message {
  final bool left, right;
  const Steer({required this.left, required this.right});
  @override
  String get type => 'steer';
  @override
  Map<String, Object?> get fields => {'left': left, 'right': right};
}

/// Phone -> TV, Sumo: where the joystick points ([dir] 0-15, 0 = right, counter-clockwise
/// in steps of 22.5 degrees) and how hard it is pulled ([force] 0-3, 0 = let go). Sent when
/// either changes, never per frame.
class SumoMove extends Message {
  final int dir, force;
  const SumoMove(this.dir, this.force);
  @override
  String get type => 'sumoMove';
  @override
  Map<String, Object?> get fields => {'dir': dir, 'force': force};
}

/// Phone -> TV, Sumo: the Dash button was pressed.
class SumoDash extends Message {
  const SumoDash();
  @override
  String get type => 'sumoDash';
}

class Answer extends Message {
  final int index;
  const Answer(this.index);
  @override
  String get type => 'answer';
  @override
  Map<String, Object?> get fields => {'index': index};
}

class StartGame extends Message {
  final GameKind game;
  final String? packId;
  const StartGame(this.game, this.packId);
  @override
  String get type => 'start';
  @override
  Map<String, Object?> get fields => {'game': game.name, 'packId': packId};
}

class Kick extends Message {
  final int playerId;
  const Kick(this.playerId);
  @override
  String get type => 'kick';
  @override
  Map<String, Object?> get fields => {'playerId': playerId};
}

/// Host only: how many bots to have in the lobby. The TV clamps it so that
/// players + bots never exceed 16.
class SetBots extends Message {
  final int count;
  const SetBots(this.count);
  @override
  String get type => 'bots';
  @override
  Map<String, Object?> get fields => {'count': count};
}

/// Host only, lobby only: the game settings. The TV clamps them and answers
/// with a fresh [LobbyState].
class SetSettings extends Message {
  final GameSettings settings;
  const SetSettings(this.settings);
  @override
  String get type => 'settings';
  @override
  Map<String, Object?> get fields => settings.toJson();
}

/// Host only, lobby only: the game whose details the host is looking at
/// (null: the carousel). The TV shows it to everyone via [LobbyState.selected].
class SelectGame extends Message {
  final GameKind? game;
  const SelectGame(this.game);
  @override
  String get type => 'select';
  @override
  Map<String, Object?> get fields => {'game': game?.name};
}

/// Host phone -> TV, lobby only: the host opened ([open]) or closed the pack
/// screen. The TV shows its pack grid meanwhile. A phone that is not the host
/// is ignored.
class PackScreen extends Message {
  final bool open;
  const PackScreen(this.open);
  @override
  String get type => 'packScreen';
  @override
  Map<String, Object?> get fields => {'open': open};
}

class Ping extends Message {
  final int t;
  const Ping(this.t);
  @override
  String get type => 'ping';
  @override
  Map<String, Object?> get fields => {'t': t};
}

// TV -> phone

class Welcome extends Message {
  final int playerId, colorIndex;
  final String token;

  /// This player's character id; '' if none.
  final String character;
  const Welcome(this.playerId, this.colorIndex, this.token, {this.character = ''});
  @override
  String get type => 'welcome';
  @override
  Map<String, Object?> get fields =>
      {'playerId': playerId, 'colorIndex': colorIndex, 'token': token, 'character': character};
}

/// What a lobby change was: a setting's value ([setting], with [LobbyChange.key]
/// and the old and new value), the host moving to another game ([game]), the
/// TV settings panel opened with the remote ([settings]) or the host opening
/// the pack screen ([packs]).
enum ChangeKind { setting, game, settings, packs }

/// Who made it: the host's phone or the TV remote.
enum ChangeBy { phone, remote }

/// Where the host is, for the screens that watch: the game card ([home]), the
/// settings (the TV panel is open) or the pack screen ([packs]).
enum HostView { home, settings, packs }

/// One line of "what the host changed". Each screen words it with its own
/// labels. `old` and `new` are the raw JSON values of the `GameSettings` key
/// (an int, a bool, an enum name, a sorted list of ids for a `*OffPacks` key);
/// 'bots' is the one key that is not a setting (an int).
class LobbyChange with _JsonEq {
  final ChangeKind kind;

  /// The game the change is about; null when no game was open.
  final GameKind? game;
  final String? key;
  final Object? old, new_;
  final ChangeBy by;
  const LobbyChange.setting(this.game, String this.key, this.old, this.new_, this.by) : kind = ChangeKind.setting;
  const LobbyChange.game(this.game, this.by)
      : kind = ChangeKind.game,
        key = null,
        old = null,
        new_ = null;
  const LobbyChange.settings(this.game, this.by)
      : kind = ChangeKind.settings,
        key = null,
        old = null,
        new_ = null;
  const LobbyChange.packs(this.game, this.by)
      : kind = ChangeKind.packs,
        key = null,
        old = null,
        new_ = null;
  const LobbyChange._(this.kind, this.game, this.key, this.old, this.new_, this.by);

  /// Throws on an unknown kind or by (the lobby decode drops such an entry).
  factory LobbyChange.fromJson(Map<String, dynamic> j) => LobbyChange._(
      ChangeKind.values.byName(j['kind'] as String),
      j['game'] == null ? null : GameKind.values.byName(j['game'] as String),
      j['key'] as String?,
      j['old'],
      j['new'],
      ChangeBy.values.byName(j['by'] as String));
  @override
  Map<String, Object?> toJson() => {
        'kind': kind.name,
        'game': game?.name,
        'key': key,
        'old': old,
        'new': new_,
        'by': by.name,
      };
}

class LobbyState extends Message {
  final List<PlayerInfo> players;
  final List<PackInfo> packs;
  final int hostId;
  final GameSettings settings;

  /// Uljez word packs (questionCount = number of word pairs).
  final List<PackInfo> uljezPacks;

  /// The packs of the party games (questionCount = words / questions / prompts).
  final List<PackInfo> objasniPacks, kolikoPacks, blefPacks, tkobiPacks;

  /// Ideja's problem and word packs, in one list (questionCount = entries).
  final List<PackInfo> idejaPacks;

  /// The game every screen shows (the host moves it with ‹ › or the remote's
  /// ◀ ▶). Set whenever the TV runs a lobby; null only from an older TV.
  final GameKind? selected;

  /// What the host changed, newest first, at most 5.
  final List<LobbyChange> changes;

  /// The setting change to outline on every screen (cleared by a game change).
  final LobbyChange? changed;

  /// Where the host is (the TV opens its settings panel or pack grid to match).
  final HostView hostView;
  const LobbyState(
      {required this.players,
      required this.packs,
      required this.hostId,
      this.selected,
      this.changes = const [],
      this.changed,
      this.hostView = HostView.home,
      this.uljezPacks = const [],
      this.objasniPacks = const [],
      this.kolikoPacks = const [],
      this.blefPacks = const [],
      this.tkobiPacks = const [],
      this.idejaPacks = const [],
      this.settings = const GameSettings()});
  @override
  String get type => 'lobby';
  @override
  Map<String, Object?> get fields => {
        'players': [for (final p in players) p.toJson()],
        'packs': [for (final p in packs) p.toJson()],
        'hostId': hostId,
        'selected': selected?.name,
        'changes': [for (final c in changes) c.toJson()],
        'changed': changed?.toJson(),
        'hostView': hostView.name,
        'uljezPacks': [for (final p in uljezPacks) p.toJson()],
        'objasniPacks': [for (final p in objasniPacks) p.toJson()],
        'kolikoPacks': [for (final p in kolikoPacks) p.toJson()],
        'blefPacks': [for (final p in blefPacks) p.toJson()],
        'tkobiPacks': [for (final p in tkobiPacks) p.toJson()],
        'idejaPacks': [for (final p in idejaPacks) p.toJson()],
        'settings': settings.toJson(),
      };
}

class QuizQuestion extends Message {
  final int number, total, seconds;
  final List<String> choices;
  const QuizQuestion(this.number, this.total, this.choices, this.seconds);
  @override
  String get type => 'quizQ';
  @override
  Map<String, Object?> get fields => {
        'number': number,
        'total': total,
        'choices': choices,
        'seconds': seconds,
      };
}

class QuizReveal extends Message {
  final int correctIndex, yourPoints, yourTotal;
  const QuizReveal(this.correctIndex, this.yourPoints, this.yourTotal);
  @override
  String get type => 'quizReveal';
  @override
  Map<String, Object?> get fields => {
        'correctIndex': correctIndex,
        'yourPoints': yourPoints,
        'yourTotal': yourTotal,
      };
}

/// How a Curve round ended for one phone: it won it, it tied (crashed on the
/// last tick with the others), or someone else won / it crashed earlier.
enum RoundEnd { won, tie, over }

class CurveStatus extends Message {
  final bool alive;
  final int score, target;

  /// The current round of the match, 1-based; null from an older TV.
  final int? round;

  /// Set once the round is over (the same message that carries the new score);
  /// null while it runs and from an older TV.
  final RoundEnd? end;

  /// True when the match is Sumo (the same status serves both games); false from an older TV.
  final bool sumo;
  const CurveStatus(
      {required this.alive,
      required this.score,
      required this.target,
      this.round,
      this.end,
      this.sumo = false});
  @override
  String get type => 'curve';
  @override
  Map<String, Object?> get fields => {
        'alive': alive,
        'score': score,
        'target': target,
        'round': round,
        'end': end?.name,
        'sumo': sumo,
      };
}

class Results extends Message {
  final List<Placement> placements;

  /// Up to 3 awards from the game's own numbers (empty for a game with none).
  final List<Award> awards;
  const Results(this.placements, {this.awards = const []});
  @override
  String get type => 'results';
  @override
  Map<String, Object?> get fields => {
        'placements': [for (final p in placements) p.toJson()],
        if (awards.isNotEmpty) 'awards': [for (final a in awards) a.toJson()],
      };
}

class Effect extends Message {
  final String name;
  const Effect(this.name);
  @override
  String get type => 'effect';
  @override
  Map<String, Object?> get fields => {'name': name};
}

class Pong extends Message {
  final int t;
  const Pong(this.t);
  @override
  String get type => 'pong';
  @override
  Map<String, Object?> get fields => {'t': t};
}

/// TV to one phone: the game now waits on you. [next] is the turn games'
/// "you're next" (two short buzzes), otherwise one.
class YourMove extends Message {
  final bool next;
  const YourMove({this.next = false});
  @override
  String get type => 'yourMove';
  @override
  Map<String, Object?> get fields => {'next': next};
}

class Waiting extends Message {
  final String reason;
  const Waiting(this.reason);
  @override
  String get type => 'waiting';
  @override
  Map<String, Object?> get fields => {'reason': reason};
}

class ErrorMsg extends Message {
  final String message;
  const ErrorMsg(this.message);
  @override
  String get type => 'error';
  @override
  Map<String, Object?> get fields => {'message': message};
}

class Kicked extends Message {
  const Kicked();
  @override
  String get type => 'kicked';
}

// Vukodlak. Privacy rule: every alive phone gets the SAME message types at the
// same moments; only short text and the choice list differ. Private messages
// go to one phone only and never inside a broadcast.

/// Fixed width of the free-text field in [NightPrompt] and [Morning]: the
/// session pads to it so a message's length does not tell the role. 200 holds
/// the longest hint (an alpha with two packmates, 16-letter names).
const wolfTextWidth = 200;

/// Phone -> TV, night: [target] is the id picked (null: skipped, or a sum
/// answer: the TV does not look). [special] is the extra switch every phone
/// carries; only some roles read it.
class NightPick extends Message {
  final int? target;
  final bool special;
  const NightPick(this.target, {this.special = false});
  @override
  String get type => 'nightPick';
  @override
  Map<String, Object?> get fields => {'target': target, 'special': special};
}

/// Phone -> TV, day vote: [target] null = skip.
class Vote extends Message {
  final int? target;
  const Vote(this.target);
  @override
  String get type => 'vote';
  @override
  Map<String, Object?> get fields => {'target': target};
}

/// Phone -> TV, Uljez: the speaker's "Dao sam trag". Passes the turn; from
/// anyone else, or out of turn, it is ignored.
class UljezDone extends Message {
  const UljezDone();
  @override
  String get type => 'uljezDone';
  @override
  Map<String, Object?> get fields => const {};
}

/// TV -> every phone: [host] is the player who is host now. Sent whenever the
/// host changes during a game (kick, the host's phone dropping, a return) and
/// to a phone that (re)connects in a game, right after the lobby. The lobby
/// state is not resent mid-game (it would send the phones back to the lobby),
/// so a phone keeps this id in place of `LobbyState.hostId` until the next
/// lobby state.
class HostIs extends Message {
  final int host;
  const HostIs(this.host);
  @override
  String get type => 'hostIs';
  @override
  Map<String, Object?> get fields => {'host': host};
}

/// TV -> every phone, during a game: the players still in it (kicked and dead
/// ones left out), each with [PlayerInfo.connected]. Sent identically to all
/// phones whenever a kick, death, drop or return changes it, and to a phone
/// that (re)connects. Like [HostIs] it replaces `LobbyState.players` for the
/// kick list until the next lobby state; names and colours stay the same.
class GamePlayers extends Message {
  final List<PlayerInfo> players;
  const GamePlayers(this.players);
  @override
  String get type => 'gamePlayers';
  @override
  Map<String, Object?> get fields => {'players': [for (final p in players) p.toJson()]};
}

/// Phone -> TV, "Idemo glasati" (Uljez from the end of round 1, Vukodlak by
/// day): [on] is the phone's wish, not a toggle, so a double send changes
/// nothing. Ignored when the wish is not open for that player.
class ReadyToVote extends Message {
  final bool on;
  const ReadyToVote(this.on);
  @override
  String get type => 'readyToVote';
  @override
  Map<String, Object?> get fields => {'on': on};
}

/// TV -> one phone (Uljez; Vukodlak day, living players only): the state of
/// "Idemo glasati". [open] false = hide the button (Uljez round 1); [ready] is
/// this phone's own wish; [want] of the players still in (connected or not) want to
/// vote and the vote starts at [needed] (more than half). The same shape for
/// every phone; it carries nothing private. Sent again on every change and on
/// reconnect. Never sent at night.
class VoteWish extends Message {
  final bool open, ready;
  final int want, needed;
  const VoteWish({required this.open, required this.ready, required this.want, required this.needed});
  @override
  String get type => 'voteWish';
  @override
  Map<String, Object?> get fields => {'open': open, 'ready': ready, 'want': want, 'needed': needed};
}

/// Phone -> TV, Vukodlak before night 1: "Spreman" after looking at the role.
/// Final (no way back); ignored outside that stage.
class ReadyToPlay extends Message {
  const ReadyToPlay();
  @override
  String get type => 'readyToPlay';
  @override
  Map<String, Object?> get fields => const {};
}

/// TV -> one phone, Vukodlak before night 1: whether this phone has pressed
/// Spreman, and how many of the [total] players still in have. Identical in
/// shape for every phone; sent on every change and on reconnect. Night 1
/// starts when [count] reaches [total].
class PlayWait extends Message {
  final bool ready;
  final int count, total;
  const PlayWait({required this.ready, required this.count, required this.total});
  @override
  String get type => 'playWait';
  @override
  Map<String, Object?> get fields => {'ready': ready, 'count': count, 'total': total};
}

/// Phone -> TV: the farewell pick of a player who just went out (only a
/// hunter's counts; everyone gets the same window).
class Shoot extends Message {
  final int? target;
  const Shoot(this.target);
  @override
  String get type => 'shoot';
  @override
  Map<String, Object?> get fields => {'target': target};
}

/// TV -> one phone: your role, your packmates' ids (wolves only), the roles
/// that are in this game's mix, and whether roles stay hidden. Resent to
/// every alive phone each morning and on reconnect.
class RoleMsg extends Message {
  final WolfRole role;
  final List<int> mates;
  final List<WolfRole> possible;
  final bool hide;
  const RoleMsg(this.role, this.mates, this.possible, {required this.hide});
  @override
  String get type => 'role';
  @override
  Map<String, Object?> get fields => {
        'role': role.name,
        'mates': mates,
        'possible': [for (final r in possible) r.name],
        'hide': hide,
      };
}

/// TV -> one phone, night: the hint [text] (padded), and the list to choose
/// from: [choices] are the labels, [ids] what a pick sends back. For a role
/// with a night action the labels are the alive players; otherwise they are
/// the five answers of a sum. Every phone has one list, every night. The
/// cupid's second lover is a second prompt for that phone alone (the list
/// without self and the first pick). [picked], [picked2] (the cupid's two,
/// once both are sent) and [special] restore the screen.
class NightPrompt extends Message {
  final int night;
  final String text;
  final List<String> choices;
  final List<int> ids;
  final int? picked;
  final int? picked2;
  final bool special;

  /// Ids in [ids] of players kicked tonight: the row stays, with the name, but
  /// cannot be picked. For a sum the ids are answers, so [out] holds the answer positions that match
  /// the kicked players' rows: the same rows grey on every phone. Every phone
  /// carries the field.
  final List<int> out;

  /// Show the power switch: only the herbalist (poison instead of cure) and the
  /// alpha (convert instead of kill) get true, while that power is left. A sum
  /// phone never does. False from an older TV.
  final bool power;

  /// This phone already confirmed its night answer (the same for every role,
  /// a sum included): show 'Poslano'. False from an older TV.
  final bool done;
  const NightPrompt(
      {required this.night,
      required this.text,
      required this.choices,
      required this.ids,
      this.picked,
      this.picked2,
      this.special = false,
      this.out = const [],
      this.power = false,
      this.done = false});
  @override
  String get type => 'night';
  @override
  Map<String, Object?> get fields => {
        'night': night,
        'text': text,
        'choices': choices,
        'ids': ids,
        'picked': picked,
        'picked2': picked2,
        'special': special,
        'out': out,
        'power': power,
        'done': done,
      };
}

/// TV -> one phone, morning: a short private result (padded); the same text
/// for a player with nothing to learn.
class Morning extends Message {
  final int day;
  final String text;
  const Morning(this.day, this.text);
  @override
  String get type => 'morning';
  @override
  Map<String, Object?> get fields => {'day': day, 'text': text};
}

/// TV -> every alive phone: the day vote opens. [canVote] is false for a
/// spared fool; [ids] are the players that can be voted for.
class VotePrompt extends Message {
  final int day;
  final int seconds;
  final List<int> ids;
  final bool canVote;
  final int? picked;
  const VotePrompt(
      {required this.day,
      required this.seconds,
      required this.ids,
      this.canVote = true,
      this.picked});
  @override
  String get type => 'votePrompt';
  @override
  Map<String, Object?> get fields =>
      {'day': day, 'seconds': seconds, 'ids': ids, 'canVote': canVote, 'picked': picked};
}

/// TV -> a phone whose player just went out: the same window for every one.
class Farewell extends Message {
  final int seconds;
  final List<int> ids;
  const Farewell({required this.seconds, required this.ids});
  @override
  String get type => 'farewell';
  @override
  Map<String, Object?> get fields => {'seconds': seconds, 'ids': ids};
}

/// TV -> everyone, at the end: who won and everybody's role.
class WolfEnd extends Message {
  final WolfWinner winner;
  final Map<int, WolfRole> roles;
  const WolfEnd(this.winner, this.roles);
  @override
  String get type => 'wolfEnd';
  @override
  Map<String, Object?> get fields => {
        'winner': winner.name,
        'roles': {for (final e in roles.entries) '${e.key}': e.value.name},
      };
}

// Uljez. The impostor's phone gets the same message types at the same moments
// as every other phone; only the word differs.

/// Phone -> TV: the caught impostor's pick among the guess options.
class Guess extends Message {
  final int index;
  const Guess(this.index);
  @override
  String get type => 'guess';
  @override
  Map<String, Object?> get fields => {'index': index};
}

/// TV -> one phone: your word (everyone gets one; sent at the start and on
/// reconnect). The phone shows it only while a finger is down.
class UljezWord extends Message {
  final String word;
  const UljezWord(this.word);
  @override
  String get type => 'uljezWord';
  @override
  Map<String, Object?> get fields => {'word': word};
}

/// TV -> everyone: whose turn it is to give a clue ([stage] 'clues', [speaker]
/// the player id). [stage] is always 'clues' now (no discussion stage).
/// Public: it carries no private information.
class UljezTurn extends Message {
  final int round, seconds;
  final int? speaker;
  final String stage;
  const UljezTurn({required this.round, required this.speaker, required this.seconds, required this.stage});
  @override
  String get type => 'uljezTurn';
  @override
  Map<String, Object?> get fields =>
      {'round': round, 'speaker': speaker, 'seconds': seconds, 'stage': stage};
}

/// TV -> the caught impostor only (everybody already knows who was voted
/// out): the 4 options, pick one with [Guess].
class UljezGuess extends Message {
  final int seconds;
  final List<String> options;
  const UljezGuess({required this.seconds, required this.options});
  @override
  String get type => 'uljezGuess';
  @override
  Map<String, Object?> get fields => {'seconds': seconds, 'options': options};
}

/// TV -> everyone, at the end: both words and who the impostors were.
class UljezEnd extends Message {
  final UljezWinner winner;
  final String villageWord, impostorWord;
  final List<int> impostors;
  const UljezEnd(this.winner, this.villageWord, this.impostorWord, this.impostors);
  @override
  String get type => 'uljezEnd';
  @override
  Map<String, Object?> get fields =>
      {'winner': winner.name, 'village': villageWord, 'impostor': impostorWord, 'impostors': impostors};
}

// Objasni (explain the word in teams).

enum ObjasniAct { correct, skip, foul }

/// 'ready' (waiting for the explainer's Kreni), 'play', 'summary' (the 5 s after a turn).
enum ObjasniStage { ready, play, summary }

/// explain: the explainer's phone (word, Točno / Preskoči). watch: the other
/// team (word, Prekršaj). guess: the explainer's team (no word: Pogađaj naglas!).
enum ObjasniRole { explain, watch, guess }

/// Phone -> TV, host only, in the Objasni setup: draw the teams again.
class Reshuffle extends Message {
  const Reshuffle();
  @override
  String get type => 'reshuffle';
}

/// Phone -> TV: "Kreni". The host's in the setup (start the game), the explainer's
/// when it is their turn (start the clock).
class Go extends Message {
  const Go();
  @override
  String get type => 'go';
}

/// Phone -> TV: Točno / Preskoči (the explainer), Prekršaj (the other team).
class ObjasniAction extends Message {
  final ObjasniAct act;

  /// The [ObjasniTurn.wordNo] of the word the press is about. The TV ignores a
  /// press for a word that is no longer on screen (two phones racing for the
  /// same word, a double tap). Null from an older phone: no check.
  final int? wordNo;
  const ObjasniAction(this.act, {this.wordNo});
  @override
  String get type => 'objasniAction';
  @override
  Map<String, Object?> get fields => {'act': act.name, 'wordNo': wordNo};
}

/// TV -> everyone: the teams (player ids) and which one this phone is on ([team]).
/// Teams are public. Sent in the setup and after every Promiješaj.
class ObjasniTeams extends Message {
  final int team;
  final List<List<int>> teams;
  const ObjasniTeams({required this.team, required this.teams});
  @override
  String get type => 'objasniTeams';
  @override
  Map<String, Object?> get fields => {'team': team, 'teams': teams};
}

/// TV -> one phone: the state of the turn for ITS role. [word] is set only for
/// the explainer and the other team, never for the explainer's own team.
/// [team] is the team on turn; [scores] are both teams' scores.
class ObjasniTurn extends Message {
  final ObjasniStage stage;
  final ObjasniRole role;
  final int team, explainer, seconds;
  final String? word;

  /// Counts the words of the game; echo it in [ObjasniAction.wordNo].
  final int wordNo;
  final List<int> scores;
  const ObjasniTurn(
      {required this.stage,
      required this.role,
      required this.team,
      required this.explainer,
      required this.word,
      this.wordNo = 0,
      required this.seconds,
      required this.scores});
  @override
  String get type => 'objasniTurn';
  @override
  Map<String, Object?> get fields => {
        'stage': stage.name,
        'role': role.name,
        'team': team,
        'explainer': explainer,
        'word': word,
        'wordNo': wordNo,
        'seconds': seconds,
        'scores': scores,
      };
}

// Koliko? (guess the number).

/// Phone -> TV: the player's number (>= 0). The phone groups the digits as they
/// are typed; what travels is the plain number. The first one counts.
class NumberAnswer extends Message {
  final double value;
  const NumberAnswer(this.value);
  @override
  String get type => 'number';
  @override
  Map<String, Object?> get fields => {'value': value};
}

/// TV -> every phone: a question is open. [seconds] is the time left when sent;
/// [sent] is this phone's own number if it already answered (a reload).
class KolikoAsk extends Message {
  final int number, total, seconds;
  final String q, unit;
  final double? sent;
  const KolikoAsk(
      {required this.number,
      required this.total,
      required this.seconds,
      required this.q,
      required this.unit,
      this.sent});
  @override
  String get type => 'kolikoAsk';
  @override
  Map<String, Object?> get fields =>
      {'number': number, 'total': total, 'seconds': seconds, 'q': q, 'unit': unit, 'sent': sent};
}

/// TV -> one phone after the reveal: the true answer, this phone's own number
/// (null: no answer), its rank, the points it got and its total. Nobody else's
/// numbers are sent to a phone.
class KolikoResult extends Message {
  final double answer;
  final double? value;
  final int? rank;
  final int points, total;

  /// The question's unit ('m', 'km'...), so a phone that reloads during the
  /// reveal can still show it; '' when there is none or from an older TV.
  final String unit;
  const KolikoResult(
      {required this.answer,
      required this.value,
      required this.rank,
      required this.points,
      required this.total,
      this.unit = ''});
  @override
  String get type => 'kolikoResult';
  @override
  Map<String, Object?> get fields =>
      {'answer': answer, 'value': value, 'rank': rank, 'points': points, 'total': total, 'unit': unit};
}

// Postotak (what share of people). The true percent travels only in [PostotakResult].

/// Phone -> TV: the setter's number, 0-100. The first one counts.
class PostotakSet extends Message {
  final int value;
  const PostotakSet(this.value);
  @override
  String get type => 'postotakSet';
  @override
  Map<String, Object?> get fields => {'value': value};
}

/// Phone -> TV: Više (true) or Manje (false). The first one counts.
class PostotakGuess extends Message {
  final bool higher;
  const PostotakGuess(this.higher);
  @override
  String get type => 'postotakGuess';
  @override
  Map<String, Object?> get fields => {'higher': higher};
}

/// TV -> every phone: a round is open. [setterId] is who sets; that phone shows
/// the slider, the others Više / Manje once [said] (the setter's number) is
/// there. [mine] is this phone's own guess if it already answered (a reload).
/// The true percent is not here.
class PostotakAsk extends Message {
  final int number, total, seconds, year, setterId;
  final String q, who;

  /// Who ran the survey ("YouGov, SAD"); empty if the pack gave none.
  final String source;
  final int? said;
  final bool? mine;
  const PostotakAsk(
      {required this.number,
      required this.total,
      required this.seconds,
      required this.q,
      required this.who,
      required this.year,
      required this.setterId,
      this.said,
      this.mine,
      this.source = ''});
  @override
  String get type => 'postotakAsk';
  @override
  Map<String, Object?> get fields => {
        'number': number,
        'total': total,
        'seconds': seconds,
        'q': q,
        'who': who,
        'year': year,
        'setterId': setterId,
        'said': said,
        'mine': mine,
        'source': source
      };
}

/// TV -> one phone after the reveal: the true percent, the setter's number
/// (null: sent nothing), this phone's own guess (null: none), its points and total.
/// [standings] is the game's top 3 so far as [player id, points] pairs; [next] the seconds to the next round.
class PostotakResult extends Message {
  final int percent, setterId, points, total, next;
  final int? said;
  final bool? mine;
  final List<List<int>> standings;
  const PostotakResult(
      {required this.percent,
      required this.setterId,
      required this.said,
      required this.mine,
      required this.points,
      required this.total,
      this.standings = const [],
      this.next = 0});
  @override
  String get type => 'postotakResult';
  @override
  Map<String, Object?> get fields =>
      {'percent': percent, 'setterId': setterId, 'said': said, 'mine': mine, 'points': points, 'total': total, 'standings': standings, 'next': next};
}

// Skala (a clue on a scale). The target travels only to the clue-giver's phone
// while the round is open, and to everyone in [SkalaResult] after the reveal.

/// Phone -> TV: the clue-giver's clue (the TV checks 1-30 characters).
class SkalaClue extends Message {
  final String text;
  const SkalaClue(this.text);
  @override
  String get type => 'skalaClue';
  @override
  Map<String, Object?> get fields => {'text': text};
}

/// Phone -> TV: a guesser's spot on the scale, 0-100. The first one counts.
class SkalaGuess extends Message {
  final int value;
  const SkalaGuess(this.value);
  @override
  String get type => 'skalaGuess';
  @override
  Map<String, Object?> get fields => {'value': value};
}

/// TV -> every phone: a round is open. [clue] is empty while the giver is
/// still typing (the giver's phone shows the field, the others wait), then the
/// guessers get the slider. [target] is set ONLY in the message to the giver.
/// [sent] is this phone's own guess if it already sent one (a reload).
class SkalaAsk extends Message {
  final int number, total, seconds, giverId;
  final String left, right, clue;
  final int? target, sent;
  const SkalaAsk(
      {required this.number,
      required this.total,
      required this.seconds,
      required this.left,
      required this.right,
      required this.giverId,
      required this.clue,
      this.target,
      this.sent});
  @override
  String get type => 'skalaAsk';
  @override
  Map<String, Object?> get fields => {
        'number': number,
        'total': total,
        'seconds': seconds,
        'left': left,
        'right': right,
        'giverId': giverId,
        'clue': clue,
        'target': target,
        'sent': sent
      };
}

/// TV -> one phone after the reveal: the target, the clue (empty: none came),
/// this phone's own guess (null: none), its points and its total. Nobody
/// else's guess is sent to a phone.
class SkalaResult extends Message {
  final int target, giverId, points, total;
  final String clue;
  final int? guess;
  const SkalaResult(
      {required this.target,
      required this.giverId,
      required this.clue,
      required this.guess,
      required this.points,
      required this.total});
  @override
  String get type => 'skalaResult';
  @override
  Map<String, Object?> get fields =>
      {'target': target, 'giverId': giverId, 'clue': clue, 'guess': guess, 'points': points, 'total': total};
}

// Blef (bluff trivia). Nobody sees another player's fake before the list.

/// Phone -> TV: a fake answer (at most 40 characters; the TV checks it).
class BlefFake extends Message {
  final String text;
  const BlefFake(this.text);
  @override
  String get type => 'blefFake';
  @override
  Map<String, Object?> get fields => {'text': text};
}

/// Phone -> TV: the entry (an id from [BlefList.ids]) the player believes.
class BlefPick extends Message {
  final int index;
  const BlefPick(this.index);
  @override
  String get type => 'blefPick';
  @override
  Map<String, Object?> get fields => {'index': index};
}

/// TV -> every phone: a question to write a fake for. [sent] is this phone's
/// own accepted fake (also the ack, and the restore after a reload).
class BlefWrite extends Message {
  final int number, total, seconds;
  final String q;
  final String? sent;
  const BlefWrite({required this.number, required this.total, required this.seconds, required this.q, required this.sent});
  @override
  String get type => 'blefWrite';
  @override
  Map<String, Object?> get fields =>
      {'number': number, 'total': total, 'seconds': seconds, 'q': q, 'sent': sent};
}

/// TV -> one phone: the entries to pick from WITHOUT this player's own fake.
/// [ids] are what [BlefPick] sends back. No writers, no marks: nothing says
/// which entry is the true one. [picked] restores a reload.
class BlefList extends Message {
  final int seconds;
  final List<String> options;
  final List<int> ids;
  final int? picked;
  const BlefList({required this.seconds, required this.options, required this.ids, this.picked});
  @override
  String get type => 'blefList';
  @override
  Map<String, Object?> get fields => {'seconds': seconds, 'options': options, 'ids': ids, 'picked': picked};
}

/// TV -> one phone after the reveal: its own points for the question.
class BlefResult extends Message {
  final int points, total, fooled;
  final bool foundTruth;
  const BlefResult({required this.points, required this.total, required this.foundTruth, required this.fooled});
  @override
  String get type => 'blefResult';
  @override
  Map<String, Object?> get fields =>
      {'points': points, 'total': total, 'foundTruth': foundTruth, 'fooled': fooled};
}

// Ideja za milijun. A player's words and idea name go only to their own phone
// until their pitch; the TV builds every phone its own [IdejaState].

class IdejaSwap extends Message {
  final int index;
  const IdejaSwap(this.index);
  @override
  String get type => 'idejaSwap';
  @override
  Map<String, Object?> get fields => {'index': index};
}

/// Pošalji: the idea's name (at most 40 characters; the TV checks it).
class IdejaName extends Message {
  final String text;
  const IdejaName(this.text);
  @override
  String get type => 'idejaName';
  @override
  Map<String, Object?> get fields => {'text': text};
}

/// Gotovo: the pitcher ends their pitch early.
class IdejaDone extends Message {
  const IdejaDone();
  @override
  String get type => 'idejaDone';
  @override
  Map<String, Object?> get fields => const {};
}

class IdejaPlace extends Message {
  final int cheque, idea;
  const IdejaPlace(this.cheque, this.idea);
  @override
  String get type => 'idejaPlace';
  @override
  Map<String, Object?> get fields => {'cheque': cheque, 'idea': idea};
}

/// Potvrdi: the investor is done.
class IdejaConfirm extends Message {
  const IdejaConfirm();
  @override
  String get type => 'idejaConfirm';
  @override
  Map<String, Object?> get fields => const {};
}

/// Kreni: the next investor starts the round.
class IdejaGo extends Message {
  const IdejaGo();
  @override
  String get type => 'idejaGo';
  @override
  Map<String, Object?> get fields => const {};
}

enum IdejaStage { order, think, next, pitch, invest, reveal, standings, end }

/// TV -> one phone: everything that phone may know right now (also the restore
/// after a reload).
class IdejaState extends Message {
  final IdejaStage stage;
  final int number, total, seconds, investor;
  final String problem;

  /// This phone's own words and sent name.
  final List<String> words;
  final String? name;
  final bool canSwap;

  /// Who is pitching, or up next.
  final int? who;

  /// For the investor while investing: the ideas heard, the cheques and where they are.
  final List<IdejaIdea> ideas;
  final List<int> cheques;
  final Map<int, int> placed;

  /// This phone's money from this round (null until revealed) and in all.
  final int? got;
  final int money;
  final int? nextInvestor;

  /// The investor's phone is gone and the round waits for it.
  final bool waiting, skipped;

  const IdejaState({
    required this.stage,
    required this.number,
    required this.total,
    required this.investor,
    this.seconds = 0,
    this.problem = '',
    this.words = const [],
    this.name,
    this.canSwap = false,
    this.who,
    this.ideas = const [],
    this.cheques = const [],
    this.placed = const {},
    this.got,
    this.money = 0,
    this.nextInvestor,
    this.waiting = false,
    this.skipped = false,
  });

  factory IdejaState._fromJson(Map<String, dynamic> m) => IdejaState(
        stage: IdejaStage.values.byName(m['stage'] as String),
        number: m['number'] as int,
        total: m['total'] as int,
        investor: m['investor'] as int,
        seconds: m['seconds'] as int,
        problem: m['problem'] as String,
        words: [for (final w in m['words'] as List) w as String],
        name: m['name'] as String?,
        canSwap: m['canSwap'] as bool,
        who: m['who'] as int?,
        ideas: [
          for (final i in m['ideas'] as List)
            IdejaIdea((i as Map)['id'] as int, i['name'] as String, [for (final w in i['words'] as List) w as String])
        ],
        cheques: [for (final c in m['cheques'] as List) c as int],
        placed: {for (final e in (m['placed'] as Map).entries) int.parse(e.key as String): e.value as int},
        got: m['got'] as int?,
        money: m['money'] as int,
        nextInvestor: m['nextInvestor'] as int?,
        waiting: m['waiting'] as bool,
        skipped: m['skipped'] as bool,
      );

  @override
  String get type => 'idejaState';
  @override
  Map<String, Object?> get fields => {
        'stage': stage.name,
        'number': number,
        'total': total,
        'investor': investor,
        'seconds': seconds,
        'problem': problem,
        'words': words,
        'name': name,
        'canSwap': canSwap,
        'who': who,
        'ideas': [for (final i in ideas) {'id': i.id, 'name': i.name, 'words': i.words}],
        'cheques': cheques,
        'placed': {for (final e in placed.entries) '${e.key}': e.value},
        'got': got,
        'money': money,
        'nextInvestor': nextInvestor,
        'waiting': waiting,
        'skipped': skipped,
      };
}

// Tko bi? (who in the room). The phone votes with the existing [Vote] (any
// player, yourself included, one tap); nobody ever receives who voted for whom.

/// TV -> every phone: a prompt. [ids] are the players that can be voted for
/// (all of them); [picked] restores a reload.
class TkobiAsk extends Message {
  final int number, total, seconds;
  final String text;
  final List<int> ids;
  final int? picked;
  const TkobiAsk(
      {required this.number,
      required this.total,
      required this.seconds,
      required this.text,
      required this.ids,
      this.picked});
  @override
  String get type => 'tkobiAsk';
  @override
  Map<String, Object?> get fields =>
      {'number': number, 'total': total, 'seconds': seconds, 'text': text, 'ids': ids, 'picked': picked};
}

/// TV -> every phone after the reveal: how many votes each player got (public),
/// who is crowned, and whether THIS phone's vote went to a crowned player.
class TkobiResult extends Message {
  final Map<int, int> counts;
  final List<int> crowned;
  final bool votedRight;
  final int points, total;
  const TkobiResult(
      {required this.counts, required this.crowned, required this.votedRight, required this.points, required this.total});
  @override
  String get type => 'tkobiResult';
  @override
  Map<String, Object?> get fields => {
        'counts': {for (final e in counts.entries) '${e.key}': e.value},
        'crowned': crowned,
        'votedRight': votedRight,
        'points': points,
        'total': total,
      };
}

/// A lobby change from the wire; an entry this build does not know is dropped.
LobbyChange? _change(Object? v) {
  if (v is! Map<String, dynamic>) return null;
  try {
    return LobbyChange.fromJson(v);
  } catch (_) {
    return null;
  }
}

List<LobbyChange> _changes(Object? v) =>
    v is List ? [for (final e in v) ?_change(e)] : const [];

/// Phone -> TV: Pucaj. The aim of THIS phone's tank; the TV keeps it until the
/// volley fires and sends it to nobody.
class TenkoviFire extends Message {
  final int angle, power;
  final TenkoviShell shell;
  const TenkoviFire(this.angle, this.power, this.shell);
  @override
  String get type => 'tkFire';
  @override
  Map<String, Object?> get fields => {'angle': angle, 'power': power, 'shell': shell.name};
}

/// Phone -> TV, in the move phase: ◀ (-1), let go (0) or ▶ (1), held until the next one.
class TenkoviDrive extends Message {
  final int dir;
  const TenkoviDrive(this.dir);

  /// Null (the message is dropped) for anything but -1, 0 or 1.
  static TenkoviDrive? valid(int dir) => dir.abs() <= 1 ? TenkoviDrive(dir) : null;
  @override
  String get type => 'tkDrive';
  @override
  Map<String, Object?> get fields => {'dir': dir};
}

/// Phone -> TV, in the move phase: jump.
class TenkoviJump extends Message {
  const TenkoviJump();
  @override
  String get type => 'tkJump';
  @override
  Map<String, Object?> get fields => const {};
}

/// TV -> each phone, the same shape for all of them. Nothing in it is another
/// player's aim or offer: [ready] is only a count, [sent], [last] and [offer]
/// are this phone's own (null / empty before Pucaj, the first turn, or outside
/// the firing round). [ground] is the same for every phone; [x] is public too
/// (the TV shows every tank).
class TenkoviTurn extends Message {
  /// [ground] has one height per [groundStep] px of the board.
  static const groundStep = 10, groundLength = Tenkovi.w ~/ groundStep;

  /// 'move' (5 s of driving), 'aim' (set the shot), 'fly' (the volley is in the
  /// air), 'end' (the round is over).
  final String stage;
  final int round, rounds, turn, wind, hp, maxHp, ready, total, points, score;

  /// Whole seconds of driving left in the move phase (0 outside it).
  final int seconds;
  final TenkoviMap map;
  final bool alive;

  /// This phone's 3 weapons for the firing round, each with its tier (empty
  /// outside the firing round, or once its tank is out).
  final List<(TenkoviShell, TenkoviRarity)> offer;

  /// This phone's pressed aim [angle, power, shell index], and its last volley's [angle, power].
  final List<int>? sent, last;

  /// The player who won the round; null is a draw (only at 'end').
  final int? winner;

  /// Who has not pressed Pucaj yet (public: the TV shows who is ready).
  final List<int> waiting;

  /// In 'aim': the ground height (px, y up) at x = 0, 10, … 1590, for the map
  /// strip and the aim close-up; empty otherwise.
  final List<int> ground;

  /// In 'aim': this phone's tank x (0..1599); null otherwise or once it is out.
  final int? x;
  const TenkoviTurn({
    required this.stage,
    required this.round,
    required this.rounds,
    this.turn = 1,
    required this.map,
    required this.wind,
    required this.alive,
    required this.hp,
    this.maxHp = Tenkovi.maxHp,
    this.seconds = 0,
    this.offer = const [],
    required this.ready,
    required this.total,
    this.sent,
    this.last,
    this.points = 0,
    this.score = 0,
    this.winner,
    this.waiting = const [],
    this.ground = const [],
    this.x,
  });
  @override
  String get type => 'tkTurn';
  @override
  Map<String, Object?> get fields => {
        'stage': stage,
        'round': round,
        'rounds': rounds,
        'turn': turn,
        'map': map.name,
        'wind': wind,
        'alive': alive,
        'hp': hp,
        'maxHp': maxHp,
        'seconds': seconds,
        'offer': [for (final (s, r) in offer) [s.name, r.name]],
        'ready': ready,
        'total': total,
        'sent': sent,
        'last': last,
        'points': points,
        'score': score,
        'winner': winner,
        'waiting': waiting,
        'ground': ground,
        'x': x,
      };
}

// Fora (the funnier answer). Names reach the TV only with the reveal; a phone
// never gets another player's name or answer except on the ballot, nameless.

/// Phone -> TV: the player's answer (at most 60 characters; the TV checks it).
class ForaAnswer extends Message {
  final String text;
  const ForaAnswer(this.text);
  @override
  String get type => 'foraAnswer';
  @override
  Map<String, Object?> get fields => {'text': text};
}

/// Phone -> TV: the ballot entry (index into [ForaBallot.answers]) the player picks.
class ForaVote extends Message {
  final int index;
  const ForaVote(this.index);
  @override
  String get type => 'foraVote';
  @override
  Map<String, Object?> get fields => {'index': index};
}

/// TV -> every phone: write an answer to this phone's own prompt. [sent] is its
/// accepted answer (the ack, and the restore after a reload).
class ForaWrite extends Message {
  final int round, rounds, seconds;
  final String prompt;
  final String? sent;
  const ForaWrite({required this.round, required this.rounds, required this.seconds, required this.prompt, this.sent});
  @override
  String get type => 'foraWrite';
  @override
  Map<String, Object?> get fields =>
      {'round': round, 'rounds': rounds, 'seconds': seconds, 'prompt': prompt, 'sent': sent};
}

/// TV -> every phone: the answers to one prompt, without names. [canVote] is
/// false for the players in the group (they wait); [picked] is this phone's vote.
class ForaBallot extends Message {
  final int seconds;
  final String prompt;
  final List<String> answers;
  final bool canVote;
  final int? picked;
  const ForaBallot(
      {required this.seconds, required this.prompt, required this.answers, required this.canVote, this.picked});
  @override
  String get type => 'foraBallot';
  @override
  Map<String, Object?> get fields =>
      {'seconds': seconds, 'prompt': prompt, 'answers': answers, 'canVote': canVote, 'picked': picked};
}

/// TV -> one phone after the reveal: the points this phone got for the group
/// just voted on, and its total. After the reveal the names are no secret: [authors] (player ids) and
/// [scores] (points incl. bonus) follow the ballot's order, [bonus] is the ballot index the whole room
/// voted for (-1: none), [standings] the game's top 3 as [id, points].
class ForaResult extends Message {
  final int points, total, bonus;
  final List<int> authors, scores;
  final List<List<int>> standings;
  const ForaResult({required this.points, required this.total, this.authors = const [], this.scores = const [], this.bonus = -1, this.standings = const []});
  @override
  String get type => 'foraResult';
  @override
  Map<String, Object?> get fields => {'points': points, 'total': total, 'authors': authors, 'scores': scores, 'bonus': bonus, 'standings': standings};
}

// Jeka (one clue each). The secret word reaches no phone but the writers', and
// no screen but in [JekaResult]; clues reach the TV only after the cancelling.

/// Writer phone -> TV: the player's one clue (at most 20 characters; the TV checks it).
class JekaClue extends Message {
  final String text;
  const JekaClue(this.text);
  @override
  String get type => 'jekaClue';
  @override
  Map<String, Object?> get fields => {'text': text};
}

/// Checker phone -> TV: cross out the clues at these two positions of the list
/// the checker was sent ([JekaCheck.clues]).
class JekaCross extends Message {
  final int a, b;
  const JekaCross(this.a, this.b);
  @override
  String get type => 'jekaCross';
  @override
  Map<String, Object?> get fields => {'a': a, 'b': b};
}

/// Checker phone -> TV: Gotovo, nothing (more) to cross out: the cross-out step ends at once and the guess starts.
/// The TV takes it from the current checker during that step only.
class JekaDone extends Message {
  const JekaDone();
  @override
  String get type => 'jekaDone';
  @override
  Map<String, Object?> get fields => const {};
}

/// Guesser phone -> TV: the guess (at most 40 characters).
class JekaGuess extends Message {
  final String text;
  const JekaGuess(this.text);
  @override
  String get type => 'jekaGuess';
  @override
  Map<String, Object?> get fields => {'text': text};
}

/// TV -> every phone: a round opens. [word] is set for the writers and null for
/// the guesser ([guesserId]). [sent] is this phone's accepted clue (ack/reload).
class JekaWrite extends Message {
  final int number, total, seconds, guesserId;
  final String? word, sent;
  const JekaWrite(
      {required this.number,
      required this.total,
      required this.seconds,
      required this.guesserId,
      this.word,
      this.sent});
  @override
  String get type => 'jekaWrite';
  @override
  Map<String, Object?> get fields =>
      {'number': number, 'total': total, 'seconds': seconds, 'guesserId': guesserId, 'word': word, 'sent': sent};
}

/// TV -> every phone while the checker crosses out near-matches. [clues] (the
/// surviving ones, without names) go to the checker only; the others get [].
class JekaCheck extends Message {
  final int seconds;
  final bool canCheck;
  final List<String> clues;
  const JekaCheck({required this.seconds, required this.canCheck, required this.clues});
  @override
  String get type => 'jekaCheck';
  @override
  Map<String, Object?> get fields => {'seconds': seconds, 'canCheck': canCheck, 'clues': clues};
}

/// TV -> every phone: the surviving clues and the guess step. [canGuess] is true
/// for the guesser only; [sent] is its accepted guess (ack/reload).
class JekaGuessAsk extends Message {
  final int seconds;
  final bool canGuess;
  final List<String> clues;
  final String? sent;
  const JekaGuessAsk({required this.seconds, required this.canGuess, required this.clues, this.sent});
  @override
  String get type => 'jekaGuessAsk';
  @override
  Map<String, Object?> get fields => {'seconds': seconds, 'canGuess': canGuess, 'clues': clues, 'sent': sent};
}

/// TV -> every phone after the reveal: the word, the guess, whether it was right,
/// this phone's points for the round and its total.
class JekaResult extends Message {
  final String word;
  final String? guess;
  final bool right;
  final int points, total;
  const JekaResult(
      {required this.word, required this.guess, required this.right, required this.points, required this.total});
  @override
  String get type => 'jekaResult';
  @override
  Map<String, Object?> get fields =>
      {'word': word, 'guess': guess, 'right': right, 'points': points, 'total': total};
}
