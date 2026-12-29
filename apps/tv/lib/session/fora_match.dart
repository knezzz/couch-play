import 'dart:async';
import 'dart:math';

import 'package:core/core.dart';

import '../sound/sfx.dart';

enum ForaStageTv { write, vote, reveal, over }

/// One game of Fora on the TV: everyone writes an answer to their group's
/// prompt, the others vote group by group, then the names appear.
///
/// PRIVACY. Answers carry no names until [reveal]: [ballot] and [ForaBallot]
/// hold texts only. During writing the TV and the phones learn only WHO has
/// answered, never what. A phone gets its own prompt, never another group's.
class ForaMatch {
  ForaMatch({
    required this.ids,
    required this.pack,
    required this.rounds,
    required this.send,
    required this.clock,
    required this.random,
    this.sfx = const SilentSfx(),
    this.notify,
    this.onOver,
  });

  final List<int> ids;
  final ForaPack pack;
  final int rounds;
  final void Function(int id, Message m) send;
  final Duration Function() clock;
  final Random random;
  Sfx sfx;
  final void Function()? notify;
  final void Function(Map<int, int> scores)? onOver;

  static const revealTime = Duration(seconds: 8);

  late ForaGame _game;
  ForaStageTv stage = ForaStageTv.write;
  Timer? _tick, _timer;
  final _kicked = <int>{};
  var _left = 0;
  Duration _stageEnd = Duration.zero;

  int get round => _game.round;

  /// The group being voted on, 1-based, and how many there are (1 while writing: every group writes at once).
  int get pair => stage == ForaStageTv.write ? 1 : _game.groups.indexOf(_game.currentGroup) + 1;
  int get pairs => _game.groups.length;
  int get secondsLeft => _left;
  Set<int> get answered => _game.answered;
  AwardStats get awardStats => _game.awardStats;
  Set<int> get voted => _game.voted;
  Map<int, int> get totals => Map.of(_game.totals);

  /// While voting: the group's prompt, its answers without names, who is in the
  /// group and who votes.
  String? get prompt => stage == ForaStageTv.vote || stage == ForaStageTv.reveal ? _game.currentPrompt : null;
  List<String> get ballot => stage == ForaStageTv.vote ? _game.ballot : const [];
  List<int> get group => stage == ForaStageTv.vote || stage == ForaStageTv.reveal ? _game.currentGroup : const [];
  Set<int> get voters => stage == ForaStageTv.vote ? _game.voters : const {};

  /// Only after the votes (null before): the answers with names, votes, points.
  ForaReveal? get reveal => stage == ForaStageTv.reveal ? _game.lastReveal : null;

  Duration get remaining {
    final r = _stageEnd - clock();
    return r.isNegative ? Duration.zero : r;
  }

  void start() {
    _game = ForaGame(ids, pack, rounds: rounds, random: random);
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

  /// Show whatever the rules are now at: writing, a group to vote on, or the end.
  void _enter() {
    switch (_game.phase) {
      case ForaPhase.writing:
        stage = ForaStageTv.write;
        sfx.play(Sound.quizStart);
        _startClock(ForaGame.writeSeconds, _closeWriting);
        for (final id in ids) {
          send(id, _writeMsg(id));
          send(id, const YourMove());
        }
      case ForaPhase.voting:
        stage = ForaStageTv.vote;
        sfx.play(Sound.quizStart);
        _startClock(ForaGame.voteSeconds, _reveal);
        for (final id in ids) {
          send(id, _ballotMsg(id));
          if (_game.voters.contains(id)) send(id, const YourMove());
        }
      case ForaPhase.revealed:
      case ForaPhase.over:
        _finish();
    }
    notify?.call();
  }

  ForaWrite _writeMsg(int id) => ForaWrite(
      round: _game.round,
      rounds: _game.rounds,
      seconds: _left,
      prompt: _game.promptOf(_game.groupOf(id)),
      sent: _game.answerOf(id));

  ForaBallot _ballotMsg(int id) => ForaBallot(
      seconds: _left,
      prompt: _game.currentPrompt,
      answers: _game.ballot,
      canVote: _game.voters.contains(id),
      picked: _game.voteOf(id));

  ForaResult _resultMsg(int id) {
    final e = _game.lastReveal!.entries.where((e) => e.authorId == id).firstOrNull;
    final r = _game.lastReveal!;
    final top = _game.totals.entries.toList()..sort((a, b) => b.value != a.value ? b.value.compareTo(a.value) : a.key.compareTo(b.key));
    return ForaResult(
        points: e?.points ?? 0,
        total: _game.totals[id]!,
        authors: [for (final x in r.entries) x.authorId],
        scores: [for (final x in r.entries) x.points],
        bonus: r.entries.indexWhere((x) => x.bonus),
        standings: [for (final x in top.take(3)) [x.key, x.value]]);
  }

  void onAnswer(int id, ForaAnswer m) {
    if (stage != ForaStageTv.write || !_game.answer(id, m.text)) return;
    send(id, _writeMsg(id)); // the ack
    notify?.call();
    if (_everyoneAnswered) _closeWriting();
  }

  /// Writing closes early only when every player still in the game has answered,
  /// away ones included (a locked phone keeps its place); else the clock runs.
  bool get _everyoneAnswered => ids.where((i) => !_kicked.contains(i)).every(_game.answered.contains);

  void onVote(int id, ForaVote m) {
    if (stage != ForaStageTv.vote || !_game.vote(id, m.index)) return;
    send(id, _ballotMsg(id));
    notify?.call();
    if (_game.allVoted) _reveal();
  }

  void _closeWriting() {
    if (stage != ForaStageTv.write) return;
    _tick?.cancel();
    _game.closeWriting();
    _enter();
  }

  void _reveal() {
    if (stage != ForaStageTv.vote) return;
    _tick?.cancel();
    _game.reveal();
    stage = ForaStageTv.reveal;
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
    _enter();
  }

  void _finish() {
    _tick?.cancel();
    _timer?.cancel();
    stage = ForaStageTv.over;
    sfx.play(Sound.fanfare);
    notify?.call();
    onOver?.call(_game.sessionScores);
  }

  /// A drop keeps the writing step open for the 60 s; a [kicked] player is gone
  /// for good, so nothing waits for them. The vote step does not wait for an away voter.
  void setAway(int id, bool away, {bool kicked = false}) {
    if (!ids.contains(id) || stage == ForaStageTv.over) return;
    if (kicked) _kicked.add(id);
    _game.setAway(id, away);
    if (stage == ForaStageTv.write && kicked && _game.answered.isNotEmpty && _everyoneAnswered) {
      _closeWriting();
      return;
    }
    if (stage == ForaStageTv.vote && _game.allVoted && _game.voted.isNotEmpty) {
      _reveal();
      return;
    }
    notify?.call();
  }

  /// A reload: the open step with the phone's own answer or vote, or its result.
  void rejoin(int id) {
    if (!ids.contains(id) || stage == ForaStageTv.over) return;
    switch (stage) {
      case ForaStageTv.write:
        send(id, _writeMsg(id));
      case ForaStageTv.vote:
        send(id, _ballotMsg(id));
      default:
        // The phone's reveal screen needs the ballot (answers, its own pick) as well as the result.
        send(id, _ballotMsg(id));
        send(id, _resultMsg(id));
    }
  }
}
