import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/session/session.dart';
import 'package:tv/ui/join_corner.dart';
import 'package:tv/ui/results_screen.dart';
import 'package:tv/ui/tv_theme.dart';

const _ps = [PlayerInfo(0, 'Ana', 1, true, 3), PlayerInfo(1, 'Luka', 0, true, 2), PlayerInfo(2, 'Ivana', 4, true, 1)];
const _three = [Award('koliko-exact', 0, 5), Award('koliko-closest', 1, 3), Award('blef-truth', 2, 4)];

/// Three award cards can reach the corner's place on the results: then the corner steps aside and the footer
/// carries the address instead.
void main() {
  test('the corner yields to three awards on the results only; awards for absent players do not count', () {
    expect(joinCornerYieldsToAwards(Phase.results, _three, _ps), isTrue);
    expect(joinCornerYieldsToAwards(Phase.results, _three.take(2).toList(), _ps), isFalse);
    expect(joinCornerYieldsToAwards(Phase.results, [..._three.take(2), const Award('blef-truth', 9, 1)], _ps), isFalse);
    expect(joinCornerYieldsToAwards(Phase.lobby, _three, _ps), isFalse);
  });

  testWidgets('the results footer carries the address when main gives one, and nothing otherwise', (t) async {
    t.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Widget app(String? address) => MaterialApp(
          theme: tvTheme(),
          builder: (_, child) => EffectLayer(child: child!),
          home: JoinAddress(
            address: address,
            child: const ResultsScreen(placements: [Placement(0, 1, 100, 3), Placement(1, 2, 90, 2), Placement(2, 3, 80, 1)], players: _ps, awards: _three),
          ),
        );
    await t.pumpWidget(app('192.168.1.5:8080'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('192.168.1.5:8080'), findsOneWidget);
    await t.pumpWidget(app(null));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('192.168.1.5:8080'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });
}
