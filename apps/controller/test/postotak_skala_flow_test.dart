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
      players: [for (var i = 0; i < 3; i++) PlayerInfo(i, ['Luka', 'Ana', 'Marko'][i], i, true, 0, character: characterIds[i])],
    );

Future<FakeConnection> _app(WidgetTester t, int myId) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final c = FakeConnection();
  await t.pumpWidget(KeyedSubtree(key: UniqueKey(), child: App(c))); // a fresh app each time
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

const _ask = PostotakAsk(number: 1, total: 3, seconds: 30, q: 'Koliko?', who: '100 Hrvata', year: 2025, setterId: 1);

void main() {
  testWidgets('Postotak: the setter confirms a number, a guesser taps Više', (t) async {
    var c = await _app(t, 1);
    await _send(t, c, _ask);
    t.widget<Slider>(find.byKey(const ValueKey('slider'))).onChanged!(58);
    await t.pump();
    await t.tap(find.byKey(const ValueKey('confirm')));
    expect(c.sent.last, const PostotakSet(58));

    c = await _app(t, 0);
    await _send(t, c, _ask); // the setter has not sent yet: a guesser waits
    expect(find.byKey(const ValueKey('more')), findsNothing);
    await _send(t, c, const PostotakAsk(number: 1, total: 3, seconds: 15, q: 'Koliko?', who: '100 Hrvata', year: 2025, setterId: 1, said: 58));
    await t.tap(find.byKey(const ValueKey('more')));
    expect(c.sent.last, const PostotakGuess(true));
    await _send(t, c, const PostotakResult(percent: 62, setterId: 1, said: 58, mine: true, points: 1, total: 1));
    expect(find.text('Više: točno'), findsOneWidget);
  });

  testWidgets('Skala: only the giver is asked for a clue; a guesser waits, then gets the slider', (t) async {
    const ask = SkalaAsk(number: 1, total: 3, seconds: 45, left: 'Hladno', right: 'Vruće', giverId: 1, clue: '', target: 71);
    var c = await _app(t, 1);
    await _send(t, c, ask);
    expect(find.byKey(const ValueKey('target')), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('blef-field')), 'toplo');
    await t.tap(find.byKey(const ValueKey('blef-send')));
    expect(c.sent.last, const SkalaClue('toplo'));

    c = await _app(t, 0);
    await _send(t, c, const SkalaAsk(number: 1, total: 3, seconds: 45, left: 'Hladno', right: 'Vruće', giverId: 1, clue: ''));
    expect(find.byKey(const ValueKey('confirm')), findsNothing);
    await _send(t, c, const SkalaAsk(number: 1, total: 3, seconds: 30, left: 'Hladno', right: 'Vruće', giverId: 1, clue: 'toplo'));
    expect(find.byKey(const ValueKey('target')), findsNothing);
    await t.tap(find.byKey(const ValueKey('confirm')));
    expect(c.sent.last, const SkalaGuess(50));
    await _send(t, c, const SkalaResult(target: 71, giverId: 1, clue: 'toplo', guess: 50, points: 0, total: 0));
    expect(find.text('Tvoj pogodak: 50'), findsOneWidget);
  });
}
