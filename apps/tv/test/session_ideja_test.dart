import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/packs/party_packs.dart';
import 'package:tv/session/ideja_match.dart';
import 'package:tv/strings.dart';
import 'package:tv/session/session.dart';

import 'session_test.dart' show FakePeer, join;

IdejaProblemPack problems(String id) => IdejaProblemPack(id, 'P $id', [for (var i = 0; i < 60; i++) '$id problem $i.']);
IdejaWordPack words(String id) => IdejaWordPack(id, 'W $id', [for (var i = 0; i < 150; i++) '${id}rijec$i;']);

/// Task 62: Ideja za milijun inside the Session.
void main() {
  late Session s;
  late List<FakePeer> ps;
  var at = Duration.zero;

  void room(int n, {int bots = 0}) {
    at = Duration.zero;
    s = Session(random: Random(1), clock: () => at)
      ..idejaProblemPacks = [problems('pro')]
      ..idejaWordPacks = [words('rje')];
    ps = [for (var i = 0; i < n; i++) join(s, 'P$i', token: 't$i')];
    if (bots > 0) s.setBotCount(bots);
  }

  int idOf(FakePeer p) => p.sent.whereType<Welcome>().first.playerId;
  FakePeer peer(int id) => ps.firstWhere((p) => idOf(p) == id);
  IdejaState state(int id) => peer(id).last<IdejaState>()!;
  IdejaMatch match() => s.ideja!;
  List<int> pitchers() => [for (final p in ps) if (idOf(p) != match().investor) idOf(p)];

  Future<void> wait(WidgetTester t, Duration d) async {
    for (var left = d; left > Duration.zero; left -= const Duration(seconds: 1)) {
      at += const Duration(seconds: 1);
      await t.pump(const Duration(seconds: 1));
    }
  }

  Future<void> begin(WidgetTester t, int n) async {
    room(n);
    ps[0].say(const StartGame(GameKind.ideja, null));
    await wait(t, IdejaMatch.orderTime);
    expect(match().stage, IdejaStage.think);
  }

  Future<void> everyoneSends(WidgetTester t) async {
    for (final id in pitchers()) {
      peer(id).say(IdejaName('ime od $id'));
    }
    await t.pump();
  }

  /// Gotovo for every pitch, until the investor's turn.
  Future<void> allPitch(WidgetTester t) async {
    for (var guard = 0; match().stage != IdejaStage.invest; guard++) {
      expect(guard, lessThan(20), reason: 'stuck in ${match().stage}');
      if (match().stage == IdejaStage.pitch) {
        peer(match().pitcher!).say(const IdejaDone());
        await t.pump();
      } else {
        await wait(t, IdejaMatch.nextTime);
      }
    }
  }

  void invest() {
    final investor = peer(match().investor);
    final ideas = state(match().investor).ideas;
    final cheques = state(match().investor).cheques;
    for (var i = 0; i < cheques.length; i++) {
      investor.say(IdejaPlace(cheques[i], ideas[i].id));
    }
    investor.say(const IdejaConfirm());
  }

  Future<void> toStandings(WidgetTester t) async {
    await everyoneSends(t);
    await allPitch(t);
    invest();
    await wait(t, IdejaMatch.stepTime * state(match().investor).cheques.length);
    expect(match().stage, IdejaStage.standings);
  }

  testWidgets('the bundled packs load: both kinds from one folder', (t) async {
    expect(await loadIdejaProblemPacks(rootBundle), hasLength(2));
    expect(await loadIdejaWordPacks(rootBundle), hasLength(2));
  });

  test('the home card says 3 to 8', () {
    expect(Strings.homeMeta(GameKind.ideja, const GameSettings(), null), startsWith('3–8 igrača · '));
  });

  test('eight players at most, and a dropped ninth does not count', () async {
    room(9);
    ps[0].say(const StartGame(GameKind.ideja, null));
    expect(ps[0].last<ErrorMsg>()!.message, gameFit(GameKind.ideja, s.playerInfos)!.line);
    expect(s.phase, Phase.lobby);
    await ps[8].drop();
    ps[0].say(const StartGame(GameKind.ideja, null));
    expect(s.phase, isNot(Phase.lobby));
    s.dispose();
  });

  test('three players at least, no bots, a pack of each kind', () {
    room(2);
    ps[0].say(const StartGame(GameKind.ideja, null));
    expect(ps[0].last<ErrorMsg>()!.message, gameFit(GameKind.ideja, s.playerInfos)!.line);
    s.dispose();
    room(3, bots: 1);
    ps[0].say(const StartGame(GameKind.ideja, null));
    expect(ps[0].last<ErrorMsg>()!.message, gameFit(GameKind.ideja, s.playerInfos)!.line);
    s.dispose();
    room(3);
    s.idejaWordPacks = [];
    ps[0].say(const StartGame(GameKind.ideja, null));
    expect(s.phase, Phase.lobby);
    s.dispose();
  });

  test('a problem pack and a word pack stay ticked', () {
    room(3);
    s.idejaProblemPacks = [problems('pro'), problems('pro2')];
    ps[0].say(const SetSettings(GameSettings(idejaOffPacks: {'pro'})));
    ps[0].say(const SetSettings(GameSettings(idejaOffPacks: {'pro', 'pro2'})));
    expect(s.settings.idejaOffPacks, {'pro'}, reason: 'the last problem pack stays');
    ps[0].say(const SetSettings(GameSettings(idejaOffPacks: {'pro2', 'rje'})));
    expect(s.settings.idejaOffPacks, {'pro2'}, reason: 'the only word pack stays');
    s.dispose();
  });

  testWidgets('words and names reach nobody but their owner before that pitch', (t) async {
    await begin(t, 4);
    final investor = match().investor;
    final hands = {for (final id in pitchers()) id: state(id).words};
    expect(hands.values.expand((w) => w).toSet(), hasLength(6), reason: 'two each, all different');
    for (final id in pitchers()) {
      peer(id).say(IdejaName('tajna$id!'));
    }
    await t.pump();

    final heard = <int>{};
    void check() {
      for (final p in ps) {
        final wire = p.sent.map((m) => m.encode()).join();
        for (final MapEntry(key: owner, value: hand) in hands.entries) {
          if (owner == idOf(p) || heard.contains(owner)) continue;
          expect(wire, isNot(contains('tajna$owner!')), reason: '${idOf(p)} heard the name of $owner');
          for (final w in hand) {
            expect(wire, isNot(contains(w)), reason: '${idOf(p)} heard a word of $owner');
          }
        }
      }
      expect({for (final i in match().ideas) i.id}, heard..addAll([?match().pitcher]), reason: 'the TV too');
    }

    for (var guard = 0; match().stage != IdejaStage.invest; guard++) {
      expect(guard, lessThan(20), reason: 'stuck in ${match().stage}');
      if (match().stage == IdejaStage.pitch) {
        heard.add(match().pitcher!);
        check();
        peer(match().pitcher!).say(const IdejaDone());
        await t.pump();
      } else {
        check();
        await wait(t, IdejaMatch.nextTime);
      }
    }
    expect(state(investor).ideas, hasLength(3));
    for (final id in hands.keys) {
      expect(state(id).ideas, isEmpty);
      expect(state(id).placed, isEmpty);
    }
    s.dispose();
  });

  testWidgets('one swap, and time running out: no name sent is "(bez imena)", pitches end by themselves', (t) async {
    await begin(t, 3);
    final first = pitchers().first;
    final before = state(first).words;
    expect(state(first).canSwap, isTrue);
    peer(first).say(const IdejaSwap(0));
    await t.pump();
    expect(state(first).words.first, isNot(before.first));
    expect(state(first).words.last, before.last);
    expect(state(first).canSwap, isFalse);
    await wait(t, const Duration(seconds: 90));
    expect(match().stage, IdejaStage.pitch);
    expect(match().ideas.single.name, IdejaGame.noName);
    await wait(t, const Duration(seconds: 45));
    expect(match().stage, IdejaStage.next);
    await wait(t, IdejaMatch.nextTime + const Duration(seconds: 45));
    expect(match().stage, IdejaStage.invest);
    expect(state(match().investor).cheques, [3, 1]);
    s.dispose();
  });

  testWidgets('cheques are revealed smallest first, money follows, only the next investor starts the round', (t) async {
    await begin(t, 4);
    await everyoneSends(t);
    await allPitch(t);
    final investor = match().investor;
    invest();
    await t.pump();
    expect(match().revealed.map((c) => c.$1), [1]);
    final winner = match().totals.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    expect([state(winner).got, state(winner).money], [null, 0], reason: 'the 3 M€ is not out yet');
    await wait(t, IdejaMatch.stepTime * 2);
    expect(match().revealed.map((c) => c.$1), [1, 2, 3]);
    expect([state(winner).got, state(winner).money], [3, 3]);
    await wait(t, IdejaMatch.stepTime);
    expect(match().stage, IdejaStage.standings);

    final next = match().nextInvestor!;
    peer(investor).say(const IdejaGo());
    expect(match().stage, IdejaStage.standings);
    peer(next).say(const IdejaGo());
    await t.pump();
    expect([match().stage, match().investor, match().number], [IdejaStage.think, next, 2]);
    s.dispose();
  });

  testWidgets('everyone invests once, then the end screen and the session points', (t) async {
    await begin(t, 3);
    for (var round = 0; round < 3; round++) {
      await toStandings(t);
      if (match().nextInvestor != null) {
        peer(match().nextInvestor!).say(const IdejaGo());
        await t.pump();
      }
    }
    await wait(t, IdejaMatch.standingsTime);
    expect(match().stage, IdejaStage.end);
    expect(match().totals.values.reduce((a, b) => a + b), 3 * 4); // 3 M€ + 1 M€ a round
    await wait(t, IdejaMatch.endTime);
    expect(s.phase, Phase.results);
    s.dispose();
  });

  testWidgets('a locked investor phone comes back with its cheques; after 60 s the round is skipped', (t) async {
    await begin(t, 4);
    await everyoneSends(t);
    await allPitch(t);
    final investor = match().investor;
    final i = ps.indexWhere((p) => idOf(p) == investor);
    final idea = state(investor).ideas.first.id;
    peer(investor).say(IdejaPlace(3, idea));
    peer(investor).close();
    await t.pump();
    await wait(t, const Duration(seconds: 30));
    expect([match().stage, match().waiting], [IdejaStage.invest, true]);
    ps[i] = join(s, 'P$i', token: 't$i');
    await t.pump();
    expect(match().waiting, isFalse);
    expect(state(investor).placed, {3: idea});

    peer(investor).close();
    await t.pump();
    await wait(t, IdejaMatch.investorGrace);
    expect([match().stage, match().skipped], [IdejaStage.standings, true]);
    expect(match().totals.values.every((v) => v == 0), isTrue);
    s.dispose();
  });

  testWidgets('an investor phone locked while thinking and back during the pitches skips nothing', (t) async {
    await begin(t, 4);
    final investor = match().investor;
    final i = ps.indexWhere((p) => idOf(p) == investor);
    peer(investor).close();
    await t.pump();
    await wait(t, IdejaMatch.investorGrace + const Duration(seconds: 5));
    expect([match().stage, match().waiting, match().number], [IdejaStage.think, false, 1]);
    await everyoneSends(t);
    expect([match().stage, match().waiting], [IdejaStage.pitch, false]);
    ps[i] = join(s, 'P$i', token: 't$i');
    await t.pump();
    await allPitch(t);
    expect([match().skipped, match().waiting], [false, false]);
    expect(state(investor).cheques, [3, 2, 1]);
    s.dispose();
  });

  testWidgets('an investor still gone gets the 60 s from the start of investing', (t) async {
    await begin(t, 4);
    final investor = match().investor;
    peer(investor).close();
    await t.pump();
    await wait(t, const Duration(seconds: 40));
    for (final id in pitchers().where((id) => id != investor)) {
      peer(id).say(IdejaName('ime $id'));
    }
    await t.pump();
    for (var guard = 0; match().stage != IdejaStage.invest; guard++) {
      expect(guard, lessThan(20), reason: 'stuck in ${match().stage}');
      if (match().stage == IdejaStage.pitch) {
        peer(match().pitcher!).say(const IdejaDone());
        await t.pump();
      } else {
        await wait(t, IdejaMatch.nextTime);
      }
    }
    expect(match().waiting, isTrue); // "Čekamo investitora"
    await wait(t, IdejaMatch.investorGrace - const Duration(seconds: 1));
    expect(match().stage, IdejaStage.invest);
    await wait(t, const Duration(seconds: 1));
    expect([match().stage, match().skipped], [IdejaStage.standings, true]);
    s.dispose();
  });

  testWidgets('the Kreni wait: a next investor gone since thinking gets 60 s, then it passes on', (t) async {
    await begin(t, 4);
    // The one who invests next, taken from the order screen.
    final next = match().investorOrder[1];
    peer(next).close();
    await t.pump();
    for (final id in pitchers().where((id) => id != next)) {
      peer(id).say(IdejaName('ime $id'));
    }
    await t.pump();
    await allPitch(t);
    invest();
    await wait(t, IdejaMatch.stepTime * 4);
    expect([match().stage, match().nextInvestor, match().waiting], [IdejaStage.standings, next, true]);
    await wait(t, IdejaMatch.investorGrace);
    expect([match().nextInvestor, match().waiting], [match().investorOrder[2], false]);
    s.dispose();
  });

  testWidgets('a kicked investor skips the round at once', (t) async {
    await begin(t, 4);
    final investor = match().investor;
    expect(s.kickFromTv(investor), isTrue);
    await t.pump();
    expect([match().stage, match().skipped], [IdejaStage.standings, true]);
    s.dispose();
  });
}
