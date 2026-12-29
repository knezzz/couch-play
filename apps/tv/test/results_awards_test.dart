import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/ui/join_corner.dart';
import 'package:tv/ui/results_screen.dart';
import 'package:tv/ui/tv_theme.dart';

import 'corner_room.dart';

const _four = [
  PlayerInfo(0, 'Ana', 1, true, 13),
  PlayerInfo(1, 'Luka', 0, true, 10),
  PlayerInfo(2, 'Ivana', 4, true, 8),
  PlayerInfo(3, 'Marko', 3, true, 3),
];
const _places = [Placement(0, 1, 8420, 4), Placement(1, 2, 7910, 3), Placement(2, 3, 5200, 2), Placement(3, 4, 2960, 1)];
const _three = [Award('koliko-exact', 1, 5), Award('koliko-closest', 2, 3), Award('blef-truth', 0, 4)];

Widget _app(List<Award> awards, {List<PlayerInfo> players = _four, List<Placement> places = _places}) => MaterialApp(
      theme: tvTheme(),
      builder: (_, child) => EffectLayer(child: child!),
      home: ResultsScreen(placements: places, players: players, label: 'Koliko', awards: awards),
    );

Future<void> _at(WidgetTester t, Size s, Widget w) async {
  t.view
    ..physicalSize = s
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(w);
  await t.pump(const Duration(milliseconds: 300));
  expect(t.takeException(), isNull);
}

void main() {
  setUpAll(() => TestWidgetsFlutterBinding.ensureInitialized());

  for (final s in const [Size(1920, 1080), Size(960, 540)]) {
    testWidgets('${s.width.toInt()}: no awards, no panel; the evening panel stays', (t) async {
      await t.runAsync(loadFonts);
      await _at(t, s, _app(const []));
      expect(find.byKey(const ValueKey('awards')), findsNothing);
      expect(find.byKey(const ValueKey('tonight')), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('${s.width.toInt()}: one award: name, player, reason', (t) async {
      await t.runAsync(loadFonts);
      await _at(t, s, _app(const [Award('koliko-exact', 1, 5)]));
      expect(find.text('Nagrade'), findsOneWidget);
      expect(find.textContaining('Snajper · Luka'), findsOneWidget);
      expect(find.text('Točnih pogodaka: 5'), findsOneWidget);
      expect(find.byKey(const ValueKey('tonight')), findsNothing);
      await t.pump(const Duration(seconds: 5)); // the second half of the hold: the evening panel again
      expect(find.byKey(const ValueKey('tonight')), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('${s.width.toInt()}: three awards, one for a player not in the results is skipped, none covered by the corner', (t) async {
      await t.runAsync(loadFonts);
      await _at(t, s, _app(_three));
      expect(find.byKey(const ValueKey('award-koliko-exact')), findsOneWidget);
      expect(find.byKey(const ValueKey('award-koliko-closest')), findsOneWidget);
      expect(find.byKey(const ValueKey('award-blef-truth')), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await _at(t, s, _app(const [Award('koliko-exact', 9, 5), Award('koliko-closest', 2, 3)]));
      expect(find.byKey(const ValueKey('award-koliko-exact')), findsNothing, reason: 'player 9 is not in the results');
      expect(find.byKey(const ValueKey('award-koliko-closest')), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      final covered = await coveredByCorner(t, _app(_three), sizes: [s]);
      expect(covered, isEmpty, reason: covered.join('\n'));
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('16 players: the awards get their own third of the hold', (t) async {
    await t.runAsync(loadFonts);
    final ps = [for (var i = 0; i < 16; i++) PlayerInfo(i, 'Igrac$i', i % 8, true, 16 - i, character: characterIds[i])];
    final pl = [for (var i = 0; i < 16; i++) Placement(i, i + 1, 1000 - i, 16 - i)];
    await _at(t, const Size(1920, 1080), _app(const [Award('koliko-exact', 1, 5)], players: ps, places: pl));
    expect(find.byKey(const ValueKey('place-3')), findsOneWidget);
    await t.pump(const Duration(milliseconds: 2800));
    expect(find.byKey(const ValueKey('awards')), findsOneWidget);
    await t.pump(const Duration(milliseconds: 2800));
    expect(find.byKey(const ValueKey('tonight')), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
}
