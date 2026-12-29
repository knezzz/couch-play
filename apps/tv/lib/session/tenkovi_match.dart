import 'dart:async';
import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import '../sound/sfx.dart';

enum TenkoviStageTv { move, aim, fly, end, over }

/// One match of Tenkovi on the TV: the rules live in core ([TenkoviRound]);
/// this runs the stages, talks to the phones and pays out the points.
///
/// A turn: 5 s of driving for everyone ([TenkoviStageTv.move]), then the
/// firing round with each tank's 3-weapon offer ([TenkoviStageTv.aim]), then
/// the volley ([TenkoviStageTv.fly]).
///
/// PRIVACY. An aim (angle, power, shell) goes from a phone to [onFire] and
/// stays inside [round] until the volley fires. Nothing is sent about it to
/// any phone (each phone only ever gets back its OWN aim and its OWN offer in
/// [TenkoviTurn]), and the TV reads only [ready] (a set of ids) before the volley.
class TenkoviTvMatch {
  TenkoviTvMatch({
    required this.ids,
    required this.settings,
    required this.send,
    required this.random,
    this.sfx = const SilentSfx(),
    this.notify,
    this.onOver,
    this.breakTime = const Duration(seconds: 6),
    Duration Function()? clock,
  }) : clock = clock ?? _wall;

  static final _stopwatch = Stopwatch()..start();
  static Duration _wall() => _stopwatch.elapsed;

  final List<int> ids;
  final GameSettings settings;
  final void Function(int id, Message m) send;
  final Random random;
  Sfx sfx;
  final void Function()? notify;
  final void Function(Map<int, int> scores)? onOver;
  final Duration breakTime;

  /// The match runs its own volley (see [_loop]): the TV view only draws.
  final Duration Function() clock;

  late TenkoviMatch match;
  TenkoviStageTv stage = TenkoviStageTv.move;

  /// Whole seconds of driving left, as last told to the phones.
  int _seconds = 0;
  final _away = <int>{};
  Timer? _timer;

  /// The last volley's aim of each tank (its own phone gets it back as "Prošli put").
  final _last = <int, List<int>>{};

  /// The aims of the volley in the air. Public from the moment it fires: the TV
  /// turns each barrel to its angle, as the board shows.
  final volleyAims = <int, TenkoviAim>{};

  /// Round points and winner of the round that just ended (stage end).
  Map<int, int> lastPoints = const {};
  int? lastWinner;

  /// Who was still alive when the round ended: one tank, or several when only
  /// absent players were left and the round was ended for them.
  List<int> lastSurvivors = const [];

  /// What happened in the ticks since the TV last looked (blasts to draw, sounds are
  /// played here). The TV drains it.
  final events = <TenkoviEvent>[];

  final _hits = <int, int>{}, _taken = <int, int>{};

  /// Counters for the awards: hits on other tanks, hits taken from them (own shots count for neither).
  AwardStats get awardStats => {'hits': Map.of(_hits), 'taken': Map.of(_taken)};

  @visibleForTesting
  void countHurts(Iterable<TenkoviEvent> ev) {
    for (final e in ev) {
      if (e is TkHurt && e.by != e.id) {
        _hits[e.by] = (_hits[e.by] ?? 0) + 1;
        _taken[e.id] = (_taken[e.id] ?? 0) + 1;
      }
    }
  }

  TenkoviRound get round => match.round!;
  int get roundNo => stage == TenkoviStageTv.end || stage == TenkoviStageTv.over
      ? match.played
      : match.played + 1;
  int get rounds => match.rounds;
  Map<int, int> get scores => Map.of(match.scores);
  Set<int> get connected => {for (final i in ids) if (!_away.contains(i)) i};

  /// Ticks for the TV (who pressed Pucaj), never what they set.
  Set<int> get ready => round.ready;

  void start() {
    final pick = settings.tenkoviMap;
    match = TenkoviMatch(
      ids,
      rounds: settings.tenkoviRounds,
      map: pick == TenkoviMapPick.random ? null : TenkoviMap.values.byName(pick.name),
      seed: random.nextInt(1 << 30),
    );
    _newRound();
  }

  void dispose() {
    _timer?.cancel();
    _stallTimer?.cancel();
    _loop?.cancel();
  }

  // --- the volley loop and the pause ---

  Timer? _loop;
  Duration _loopLast = Duration.zero;
  double _acc = 0;

  /// True while the session has the whole game frozen (nobody to play, or one
  /// player left): nothing advances and no Pucaj is taken.
  bool paused = false;

  bool get _running => stage == TenkoviStageTv.move || stage == TenkoviStageTv.fly;

  /// The move phase and the volley run here at 1/60 s steps from [clock],
  /// whether or not any screen is drawing; a frame that comes late catches up
  /// (at most 6 steps).
  void _startLoop() {
    _loop?.cancel();
    _loopLast = clock();
    _acc = 0;
    _loop = Timer.periodic(const Duration(milliseconds: 16), (_) => _pump());
  }

  void _pump() {
    if (paused || !_running) return;
    final now = clock();
    _acc += (now - _loopLast).inMicroseconds / 1e6;
    _loopLast = now;
    if (_acc > 0.1) _acc = 0.1;
    const step = 1 / Tenkovi.tickHz;
    var n = 0;
    while (_acc >= step && n < 6 && _running) {
      _acc -= step;
      n++;
      tick();
    }
    if (!_running) _loop?.cancel();
  }

  /// Freezes the match: a volley in the air stops where it is and goes on from
  /// there on [resume]; nothing fires twice and nothing is lost.
  void pause() {
    if (paused) return;
    paused = true;
    // A release sent while paused is dropped, so no held ▶ survives the pause.
    for (final t in round.tanks) {
      round.drive(t.id, 0);
    }
    _loop?.cancel();
    _timer?.cancel();
    _stallTimer?.cancel();
    _stallTimer = null;
    notify?.call();
  }

  /// Carries on: the volley flies again, a round break starts its card again,
  /// and everybody is told the turn once more.
  void resume() {
    if (!paused) return;
    paused = false;
    switch (stage) {
      case TenkoviStageTv.move || TenkoviStageTv.fly:
        _startLoop();
      case TenkoviStageTv.end:
        _startBreak();
      default:
    }
    _tellAll();
    _maybeFire();
    _checkStall();
    notify?.call();
  }

  void _newRound() {
    match.start();
    _startTurn();
  }

  /// Every turn starts with the move phase.
  void _startTurn() {
    stage = TenkoviStageTv.move;
    round.startMove();
    _seconds = _secondsLeft;
    _startLoop();
    _tellAll();
    // Once a turn: the drive, with the aim right after it.
    for (final t in round.living) {
      send(t.id, const YourMove());
    }
    notify?.call();
  }

  int get _secondsLeft => (round.moveLeft / Tenkovi.tickHz).ceil();

  /// ◀ / let go / ▶ from a phone, held until the next one (move phase only).
  void onDrive(int id, TenkoviDrive m) {
    if (paused || stage != TenkoviStageTv.move || !connected.contains(id)) return;
    round.drive(id, m.dir);
  }

  /// Jump from a phone (move phase only).
  void onJump(int id) {
    if (paused || stage != TenkoviStageTv.move || !connected.contains(id)) return;
    round.jump(id);
  }

  /// The move phase is over: the firing round starts, with the offers dealt.
  void _aim() {
    _loop?.cancel();
    stage = TenkoviStageTv.aim;
    _tellAll();
    _maybeFire(); // everyone left may be away
    _checkStall();
    notify?.call();
  }

  /// Pucaj from a phone.
  void onFire(int id, TenkoviFire m) {
    if (paused || stage != TenkoviStageTv.aim || !ids.contains(id)) return;
    if (!round.submit(id, TenkoviAim(m.angle, m.power, m.shell))) return;
    sfx.play(Sound.menuConfirm);
    _tellAll(); // the count; each phone's own aim only to itself
    _maybeFire();
    notify?.call();
  }

  void _maybeFire() {
    if (paused || stage != TenkoviStageTv.aim || !round.shouldFire(connected)) return;
    for (final e in round.aims.entries) {
      if (connected.contains(e.key)) {
        _last[e.key] = [e.value.angle, e.value.power];
      }
    }
    volleyAims
      ..clear()
      ..addAll({
        for (final e in round.aims.entries)
          if (connected.contains(e.key)) e.key: e.value,
      });
    events.addAll(round.fire(connected));
    stage = TenkoviStageTv.fly;
    _startLoop();
    sfx.play(Sound.cannon);
    _tellAll();
  }

  /// One 1/60 s step of the move phase or the volley (the loop calls it; tests
  /// may too).
  void tick() {
    if (paused || !_running) return;
    final ev = round.tick(connected);
    countHurts(ev);
    for (final e in ev) {
      switch (e) {
        case TkMoveDone(:final over):
          events.addAll(ev);
          return over ? _endRound() : _aim();
        case TkBlast(:final shell):
          sfx.play(shell == TenkoviShell.heavy ? Sound.bigBlast : Sound.blast);
        case TkKnockout():
          sfx.play(Sound.crash);
        case TkVolleyDone(:final over):
          events.addAll(ev);
          return over ? _endRound() : _nextTurn();
        default:
      }
    }
    events.addAll(ev);
    if (stage == TenkoviStageTv.move) {
      if (_secondsLeft != _seconds) {
        _seconds = _secondsLeft;
        _tellAll();
      }
      notify?.call(); // the tanks moved
    }
  }

  void _nextTurn() => _startTurn();

  void _endRound() {
    _loop?.cancel();
    _stallTimer?.cancel();
    _stallTimer = null;
    lastWinner = round.winner;
    lastSurvivors = [for (final t in round.living) t.id]..sort();
    lastPoints = match.finish();
    stage = TenkoviStageTv.end;
    sfx.play(Sound.roundWin);
    _tellAll();
    notify?.call();
    _startBreak();
  }

  void _startBreak() {
    _timer?.cancel();
    _timer = Timer(breakTime, () {
      if (match.over) {
        stage = TenkoviStageTv.over;
        sfx.play(Sound.fanfare);
        notify?.call();
        onOver?.call(match.scores);
      } else {
        _newRound();
      }
    });
  }

  void setAway(int id, bool away) {
    if (!ids.contains(id) || stage == TenkoviStageTv.over) return;
    away ? _away.add(id) : _away.remove(id);
    if (away && stage == TenkoviStageTv.move) round.drive(id, 0); // no held ▶ when it comes back
    _tellAll();
    _maybeFire();
    _checkStall();
    notify?.call();
  }

  /// How long absent players get to come back before their round is ended.
  static const stallGrace = Duration(seconds: 30);
  Timer? _stallTimer;

  /// Every connected tank is out and 2 or more absent ones are alive, while at
  /// least 2 phones are still connected (fewer is the session's 30 s pause): nobody
  /// can fire.
  bool get _stalled =>
      !paused &&
      stage == TenkoviStageTv.aim &&
      round.living.length >= 2 &&
      connected.length >= 2 &&
      !round.living.any((t) => connected.contains(t.id));

  /// Gives the absent players the same 30 s as a pause; a living tank that comes
  /// back, a pause, or the end of the turn cancels it. When it runs out the round
  /// ends: the absent tanks tie at the top, everyone else gets the players they
  /// outlived.
  void _checkStall() {
    if (!_stalled) {
      _stallTimer?.cancel();
      _stallTimer = null;
      return;
    }
    _stallTimer ??= Timer(stallGrace, () {
      _stallTimer = null;
      if (_stalled) _endRound();
    });
  }

  void rejoin(int id) {
    if (ids.contains(id) && stage != TenkoviStageTv.over) send(id, _turnFor(id));
  }

  void _tellAll() {
    for (final id in ids) {
      send(id, _turnFor(id));
    }
  }

  TenkoviTurn _turnFor(int id) {
    final t = round.tank(id);
    final a = round.aims[id];
    final waiting = round.living.where((x) => connected.contains(x.id)).length;
    return TenkoviTurn(
      stage: switch (stage) {
        TenkoviStageTv.move => 'move',
        TenkoviStageTv.aim => 'aim',
        TenkoviStageTv.fly => 'fly',
        _ => 'end',
      },
      round: roundNo.clamp(1, rounds),
      turn: round.volleys + (stage == TenkoviStageTv.aim || stage == TenkoviStageTv.move ? 1 : 0),
      rounds: rounds,
      map: round.map,
      wind: round.wind,
      alive: t.alive,
      hp: t.hp,
      seconds: stage == TenkoviStageTv.move ? _seconds : 0,
      offer: stage == TenkoviStageTv.aim ? [for (final s in t.offer) (s, Tenkovi.rarity(s))] : const [],
      ready: round.aims.keys.where(connected.contains).length,
      total: waiting,
      sent: a == null ? null : [a.angle, a.power, a.shell.index],
      last: _last[id],
      points: stage == TenkoviStageTv.end || stage == TenkoviStageTv.over ? (lastPoints[id] ?? 0) : 0,
      score: match.scores[id] ?? 0,
      winner: stage == TenkoviStageTv.end || stage == TenkoviStageTv.over ? lastWinner : null,
      waiting: stage == TenkoviStageTv.aim
          ? [for (final t in round.living) if (connected.contains(t.id) && !round.aims.containsKey(t.id)) t.id]
          : const [],
      ground: stage == TenkoviStageTv.aim
          ? [
              for (var i = 0; i < TenkoviTurn.groundLength; i++)
                round.ground[i * TenkoviTurn.groundStep].round().clamp(0, Tenkovi.h),
            ]
          : const [],
      x: stage == TenkoviStageTv.aim && t.alive ? t.x : null,
    );
  }
}
