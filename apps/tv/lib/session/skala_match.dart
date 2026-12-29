import 'dart:async';
import 'dart:math';

import 'package:core/core.dart';

import '../sound/sfx.dart';

enum SkalaStageTv { clue, guess, reveal, over }

/// One game of Skala on the TV: the giver's clue, everyone's guesses, the
/// reveal and the points.
///
/// PRIVACY. This class has no target getter. During a round the target exists
/// only in the [SkalaAsk] sent to the giver's phone; the TV and the guessers
/// get it in the reveal ([reveal] and [SkalaResult]). Until then the TV learns
/// only WHO has guessed, never where.
class SkalaMatch {
  SkalaMatch({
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
  final SkalaPack pack;
  final void Function(int id, Message m) send;
  final Duration Function() clock;
  final Random random;
  Sfx sfx;
  final void Function()? notify;
  final void Function(Map<int, int> scores)? onOver;

  static const revealTime = Duration(seconds: 8);

  late SkalaGame _game;
  SkalaStageTv stage = SkalaStageTv.clue;
  Timer? _tick, _timer;
  var _left = 0;
  Duration _stageEnd = Duration.zero;

  AwardStats get awardStats => _game.awardStats;
  int get number => _game.number;
  int get total => _game.total;
  int get giverId => _game.giver;
  String get left => _game.scale.left;
  String get right => _game.scale.right;
  String get clue => _game.clue;
  int get secondsLeft => _left;
  Set<int> get guessed => _game.sent;
  Map<int, int> get totals => Map.of(_game.totals);

  /// Only after the reveal (null before): the target, every guess, the points.
  SkalaReveal? get reveal => stage == SkalaStageTv.reveal ? _game.lastReveal : null;

  Duration get remaining {
    final r = _stageEnd - clock();
    return r.isNegative ? Duration.zero : r;
  }

  void start() {
    _game = SkalaGame(ids, pack, random: random);
    _openClue();
  }

  void dispose() {
    _tick?.cancel();
    _timer?.cancel();
  }

  /// The giver's phone also gets the target; nobody else does.
  SkalaAsk _askMsg(int id) => SkalaAsk(
        number: _game.number,
        total: _game.total,
        seconds: _left,
        left: _game.scale.left,
        right: _game.scale.right,
        giverId: _game.giver,
        clue: _game.clue,
        target: _game.targetFor(id),
        sent: _game.sent.contains(id) ? _own[id] : null,
      );

  final Map<int, int> _own = {}; // each guesser's own guess, for a reload only

  void _runClock(int seconds, void Function() onZero) {
    _left = seconds;
    _stageEnd = clock() + Duration(seconds: seconds);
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

  void _openClue() {
    stage = SkalaStageTv.clue;
    _own.clear();
    sfx.play(Sound.quizStart);
    _runClock(skalaClueSeconds, _reveal); // no clue by now: the round scores nothing
    for (final id in ids) {
      send(id, _askMsg(id));
    }
    notify?.call();
    if (_kicked.contains(_game.giver)) _reveal(); // their turn came after they were kicked: no clue, no wait
  }

  /// The giver's clue (the game checks who and how long).
  void onClue(int id, SkalaClue m) {
    if (stage != SkalaStageTv.clue || _game.sendClue(id, m.text) != SkalaClueResult.ok) return;
    _game.startGuessing();
    stage = SkalaStageTv.guess;
    _runClock(skalaGuessSeconds, _reveal);
    for (final p in ids) {
      send(p, _askMsg(p));
    }
    notify?.call();
    if (_game.allGuessed) _reveal(); // everybody else is away
  }

  void onGuess(int id, SkalaGuess m) {
    if (stage != SkalaStageTv.guess || !_game.sendGuess(id, m.value)) return;
    _own[id] = m.value;
    notify?.call();
    if (_game.allGuessed) _reveal();
  }

  SkalaResult _resultMsg(int id) {
    final r = _game.lastReveal!;
    final e = r.entries.where((e) => e.id == id).firstOrNull;
    return SkalaResult(
      target: r.target,
      giverId: _game.giver,
      clue: _game.clue,
      guess: e?.guess,
      points: id == _game.giver ? r.giverPoints : (e?.points ?? 0),
      total: _game.totals[id]!,
    );
  }

  void _reveal() {
    if (stage != SkalaStageTv.clue && stage != SkalaStageTv.guess) return;
    _tick?.cancel();
    _game.reveal();
    stage = SkalaStageTv.reveal;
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
    _openClue();
  }

  void _finish() {
    _tick?.cancel();
    _timer?.cancel();
    stage = SkalaStageTv.over;
    sfx.play(Sound.fanfare);
    notify?.call();
    onOver?.call(_game.sessionScores);
  }

  final _kicked = <int>{};

  void setAway(int id, bool away, {bool kicked = false}) {
    if (!ids.contains(id) || stage == SkalaStageTv.over) return;
    _game.setAway(id, away);
    if (kicked) _kicked.add(id);
    // A kicked giver ends the round at once (a drop keeps the clock, and the giver may come back).
    if (kicked && id == _game.giver && (stage == SkalaStageTv.clue || stage == SkalaStageTv.guess)) return _reveal();
    if (stage == SkalaStageTv.guess && _game.allGuessed) _reveal();
    notify?.call();
  }

  /// A reload: the open round (the giver gets the target again, a guesser its
  /// own guess) or the phone's own result.
  void rejoin(int id) {
    if (!ids.contains(id) || stage == SkalaStageTv.over) return;
    send(id, stage == SkalaStageTv.reveal ? _resultMsg(id) : _askMsg(id));
  }
}
