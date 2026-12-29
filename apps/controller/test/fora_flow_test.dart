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

void main() {
  testWidgets('Fora: write, then vote for a card, then the result with the names', (t) async {
    final c = await _app(t, 2);
    await _send(t, c, const ForaWrite(round: 1, rounds: 2, seconds: 60, prompt: 'Najgore ime za zubara'));
    await t.enterText(find.byKey(const ValueKey('blef-field')), 'Dr. Bol');
    await t.tap(find.byKey(const ValueKey('blef-send')));
    expect(c.sent.last, const ForaAnswer('Dr. Bol'));

    await _send(t, c, const ForaBallot(seconds: 15, prompt: 'Najgore ime za zubara', answers: ['Dr. Bol', 'Zubo Zubić'], canVote: true));
    await t.tap(find.byKey(const ValueKey('vote-1')));
    expect(c.sent.last, const ForaVote(1));
    await t.pump();
    expect(find.text('Poslano'), findsOneWidget);
    await _send(t, c, const ForaBallot(seconds: 12, prompt: 'Najgore ime za zubara', answers: ['Dr. Bol', 'Zubo Zubić'], canVote: true, picked: 1)); // the TV's ack

    await _send(t, c, const ForaResult(points: 0, total: 3, authors: [0, 1], scores: [5, 0], bonus: 0, standings: [[0, 5], [2, 3]]));
    expect(find.text('Tvoj glas: B · Zubo Zubić (Ana)'), findsOneWidget);
    expect(find.text('Luka +5'), findsOneWidget);
    expect(find.text('Cijela soba za A'), findsOneWidget);
  });

  testWidgets('Fora: a player in the pair gets nothing to tap', (t) async {
    final c = await _app(t, 0);
    await _send(t, c, const ForaBallot(seconds: 15, prompt: 'p', answers: ['a', 'b'], canVote: false));
    expect(find.text('Ovaj par je tvoj'), findsOneWidget);
    expect(find.byKey(const ValueKey('vote-0')), findsNothing);
  });

  testWidgets('Fora: a reload mid-vote that already voted goes to the sent screen', (t) async {
    final c = await _app(t, 2);
    await _send(t, c, const ForaBallot(seconds: 9, prompt: 'p', answers: ['a', 'b'], canVote: true, picked: 0));
    expect(find.text('Poslano'), findsOneWidget);
  });
}
