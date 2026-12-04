import 'dart:math';

import 'package:controller/app.dart';
import 'package:controller/screens/tenkovi_text.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_connection.dart';
import 'hold.dart';

LobbyState _lobby() => LobbyState(
  hostId: 0,
  packs: const [],
  players: [
    for (var i = 0; i < 4; i++)
      PlayerInfo(i, 'P$i', i, true, 0, character: characterIds[i]),
  ],
);

TenkoviTurn _turn({
  String stage = 'aim',
  int round = 1,
  int turn = 1,
  List<int> waiting = const [],
  int wind = 4,
  bool alive = true,
  int hp = 100,
  List<(TenkoviShell, TenkoviRarity)> offer = const [
    (TenkoviShell.grenade, TenkoviRarity.common),
    (TenkoviShell.heavy, TenkoviRarity.rare),
    (TenkoviShell.cluster, TenkoviRarity.rare),
  ],
  int ready = 0,
  List<int>? sent,
  List<int>? last,
  int? winner,
  int points = 0,
  int score = 0,
  int seconds = 0,
  List<int> ground = const [],
  int? x,
}) => TenkoviTurn(
  stage: stage,
  round: round,
  rounds: 3,
  turn: turn,
  waiting: waiting,
  map: TenkoviMap.earth,
  wind: wind,
  alive: alive,
  hp: hp,
  offer: offer,
  ready: ready,
  total: 4,
  sent: sent,
  last: last,
  winner: winner,
  points: points,
  score: score,
  seconds: seconds,
  ground: ground,
  x: x,
);

Future<void> _send(WidgetTester t, FakeConnection c, Message m) async {
  c.inbox.add(m);
  await t.pump();
  await t.pump();
}

Future<FakeConnection> _app(WidgetTester t, {Size size = const Size(360, 640)}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final c = FakeConnection();
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(App(c));
  await _send(t, c, const Welcome(1, 1, 'tok'));
  await _send(t, c, _lobby());
  return c;
}

void main() {
  testWidgets('the aim screen: angle, power, projectile, wind, life; starts at 45 and 50', (t) async {
    final c = await _app(t);
    await _send(t, c, _turn());
    expect(find.byKey(const ValueKey('tenkovi-wind')), findsOneWidget);
    expect(find.text('4'), findsOneWidget, reason: 'the wind number');
    expect(find.text('Runda 1 od 3 · okret 1'), findsOneWidget);
    expect(find.byKey(const ValueKey('angle-value')), findsOneWidget);
    expect(t.widget<Text>(find.byKey(const ValueKey('angle-value'))).data, '45°');
    expect(t.widget<Text>(find.byKey(const ValueKey('power-value'))).data, '50');
    expect(find.byKey(const ValueKey('tenkovi-last-button')), findsNothing, reason: 'the first turn has no last one');
    for (final s in [TenkoviShell.grenade, TenkoviShell.heavy, TenkoviShell.cluster]) {
      expect(find.byKey(ValueKey('shell-${s.name}')), findsOneWidget);
    }
  });

  testWidgets('the screen fits a 360x640 phone with no overflow', (t) async {
    final c = await _app(t);
    await _send(t, c, _turn(last: [120, 70]));
    expect(t.takeException(), isNull);
    final fire = t.getRect(find.byKey(const ValueKey('tenkovi-fire')));
    expect(fire.bottom, lessThanOrEqualTo(640));
    expect(fire.height, greaterThanOrEqualTo(48));
  });

  testWidgets('a new turn starts from last turn\'s values, with "Prošli put"', (t) async {
    final c = await _app(t);
    await _send(t, c, _turn(last: [120, 70]));
    expect(t.widget<Text>(find.byKey(const ValueKey('angle-value'))).data, '120°');
    expect(t.widget<Text>(find.byKey(const ValueKey('power-value'))).data, '70');
    expect(find.text('120°, 70'), findsOneWidget);
    // Fine steps, then back to last time.
    await t.tap(find.byKey(const ValueKey('angle-plus')));
    await t.tap(find.byKey(const ValueKey('power-minus')));
    await t.pump();
    expect(t.widget<Text>(find.byKey(const ValueKey('angle-value'))).data, '121°');
    expect(t.widget<Text>(find.byKey(const ValueKey('power-value'))).data, '69');
    await t.tap(find.byKey(const ValueKey('tenkovi-last-button')));
    await t.pump();
    expect(t.widget<Text>(find.byKey(const ValueKey('angle-value'))).data, '120°');
    expect(t.widget<Text>(find.byKey(const ValueKey('power-value'))).data, '70');
  });

  testWidgets('the steppers stop at 0 and at the top', (t) async {
    final c = await _app(t);
    await _send(t, c, _turn(last: [0, 100]));
    expect(t.widget<FilledButton>(find.byKey(const ValueKey('angle-minus'))).onPressed, isNull);
    expect(t.widget<FilledButton>(find.byKey(const ValueKey('power-plus'))).onPressed, isNull);
    expect(t.widget<FilledButton>(find.byKey(const ValueKey('angle-plus'))).onPressed, isNotNull);
  });

  testWidgets('Pucaj sends the aim once, then the phone shows the hold card, hidden until held', (t) async {
    final c = await _app(t);
    await _send(t, c, _turn(last: [120, 70]));
    await t.tap(find.byKey(const ValueKey('shell-cluster')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('tenkovi-fire')));
    await t.pump();
    expect(c.sent.whereType<TenkoviFire>().single, const TenkoviFire(120, 70, TenkoviShell.cluster));
    // A second tap does nothing.
    await t.tap(find.byKey(const ValueKey('tenkovi-fire')), warnIfMissed: false);
    expect(c.sent.whereType<TenkoviFire>().length, 1);
    // The TV answers with the phone's own aim: the card hides it.
    await _send(t, c, _turn(ready: 1, sent: [120, 70, TenkoviShell.cluster.index], last: [120, 70]));
    expect(find.byKey(const ValueKey('tenkovi-fire')), findsNothing);
    await expectHiddenUntilHeld(t, 'Kasetna');
    final g = await holdCard(t);
    expect(find.text('Kut 120° · Snaga 70'), findsOneWidget);
    await g.up();
    await t.pump();
    expect(find.text('Kut 120° · Snaga 70'), findsNothing);
    expect(find.text('Pucaj je poslan'), findsOneWidget, reason: 'public, not part of the hidden aim');
  });

  testWidgets('the hidden card looks the same on every phone: no aim, no shell, no count of rounds of anything private', (t) async {
    final c = await _app(t);
    await _send(t, c, _turn(sent: [10, 20, 0]));
    expect(find.textContaining('10°'), findsNothing);
    expect(find.textContaining('Snaga 20'), findsNothing);
    expect(find.textContaining('Granata'), findsNothing);
    expect(find.byKey(const ValueKey('role-card')), findsOneWidget);
  });

  testWidgets('during the volley the card still hides the aim; a reload shows only last angle and power', (t) async {
    final c = await _app(t);
    await _send(t, c, _turn());
    await t.tap(find.byKey(const ValueKey('shell-grenade')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('tenkovi-fire')));
    await t.pump();
    await _send(t, c, _turn(stage: 'fly', last: [45, 50]));
    await expectHiddenUntilHeld(t, 'Granata');
  });

  testWidgets('the wait screen carries the board\'s grey line, the same on every phone and whatever was aimed', (t) async {
    final c = await _app(t);
    await _send(t, c, _turn(sent: [10, 20, 0], waiting: [2, 3]));
    expect(find.text('Ovaj ekran je siv i isti za sve, da nitko ne vidi tuđe ciljanje.'), findsOneWidget);
    await _send(t, c, _turn(stage: 'fly', last: [137, 83]));
    expect(find.text('Ovaj ekran je siv i isti za sve, da nitko ne vidi tuđe ciljanje.'), findsOneWidget);
    expect(find.textContaining('137'), findsNothing);
  });

  testWidgets('the picker shows only the 3 offered weapons; nothing is picked and Pucaj is off until a tap', (t) async {
    final c = await _app(t);
    await _send(t, c, _turn(offer: const [
      (TenkoviShell.napalm, TenkoviRarity.epic),
      (TenkoviShell.dirt, TenkoviRarity.common),
      (TenkoviShell.roller, TenkoviRarity.rare),
    ]));
    expect(find.byKey(const ValueKey('shell-grenade')), findsNothing);
    for (final s in [TenkoviShell.napalm, TenkoviShell.dirt, TenkoviShell.roller]) {
      expect(find.byKey(ValueKey('shell-${s.name}')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('tenkovi-picked')), findsNothing);
    expect(t.widget<FilledButton>(find.byKey(const ValueKey('tenkovi-fire'))).onPressed, isNull);
    expect(find.text(TenkoviStrings.pickFirst), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('tenkovi-fire')), warnIfMissed: false);
    expect(c.sent.whereType<TenkoviFire>(), isEmpty);
  });

  testWidgets('a card is picked with a tap, can be switched, and Pucaj fires the picked one', (t) async {
    final c = await _app(t);
    await _send(t, c, _turn(offer: const [
      (TenkoviShell.napalm, TenkoviRarity.epic),
      (TenkoviShell.dirt, TenkoviRarity.common),
      (TenkoviShell.nuke, TenkoviRarity.legendary),
    ]));
    await t.tap(find.byKey(const ValueKey('shell-napalm')));
    await t.pump();
    expect(find.descendant(of: find.byKey(const ValueKey('shell-napalm')), matching: find.byKey(const ValueKey('tenkovi-picked'))),
        findsOneWidget);
    expect(find.text(TenkoviStrings.fire), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('shell-nuke')));
    await t.pump();
    expect(find.descendant(of: find.byKey(const ValueKey('shell-nuke')), matching: find.byKey(const ValueKey('tenkovi-picked'))),
        findsOneWidget);
    expect(find.byKey(const ValueKey('tenkovi-picked')), findsOneWidget, reason: 'only one card is picked');
    await t.tap(find.byKey(const ValueKey('tenkovi-fire')));
    await t.pump();
    expect(c.sent.whereType<TenkoviFire>().single.shell, TenkoviShell.nuke);
  });

  testWidgets('Štit and Popravak grey out angle and power (no aim), and still fire', (t) async {
    final c = await _app(t);
    await _send(t, c, _turn(last: [60, 40], offer: const [
      (TenkoviShell.shield, TenkoviRarity.common),
      (TenkoviShell.repair, TenkoviRarity.rare),
      (TenkoviShell.grenade, TenkoviRarity.common),
    ]));
    Iterable<IgnorePointer> blocked() => t
        .widgetList<IgnorePointer>(find.ancestor(of: find.byKey(const ValueKey('angle-plus')), matching: find.byType(IgnorePointer)))
        .where((w) => w.ignoring);
    expect(blocked(), isEmpty);
    for (final s in ['shield', 'repair']) {
      await t.tap(find.byKey(ValueKey('shell-$s')));
      await t.pump();
      expect(blocked(), isNotEmpty, reason: '$s: no aim');
      await t.tap(find.byKey(const ValueKey('angle-plus')), warnIfMissed: false);
      await t.tap(find.byKey(const ValueKey('power-plus')), warnIfMissed: false);
      await t.pump();
      expect(t.widget<Text>(find.byKey(const ValueKey('angle-value'))).data, '60°');
      expect(t.widget<Text>(find.byKey(const ValueKey('power-value'))).data, '40');
    }
    await t.tap(find.byKey(const ValueKey('shell-grenade')));
    await t.pump();
    expect(blocked(), isEmpty, reason: 'a weapon that is shot can be aimed again');
    await t.tap(find.byKey(const ValueKey('shell-repair')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('tenkovi-fire')));
    await t.pump();
    expect(c.sent.whereType<TenkoviFire>().single.shell, TenkoviShell.repair);
  });

  testWidgets('dragging the barrel sets the angle: up is 90, to the left is past 90, below the tank stops at 0', (t) async {
    final c = await _app(t);
    await _send(t, c, _turn(last: [45, 50]));
    final box = t.getRect(find.byKey(const ValueKey('angle-drag')));
    // Straight up from the tank, then up and to the left, then down to the right.
    final g = await t.startGesture(Offset(box.center.dx, box.top + 4));
    await t.pump();
    final up = int.parse(t.widget<Text>(find.byKey(const ValueKey('angle-value'))).data!.replaceAll('°', ''));
    expect(up, inInclusiveRange(80, 100));
    await g.moveTo(Offset(box.left + 4, box.top + 10));
    await t.pump();
    final left = int.parse(t.widget<Text>(find.byKey(const ValueKey('angle-value'))).data!.replaceAll('°', ''));
    expect(left, greaterThan(100));
    await g.moveTo(Offset(box.right - 2, box.bottom - 2));
    await t.pump();
    expect(t.widget<Text>(find.byKey(const ValueKey('angle-value'))).data, '0°');
    await g.up();
    await t.tap(find.byKey(const ValueKey('shell-grenade')));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('tenkovi-fire')));
    await t.pump();
    expect(c.sent.whereType<TenkoviFire>().single.angle, 0);
  });

  testWidgets('the aim screen with the real ground and a 2-line card fits 360x640, Pucaj on screen', (t) async {
    final c = await _app(t);
    await _send(t, c, _turn(
      last: [52, 70],
      x: 410,
      ground: [for (var i = 0; i < TenkoviTurn.groundLength; i++) (300 + 120 * sin(i / 9)).round()],
      offer: const [
        (TenkoviShell.grenade, TenkoviRarity.common),
        (TenkoviShell.sticky, TenkoviRarity.epic),
        (TenkoviShell.airstrike, TenkoviRarity.epic),
      ],
    ));
    await t.tap(find.byKey(const ValueKey('shell-sticky')));
    await t.pump();
    expect(t.takeException(), isNull);
    expect(find.byKey(const ValueKey('tenkovi-map')), findsOneWidget);
    final fire = t.getRect(find.byKey(const ValueKey('tenkovi-fire')));
    expect(fire.bottom, lessThanOrEqualTo(640));
    expect(fire.height, greaterThanOrEqualTo(48));
  });

  testWidgets('the move phase: hold ▶ drives right, letting go stops (0), ◀ drives left, Skok jumps', (t) async {
    final c = await _app(t);
    await _send(t, c, _turn(stage: 'move', seconds: 5, offer: const []));
    expect(find.byKey(const ValueKey('tenkovi-fire')), findsNothing);
    expect(find.text(TenkoviStrings.drive), findsOneWidget);
    final right = await t.startGesture(t.getCenter(find.byKey(const ValueKey('tenkovi-right'))));
    await t.pump();
    expect(c.sent.whereType<TenkoviDrive>().map((m) => m.dir), [1]);
    // A new second from the TV keeps the arrow held (same screen).
    await _send(t, c, _turn(stage: 'move', seconds: 4, offer: const []));
    expect(c.sent.whereType<TenkoviDrive>().map((m) => m.dir), [1]);
    await right.up();
    await t.pump();
    expect(c.sent.whereType<TenkoviDrive>().map((m) => m.dir), [1, 0]);
    final left = await t.startGesture(t.getCenter(find.byKey(const ValueKey('tenkovi-left'))));
    await t.pump();
    await left.up();
    await t.pump();
    expect(c.sent.whereType<TenkoviDrive>().map((m) => m.dir), [1, 0, -1, 0]);
    await t.tap(find.byKey(const ValueKey('tenkovi-jump')));
    await t.pump();
    expect(c.sent.whereType<TenkoviJump>(), hasLength(1));
    expect(c.sent.whereType<TenkoviFire>(), isEmpty);
  });

  testWidgets('the move screen fits 360x640 and 390x844 and shows the seconds', (t) async {
    for (final size in const [Size(360, 640), Size(390, 844)]) {
      final c = await _app(t, size: size);
      await _send(t, c, _turn(stage: 'move', seconds: 3, offer: const []));
      expect(t.takeException(), isNull);
      expect(t.getRect(find.byKey(const ValueKey('tenkovi-jump'))).bottom, lessThanOrEqualTo(size.height));
      expect(find.textContaining('3'), findsWidgets);
    }
  });

  testWidgets('a tank that is out sees a quiet screen, no aim controls', (t) async {
    final c = await _app(t);
    await _send(t, c, _turn(alive: false, hp: 0));
    expect(find.byKey(const ValueKey('tenkovi-fire')), findsNothing);
    expect(find.byKey(const ValueKey('tenkovi-quiet')), findsOneWidget);
  });

  testWidgets('the round over: winner, draw, points', (t) async {
    final c = await _app(t);
    await _send(t, c, _turn(stage: 'end', winner: 1, points: 3, score: 5));
    expect(find.text(TenkoviStrings.youWon), findsOneWidget);
    expect(find.text('Bodovi u rundi: +3 · Ukupno: 5'), findsOneWidget);
    await _send(t, c, _turn(stage: 'end', winner: null));
    expect(find.text(TenkoviStrings.draw), findsOneWidget);
    await _send(t, c, _turn(stage: 'end', winner: 2));
    expect(find.text(TenkoviStrings.roundOver), findsOneWidget);
  });

  testWidgets('a reload mid-turn gets the aim screen again; back in the lobby the game is forgotten', (t) async {
    final c = await _app(t);
    await _send(t, c, _turn());
    expect(find.byKey(const ValueKey('tenkovi-fire')), findsOneWidget);
    await _send(t, c, _lobby());
    expect(find.byKey(const ValueKey('tenkovi-fire')), findsNothing);
  });

  testWidgets('390x844 works too', (t) async {
    final c = await _app(t, size: const Size(390, 844));
    await _send(t, c, _turn(last: [90, 90]));
    expect(t.takeException(), isNull);
  });
}
