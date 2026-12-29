import 'package:controller/screens/results_screen.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _places = [Placement(0, 1, 8420, 4), Placement(1, 2, 7910, 3)];
const _names = {0: 'Ana', 1: 'Luka', 2: 'Ivana'};
const _three = [Award('koliko-exact', 1, 5), Award('koliko-closest', 2, 3), Award('blef-truth', 0, 4)];

Future<void> _show(WidgetTester t, Size s, List<Award> awards) async {
  t.view
    ..physicalSize = s
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(home: ResultsScreen(_places, 0, awards: awards, names: _names)));
  expect(t.takeException(), isNull);
}

void main() {
  for (final s in const [Size(360, 640), Size(390, 844)]) {
    group('$s', () {
      testWidgets('no awards: no heading', (t) async {
        await _show(t, s, const []);
        expect(find.text('Nagrade'), findsNothing);
      });
      testWidgets('one award', (t) async {
        await _show(t, s, const [Award('koliko-exact', 1, 5)]);
        expect(find.text('Snajper · Luka'), findsOneWidget);
        expect(find.text('Točnih pogodaka: 5'), findsOneWidget);
      });
      testWidgets('three awards fit (scrolls if it must); an unknown player is skipped', (t) async {
        await _show(t, s, _three);
        expect(find.byKey(const ValueKey('award-blef-truth')), findsOneWidget);
        await _show(t, s, const [Award('koliko-exact', 9, 5)]);
        expect(find.text('Nagrade'), findsNothing, reason: 'the only award was for someone not in the game');
      });
    });
  }
}
