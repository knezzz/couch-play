import 'dart:async';
import 'dart:math';

import 'package:core/core.dart';

import '../sound/sfx.dart';

enum JekaStageTv { clue, cross, guess, reveal, over }

/// One game of Jeka on the TV: everyone but the guesser writes a clue for the
/// secret word, matching clues are crossed out, the checker crosses out
/// near-matches, then the guesser guesses.
///
/// PRIVACY. The word leaves this class only to the writers' phones
/// ([JekaWrite.word]) and, after the guess step, through [reveal] and
/// [JekaResult]. The TV never gets it before. Clues reach the TV ([clues]) only
/// once the cancelling is over, without names; during writing it learns only
/// who has written.
class JekaMatch {
  JekaMatch({
    required this.ids,
    required this.pack,
    required this.hostId,
    required this.send,
    required this.clock,
    required this.random,
    this.sfx = const SilentSfx(),
    this.notify,
    this.onOver,
  });

  final List<int> ids;
  final JekaPack pack;
  final int hostId;
  final void Function(int id, Message m) send;
  final Duration Function() clock;
  final Random random;
  Sfx sfx;
  final void Function()? notify;
  final void Function(Map<int, int> scores)? onOver;

  static const revealTime = Duration(seconds: 8);

  late JekaGame _game;
  JekaStageTv stage = JekaStageTv.clue;
  Timer? _tick, _timer;
  final _kicked = <int>{};
  var _left = 0;
  Duration _stageEnd = Duration.zero;
  // What the checker's phone was last sent, so a tap on position i means that clue.
  List<(int, String)> _checkList = const [];

  int get number => _game.number;
  int get total => _game.total;
  int get guesserId => _game.guesser;
  int get checkerId => _game.checker;
  int get secondsLeft => _left;
  Set<int> get written => _game.written;
  AwardStats get awardStats => _game.awardStats;
  Map<int, int> get totals => Map.of(_game.totals);

  /// How many clues are left while the checker works: a number only, the texts stay off the TV until the guess step.
  int get survivorCount => stage == JekaStageTv.cross || stage == JekaStageTv.guess ? _game.survivors.length : 0;

  /// The surviving clues without names: only from the guess step on.
  List<String> get clues =>
      stage == JekaStageTv.guess || stage == JekaStageTv.reveal ? [for (final s in _game.survivors) s.$2] : const [];

  /// Only after the guess step (null before): the word, the guess, every clue with its writer.
  JekaReveal? get reveal => stage == JekaStageTv.reveal ? _game.lastReveal : null;

  Duration get remaining {
    final r = _stageEnd - clock();
    return r.isNegative ? Duration.zero : r;
  }

  void start() {
    _game = JekaGame(ids, pack, hostId: hostId, random: random);
    _enter();
  }

  void dispose() {
    _tick?.cancel();
    _timer?.cancel();
  }

  void _startClock(int seconds, void Function() onZero) {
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

  /// Writing closes early only when every writer still in the game has written,
  /// away ones included (a locked phone keeps its place); else the clock runs.
  bool get _everyoneWrote =>
      ids.where((i) => i != _game.guesser && !_kicked.contains(i)).every(_game.written.contains);

  /// Show whatever the rules are now at.
  void _enter() {
    // A kicked player's own turn to guess is skipped.
    while (_game.phase == JekaPhase.clues && _kicked.contains(_game.guesser)) {
      _game.next();
    }
    switch (_game.phase) {
      case JekaPhase.clues:
        stage = JekaStageTv.clue;
        sfx.play(Sound.quizStart);
        _startClock(JekaGame.clueSeconds, _closeClues);
        for (final id in ids) {
          send(id, _writeMsg(id));
          if (id != _game.guesser) send(id, const YourMove());
        }
      case JekaPhase.cancelling:
        if (_kicked.contains(_game.checker)) {
          // nobody to wait for: no near-matches to cross out this round
          _game.closeCancelling();
          return _enter();
        }
        stage = JekaStageTv.cross;
        _startClock(JekaGame.crossSeconds, _closeCross);
        _checkList = _game.survivors;
        for (final id in ids) {
          send(id, _checkMsg(id));
        }
        send(_game.checker, const YourMove());
      case JekaPhase.guess:
        stage = JekaStageTv.guess;
        sfx.play(Sound.quizStart);
        _startClock(JekaGame.guessSeconds, _closeGuess);
        for (final id in ids) {
          send(id, _guessMsg(id));
        }
        send(_game.guesser, const YourMove());
      case JekaPhase.revealed:
        _showReveal();
      case JekaPhase.over:
        _finish();
    }
    notify?.call();
  }

  JekaWrite _writeMsg(int id) => JekaWrite(
      number: _game.number,
      total: _game.total,
      seconds: _left,
      guesserId: _game.guesser,
      word: id == _game.guesser ? null : _game.word,
      sent: _game.clueOf(id));

  JekaCheck _checkMsg(int id) {
    final can = id == _game.checker;
    return JekaCheck(seconds: _left, canCheck: can, clues: can ? [for (final s in _checkList) s.$2] : const []);
  }

  JekaGuessAsk _guessMsg(int id) => JekaGuessAsk(
      seconds: _left,
      canGuess: id == _game.guesser,
      clues: [for (final s in _game.survivors) s.$2],
      sent: id == _game.guesser ? _game.guessOf : null);

  JekaResult _resultMsg(int id) {
    final r = _game.lastReveal!;
    final pts = !r.right ? 0 : (id == _game.guesser ? 2 : (r.survivors.contains(id) ? 1 : 0));
    return JekaResult(word: r.word, guess: r.guess, right: r.right, points: pts, total: _game.totals[id]!);
  }

  void onClue(int id, JekaClue m) {
    if (stage != JekaStageTv.clue || !_game.clue(id, m.text)) return;
    send(id, _writeMsg(id)); // the ack
    notify?.call();
    if (_everyoneWrote) _closeClues();
  }

  void onCross(int id, JekaCross m) {
    if (stage != JekaStageTv.cross) return;
    if (m.a < 0 || m.b < 0 || m.a >= _checkList.length || m.b >= _checkList.length) return;
    // _checkList stays as sent for the whole step: a tap on position i always means the clue the phone showed.
    if (!_game.crossOut(id, _checkList[m.a].$1, _checkList[m.b].$1)) return;
    send(id, _checkMsg(id));
    notify?.call();
  }

  /// Gotovo from the checker ends the cross-out step at once; from anyone else, or in another stage, nothing.
  /// A checker who never taps (or drops) is covered by the step's own timer.
  void onDone(int id) {
    if (stage != JekaStageTv.cross || id != _game.checker) return;
    _closeCross();
  }

  void onGuess(int id, JekaGuess m) {
    if (stage != JekaStageTv.guess || !_game.guess(id, m.text)) return;
    send(id, _guessMsg(id)); // the ack
    _closeGuess();
  }

  void _closeClues() {
    if (stage != JekaStageTv.clue) return;
    _tick?.cancel();
    _game.closeClues();
    _enter();
  }

  void _closeCross() {
    if (stage != JekaStageTv.cross) return;
    _tick?.cancel();
    _game.closeCancelling();
    _enter();
  }

  void _closeGuess() {
    if (stage != JekaStageTv.guess) return;
    _tick?.cancel();
    _game.closeGuess();
    _enter();
  }

  void _showReveal() {
    _tick?.cancel();
    stage = JekaStageTv.reveal;
    sfx.play(_game.lastReveal!.right ? Sound.right : Sound.wrong);
    for (final id in ids) {
      send(id, _resultMsg(id));
    }
    _stageEnd = clock() + revealTime;
    _timer?.cancel();
    _timer = Timer(revealTime, _next);
  }

  void _next() {
    _game.next();
    _enter();
  }

  void _finish() {
    _tick?.cancel();
    _timer?.cancel();
    stage = JekaStageTv.over;
    sfx.play(Sound.fanfare);
    notify?.call();
    onOver?.call(_game.sessionScores);
  }

  /// A drop keeps the clock running (a locked phone comes back); a [kicked]
  /// player is gone for good: a writer's step closes once the rest wrote, a
  /// kicked guesser's round is skipped and a kicked checker's step ends at once.
  void setAway(int id, bool away, {bool kicked = false}) {
    if (!ids.contains(id) || stage == JekaStageTv.over) return;
    _game.setAway(id, away);
    if (!kicked) {
      notify?.call();
      return;
    }
    _kicked.add(id);
    if (id == _game.guesser && stage != JekaStageTv.reveal) {
      _tick?.cancel();
      _game.next();
      return _enter();
    }
    if (stage == JekaStageTv.cross && id == _game.checker) return _closeCross();
    if (stage == JekaStageTv.clue && _game.written.isNotEmpty && _everyoneWrote) return _closeClues();
    notify?.call();
  }

  /// A reload: the open step with the phone's own clue or guess, or its result.
  void rejoin(int id) {
    if (!ids.contains(id) || stage == JekaStageTv.over) return;
    // A reloaded phone has an empty inbox and the flow needs the round's JekaWrite before any later step's message.
    send(id, _writeMsg(id));
    switch (stage) {
      case JekaStageTv.clue:
        break;
      case JekaStageTv.cross:
        send(id, _checkMsg(id));
      case JekaStageTv.guess:
        send(id, _guessMsg(id));
      default:
        send(id, _resultMsg(id));
    }
  }
}
