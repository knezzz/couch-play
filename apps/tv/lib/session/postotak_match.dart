import 'dart:async';
import 'dart:math';

import 'package:core/core.dart';

import '../sound/sfx.dart';

enum PostotakStageTv { set, guess, reveal, over }

/// One game of Postotak on the TV: the setter names a share, the others say
/// Više or Manje, then the true share is shown.
///
/// PRIVACY. The true percent leaves this class only through [reveal] and
/// [PostotakResult], after the guessing step. During a round the TV and the
/// phones learn who has answered, never which way; the setter's number is public
/// from the guessing step on (it is the needle).
class PostotakMatch {
  PostotakMatch({
    required this.ids,
    required this.pack,
    required this.send,
    required this.clock,
    required this.random,
    this.sfx = const SilentSfx(),
    this.notify,
    this.onOver,
  });

  final List<int> ids;
  final PostotakPack pack;
  final void Function(int id, Message m) send;
  final Duration Function() clock;
  final Random random;
  Sfx sfx;
  final void Function()? notify;
  final void Function(Map<int, int> scores)? onOver;

  static const revealTime = Duration(seconds: 8);

  late PostotakGame _game;
  PostotakStageTv stage = PostotakStageTv.set;
  Timer? _tick, _timer;
  var _left = 0;
  Duration _stageEnd = Duration.zero;

  int get number => _game.number;
  int get total => _game.total;
  int get setterId => _game.setter;
  String get q => _game.current.q;
  String get who => _game.current.who;
  int get year => _game.current.year;

  /// Only who ran the survey: the pack's source is "Org: URL" and the URL can hold the answer
  /// ("32-of-americans"), so everything after the first ":" stays in the pack. No ":" falls back to [who].
  String get source => _org(_game.current.source, _game.current.who);

  static String _org(String source, String who) {
    final i = source.indexOf(':');
    final org = i < 0 ? '' : source.substring(0, i).trim();
    return org.isEmpty ? who : org;
  }
  int get secondsLeft => _left;

  /// The setter's number, from the guessing step on; null while they are setting.
  int? get said => stage == PostotakStageTv.set ? null : _game.setterValue;
  Set<int> get answered => _game.answered;
  AwardStats get awardStats => _game.awardStats;
  Map<int, int> get totals => Map.of(_game.totals);

  /// Only after the guessing step (null before): the true percent and the points.
  PostotakReveal? get reveal => stage == PostotakStageTv.reveal ? _game.lastReveal : null;

  Duration get remaining {
    final r = _stageEnd - clock();
    return r.isNegative ? Duration.zero : r;
  }

  void start() {
    _game = PostotakGame(ids, pack, random: random);
    _set();
  }

  void dispose() {
    _tick?.cancel();
    _timer?.cancel();
  }

  PostotakAsk _askMsg(int id) => PostotakAsk(
      number: _game.number,
      total: _game.total,
      seconds: _left,
      q: _game.current.q,
      who: _game.current.who,
      year: _game.current.year,
      source: source,
      setterId: _game.setter,
      said: said,
      mine: _game.guessOf(id));

  PostotakResult _resultMsg(int id) {
    final r = _game.lastReveal!;
    final pts = id == r.setterId ? r.setterPoints : r.entries.firstWhere((e) => e.id == id).points;
    return PostotakResult(
        percent: r.percent,
        setterId: r.setterId,
        said: r.setterValue,
        mine: _game.guessOf(id),
        points: pts,
        total: _game.totals[id]!,
        standings: _top3(),
        next: revealTime.inSeconds);
  }

  /// The game's best three so far as [id, points], for the phones' result list.
  List<List<int>> _top3() {
    final e = _game.totals.entries.toList()..sort((a, b) => b.value != a.value ? b.value.compareTo(a.value) : a.key.compareTo(b.key));
    return [for (final x in e.take(3)) [x.key, x.value]];
  }

  void _startClock(int seconds, void Function() onZero) {
    _left = seconds;
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      _left--;
      if (_left > 0) sfx.play(_left <= 5 ? Sound.tick : Sound.quizTick);
      if (_left <= 0) {
        onZero();
      } else {
        notify?.call();
      }
    });
  }

  void _sendAsk() {
    for (final id in ids) {
      send(id, _askMsg(id));
      // The buzz only for who can act now: the setter, then the guessers.
      if ((id == setterId) == (stage == PostotakStageTv.set)) send(id, const YourMove());
    }
  }

  void _set() {
    stage = PostotakStageTv.set;
    sfx.play(Sound.quizStart);
    _startClock(PostotakGame.setSeconds, _setTimeout);
    _sendAsk();
    notify?.call();
  }

  void _setTimeout() {
    _game.timeoutSetting();
    _reveal();
  }

  void onSet(int id, PostotakSet m) {
    if (stage != PostotakStageTv.set || !_game.setValue(id, m.value)) return;
    stage = PostotakStageTv.guess;
    _startClock(PostotakGame.guessSeconds, _reveal);
    _sendAsk();
    notify?.call();
    if (_game.allGuessed && _game.answered.isNotEmpty) _reveal();
  }

  void onGuess(int id, PostotakGuess m) {
    if (stage != PostotakStageTv.guess || !_game.guess(id, m.higher)) return;
    notify?.call();
    if (_game.allGuessed) _reveal();
  }

  void _reveal() {
    if (stage == PostotakStageTv.reveal || stage == PostotakStageTv.over) return;
    _tick?.cancel();
    _game.reveal();
    stage = PostotakStageTv.reveal;
    sfx.play(Sound.right);
    for (final id in ids) {
      send(id, _resultMsg(id));
    }
    _stageEnd = clock() + revealTime;
    _timer?.cancel();
    _timer = Timer(revealTime, _next);
    notify?.call();
  }

  void _next() {
    _game.next();
    if (_game.over) return _finish();
    _set();
  }

  void _finish() {
    _tick?.cancel();
    _timer?.cancel();
    stage = PostotakStageTv.over;
    sfx.play(Sound.fanfare);
    notify?.call();
    onOver?.call(_game.sessionScores);
  }

  /// A dropped setter keeps the 30 s turn (a locked phone comes back); only a
  /// [kicked] one ends the round at once.
  void setAway(int id, bool away, {bool kicked = false}) {
    if (!ids.contains(id) || stage == PostotakStageTv.over) return;
    _game.setAway(id, away);
    if (kicked && stage == PostotakStageTv.set && id == _game.setter) {
      _setTimeout();
      return;
    }
    if (stage == PostotakStageTv.guess && _game.allGuessed && _game.answered.isNotEmpty) _reveal();
    notify?.call();
  }

  /// A reload: the open round with the phone's own answer, or its own result.
  void rejoin(int id) {
    if (!ids.contains(id) || stage == PostotakStageTv.over) return;
    send(id, stage == PostotakStageTv.reveal ? _resultMsg(id) : _askMsg(id));
  }
}
