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
    expect(find.text('prekriženo'), findsNWidgets(2), reason: 'this phone strikes out the rows it crossed');
    await _send(t, c, const JekaCheck(seconds: 12, canCheck: true, clues: ['kotači', 'pedala', 'kotač'])); // the TV's re-send: same list
    expect(find.text('prekriženo'), findsNWidgets(2));
    await t.tap(find.byKey(const ValueKey('clue-0')));
    await t.pump();
    expect(c.sent.whereType<JekaCross>().length, 1, reason: 'a crossed row cannot be tapped again');
  });

  testWidgets('Jeka checker: (0,1) then (2,3) go out as two pairs on the same list', (t) async {
    final c = await _app(t, 0);
    await _send(t, c, const JekaWrite(number: 1, total: 4, seconds: 45, guesserId: 1, word: 'bicikl'));
    await _send(t, c, const JekaCheck(seconds: 15, canCheck: true, clues: ['A', 'B', 'C', 'D', 'E', 'F']));
    for (final i in [0, 1, 2, 3]) {
      await t.tap(find.byKey(ValueKey('clue-$i')));
      await t.pump();
    }
    expect(c.sent.whereType<JekaCross>().toList(), [const JekaCross(0, 1), const JekaCross(2, 3)]);
  });

  testWidgets('Jeka checker: Gotovo sends JekaDone', (t) async {
    final c = await _app(t, 0);
    await _send(t, c, const JekaWrite(number: 1, total: 4, seconds: 45, guesserId: 1, word: 'bicikl'));
    await _send(t, c, const JekaCheck(seconds: 15, canCheck: true, clues: ['A', 'B']));
    await t.tap(find.byKey(const ValueKey('done')));
    await t.pump();
    expect(c.sent.last, const JekaDone());
  });

  testWidgets('Jeka: a reloaded phone (empty inbox) gets JekaWrite then the stage message and shows the right screen', (t) async {
    final c = await _app(t, 1);
    await _send(t, c, const JekaWrite(number: 1, total: 4, seconds: 30, guesserId: 1));
    await _send(t, c, const JekaGuessAsk(seconds: 22, canGuess: true, clues: ['pedala']));
    expect(find.byKey(const ValueKey('blef-field')), findsOneWidget, reason: 'the guesser can guess after a reload');
    await _send(t, c, const JekaResult(word: 'bicikl', guess: 'x', right: false, points: 0, total: 0));
    expect(find.text('bicikl'), findsOneWidget);
  });

  testWidgets('Jeka: only the guesser is told "Ti pogađaš"; writers and the checker who are done watch the TV', (t) async {
    // The guesser (id 1): write step, check step.
    var c = await _app(t, 1);
    await _send(t, c, const JekaWrite(number: 1, total: 4, seconds: 45, guesserId: 1));
    expect(find.text('Ti pogađaš'), findsOneWidget);
    await _send(t, c, const JekaCheck(seconds: 15, canCheck: false, clues: []));
    expect(find.text('Ti pogađaš'), findsOneWidget, reason: 'the guesser keeps it while the host checks');
    await _send(t, c, const JekaGuessAsk(seconds: 30, canGuess: true, clues: ['a']));
    expect(find.byKey(const ValueKey('blef-field')), findsOneWidget);

    // A writer (id 2) who is waiting: the check step, then the guess step.
    c = await _app(t, 2);
    await _send(t, c, const JekaWrite(number: 1, total: 4, seconds: 45, guesserId: 1, word: 'bicikl', sent: 'pedala'));
    await _send(t, c, const JekaCheck(seconds: 15, canCheck: false, clues: []));
    expect(find.text('Ti pogađaš'), findsNothing);
    expect(find.text('Gledaj TV'), findsOneWidget);
    expect(find.text('Domaćin provjerava tragove.'), findsOneWidget);
    await _send(t, c, const JekaGuessAsk(seconds: 30, canGuess: false, clues: ['a']));
    expect(find.text('Ti pogađaš'), findsNothing);
    expect(find.text('Gledaj TV'), findsOneWidget);
    expect(find.text('Pogledaj tragove na TV-u.'), findsOneWidget);

    // The checker (id 0) after Gotovo: the sent screen, then the guess step: watch the TV.
    c = await _app(t, 0);
    await _send(t, c, const JekaWrite(number: 1, total: 4, seconds: 45, guesserId: 1, word: 'bicikl'));
    await _send(t, c, const JekaCheck(seconds: 15, canCheck: true, clues: ['A', 'B']));
    await t.tap(find.byKey(const ValueKey('done')));
    await t.pump();
    expect(find.text('Ti pogađaš'), findsNothing);
    await _send(t, c, const JekaGuessAsk(seconds: 30, canGuess: false, clues: ['A']));
    expect(find.text('Ti pogađaš'), findsNothing);
    expect(find.text('Gledaj TV'), findsOneWidget);
  });
}
