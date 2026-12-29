import 'dart:math';

import 'awards.dart';

/// Ideja za milijun (pitch game), pure Dart. Rules: party games spec, §6.
///
/// Rule readings (simplest):
///  * One random investor order, repeated for the second krug.
///  * A swap is only possible before the idea is sent.
///  * A pitcher who is gone when their turn comes is skipped (no idea, no money).
///    Gone after their pitch started, it stays: they are talking, and a phone may
///    simply have locked.
///  * Cheques follow the number of ideas heard: 3/2/1, 3/1 for two, 3 for one.
///    No ideas: straight to the reveal.
///  * A cheque put on an idea that has one takes its place; the old one comes back.
///  * An investor who drops out before the reveal skips the round ([skipped]); one
///    already gone when their round would start is passed over.
///
/// Privacy: [cardOf] is for that player's own phone only. The TV and the other
/// phones read [ideaOf] / [ideas], which hold nothing before that player's pitch.
List<String> _texts(Map<String, dynamic> j, String key, int least) {
  final raw = j[key];
  if (j['id'] is! String || j['title'] is! String || raw is! List) throw const FormatException('bad pack');
  final out = <String>[];
  final seen = <String>{};
  for (final e in raw) {
    if (e is! String || e.trim().isEmpty) throw FormatException('an empty entry in $key');
    if (!seen.add(e.trim().toLowerCase())) throw FormatException('repeated in $key: $e');
    out.add(e.trim());
  }
  if (out.length < least) throw FormatException('fewer than $least $key');
  return out;
}

class IdejaProblemPack {
  const IdejaProblemPack(this.id, this.title, this.problems);
  final String id;
  final String title;
  final List<String> problems;

  /// {"id","title","problems":[...]}: at least 60, none empty, no duplicates
  /// ignoring case. Throws [FormatException].
  static IdejaProblemPack fromJson(Map<String, dynamic> j) {
    final list = _texts(j, 'problems', 60);
    return IdejaProblemPack(j['id'] as String, j['title'] as String, list);
  }
}

class IdejaWordPack {
  const IdejaWordPack(this.id, this.title, this.words);
  final String id;
  final String title;
  final List<String> words;

  /// {"id","title","words":[...]}: at least 150, none empty, no duplicates
  /// ignoring case. Throws [FormatException].
  static IdejaWordPack fromJson(Map<String, dynamic> j) {
    final list = _texts(j, 'words', 150);
    return IdejaWordPack(j['id'] as String, j['title'] as String, list);
  }
}

/// One player's words and idea name.
class IdejaIdea {
  const IdejaIdea(this.id, this.name, this.words);
  final int id;
  final String name;
  final List<String> words;
}

enum IdejaPhase { thinking, pitching, investing, reveal, over }

class IdejaGame {
  IdejaGame(List<int> ids, IdejaProblemPack problems, IdejaWordPack words, {int krugovi = 1, Random? random})
      : ids = List.unmodifiable(ids),
        _words = words.words,
        _random = random ?? Random() {
    if (ids.length < 3 || ids.length > 8) throw ArgumentError('Ideja za milijun is for 3 to 8 players');
    investorOrder = List.unmodifiable([...ids]..shuffle(_random));
    _rounds = [for (var k = 0; k < krugovi; k++) ...investorOrder];
    _problems = [...problems.problems]..shuffle(_random);
    for (final id in ids) {
      totals[id] = 0;
    }
    _deal();
  }

  static const noName = '(bez imena)';
  static const maxName = 40;

  final List<int> ids;
  final List<String> _words;
  final Random _random;
  late final List<int> investorOrder;
  late final List<int> _rounds; // one investor per round
  late final List<String> _problems;
  final Map<int, int> totals = {}; // M€
  final Set<int> _away = {};
  final Map<int, Set<String>> _had = {}; // every word a player has been dealt
  final Set<int> _swapped = {};
  final Map<int, List<String>> _hands = {};
  final Map<int, String> _names = {};
  final List<int> _pitched = [];
  List<int> _order = [];
  var _at = 0; // next place in _order
  var _i = 0;

  IdejaPhase phase = IdejaPhase.thinking;
  bool skipped = false;

  /// Who is pitching now; null between pitches ("Sljedeći: …").
  int? pitcher;

  /// Cheque (M€) to idea, while the investor moves them and after Potvrdi.
  final Map<int, int> placed = {};

  int get total => _rounds.length;
  int get number => _i + 1;
  int get investor => _rounds[_i];
  String get problem => _problems[_i % _problems.length];
  List<int> get pitchers => [for (final id in ids) if (id != investor) id];
  Set<int> get away => Set.unmodifiable(_away);
  Set<int> get sent => {..._names.keys};
  bool get allSent => pitchers.where(_present).every(_names.containsKey);

  bool _present(int id) => ids.contains(id) && !_away.contains(id);

  void setAway(int id, bool away) {
    if (!ids.contains(id)) return;
    if (!away) {
      _away.remove(id);
      return;
    }
    _away.add(id);
    if (phase != IdejaPhase.over && phase != IdejaPhase.reveal && id == investor) {
      skipped = true;
      pitcher = null;
      placed.clear();
      phase = IdejaPhase.reveal;
    }
  }

  // ---- thinking ----

  /// A word nobody holds this round and [id] never had.
  String _draw(int id) {
    final held = {for (final h in _hands.values) ...h};
    final had = _had.putIfAbsent(id, () => {});
    final free = [for (final w in _words) if (!held.contains(w) && !had.contains(w)) w];
    final word = free[_random.nextInt(free.length)];
    had.add(word);
    return word;
  }

  void _deal() {
    for (final id in pitchers) {
      final hand = _hands[id] = [];
      hand.add(_draw(id));
      hand.add(_draw(id));
    }
  }

  /// This player's own words and name, for their phone only; null for the investor.
  IdejaIdea? cardOf(int id) {
    final hand = _hands[id];
    return hand == null ? null : IdejaIdea(id, _names[id] ?? noName, List.unmodifiable(hand));
  }

  bool _writing(int id) =>
      phase == IdejaPhase.thinking && _present(id) && _hands.containsKey(id) && !_names.containsKey(id);

  bool canSwap(int id) => _writing(id) && !_swapped.contains(id);

  bool swap(int id, int index) {
    if (!canSwap(id) || index < 0 || index > 1) return false;
    _hands[id]![index] = _draw(id);
    _swapped.add(id);
    return true;
  }

  bool submit(int id, String name) {
    final t = name.trim();
    if (!_writing(id) || t.isEmpty || t.runes.length > maxName) return false;
    _names[id] = t;
    return true;
  }

  /// Time is up, or everyone sent.
  void closeThinking() {
    if (phase != IdejaPhase.thinking) return;
    _order = pitchers..shuffle(_random);
    phase = IdejaPhase.pitching;
  }

  // ---- pitching ----

  List<int> get pitchOrder => List.unmodifiable(_order);

  /// Who [startPitch] will put up; null when nobody present is left.
  int? get upNext => phase != IdejaPhase.pitching ? null : _order.skip(_at).where(_present).firstOrNull;

  void startPitch() {
    if (phase != IdejaPhase.pitching || pitcher != null) return;
    final next = upNext;
    if (next == null) return _toInvesting();
    _at = _order.indexOf(next) + 1;
    pitcher = next;
    _pitched.add(next);
  }

  /// Time is up, or [by] (who must be the pitcher) tapped Gotovo.
  bool endPitch({int? by}) {
    if (pitcher == null || (by != null && by != pitcher)) return false;
    pitcher = null;
    if (upNext == null) _toInvesting();
    return true;
  }

  /// What the room may know about [id]: null until their pitch has started.
  IdejaIdea? ideaOf(int id) => _pitched.contains(id) ? cardOf(id) : null;

  /// The ideas heard so far, in pitch order.
  List<IdejaIdea> get ideas => [for (final id in _pitched) cardOf(id)!];

  // ---- investing ----

  List<int> get cheques {
    final heard = phase == IdejaPhase.investing || phase == IdejaPhase.reveal;
    return switch (heard ? _pitched.length : pitchers.where(_present).length) {
      0 => const [],
      1 => const [3],
      2 => const [3, 1],
      _ => const [3, 2, 1],
    };
  }

  void _toInvesting() => phase = _pitched.isEmpty ? IdejaPhase.reveal : IdejaPhase.investing;

  bool place(int by, int cheque, int target) {
    if (phase != IdejaPhase.investing || by != investor) return false;
    if (!cheques.contains(cheque) || !_pitched.contains(target)) return false;
    placed.removeWhere((_, t) => t == target);
    placed[cheque] = target;
    return true;
  }

  /// Potvrdi: only with every cheque on an idea.
  bool confirm(int by) {
    if (phase != IdejaPhase.investing || by != investor || placed.length != cheques.length) return false;
    placed.forEach((m, id) {
      totals[id] = totals[id]! + m;
      _best[id] = max(_best[id] ?? 0, m);
    });
    phase = IdejaPhase.reveal;
    return true;
  }

  // ---- reveal ----

  /// (M€, idea), smallest first.
  List<(int, int)> get revealOrder => phase != IdejaPhase.reveal
      ? const []
      : [for (final m in placed.keys.toList()..sort()) (m, placed[m]!)];

  /// What each heard idea got this round.
  Map<int, int> get awards =>
      {for (final id in _pitched) id: placed.entries.where((e) => e.value == id).fold(0, (s, e) => s + e.key)};

  int? get _nextRound {
    for (var i = _i + 1; i < _rounds.length; i++) {
      if (_present(_rounds[i])) return i;
    }
    return null;
  }

  /// "Sljedeći investitor": null after the last round.
  int? get nextInvestor => _nextRound == null ? null : _rounds[_nextRound!];

  /// The new investor tapped Kreni (or there is none and the game ends).
  bool next() {
    if (phase != IdejaPhase.reveal) return false;
    final round = _nextRound;
    _hands.clear();
    _names.clear();
    _pitched.clear();
    placed.clear();
    _order = [];
    _at = 0;
    skipped = false;
    if (round == null) {
      phase = IdejaPhase.over;
    } else {
      _i = round;
      phase = IdejaPhase.thinking;
      _deal();
    }
    return true;
  }

  AwardStats get awardStats => {'millions': Map.of(_best)};

  final Map<int, int> _best = {}; // the most millions one player got in a single round

  Map<int, int> get sessionScores => phase == IdejaPhase.over ? Map.of(totals) : const {};
}
