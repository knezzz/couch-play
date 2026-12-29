import 'dart:math';

import 'awards.dart';

/// Postotak: what share of people, pure Dart.
///
/// Rule readings (simplest):
///  * 3-16 players. The setters go in random order, each once; at most 12 rounds.
///  * The setter has [setSeconds] to send a whole number 0-100; the others then
///    have [guessSeconds] for Više (true share is higher) or Manje. The session
///    runs the clocks; it calls [timeoutSetting] when the setter sent nothing.
///  * Setter: 3 within 5, 2 within 10, 1 within 20. Others: 1 for the right
///    direction; nobody else scores when the setter is within 2 (that includes
///    an exact hit, where there is no direction).
///  * A setter who sends nothing (or is away): the round scores nobody and has
///    no guessing step.
///  * A player who drops out is not waited for while away and keeps their points;
///    coming back while the step is open puts them in again for it.
///  * The game's points are the totals; they go through placementPoints.
class PostotakSurvey {
  const PostotakSurvey(this.q, this.percent, this.who, this.year, this.source);
  final String q;
  final int percent;
  final String who;
  final int year;
  final String source;
}

class PostotakPack {
  const PostotakPack(this.id, this.title, this.surveys);
  final String id;
  final String title;
  final List<PostotakSurvey> surveys;

  /// {"id","title","surveys":[{"q","percent","who","year","source"}]}: at least
  /// 12 surveys (the round cap), percent a whole number 0-100. Throws [FormatException].
  factory PostotakPack.fromJson(Map<String, dynamic> j) {
    final id = j['id'], title = j['title'], raw = j['surveys'];
    if (id is! String || title is! String || raw is! List) throw const FormatException('bad pack');
    final out = <PostotakSurvey>[];
    for (final e in raw) {
      if (e is! Map) throw const FormatException('bad survey');
      final q = e['q'], p = e['percent'], who = e['who'], year = e['year'], source = e['source'];
      if (q is! String || q.trim().isEmpty) throw const FormatException('a survey has no text');
      if (p is! int || p < 0 || p > 100) throw FormatException('bad percent for: $q');
      if (who is! String || who.trim().isEmpty) throw FormatException('no "who" for: $q');
      if (year is! int) throw FormatException('bad year for: $q');
      if (source is! String || source.trim().isEmpty) throw FormatException('no source for: $q');
      out.add(PostotakSurvey(q.trim(), p, who.trim(), year, source));
    }
    if (out.length < PostotakGame.maxRounds) throw const FormatException('fewer than 12 surveys');
    return PostotakPack(id, title, out);
  }
}

enum PostotakPhase { setting, guessing, revealed }

/// One guesser's result. [higher] null = no answer.
class PostotakEntry {
  const PostotakEntry(this.id, this.higher, this.points);
  final int id;
  final bool? higher;
  final int points;
}

class PostotakReveal {
  const PostotakReveal(this.percent, this.setterId, this.setterValue, this.setterPoints, this.entries);
  final int percent;
  final int setterId;

  /// Null if the setter sent nothing.
  final int? setterValue;
  final int setterPoints;
  final List<PostotakEntry> entries;
}

class PostotakGame {
  PostotakGame(List<int> ids, PostotakPack pack, {Random? random}) : ids = List.unmodifiable(ids) {
    if (ids.length < 3 || ids.length > 16) throw ArgumentError('Postotak is for 3 to 16 players');
    final rnd = random ?? Random();
    _setters = ([...ids]..shuffle(rnd)).take(min(maxRounds, pack.surveys.length)).toList();
    _surveys = ([...pack.surveys]..shuffle(rnd)).take(_setters.length).toList();
    for (final id in ids) {
      totals[id] = 0;
    }
  }

  static const maxRounds = 12;
  static const setSeconds = 30;
  static const guessSeconds = 15;

  final List<int> ids;
  late final List<int> _setters;
  late final List<PostotakSurvey> _surveys;
  final Map<int, int> totals = {};
  final Map<int, int> _rights = {}, _setterPts = {};
  final Map<int, bool> _guesses = {};
  final Set<int> _away = {};
  final Set<int> _missed = {};
  var _i = 0;
  var _phase = PostotakPhase.setting;
  int? _value;
  PostotakReveal? lastReveal;

  int get total => _setters.length;
  int get number => _i + 1;
  bool get over => _i >= _setters.length;
  PostotakPhase get phase => _phase;
  int get setter => _setters[_i];
  PostotakSurvey get current => _surveys[_i];

  /// The setter's number; the TV shows it from the guessing step on.
  int? get setterValue => _value;
  Set<int> get answered => {..._guesses.keys};
  bool? guessOf(int id) => _guesses[id];
  Set<int> get away => Set.unmodifiable(_away);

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

  /// The setter's number; false if it does not count.
  bool setValue(int id, int value) {
    if (over || _phase != PostotakPhase.setting || id != setter || !_present(id)) return false;
    if (value < 0 || value > 100) return false;
    _value = value;
    _phase = PostotakPhase.guessing;
    _missed.clear(); // away during the setting step does not carry over
    return true;
  }

  /// The setter sent nothing in time: nobody scores this round.
  void timeoutSetting() {
    if (over || _phase != PostotakPhase.setting) return;
    reveal();
  }

  /// Više (true) or Manje (false) from [id]; false if it does not count.
  bool guess(int id, bool higher) {
    if (over || _phase != PostotakPhase.guessing || id == setter || !ids.contains(id)) return false;
    if (!_present(id) || _guesses.containsKey(id)) return false;
    _guesses[id] = higher;
    return true;
  }

  /// Every present guesser has answered.
  bool get allGuessed => ids.where((i) => i != setter && _present(i)).every(_guesses.containsKey);

  PostotakReveal reveal() {
    if (_phase == PostotakPhase.revealed) return lastReveal!;
    _phase = PostotakPhase.revealed;
    final truth = current.percent, said = _value;
    final diff = said == null ? null : (truth - said).abs();
    final setterPts = diff == null ? 0 : (diff <= 5 ? 3 : diff <= 10 ? 2 : diff <= 20 ? 1 : 0);
    totals[setter] = totals[setter]! + setterPts;
    if (setterPts > 0) _setterPts[setter] = (_setterPts[setter] ?? 0) + setterPts;
    final entries = <PostotakEntry>[];
    for (final id in ids) {
      if (id == setter) continue;
      final g = _guesses[id];
      final pts = (g != null && diff != null && diff > 2 && g == (truth > said!)) ? 1 : 0;
      totals[id] = totals[id]! + pts;
      if (pts > 0) _rights[id] = (_rights[id] ?? 0) + 1;
      entries.add(PostotakEntry(id, g, pts));
    }
    return lastReveal = PostotakReveal(truth, setter, said, setterPts, entries);
  }

  /// To the next round (reveals first if that was skipped).
  void next() {
    if (over) return;
    reveal();
    _i++;
    _guesses.clear();
    _missed.clear();
    _value = null;
    _phase = PostotakPhase.setting;
    lastReveal = null;
  }

  /// Counters for the awards: right directions, points as the setter.
  AwardStats get awardStats => {'right': Map.of(_rights), 'setter': Map.of(_setterPts)};

  /// The game's points per player; empty until the game is over.
  Map<int, int> get sessionScores => over ? Map.of(totals) : const {};
}
