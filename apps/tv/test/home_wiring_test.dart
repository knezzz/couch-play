import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/main.dart';
import 'package:tv/packs/party_packs.dart';
import 'package:tv/session/session.dart';
import 'package:tv/ui/home_screen.dart';

import 'corner_room.dart';
import 'session_test.dart' show FakePeer, join;

/// The home inside the real app: what the host's phone and the remote do to it.
final _games = GameKind.values.toList();

void main() {
  late Session s;
  late FakePeer a;

  Future<void> start(WidgetTester t) async {
    t.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    s = Session(random: Random(1));
    await t.pumpWidget(TvApp(session: s, serve: false));
    a = join(s, 'Ana', token: 'ta');
    join(s, 'Ben', token: 'tb');
    await t.pump();
  }

  Finder title(String name) => find.byKey(ValueKey('title-$name'));

  testWidgets('the crown is on the session\'s host', (t) async {
    await start(t);
    final ana = find.byKey(ValueKey('player-${s.hostId}'));
    expect(find.descendant(of: ana, matching: find.text('Ana')), findsOneWidget);
    expect(find.descendant(of: ana, matching: find.byKey(const ValueKey('crown'))), findsOneWidget);
    await t.pump(const Duration(seconds: 3)); // the join glow ends
  });

  testWidgets('every game is on the home', (t) async {
    await start(t);
    expect(homeGames.toSet(), _games.toSet());
    for (final g in _games) {
      a.say(SelectGame(g));
      await t.pump();
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(s.selectedGame, g);
    }
  });

  for (final (kind, name) in [(GameKind.vukodlak, 'Vukodlak'), (GameKind.uljez, 'Uljez')]) {
    testWidgets('the host\'s phone selecting $name moves the TV there, and OK does not start Curve or Kviz', (t) async {
      await start(t);
      a.say(SelectGame(kind));
      await t.pump();
      expect(title(name), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.select);
      await t.pump();
      expect(s.phase, isNot(Phase.curve));
      expect(s.phase, isNot(Phase.quiz));
      await t.pump(const Duration(seconds: 5)); // the notice goes away
    });
  }

  for (final (kind, phase) in [(GameKind.fora, Phase.fora), (GameKind.jeka, Phase.jeka)]) {
    testWidgets('${kind.name} is on the home after Skala, and the host\'s Igraj starts it', (t) async {
      expect(homeGames.indexOf(kind), greaterThan(homeGames.indexOf(GameKind.skala)));
      await t.runAsync(loadFonts); // the game's own screen draws 40 px lines: real widths
      await start(t);
      s.foraPacks = [ForaPack('p', 'P', [for (var i = 0; i < 24; i++) 'Prompt $i'])];
      s.jekaPacks = [JekaPack('p', 'P', [for (var i = 0; i < 12; i++) 'Zvjezdarnica$i'])];
      join(s, 'Cvita', token: 'tc');
      join(s, 'Dino', token: 'td');
      await t.pump();
      a.say(SelectGame(kind));
      await t.pump();
      expect(s.selectedGame, kind);
      a.say(StartGame(kind, null)); // the host's Igraj on the phone
      await t.pump();
      expect(s.phase, phase);
      await t.pumpWidget(const SizedBox());
      s.dispose();
      await t.pump(const Duration(seconds: 5));
    });
  }

  // The remote: walk right to the card, OK. Real packs, a connected host, nothing open over the home.
  for (final (kind, phase) in [(GameKind.fora, Phase.fora), (GameKind.jeka, Phase.jeka)]) {
    for (final n in [4, 3]) {
      testWidgets('remote: walk to ${kind.name} and OK with $n players ${n >= 4 ? 'starts it' : 'says too few'}', (t) async {
        await t.runAsync(loadFonts);
        await start(t);
        await t.runAsync(() async {
          s.foraPacks = await loadForaPacks(rootBundle);
          s.jekaPacks = await loadJekaPacks(rootBundle);
        });
        for (var i = 3; i <= n; i++) {
          join(s, 'Igrac$i', token: 'x$i');
        }
        await t.pump();
        for (var i = 0; i < homeGames.length && s.selectedGame != kind; i++) {
          await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
          await t.pump();
        }
        expect(s.selectedGame, kind);
        await t.sendKeyEvent(LogicalKeyboardKey.select);
        await t.pump();
        if (n >= 4) {
          expect(s.phase, phase);
        } else {
          expect(s.phase, Phase.lobby);
          expect(find.textContaining('Treba barem 4 igrača, vas je 3'), findsWidgets);
        }
        await t.pumpWidget(const SizedBox());
        s.dispose();
        await t.pump(const Duration(seconds: 5));
      });
    }
  }

  testWidgets('the remote can walk to every game and the session follows', (t) async {
    await start(t);
    final seen = <GameKind?>[s.selectedGame];
    for (var i = 0; i < homeGames.length; i++) {
      await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await t.pump();
      seen.add(s.selectedGame);
    }
    expect(seen.skip(1).toSet(), homeGames.toSet());
  });
}
