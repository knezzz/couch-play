import 'dart:async';
import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/foundation.dart';

import '../sound/sfx.dart';

/// One game of Ideja za milijun on the TV: the timers and screens around
/// [IdejaGame].
///
/// PRIVACY. A player's words and idea name leave [game] only through [_viewFor]
/// (their own phone) and, from their pitch on, [ideas]. The TV reads the getters
/// here, never [game].
class IdejaMatch {
  IdejaMatch({
    required this.ids,
    required this.problems,
    required this.words,
    required this.settings,
    required this.send,
    required this.random,
    this.sfx = const SilentSfx(),
    this.notify,
    this.onOver,
  });

  final List<int> ids;
  final IdejaProblemPack problems;
  final IdejaWordPack words;
  final GameSettings settings;
  final void Function(int id, Message m) send;
  final Random random;
  Sfx sfx;
  final void Function()? notify;
  final void Function(Map<int, int> scores)? onOver;

  static const orderTime = Duration(seconds: 5);
  static const nextTime = Duration(seconds: 3);
  static const stepTime = Duration(seconds: 3);
  static const standingsTime = Duration(seconds: 6); // after the last round
  static const endTime = Duration(seconds: 8);

  /// How long investing, or Kreni, waits for an investor whose phone dropped.
  static const investorGrace = Duration(seconds: 60);

  @visibleForTesting
  late IdejaGame game;

  AwardStats get awardStats => game.awardStats;
  IdejaStage stage = IdejaStage.order;
  Timer? _tick, _timer, _grace;
  int? _graceFor;
  final _gone = <int>{}, _kicked = <int>{};
  var _left = 0;
  var _shown = 0; // cheques revealed
  var _over = false;

  // ---- what the TV may show ----

  int get number => game.number;
  int get total => game.total;
  String get problem => game.problem;
  int get investor => game.investor;
  List<int> get investorOrder => game.investorOrder;
  int get secondsLeft => _left;
  Set<int> get sent => game.sent;
  List<int> get pitchers => game.pitchers;
  List<int> get pitchOrder => game.pitchOrder;
  int? get pitcher => stage == IdejaStage.pitch ? game.pitcher : null;
  int? get upNext => stage == IdejaStage.next ? game.upNext : null;

  /// The ideas heard so far, in pitch order.
  List<IdejaIdea> get ideas => game.ideas;

  /// (M€, whose) revealed so far, smallest first.
  List<(int, int)> get revealed => game.revealOrder.take(_shown).toList();
  Map<int, int> get totals => Map.of(game.totals);
  int? get nextInvestor => stage == IdejaStage.standings ? game.nextInvestor : null;
  bool get waiting => _graceFor != null;
  bool get skipped => game.skipped;

  void start() {
    game = IdejaGame(ids, problems, words, krugovi: settings.idejaRounds, random: random);
    sfx.play(Sound.quizStart);
    _timer = Timer(orderTime, _think);
    _tell();
  }

  void dispose() {
    _tick?.cancel();
    _timer?.cancel();
    _grace?.cancel();
  }

  // ---- messages ----

  IdejaState _viewFor(int id) {
    final writing = stage == IdejaStage.think || stage == IdejaStage.next || stage == IdejaStage.pitch;
    final own = writing ? game.cardOf(id) : null; // this player's card and nobody else's
    final isInvestor = id == game.investor;
    int? got;
    var unshown = 0; // money already counted by the rules but not yet on the TV
    if (stage == IdejaStage.reveal || stage == IdejaStage.standings) {
      final mine = [for (final (m, to) in revealed) if (to == id) m];
      unshown = (game.awards[id] ?? 0) - mine.fold(0, (a, b) => a + b);
      if (mine.isNotEmpty) got = mine.fold<int>(0, (a, b) => a + b);
      if (stage == IdejaStage.standings && !isInvestor) got ??= 0;
    }
    return IdejaState(
      stage: stage,
      number: game.number,
      total: game.total,
      investor: game.investor,
      seconds: stage == IdejaStage.think || stage == IdejaStage.pitch ? _left : 0,
      problem: game.problem,
      words: own?.words ?? const [],
      name: own == null || (stage == IdejaStage.think && !game.sent.contains(id)) ? null : own.name,
      canSwap: stage == IdejaStage.think && game.canSwap(id),
      who: stage == IdejaStage.next ? game.upNext : pitcher,
      ideas: isInvestor && stage == IdejaStage.invest ? game.ideas : const [],
      cheques: isInvestor ? game.cheques : const [],
      placed: isInvestor && stage == IdejaStage.invest ? Map.of(game.placed) : const {},
      got: got,
      money: game.totals[id]! - unshown,
      nextInvestor: nextInvestor,
      waiting: waiting,
      skipped: game.skipped,
    );
  }

  void _tellOne(int id) => send(id, _viewFor(id));

  void _tell() {
    for (final id in ids) {
      _tellOne(id);
    }
    notify?.call();
  }

  void onSwap(int id, int index) {
    if (stage == IdejaStage.think && game.swap(id, index)) _tellOne(id);
  }

  void onName(int id, String text) {
    if (stage != IdejaStage.think || !game.submit(id, text)) return;
    _tellOne(id);
    notify?.call();
    _closeIfAllSent();
  }

  void onDone(int id) {
    if (stage == IdejaStage.pitch && game.endPitch(by: id)) _pitchEnded();
  }

  void onPlace(int id, int cheque, int idea) {
    if (stage == IdejaStage.invest && game.place(id, cheque, idea)) _tellOne(id);
  }

  void onConfirm(int id) {
    if (stage == IdejaStage.invest && game.confirm(id)) _reveal();
  }

  void onGo(int id) {
    if (stage != IdejaStage.standings || id != game.nextInvestor) return;
    game.next();
    for (final gone in _gone) {
      game.setAway(gone, true); // skipped as pitchers this round
    }
    _think();
  }

  // ---- the round ----

  void _clock(int seconds, void Function() done) {
    _left = seconds;
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      _left--;
      if (_left > 0) sfx.play(_left <= 5 ? Sound.tick : Sound.quizTick);
      if (_left <= 0) {
        _tick?.cancel();
        done();
      } else {
        notify?.call();
      }
    });
  }

  void _think() {
    stage = IdejaStage.think;
    _shown = 0;
    sfx.play(Sound.quizStart);
    _clock(settings.idejaThink, _closeThinking);
    _watchInvestor();
    _tell();
    for (final id in game.pitchers) {
      send(id, const YourMove());
    }
  }

  void _closeIfAllSent() {
    if (stage == IdejaStage.think && game.allSent && game.sent.isNotEmpty) _closeThinking();
  }

  void _closeThinking() {
    _tick?.cancel();
    game.closeThinking();
    _startPitch();
    // The first pitcher had no "you're next" screen.
    final first = pitcher;
    if (first != null) send(first, const YourMove());
  }

  void _startPitch() {
    game.startPitch();
    if (game.phase == IdejaPhase.investing) return _invest();
    if (game.phase == IdejaPhase.reveal) return _reveal();
    stage = IdejaStage.pitch;
    _clock(settings.idejaPitch, () {
      game.endPitch();
      _pitchEnded();
    });
    _tell();
  }

  void _pitchEnded() {
    _tick?.cancel();
    if (game.phase == IdejaPhase.investing) return _invest();
    if (game.phase == IdejaPhase.reveal) return _reveal();
    stage = IdejaStage.next;
    _timer = Timer(nextTime, _startPitch);
    _tell();
    final up = game.upNext;
    if (up != null) send(up, const YourMove(next: true));
  }

  void _invest() {
    stage = IdejaStage.invest;
    _watchInvestor();
    _tell();
    send(game.investor, const YourMove());
  }

  void _reveal() {
    _tick?.cancel();
    _timer?.cancel();
    final cheques = game.revealOrder.length;
    if (cheques == 0) return _standings();
    stage = IdejaStage.reveal;
    _shown = 1;
    void step() {
      sfx.play(_shown == cheques ? Sound.fanfare : Sound.right);
      _tell();
      _timer = Timer(stepTime, () {
        if (_shown == cheques) return _standings();
        _shown++;
        step();
      });
    }

    step();
  }

  void _standings() {
    _tick?.cancel();
    _timer?.cancel();
    stage = IdejaStage.standings;
    _shown = game.revealOrder.length;
    // A phone that only dropped may still be next: it gets the Kreni wait.
    for (final id in _gone.difference(_kicked)) {
      game.setAway(id, false);
    }
    _watchInvestor();
    if (game.nextInvestor == null) _timer = Timer(standingsTime, _end);
    _tell();
    _callNextInvestor();
  }

  void _callNextInvestor() {
    final id = game.nextInvestor;
    if (id != null) send(id, const YourMove()); // their Kreni
  }

  void _end() {
    stage = IdejaStage.end;
    sfx.play(Sound.fanfare);
    _tell();
    _timer = Timer(endTime, () {
      _over = true;
      game.next();
      onOver?.call(game.sessionScores);
    });
  }

  // ---- dropping out, reload ----

  /// The investor the game is waiting on: this round's, or at the standings the next one.
  int? get _awaited => switch (stage) {
        IdejaStage.standings => game.nextInvestor,
        IdejaStage.reveal || IdejaStage.end => null,
        _ => game.investor,
      };

  void _watchInvestor() {
    final id = _awaited;
    // The wait runs only where the game stands still for them; a locked phone is normal while others think and pitch.
    final blocked = stage == IdejaStage.invest || stage == IdejaStage.standings;
    final want = blocked && id != null && _gone.contains(id) ? id : null;
    if (want == _graceFor) return;
    _grace?.cancel();
    _graceFor = want;
    if (want == null) return;
    _grace = Timer(investorGrace, () {
      _graceFor = null;
      _giveUp(want);
    });
  }

  void _giveUp(int id) {
    final atStandings = stage == IdejaStage.standings;
    game.setAway(id, true);
    if (!atStandings) return _standings(); // the round is skipped
    _watchInvestor();
    if (game.nextInvestor == null) _timer = Timer(standingsTime, _end);
    _tell();
    _callNextInvestor();
  }

  /// [kicked]: gone for good, so nothing waits for them.
  void setAway(int id, bool away, {bool kicked = false}) {
    if (!ids.contains(id) || _over) return;
    if (!away) {
      _gone.remove(id);
      game.setAway(id, false);
    } else {
      _gone.add(id);
      if (kicked) {
        _kicked.add(id);
        if (id == _awaited) {
          _grace?.cancel();
          _graceFor = null;
          return _giveUp(id);
        }
        game.setAway(id, true);
        if (stage == IdejaStage.pitch && game.endPitch(by: id)) return _pitchEnded();
      } else if (id != _awaited && stage != IdejaStage.standings) {
        game.setAway(id, true);
      }
    }
    _watchInvestor();
    _closeIfAllSent();
    _tell();
  }

  void rejoin(int id) {
    if (ids.contains(id) && !_over) _tellOne(id);
  }
}
