import 'dart:io';

import 'package:controller/screens/lobby_screen.dart';
import 'package:controller/theme.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_connection.dart';

// Task 64: the details say when the game doesn't fit, and Igraj is greyed out.

const _line = ValueKey('fit-line');

Future<FakeConnection> _show(
  WidgetTester t,
  GameKind game,
  int people, {
  int bots = 0,
  int me = 0,
  Size size = const Size(390, 844),
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final c = FakeConnection();
  await t.pumpWidget(MaterialApp(
    theme: theme,
    home: LobbyScreen(
      c,
      LobbyState(
        hostId: 0,
        packs: const [],
        selected: game,
        settings: const GameSettings(),
        players: [
          for (var i = 0; i < people + bots; i++)
            PlayerInfo(i, 'Maksimilijan$i', i % 16, true, 0, bot: i >= people, character: characterIds[i % characterIds.length]),
        ],
      ),
      me,
    ),
  ));
  await t.pump();
  return c;
}

FilledButton _play(WidgetTester t) => t.widget<FilledButton>(find.byKey(const ValueKey('play')));

String? _text(WidgetTester t) => find.byKey(_line).evaluate().isEmpty ? null : t.widget<Text>(find.byKey(_line)).data;

void main() {
  testWidgets('the host sees why, and Igraj is off until the group fits', (t) async {
    final c = await _show(t, GameKind.uljez, 2);
    expect(_text(t), 'Treba barem 3 igrača, vas je 2');
    expect(_play(t).onPressed, isNull);
    await t.tap(find.byKey(const ValueKey('play')));
    expect(c.sent, isEmpty);

    await _show(t, GameKind.uljez, 3);
    expect(_text(t), isNull);
    expect(_play(t).onPressed, isNotNull);
  });

  testWidgets('a robot in a game without robots', (t) async {
    await _show(t, GameKind.blef, 4, bots: 1);
    expect(_text(t), 'Ova igra je bez robota');
    expect(_play(t).onPressed, isNull);
  });

  testWidgets('Makni robote sends SetBots(0), and Igraj comes back with the lobby', (t) async {
    final c = await _show(t, GameKind.blef, 4, bots: 2);
    await t.tap(find.text('Makni robote'));
    expect(c.sent, [const SetBots(0)]);
    await _show(t, GameKind.blef, 4); // the TV's next lobby
    expect(_text(t), isNull);
    expect(find.text('Makni robote'), findsNothing);
    expect(_play(t).onPressed, isNotNull);
  });

  testWidgets('no robot button for a guest, or for another problem', (t) async {
    await _show(t, GameKind.blef, 4, bots: 1, me: 1);
    expect(find.text('Makni robote'), findsNothing);
    await _show(t, GameKind.uljez, 2);
    expect(find.text('Makni robote'), findsNothing);
  });

  testWidgets('a guest sees the same line', (t) async {
    await _show(t, GameKind.ideja, 9, me: 1);
    expect(_text(t), 'Previše igrača: najviše 8, vas je 9');
  });

  testWidgets('the line fits both phone sizes, 16 players, real font', (t) async {
    await t.runAsync(() async {
      final root = Platform.environment['FLUTTER_ROOT'] ?? '/Users/llama/fvm/versions/3.47.7';
      Future<ByteData> read(String f) async =>
          ByteData.view(File('$root/bin/cache/artifacts/material_fonts/$f').readAsBytesSync().buffer);
      final roboto = FontLoader('Roboto');
      for (final f in ['Regular', 'Medium', 'Bold', 'Black']) {
        roboto.addFont(read('Roboto-$f.ttf'));
      }
      await roboto.load();
      await (FontLoader('MaterialIcons')..addFont(read('MaterialIcons-Regular.otf'))).load();
    });
    for (final size in const [Size(360, 640), Size(390, 844)]) {
      for (final me in [0, 1]) {
        for (final (game, n, bots) in [(GameKind.ideja, 16, 0), (GameKind.curve, 1, 0), (GameKind.blef, 14, 2)]) {
          if (me >= n) continue;
          await _show(t, game, n, bots: bots, me: me, size: size);
          expect(t.takeException(), isNull);
          final r = t.getRect(find.byKey(_line));
          expect(r.left, greaterThanOrEqualTo(16));
          expect(r.right, lessThanOrEqualTo(size.width - 16));
          expect(r.bottom, lessThanOrEqualTo(size.height));
          if (bots > 0 && me == 0) {
            final remove = t.getRect(find.byKey(const ValueKey('remove-bots')));
            expect(remove.top, greaterThanOrEqualTo(r.bottom));
            expect(remove.height, greaterThanOrEqualTo(48));
            expect(t.getRect(find.byKey(const ValueKey('play'))).top, greaterThanOrEqualTo(remove.bottom));
            expect(t.getRect(find.byKey(const ValueKey('play'))).bottom, lessThanOrEqualTo(size.height));
          }
          if (Platform.environment['SHOTS'] == '1') {
            await expectLater(find.byType(LobbyScreen),
                matchesGoldenFile('../../../.claude/t63/png/fit-phone-${size.width.toInt()}-$me-${game.name}.png'));
          }
        }
      }
    }
  });
}
