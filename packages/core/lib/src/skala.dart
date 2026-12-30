import 'dart:math';

import 'awards.dart';

/// Skala: a clue on a scale, pure Dart.
///
/// Rule readings (simplest):
///  * 3-16 players. The clue-giver rotates in a random order, each once; at
///    most 12 rounds (and no more than the pack has scales).
///  * The giver sees a hidden target 5-95 and sends one clue (trimmed, 1-30
///    characters, no digits, 45 s). The others each send one whole-number guess 0-100
///    (30 s); the first one counts. The session runs the clocks and calls
///    [endClue] / [reveal] when time is up.
///  * Guesser points: 3 within 5, 2 within 10, 1 within 15 (limits count), else 0.
///    The giver gets the average of the guessers who played, rounded with .5
///    going up; a guesser who sent nothing counts as 0 in it.
///  * No clue by the end of the clue time (or the giver is away): the round
///    scores nothing and the target is shown.
///  * A player who drops out is not waited for and scores 0 for the round;
///    back while the step is open puts them in again. They keep their points.
///    Late joiners are left out by the session (it passes the ids at the start).
///  * The target and everyone's guess stay out of the public getters until the
///    reveal: [targetFor] gives the target to the giver only, [guessOf] nothing.
///  * The game's points are the totals; they go through placementPoints.
const skalaClueSeconds = 45;
const skalaGuessSeconds = 30;
const skalaClueMax = 30;
const skalaMaxRounds = 12;

class SkalaScale {
  const SkalaScale(this.left, this.right);
  final String left;
  final String right;
}

class SkalaPack {
  const SkalaPack(this.id, this.title, this.scales);
  final String id;
  final String title;
  final List<SkalaScale> scales;

  /// {"id","title","scales":[{"left","right"}]}: at least one scale, each with
  /// two different non-empty ends. Throws [FormatException].
  factory SkalaPack.fromJson(Map<String, dynamic> j) {
    final id = j['id'], title = j['title'], raw = j['scales'];
    if (id is! String || title is! String || raw is! List) throw const FormatException('bad pack');
    final scales = <SkalaScale>[];
    for (final e in raw) {
      if (e is! Map || e['left'] is! String || e['right'] is! String) throw const FormatException('bad scale');
      final l = (e['left'] as String).trim(), r = (e['right'] as String).trim();
      if (l.isEmpty || r.isEmpty || l == r) throw const FormatException('bad scale');
      scales.add(SkalaScale(l, r));
    }
    if (scales.isEmpty) throw const FormatException('no scales');
    return SkalaPack(id, title, scales);
  }
}

enum SkalaPhase { clue, guess, reveal }

/// [hasDigit]: a clue may not contain a digit ("Bez brojeva"; number words are fine).
enum SkalaClueResult { ok, empty, tooLong, hasDigit, alreadySent, notGiver, closed }

/// One guesser's result. [guess] null = nothing sent.
class SkalaEntry {
  const SkalaEntry(this.id, this.guess, this.points);
  final int id;
  final int? guess;
  final int points;
}

class SkalaReveal {
  const SkalaReveal(this.target, this.entries, this.giverPoints, {this.noClue = false});
  final int target;

  /// Guessers who played, nearest first, then those with no guess.
  final List<SkalaEntry> entries;
  final int giverPoints;
  final bool noClue;
}

/// What is wrong with a clue, null if nothing: the one rule the game and the giver's phone both use.
SkalaClueResult? skalaClueProblem(String text) {
  final t = text.trim();
  if (t.isEmpty) return SkalaClueResult.empty;
  if (t.runes.length > skalaClueMax) return SkalaClueResult.tooLong;
  if (RegExp(r'\p{Nd}', unicode: true).hasMatch(t)) return SkalaClueResult.hasDigit;
  return null;
}

class SkalaGame {
  SkalaGame(List<int> ids, SkalaPack pack, {Random? random})
      : ids = List.unmodifiable(ids),
        _random = random ?? Random() {
    if (ids.length < 3 || ids.length > 16) throw ArgumentError('Skala is for 3 to 16 players');
    _givers = ([...ids]..shuffle(_random)).take(min(ids.length, skalaMaxRounds)).toList();
    _scales = ([...pack.scales]..shuffle(_random));
    if (_scales.length < _givers.length) _givers.length = _scales.length;
    for (final id in ids) {
      totals[id] = 0;
    }
    _draw();
  }

  final List<int> ids;
  final Random _random;
  late final List<int> _givers;
  late final List<SkalaScale> _scales;
  final Map<int, int> totals = {};
  final Map<int, int> _bullseye = {}, _giverPts = {};
  final Map<int, int> _guesses = {};
  final Set<int> _away = {};
  final Set<int> _missed = {}; // away at some point during this step
  var _i = 0;
  late int _target;
  String _clue = '';
  var _phase = SkalaPhase.clue;
  SkalaReveal? lastReveal;

  int get total => _givers.length;
  int get number => _i + 1;
  bool get over => _i >= _givers.length;
  SkalaPhase get phase => _phase;
  int get giver => _givers[_i];
  SkalaScale get scale => _scales[_i];

  /// The clue as sent; empty until then. Public: the TV shows it.
  String get clue => _clue;

  /// Who has sent a guess (the TV shows this, not where).
  Set<int> get sent => {..._guesses.keys};
  Set<int> get away => Set.unmodifiable(_away);

  /// Private, for the session: only the giver gets the target before the reveal.
  int? targetFor(int id) => over ? null : (_phase == SkalaPhase.reveal || id == giver ? _target : null);

  /// A guess is public only after the reveal.
  int? guessOf(int id) => _phase == SkalaPhase.reveal ? _guesses[id] : null;

  void _draw() => _target = 5 + _random.nextInt(91);

  bool _present(int id) => !_away.contains(id) && !_missed.contains(id);

  /// A player drops out or comes back: they miss the rest of this step.
  void setAway(int id, bool away) {
    if (!ids.contains(id)) return;
    if (away) {
      _away.add(id);
      _missed.add(id);
    } else {
      _away.remove(id);
      _missed.remove(id);
    }
  }

  /// A kicked player's later turns as giver are dropped, so "Runda N od M" shrinks with them.
  void dropTurns(int id) {
    for (var k = _givers.length - 1; k > _i; k--) {
      if (_givers[k] == id) {
        _givers.removeAt(k);
        _scales.removeAt(k);
      }
    }
  }

  SkalaClueResult sendClue(int id, String text) {
    if (over || _phase != SkalaPhase.clue) return SkalaClueResult.closed;
    if (id != giver) return SkalaClueResult.notGiver;
    if (_clue.isNotEmpty) return SkalaClueResult.alreadySent;
    final bad = skalaClueProblem(text);
    if (bad != null) return bad;
    _clue = text.trim();
    return SkalaClueResult.ok;
  }

  /// The clue is in: open the guessing (the session calls it when the clue
  /// arrives). Does nothing without a clue.
  void startGuessing() {
    if (over || _phase != SkalaPhase.clue || _clue.isEmpty) return;
    _phase = SkalaPhase.guess;
    _missed.removeWhere((id) => id != giver); // guessers away while the giver typed are back in
  }

  /// The clue time is over: no clue means no round.
  void endClue() {
    if (_phase == SkalaPhase.clue) reveal();
  }

  /// A guess 0-100 from [id]; false if it does not count.
  bool sendGuess(int id, int value) {
    if (over || _phase != SkalaPhase.guess || !ids.contains(id) || id == giver) return false;
    if (!_present(id) || _guesses.containsKey(id) || value < 0 || value > 100) return false;
    _guesses[id] = value;
    return true;
  }

  /// Every guesser who is present has sent.
  bool get allGuessed => ids.where((i) => i != giver && _present(i)).every(_guesses.containsKey);

  static int _pointsFor(int distance) => distance <= 5 ? 3 : (distance <= 10 ? 2 : (distance <= 15 ? 1 : 0));

  SkalaReveal reveal() {
    if (_phase == SkalaPhase.reveal) return lastReveal!;
    final gave = _phase == SkalaPhase.guess;
    _phase = SkalaPhase.reveal;
    if (!gave) return lastReveal = SkalaReveal(_target, const [], 0, noClue: true);
    final played = [for (final id in ids) if (id != giver && (_guesses.containsKey(id) || _present(id))) id];
    final entries = [
      for (final id in played) SkalaEntry(id, _guesses[id], _guesses.containsKey(id) ? _pointsFor((_guesses[id]! - _target).abs()) : 0),
    ]..sort((a, b) {
        if (a.guess == null || b.guess == null) return a.guess == null ? (b.guess == null ? 0 : 1) : -1;
        final c = (a.guess! - _target).abs().compareTo((b.guess! - _target).abs());
        return c != 0 ? c : a.id.compareTo(b.id);
      });
    final sum = entries.fold(0, (s, e) => s + e.points);
    final n = entries.length;
    final giverPts = n == 0 ? 0 : (2 * sum + n) ~/ (2 * n); // average, .5 rounds up
    for (final e in entries) {
      totals[e.id] = totals[e.id]! + e.points;
      if (e.points == 3) _bullseye[e.id] = (_bullseye[e.id] ?? 0) + 1;
    }
    totals[giver] = totals[giver]! + giverPts;
    if (giverPts > 0) _giverPts[giver] = (_giverPts[giver] ?? 0) + giverPts;
    return lastReveal = SkalaReveal(_target, entries, giverPts);
  }

  /// To the next round (reveals first if that was skipped).
  void next() {
    if (over) return;
    reveal();
    _i++;
    _guesses.clear();
    _missed.clear();
    _clue = '';
    lastReveal = null;
    _phase = SkalaPhase.clue;
    if (!over) _draw();
  }

  /// Counters for the awards: guesses within 5 of the target, points as the giver.
  AwardStats get awardStats => {'bullseye': Map.of(_bullseye), 'giver': Map.of(_giverPts)};

  /// The game's points per player; empty until the game is over.
  Map<int, int> get sessionScores => over ? Map.of(totals) : const {};
}
