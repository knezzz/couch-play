import 'package:controller/app.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_connection.dart';

LobbyState _lobby() => LobbyState(
      hostId: 0,
      selected: null,
      settings: const GameSettings(),
      packs: const [],
      players: [for (var i = 0; i < 4; i++) PlayerInfo(i, ['Luka', 'Ana', 'Marko', 'Ivana'][i], i, true, 0, character: characterIds[i])],
    );

Future<FakeConnection> _app(WidgetTester t, int myId) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final c = FakeConnection();
  await t.pumpWidget(KeyedSubtree(key: UniqueKey(), child: App(c)));
  for (final m in <Message>[Welcome(myId, 0, 'tok'), _lobby()]) {
    await _send(t, c, m);
  }
  return c;
}

Future<void> _send(WidgetTester t, FakeConnection c, Message m) async {
  c.inbox.add(m);
  await t.pump();
  await t.pump();
}

void main() {
  testWidgets('Jeka writer: sees the word, a clue equal to it is refused, a clue goes out, then the result', (t) async {
    final c = await _app(t, 2);
    await _send(t, c, const JekaWrite(number: 1, total: 4, seconds: 45, guesserId: 1, word: 'bicikl'));
    expect(find.text('bicikl'), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('blef-field')), 'Bicikl');
    await t.tap(find.byKey(const ValueKey('blef-send')));
    await t.pump();
    expect(find.text('To je tajna riječ'), findsOneWidget);
    expect(c.sent.whereType<JekaClue>(), isEmpty);
    await t.enterText(find.byKey(const ValueKey('blef-field')), 'pedala');
    await t.tap(find.byKey(const ValueKey('blef-send')));
    await t.pump();
    expect(c.sent.last, const JekaClue('pedala'));

    await _send(t, c, const JekaResult(word: 'bicikl', guess: 'bicikl', right: true, points: 1, total: 4));
    expect(find.text('+1'), findsOneWidget);
  });

  testWidgets('Jeka guesser: never gets a word; waits, looks at the TV, then guesses', (t) async {
    final c = await _app(t, 1);
    await _send(t, c, const JekaWrite(number: 1, total: 4, seconds: 45, guesserId: 1));
    expect(find.text('Ti pogađaš'), findsOneWidget);
    await _send(t, c, const JekaCheck(seconds: 15, canCheck: false, clues: []));
    expect(find.text('Domaćin provjerava tragove.'), findsOneWidget);
    await _send(t, c, const JekaGuessAsk(seconds: 30, canGuess: true, clues: ['pedala']));
    await t.enterText(find.byKey(const ValueKey('blef-field')), 'bicikl');
    await t.tap(find.byKey(const ValueKey('blef-send')));
    await t.pump();
    expect(c.sent.last, const JekaGuess('bicikl'));
  });

  testWidgets('Jeka checker: two taps send the pair as list positions', (t) async {
    final c = await _app(t, 0);
    await _send(t, c, const JekaWrite(number: 1, total: 4, seconds: 45, guesserId: 1, word: 'bicikl'));
    await _send(t, c, const JekaCheck(seconds: 15, canCheck: true, clues: ['kotači', 'pedala', 'kotač']));
    await t.tap(find.byKey(const ValueKey('clue-0')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('clue-2')));
    await t.pump();
    expect(c.sent.last, const JekaCross(0, 2));
    await _send(t, c, const JekaCheck(seconds: 12, canCheck: true, clues: ['pedala']));
    expect(find.byKey(const ValueKey('clue-1')), findsNothing, reason: 'the TV sent the shorter list');
  });
}
