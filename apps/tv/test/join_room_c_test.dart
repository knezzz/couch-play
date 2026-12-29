import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/strings.dart';
import 'package:tv/session/session.dart' show Phase;
import 'package:tv/ui/join_corner.dart';
import 'package:tv/ui/results_screen.dart';

import 'corner_room.dart';

// Results fit up to 4 players. Postotak, Skala, Fora and Jeka have a full-width score row at the foot: no room (joinCornerFits).

List<PlayerInfo> _players(int n) => [for (var i = 0; i < n; i++) PlayerInfo(i, n > 8 ? 'Igrac$i' : 'Igrac wwwwwwww$i', i, true, 10 - i % 5, character: characterIds[i % characterIds.length])];

Widget _results(int n) {
  final ps = _players(n);
  return EffectLayer(
    child: ResultsScreen(
      placements: [for (var i = 0; i < n; i++) Placement(i, i + 1, 8000 - i * 50, n - i)],
      players: ps,
      label: Strings.gameQuiz('World Flags'),
    ),
  );
}

/// One scene = every widget the corner touches, at both sizes; all in one expect so every scene runs.
Future<void> _scene(WidgetTester t, Map<String, Widget> scenes) async {
  await t.runAsync(loadFonts);
  final found = <String>[];
  for (final e in scenes.entries) {
    found.addAll((await coveredByCorner(t, e.value)).map((l) => '[${e.key}] $l'));
  }
  expect(found, isEmpty, reason: 'the join corner covers play:\n${found.join('\n')}');
}

void main() {
  setUpAll(() => TestWidgetsFlutterBinding.ensureInitialized());

  test('Results fit up to 4; Postotak and Skala never', () {
    expect(joinCornerFits(Phase.results, 4), isTrue);
    expect(joinCornerFits(Phase.results, 5), isFalse);
    expect(joinCornerFits(Phase.postotak, 3), isFalse);
    expect(joinCornerFits(Phase.skala, 3), isFalse);
  });

  for (final n in [3, 4]) {
    testWidgets('Results: $n players', (t) => _scene(t, {'$n': _results(n)}));
  }
}
