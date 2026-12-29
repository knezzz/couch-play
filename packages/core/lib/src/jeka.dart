import 'dart:math';

import 'awards.dart';
import 'blef.dart' show blefFold;

/// Jeka: one clue each, pure Dart.
///
/// Rule readings (simplest):
///  * 4-16 players. The guesser rotates in random order, each once, at most 12
///    rounds. Everyone else sees the word and writes one clue (1-20 characters,
///    first one counts) in [clueSeconds].
///  * A clue equal to the word (same matching) is refused on the phone
///    ([jekaClueProblem]) and crossed out here if it still gets through.
///  * Clues that match after lower-casing, removing spaces and diacritics
///    ([blefFold]) are all crossed out, however many (a pair too).
///  * Then the checker (the host; the next player when the host guesses) has
///    [crossSeconds] to cross out near-matches by naming two surviving clues;
///    both go. An away checker cannot cross anything out until they are back;
///    the session only ends the step early for a kick.
///  * The guesser has [guessSeconds] for one guess (1-40 characters), matched the
///    same way. Right: guesser +2, each player whose clue survived +1. Wrong or
///    none: nobody. With no surviving clue the guess step is skipped.
///  * An away player cannot act (write, check, guess) until they come back, and
///    keeps their points. How long the others wait for them is the session's call.
///  * The game's points are the totals; they go through placementPoints.
class JekaPack {
  const JekaPack(this.id, this.title, this.words);
  final String id;
  final String title;
  final List<String> words;

  /// {"id","title","words":[...]}: at least 12 non-empty words (the round cap).
  /// Throws [FormatException].
  factory JekaPack.fromJson(Map<String, dynamic> j) {
    final id = j['id'], title = j['title'], raw = j['words'];
    if (id is! String || title is! String || raw is! List) throw const FormatException('bad pack');
    final out = <String>[];
    for (final e in raw) {
      if (e is! String || e.trim().isEmpty) throw const FormatException('bad word');
      out.add(e.trim());
    }
    if (out.length < JekaGame.maxRounds) throw const FormatException('fewer than 12 words');
    return JekaPack(id, title, out);
  }
}

/// What is wrong with a clue, null if nothing: the one check the writer's phone
/// uses (the game itself refuses empty and too long clues, and crosses out one
/// equal to [word] if it still gets through).
String? jekaClueProblem(String clue, String word) {
  final t = clue.trim();
  if (t.isEmpty) return 'Upiši natuknicu';
  if (t.length > JekaGame.maxClue) return 'Najviše ${JekaGame.maxClue} znakova';
  if (blefFold(t) == blefFold(word)) return 'To je tajna riječ';
  return null;
}

enum JekaPhase { clues, cancelling, guess, revealed, over }

class JekaReveal {
  const JekaReveal(this.word, this.guess, this.right, this.clues, this.survivors);
  final String word;

  /// Null if the guesser sent nothing.
  final String? guess;
  final bool right;

  /// Every clue (author, text), and which authors' clues survived.
  final List<(int, String)> clues;
  final Set<int> survivors;
}

class JekaGame {
  JekaGame(List<int> ids, JekaPack pack, {required this.hostId, Random? random}) : ids = List.unmodifiable(ids) {
    if (ids.length < 4 || ids.length > 16) throw ArgumentError('Jeka is for 4 to 16 players');
    final rnd = random ?? Random();
    _guessers = ([...ids]..shuffle(rnd)).take(min(maxRounds, pack.words.length)).toList();
    _words = ([...pack.words]..shuffle(rnd)).take(_guessers.length).toList();
    for (final id in ids) {
      totals[id] = 0;
    }
  }

  static const maxRounds = 12;
  static const clueSeconds = 45;
  static const crossSeconds = 15;
  static const guessSeconds = 30;
  static const maxClue = 20;

  final List<int> ids;
  final int hostId;
  late final List<int> _guessers;
  late final List<String> _words;
  final Map<int, int> totals = {};
  final Map<int, int> _guessed = {}, _trail = {};
  final Map<int, String> _clues = {};
  final Set<int> _crossed = {};
  final Set<int> _away = {};
  var _i = 0;
  var _phase = JekaPhase.clues;
  String? _guess;
  JekaReveal? lastReveal;

  int get total => _guessers.length;
  int get number => _i + 1;
  bool get over => _phase == JekaPhase.over;
  JekaPhase get phase => _phase;
  int get guesser => _guessers[_i];

  /// The secret word. The TV and the guesser's phone must not get it before the reveal.
  String get word => _words[_i];

  /// Who may cross out near-matches: the host, or the next player when the host guesses.
  int get checker => guesser != hostId ? hostId : ids[(ids.indexOf(hostId) + 1) % ids.length];
  bool get checkerGone => !_present(checker);
  Set<int> get written => {..._clues.keys};
  String? clueOf(int id) => _clues[id];

  /// The guesser's accepted guess in this round.
  String? get guessOf => _guess;
  Set<int> get away => Set.unmodifiable(_away);

  /// The clues that are still in (author, text), in the order they were written.
  List<(int, String)> get survivors => [
        for (final e in _clues.entries)
          if (!_crossed.contains(e.key)) (e.key, e.value)
      ];

  bool _present(int id) => !_away.contains(id);

  /// A player drops out or comes back; while away they cannot act.
  void setAway(int id, bool away) {
    if (!ids.contains(id)) return;
    if (away) {
      _away.add(id);
    } else {
      _away.remove(id);
    }
  }

  /// A clue from [id]; false if it does not count.
  bool clue(int id, String text) {
    final t = text.trim();
    if (_phase != JekaPhase.clues || id == guesser || !ids.contains(id) || !_present(id) || _clues.containsKey(id)) {
      return false;
    }
    if (t.isEmpty || t.length > maxClue) return false;
    _clues[id] = t;
    return true;
  }

  /// Everyone who is present (but the guesser) has written.
  bool get allWritten => ids.where((i) => i != guesser && _present(i)).every(_clues.containsKey);

  /// Time is up (or all wrote): the matching clues are crossed out.
  void closeClues() {
    if (_phase != JekaPhase.clues) return;
    final groups = <String, List<int>>{};
    for (final e in _clues.entries) {
      groups.putIfAbsent(blefFold(e.value), () => []).add(e.key);
    }
    for (final g in groups.values) {
      if (g.length > 1) _crossed.addAll(g);
    }
    // A clue equal to the word gives it away: crossed out, scores nothing.
    _crossed.addAll(groups[blefFold(word)] ?? const []);
    _phase = JekaPhase.cancelling;
    if (survivors.isEmpty) reveal(); // nothing to guess from
  }

  /// The checker crosses out the clues of [a] and [b] (both surviving, different).
  bool crossOut(int by, int a, int b) {
    if (_phase != JekaPhase.cancelling || by != checker || !_present(by) || a == b) return false;
    final live = {for (final s in survivors) s.$1};
    if (!live.contains(a) || !live.contains(b)) return false;
    _crossed..add(a)..add(b);
    return true;
  }

  /// The cancelling step is over: on to the guess (or the reveal if nothing is left).
  void closeCancelling() {
    if (_phase != JekaPhase.cancelling) return;
    if (survivors.isEmpty) {
      reveal();
    } else {
      _phase = JekaPhase.guess;
    }
  }

  /// The guesser's one guess; false if it does not count.
  bool guess(int id, String text) {
    final t = text.trim();
    if (_phase != JekaPhase.guess || id != guesser || !_present(id) || _guess != null) return false;
    if (t.isEmpty || t.length > 40) return false;
    _guess = t;
    return true;
  }

  /// Time is up (or the guess is in): reveal.
  void closeGuess() {
    if (_phase == JekaPhase.guess) reveal();
  }

  JekaReveal reveal() {
    if (_phase == JekaPhase.revealed) return lastReveal!;
    final live = {for (final s in survivors) s.$1};
    final right = _guess != null && live.isNotEmpty && blefFold(_guess!) == blefFold(word);
    if (right) {
      totals[guesser] = totals[guesser]! + 2;
      _guessed[guesser] = (_guessed[guesser] ?? 0) + 1;
      for (final id in live) {
        totals[id] = totals[id]! + 1;
        _trail[id] = (_trail[id] ?? 0) + 1;
      }
    }
    _phase = JekaPhase.revealed;
    return lastReveal = JekaReveal(word, _guess, right, [for (final e in _clues.entries) (e.key, e.value)], live);
  }

  /// To the next round (reveals first if that was skipped).
  void next() {
    if (_phase == JekaPhase.over) return;
    reveal();
    _i++;
    _clues.clear();
    _crossed.clear();
    _guess = null;
    lastReveal = null;
    _phase = _i >= _guessers.length ? JekaPhase.over : JekaPhase.clues;
  }

  /// Counters for the awards: words guessed, clues that led to a right guess.
  AwardStats get awardStats => {'guess': Map.of(_guessed), 'trail': Map.of(_trail)};

  /// The game's points per player; empty until the game is over.
  Map<int, int> get sessionScores => over ? Map.of(totals) : const {};
}
