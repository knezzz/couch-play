import 'dart:io';

import 'package:controller/app.dart';
import 'package:controller/strings.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_connection.dart';

// Task 65: the phone buzzes and flashes when the game waits on it.

final _flash = find.byWidgetPredicate((w) => w is CustomPaint && w.painter.runtimeType.toString() == '_PulsePainter');

Future<void> _send(WidgetTester t, FakeConnection c, Message m) async {
  c.inbox.add(m);
  await t.pump();
  await t.pump();
}

Future<FakeConnection> _joined(WidgetTester t, void Function(List<int>)? vibrate) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final c = FakeConnection();
  await t.pumpWidget(App(c, vibrate: vibrate));
  await _send(t, c, const Welcome(1, 3, 'test'));
  await _send(t, c, LobbyState(
    hostId: 0,
    packs: const [],
    players: [
      PlayerInfo(0, 'Petra', 0, true, 0, character: characterIds[3]),
      PlayerInfo(1, 'Luka', 3, true, 0, character: characterIds[4]),
    ],
  ));
  return c;
}

void main() {
  testWidgets('one buzz for now, two short ones for "you\'re next"', (t) async {
    final buzzes = <List<int>>[];
    final c = await _joined(t, buzzes.add);
    expect(buzzes, isEmpty);
    await _send(t, c, const YourMove());
    await _send(t, c, const YourMove(next: true));
    expect(buzzes, [
      [200],
      [100, 100, 100],
    ]);
    await t.pumpAndSettle();
  });

  testWidgets('a flash in my colour, gone within a second, and taps go through it', (t) async {
    final c = await _joined(t, (_) {});
    expect(_flash, findsNothing);
    await _send(t, c, const YourMove());
    await t.pump(const Duration(milliseconds: 300));
    expect(_flash, findsOneWidget);
    expect(_flash, paints..rect(color: playerColors[3].withAlpha(120)));

    await t.tap(find.text(Strings.changeCharacter)); // under the flash
    await t.pump(const Duration(milliseconds: 700));
    expect(_flash, findsNothing);
    await t.pumpAndSettle();
  });

  testWidgets('a browser that cannot vibrate still flashes, with no error', (t) async {
    final c = await _joined(t, (_) => throw UnsupportedError('no vibrate'));
    await _send(t, c, const YourMove());
    expect(_flash, findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpAndSettle();
  });

  testWidgets('the render of the flash', (t) async {
    await t.runAsync(() async {
      final root = Platform.environment['FLUTTER_ROOT'] ?? '/Users/llama/fvm/versions/3.47.7';
      final roboto = FontLoader('Roboto');
      for (final f in ['Regular', 'Medium', 'Bold', 'Black']) {
        roboto.addFont(Future.value(ByteData.view(
            File('$root/bin/cache/artifacts/material_fonts/Roboto-$f.ttf').readAsBytesSync().buffer)));
      }
      await roboto.load();
    });
    final c = await _joined(t, null);
    await _send(t, c, const YourMove());
    await t.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('../../../.claude/t63/png/yourmove.png'));
  }, skip: Platform.environment['SHOTS'] != '1');
}
