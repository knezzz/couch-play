import 'dart:math';

import 'awards.dart';

/// Fora: the funnier answer, pure Dart.
///
/// Rule readings (simplest):
///  * 4-16 players (with 3 the trio would have nobody to vote). Each round the
///    players are paired at random, an odd count makes one trio; each group gets
///    its own prompt. New pairs each round when that is possible.
///  * Each writes one answer (1-60 characters after trimming, first one counts)
///    in [writeSeconds]. A group with fewer than two answers has nothing to vote
///    on and is skipped.
///  * Groups are voted on one by one, [voteSeconds] each. The voters are everyone
///    outside the group; one vote each, for one answer on the ballot. The ballot
///    shows answers without names, in random order; names come with [reveal].
///  * 1 point per vote. The whole room for one answer adds 2: at least two votes
///    were cast, all for that answer, and no present voter stayed silent. A voter
///    who dropped out is not counted against the room.
///  * A player who drops out is not waited for while away and keeps their points;
///    coming back while the step is open puts them in again for it.
///  * The game's points are the totals; they go through placementPoints.
class ForaPack {
  const ForaPack(this.id, this.title, this.prompts);
  final String id;
  final String title;
  final List<String> prompts;

  /// {"id","title","prompts":[...]}: at least 24 non-empty prompts (8 groups, 3
  /// rounds). Throws [FormatException].
  factory ForaPack.fromJson(Map<String, dynamic> j) {
    final id = j['id'], title = j['title'], raw = j['prompts'];
    if (id is! String || title is! String || raw is! List) throw const FormatException('bad pack');
    final out = <String>[];
    for (final e in raw) {
      if (e is! String || e.trim().isEmpty) throw const FormatException('bad prompt');
      out.add(e.trim());
    }
    if (out.length < 24) throw const FormatException('fewer than 24 prompts');
    return ForaPack(id, title, out);
  }
}

enum ForaPhase { writing, voting, revealed, over }

/// Why an answer does not count, null if it does: the one rule the game and the phone's field both use
/// (1-[ForaGame.maxChars] characters after trimming).
String? foraAnswerProblem(String text) {
  final t = text.trim();
  if (t.isEmpty) return 'empty';
  if (t.runes.length > ForaGame.maxChars) return 'tooLong';
  return null;
}

class ForaEntry {
  const ForaEntry(this.authorId, this.text, this.votes, this.points, this.bonus, {this.voters = const []});
  final int authorId;

  /// Who voted for this answer (known to everyone once the names are shown).
  final List<int> voters;
  final String text;
  final int votes, points;

  /// The whole room voted for this answer (+2 included in [points]).
  final bool bonus;
}

class ForaReveal {
  const ForaReveal(this.prompt, this.entries, this.noVote);
  final String prompt;

  /// In ballot order.
  final List<ForaEntry> entries;

  /// Voters who sent no vote.
  final Set<int> noVote;
}

class ForaGame {
  ForaGame(List<int> ids, ForaPack pack, {this.rounds = 2, Random? random})
      : ids = List.unmodifiable(ids),
        _rnd = random ?? Random() {
    if (ids.length < 4 || ids.length > 16) throw ArgumentError('Fora is for 4 to 16 players');
    _prompts = [...pack.prompts]..shuffle(_rnd);
    for (final id in ids) {
      totals[id] = 0;
    }
    _startRound();
  }

  static const writeSeconds = 60;
  static const voteSeconds = 15;
  static const maxChars = 60;

  final List<int> ids;
  final int rounds;
  final Random _rnd;
  late final List<String> _prompts;
  var _promptAt = 0;
  final Map<int, int> totals = {};
  final Map<int, int> _votesGot = {}, _room = {};
  final Map<int, String> _answers = {};
  final Set<int> _away = {};
  final Set<int> _missed = {};
  final Set<String> _usedPairs = {};
  var _round = 1;
  var _phase = ForaPhase.writing;
  late List<List<int>> _groups;
  late List<String> _groupPrompts;
  var _gi = 0;
  List<int> _ballot = const [];
  final Map<int, int> _votes = {};
  ForaReveal? lastReveal;

  int get round => _round;
  ForaPhase get phase => _phase;
  bool get over => _phase == ForaPhase.over;
  List<List<int>> get groups => _groups;
  String promptOf(int group) => _groupPrompts[group];
  List<int> get currentGroup => _groups[_gi];
  String get currentPrompt => _groupPrompts[_gi];
  Set<int> get answered => {..._answers.keys};
  Set<int> get away => Set.unmodifiable(_away);

  /// The answers on the ballot, without names.
  List<String> get ballot => [for (final a in _ballot) _answers[a]!];

  /// Everyone outside the current group.
  Set<int> get voters => {for (final id in ids) if (!currentGroup.contains(id)) id};
  Set<int> get voted => {..._votes.keys};

  /// The group (index into [groups]) this player writes for this round.
  int groupOf(int id) => _groups.indexWhere((g) => g.contains(id));
  String? answerOf(int id) => _answers[id];

  /// Which ballot entry [id] voted for in the open group; null if none.
  int? voteOf(int id) => _votes[id];

  bool _present(int id) => !_away.contains(id) && !_missed.contains(id);

  static String _key(List<int> g) => (g.toList()..sort()).join('-');

  List<List<int>> _pairUp() {
    List<List<int>> groups = [];
    for (var attempt = 0; attempt < 50; attempt++) {
      final order = [...ids]..shuffle(_rnd);
      groups = [];
      var i = 0;
      while (i < order.length) {
        final n = order.length - i == 3 ? 3 : 2;
        groups.add(order.sublist(i, i + n));
        i += n;
      }
      if (!groups.any((g) => _usedPairs.contains(_key(g)))) break;
    }
    return groups;
  }

  void _startRound() {
    _groups = _pairUp();
    for (final g in _groups) {
      _usedPairs.add(_key(g));
    }
    _groupPrompts = [for (final _ in _groups) _prompts[_promptAt++ % _prompts.length]];
    _answers.clear();
    _missed.clear();
    _phase = ForaPhase.writing;
  }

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

  /// An answer from [id]; false if it does not count.
  bool answer(int id, String text) {
    if (_phase != ForaPhase.writing || !ids.contains(id) || !_present(id) || _answers.containsKey(id)) return false;
    if (foraAnswerProblem(text) != null) return false;
    _answers[id] = text.trim();
    return true;
  }

  /// Everyone who is present has answered.
  bool get allAnswered => ids.where(_present).every(_answers.containsKey);

  /// Time is up (or all answered): on to the first group that can be voted on.
  void closeWriting() {
    if (_phase != ForaPhase.writing) return;
    _gi = -1;
    _advance();
  }

  void _advance() {
    for (var i = _gi + 1; i < _groups.length; i++) {
      final authors = _groups[i].where(_answers.containsKey).toList();
      if (authors.length < 2) continue;
      _gi = i;
      _ballot = authors..shuffle(_rnd);
      _votes.clear();
      _missed.clear();
      lastReveal = null;
      _phase = ForaPhase.voting;
      return;
    }
    if (_round < rounds) {
      _round++;
      _startRound();
    } else {
      _phase = ForaPhase.over;
    }
  }

  /// A vote from [voter] for the answer at [index] on the ballot.
  bool vote(int voter, int index) {
    if (_phase != ForaPhase.voting || !voters.contains(voter) || !_present(voter) || _votes.containsKey(voter)) return false;
    if (index < 0 || index >= _ballot.length) return false;
    _votes[voter] = index;
    return true;
  }

  /// Every present voter has voted.
  bool get allVoted => voters.where(_present).every(_votes.containsKey);

  ForaReveal reveal() {
    if (_phase == ForaPhase.revealed) return lastReveal!;
    final count = List.filled(_ballot.length, 0);
    for (final i in _votes.values) {
      count[i]++;
    }
    final silentPresent = voters.any((v) => _present(v) && !_votes.containsKey(v));
    final entries = <ForaEntry>[];
    for (var i = 0; i < _ballot.length; i++) {
      final bonus = count[i] >= 2 && count[i] == _votes.length && !silentPresent;
      final pts = count[i] + (bonus ? 2 : 0);
      totals[_ballot[i]] = totals[_ballot[i]]! + pts;
      if (count[i] > 0) _votesGot[_ballot[i]] = (_votesGot[_ballot[i]] ?? 0) + count[i];
      if (bonus) _room[_ballot[i]] = (_room[_ballot[i]] ?? 0) + 1;
      entries.add(ForaEntry(_ballot[i], _answers[_ballot[i]]!, count[i], pts, bonus, voters: [for (final v in _votes.entries) if (v.value == i) v.key]));
    }
    _phase = ForaPhase.revealed;
    return lastReveal = ForaReveal(currentPrompt, entries, {for (final v in voters) if (!_votes.containsKey(v)) v});
  }

  /// To the next group, round or the end (reveals first if that was skipped).
  void next() {
    if (_phase == ForaPhase.over || _phase == ForaPhase.writing) return;
    if (_phase == ForaPhase.voting) reveal();
    _advance();
  }

  /// Counters for the awards: votes received, answers the whole room chose.
  AwardStats get awardStats => {'votes': Map.of(_votesGot), 'room': Map.of(_room)};

  /// The game's points per player; empty until the game is over.
  Map<int, int> get sessionScores => over ? Map.of(totals) : const {};
}
