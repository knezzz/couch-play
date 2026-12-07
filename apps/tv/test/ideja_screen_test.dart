import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/main.dart';
import 'package:tv/session/ideja_match.dart';
import 'package:tv/session/session.dart';
import 'package:tv/strings.dart';

import 'session_test.dart' show FakePeer, join;

const _long = 'Samohodni usisavač za mrvice ispod kauča'; // 40 characters

/// The TV's Ideja screens inside the real app, with a full room and the longest texts.
void main() {
  testWidgets('every stage fits and says what the board says', (t) async {
    t.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    var at = Duration.zero;
    final s = Session(random: Random(1), clock: () => at)
      ..idejaProblemPacks = [
        IdejaProblemPack('p', 'P', [for (var i = 0; i < 60; i++) 'Susjedi svaku nedjelju kose travu točno u vrijeme popodnevnog odmora $i.'])
      ]
      ..idejaWordPacks = [IdejaWordPack('w', 'W', [for (var i = 0; i < 150; i++) 'električna četkica$i'])];
    await t.pumpWidget(TvApp(session: s, serve: false));
    final ps = [for (var i = 0; i < 8; i++) join(s, 'Maksimilijan$i', token: 't$i')];
    FakePeer peer(int id) => ps.firstWhere((p) => p.sent.whereType<Welcome>().first.playerId == id);

    Future<void> wait(Duration d) async {
      for (var left = d; left > Duration.zero; left -= const Duration(seconds: 1)) {
        at += const Duration(seconds: 1);
        await t.pump(const Duration(seconds: 1));
      }
    }

    ps[0].say(const StartGame(GameKind.ideja, null));
    await t.pump();
    final m = s.ideja!;
    expect(find.text(Strings.idejaOrderTitle), findsOneWidget);

    await wait(IdejaMatch.orderTime);
    expect(find.text(Strings.idejaProblem), findsOneWidget);
    expect(find.textContaining('električna'), findsNothing, reason: 'no words while thinking');
    for (final id in m.pitchers) {
      peer(id).say(const IdejaName(_long));
      await t.pump();
      if (m.stage == IdejaStage.think) {
        expect(find.textContaining(_long), findsNothing);
        expect(find.byIcon(Icons.check), findsNWidgets(m.sent.length));
      }
    }

    expect(m.stage, IdejaStage.pitch);
    expect(find.text('„$_long“'), findsOneWidget);
    expect(find.textContaining('ELEKTRIČNA'), findsNWidgets(2));
    expect(find.textContaining('Pitch 1 / 7'), findsOneWidget);
    peer(m.pitcher!).say(const IdejaDone());
    await t.pump();
    expect(find.textContaining('Sljedeći:'), findsOneWidget);
    expect(find.textContaining('✓'), findsNothing);
    for (var guard = 0; m.stage != IdejaStage.invest; guard++) {
      expect(guard, lessThan(20), reason: 'stuck in ${m.stage}');
      if (m.stage == IdejaStage.pitch) {
        peer(m.pitcher!).say(const IdejaDone());
        await t.pump();
      } else {
        await wait(IdejaMatch.nextTime);
      }
    }
    expect(find.textContaining('ulaže…'), findsOneWidget);
    expect(find.text(_long), findsNWidgets(7));
    expect(find.textContaining('M€'), findsNothing, reason: 'no money before the reveal');

    final ideas = m.ideas;
    for (final (i, cheque) in const [3, 2, 1].indexed) {
      peer(m.investor).say(IdejaPlace(cheque, ideas[i].id));
    }
    await t.pump();
    expect(find.textContaining('M€'), findsNothing);
    peer(m.investor).say(const IdejaConfirm());
    await t.pump();
    expect(find.text('1 M€'), findsOneWidget);
    await wait(IdejaMatch.stepTime * 2);
    expect(find.text('3 M€'), findsOneWidget);
    await wait(IdejaMatch.stepTime);
    expect(find.text(Strings.idejaStandings), findsOneWidget);
    expect(find.textContaining('Sljedeći investitor:'), findsOneWidget);

    peer(m.nextInvestor!).close();
    await t.pump();
    await t.pump();
    expect(find.text(Strings.idejaWaiting), findsOneWidget);

    // Back asks first, as in every game.
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text(Strings.endGameTitle), findsOneWidget);
    s.dispose();
  });

  testWidgets('the pack screen does not call problems and words questions', (t) async {
    t.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = Session(random: Random(1))
      ..idejaProblemPacks = [IdejaProblemPack('p', 'P', [for (var i = 0; i < 60; i++) 'Problem $i.'])]
      ..idejaWordPacks = [IdejaWordPack('w', 'W', [for (var i = 0; i < 150; i++) 'riječ$i'])];
    await t.pumpWidget(TvApp(session: s, serve: false));
    final host = join(s, 'Ana', token: 'ta');
    host.say(const SelectGame(GameKind.ideja));
    host.say(const PackScreen(true));
    await t.pump();
    expect(find.text('2 od 2 uključeno'), findsOneWidget);
    expect([for (final p in host.last<LobbyState>()!.idejaPacks) p.group], ['problems', 'words']);
    s.dispose();
  });
}
