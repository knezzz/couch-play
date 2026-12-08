import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/session/ideja_match.dart';
import 'package:tv/session/session.dart';
import 'package:tv/session/tenkovi_match.dart';
import 'package:tv/session/wolf_match.dart';

import 'session_test.dart' show FakePeer, join;
import 'wolf_match_test.dart' show Rig;

/// Task 65: "your move" goes to just the phones that must act.
void main() {
  late Session s;
  late List<FakePeer> ps;
  late List<int> ids;
  var at = Duration.zero;

  void room(int n) {
    at = Duration.zero;
    s = Session(random: Random(1), clock: () => at)
      ..kolikoPacks = [KolikoPack('k', 'K', [for (var i = 0; i < 40; i++) KolikoQuestion('q$i', i + 1.0, '', null, 's')])]
      ..tkobiPacks = [TkobiPack('t', 'T', [for (var i = 0; i < 40; i++) 'p$i'])]
      ..blefPacks = [BlefPack('b', 'B', [for (var i = 0; i < 20; i++) BlefQuestion('q$i', 'a$i', 's')])]
      ..objasniPacks = [ObjasniPack('o', 'O', [for (var i = 0; i < 200; i++) 'r$i'])]
      ..uljezPacks = [UljezPack('u', 'U', [for (var i = 0; i < 8; i++) WordPair('a$i', 'b$i')])]
      ..idejaProblemPacks = [IdejaProblemPack('p', 'P', [for (var i = 0; i < 60; i++) 'problem $i'])]
      ..idejaWordPacks = [IdejaWordPack('w', 'W', [for (var i = 0; i < 150; i++) 'rijec$i'])];
    ps = [for (var i = 0; i < n; i++) join(s, 'P$i', token: 't$i')];
    ids = [for (final p in ps) p.sent.whereType<Welcome>().first.playerId];
  }

  FakePeer peer(int id) => ps[ids.indexOf(id)];
  void start(GameKind game) => ps[0].say(StartGame(game, null));

  /// Who has been buzzed since the last call: id -> the "you're next" flags.
  Map<int, List<bool>> buzzed() {
    final out = <int, List<bool>>{};
    for (var i = 0; i < ps.length; i++) {
      final mine = ps[i].sent.whereType<YourMove>().map((m) => m.next).toList();
      if (mine.isNotEmpty) out[ids[i]] = mine;
      ps[i].sent.removeWhere((m) => m is YourMove);
    }
    return out;
  }

  Map<int, List<bool>> now(Iterable<int> who) => {for (final id in who) id: [false]};
  Map<int, List<bool>> next(int who) => {who: [true]};

  Future<void> wait(WidgetTester t, Duration d) async {
    const step = Duration(milliseconds: 500);
    for (var left = d; left > Duration.zero; left -= step) {
      at += step;
      await t.pump(step);
    }
  }

  testWidgets('Kviz: each new question, not the answers or the reveal', (t) async {
    room(3);
    start(GameKind.quiz);
    expect(buzzed(), now(ids.skip(1)), reason: 'the host just pressed Igraj');
    ps[1].say(const Answer(0));
    expect(buzzed(), isEmpty);
    while (s.quiz!.step == QuizStep.asking) {
      await wait(t, const Duration(seconds: 1));
    }
    expect(buzzed(), isEmpty);
    while (s.quiz!.step != QuizStep.asking) {
      await wait(t, const Duration(seconds: 1));
    }
    expect(buzzed(), now(ids));
    s.dispose();
  });

  testWidgets('a dropped phone gets none', (t) async {
    room(3);
    start(GameKind.koliko);
    expect(buzzed(), now(ids.skip(1)));
    ps[2].close(); // drop() would hang under the fake clock
    await t.pump();
    ps[0].say(const NumberAnswer(1));
    ps[1].say(const NumberAnswer(2)); // everyone left has answered: reveal
    expect(buzzed(), isEmpty);
    await wait(t, const Duration(seconds: 12));
    expect(buzzed(), now(ids.take(2)));
    s.dispose();
  });

  test('Tko bi?: voting starts', () {
    room(3);
    start(GameKind.tkobi);
    expect(buzzed(), now(ids.skip(1)));
    ps[1].say(Vote(ids[0]));
    expect(buzzed(), isEmpty);
    s.dispose();
  });

  test('Blef: writing and picking; not the phone whose text opened the list', () {
    room(3);
    start(GameKind.blef);
    expect(buzzed(), now(ids.skip(1)));
    ps[0].say(const BlefFake('jedan'));
    ps[1].say(const BlefFake('dva'));
    expect(buzzed(), isEmpty);
    at += const Duration(seconds: 1);
    ps[2].say(const BlefFake('tri'));
    expect(buzzed(), now(ids.take(2)));
    s.dispose();
  });

  testWidgets('Objasni: next explainer, then the other team when the turn starts', (t) async {
    room(4);
    start(GameKind.objasni);
    expect(buzzed(), isEmpty, reason: 'the teams are the host\'s to confirm, and they just acted');
    ps[0].say(const Go());
    final o = s.objasni!;
    expect(buzzed(), o.explainer == ids[0] ? isEmpty : next(o.explainer!));
    final explainer = o.explainer!;
    final other = o.teamMembers(1 - o.turnTeam);
    at += const Duration(seconds: 2);
    peer(explainer).say(const Go());
    expect(buzzed(), now(other.where((id) => id != explainer)));
    await wait(t, Duration(seconds: o.turnSeconds));
    expect(buzzed(), isEmpty, reason: 'the summary');
    await wait(t, const Duration(seconds: 6));
    expect(buzzed(), next(o.explainer!));
    s.dispose();
  });

  test('Uljez: your clue turn and the vote; at most one a second', () {
    room(3);
    start(GameKind.uljez);
    final u = s.uljez!;
    final first = u.speaker!;
    expect(buzzed(), first == ids[0] ? isEmpty : now([first]));
    // Round the circle twice without the clock moving: nobody twice in a second.
    final got = <int, int>{};
    for (var i = 0; i < 6; i++) {
      peer(u.speaker!).say(const UljezDone());
      buzzed().forEach((id, m) => got[id] = (got[id] ?? 0) + m.length);
    }
    expect(got.values, everyElement(1));
    at += const Duration(seconds: 1);
    peer(u.speaker!).say(const UljezDone());
    expect(buzzed(), now([u.speaker!]));
    at += const Duration(seconds: 1);
    ps[0].say(const ReadyToVote(true));
    expect(buzzed(), isEmpty);
    ps[1].say(const ReadyToVote(true));
    expect(buzzed(), now([ids[0], ids[2]]));
    s.dispose();
  });

  testWidgets('Vukodlak: every night task and the day vote', (t) async {
    room(5);
    start(GameKind.vukodlak);
    expect(buzzed(), now(ids.skip(1)), reason: 'Spreman is waited for');
    at += const Duration(seconds: 1);
    for (final p in ps) {
      p.say(const ReadyToPlay());
    }
    // All of them, whatever the role: a buzz on some phones only would give roles away.
    expect(buzzed(), now(ids.take(4)));
    for (final p in ps) {
      p.say(const NightPick(null, special: false));
    }
    expect(buzzed(), isEmpty);
    await wait(t, const Duration(seconds: 40));
    final w = s.wolf!;
    expect(w.stage, WolfStage.day);
    buzzed();
    ps[0].say(const ReadyToVote(true));
    ps[1].say(const ReadyToVote(true));
    ps[2].say(const ReadyToVote(true));
    expect(w.stage, WolfStage.vote);
    expect(buzzed(), now(w.alive.where((id) => id != ids[2])));
    s.dispose();
  });

  testWidgets('Ideja: thinking, the pitchers in turn, the investor, the next Kreni', (t) async {
    room(3);
    start(GameKind.ideja);
    expect(buzzed(), isEmpty);
    await wait(t, IdejaMatch.orderTime);
    final m = s.ideja!;
    final investor = m.investor;
    expect(buzzed(), now(ids.where((id) => id != investor)));
    await wait(t, Duration(seconds: s.settings.idejaThink));
    final first = m.pitcher!;
    expect(buzzed(), now([first]));
    peer(first).say(const IdejaDone());
    final second = m.upNext!;
    expect(buzzed(), next(second));
    await wait(t, IdejaMatch.nextTime);
    expect(buzzed(), isEmpty, reason: 'told when they were next');
    peer(second).say(const IdejaDone());
    expect(buzzed(), now([investor]));
    final cheques = m.game.cheques;
    peer(investor).say(IdejaPlace(cheques[0], first));
    peer(investor).say(IdejaPlace(cheques[1], second));
    peer(investor).say(const IdejaConfirm());
    expect(buzzed(), isEmpty);
    await wait(t, IdejaMatch.stepTime * 3);
    expect(m.stage, IdejaStage.standings);
    expect(buzzed(), now([m.nextInvestor!]));
    s.dispose();
  });

  testWidgets('Tenkovi: once a turn, as the drive phase starts', (t) async {
    room(3);
    start(GameKind.tenkovi);
    final m = s.tenkovi!;
    expect(buzzed(), now(ids.skip(1)));
    at += const Duration(seconds: 5);
    while (m.stage == TenkoviStageTv.move) {
      m.tick();
    }
    expect(buzzed(), isEmpty, reason: 'the aim turn');
    for (final p in ps) {
      p.say(TenkoviFire(90, 100, p.last<TenkoviTurn>()!.offer.first.$1));
    }
    while (m.stage == TenkoviStageTv.fly) {
      m.tick();
    }
    expect(m.stage, TenkoviStageTv.move);
    expect(buzzed(), now([for (final tank in m.round.living) tank.id]));
    s.dispose();
  });

  for (final game in [GameKind.curve, GameKind.sumo]) {
    testWidgets('${game.name}: the countdown of every round', (t) async {
      room(2);
      start(game);
      expect(buzzed(), now([ids[1]]));
      at += const Duration(seconds: 5);
      final sim = s.roundSim!;
      while (sim.countingDown) {
        sim.tick();
      }
      sim.kill(s.playerInfos.last.colorIndex);
      s.curveEvents(sim.tick());
      expect(sim.roundOver, isTrue);
      expect(buzzed(), isEmpty);
      await wait(t, const Duration(seconds: 6));
      expect(buzzed(), now(ids));
      s.dispose();
    });
  }

  test('Objasni: the explainer too, when someone else presses Kreni', () {
    room(4);
    start(GameKind.objasni);
    ps[0].say(const Go());
    final o = s.objasni!;
    expect(o.explainer, isNot(ids[0]), reason: 'the case needs a guest explainer');
    buzzed();
    at += const Duration(seconds: 2);
    ps[0].say(const Go()); // the host, for an explainer who wandered off
    expect(buzzed(), now({o.explainer!, ...o.teamMembers(1 - o.turnTeam)}.where((id) => id != ids[0])));
    s.dispose();
  });

  test('Uljez: the caught impostor, to guess', () {
    room(4);
    start(GameKind.uljez);
    final u = s.uljez!;
    final impostor = ids.firstWhere(u.game.isImpostor);
    for (var i = 0; i < ids.length; i++) {
      peer(u.speaker!).say(const UljezDone());
    }
    for (final p in ps) {
      p.say(const ReadyToVote(true));
    }
    expect(u.phase, UljezPhase.vote);
    buzzed();
    at += const Duration(seconds: 2);
    peer(impostor).say(const Vote(null));
    for (final id in ids.where((id) => id != impostor)) {
      peer(id).say(Vote(impostor));
    }
    expect(u.phase, UljezPhase.guess);
    expect(buzzed(), now([impostor]));
    s.dispose();
  });

  testWidgets('Vukodlak: the hunter\'s shot only when the TV already shows the hunter', (t) async {
    for (final hide in [true, false]) {
      final r = Rig(hide: hide); // 5 is the hunter
      r.pickAll({1: const NightPick(5), 2: const NightPick(5)});
      final before = r.to(5).whereType<YourMove>().length;
      await r.wait(t, 4);
      expect(r.match.stage, WolfStage.farewell);
      expect(r.to(5).whereType<YourMove>().length - before, hide ? 0 : 1, reason: 'hide: $hide');
      r.match.dispose();
    }
  });

  testWidgets('the host, when a finished game is back in the lobby', (t) async {
    room(2);
    start(GameKind.tkobi);
    buzzed();
    s.endGame(); // Back on the remote: abandoned, nobody is called
    expect(buzzed(), isEmpty);
    start(GameKind.curve);
    buzzed();
    at += const Duration(seconds: 5);
    s.finishGame({ids[0]: 1, ids[1]: 0});
    expect(buzzed(), isEmpty);
    s.returnToLobby();
    expect(buzzed(), now([ids[0]]));
    s.dispose();
  });
}
