import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/session/session.dart' show Phase;
import 'package:tv/ui/join_corner.dart';
import 'package:tv/ui/uljez/uljez_screen.dart';

import 'corner_room.dart';

/// Uljez: the join corner leaves play alone at every stage up to 4 players. Vukodlak and Objasni have no
/// room under it (see joinCornerFits).

Future<void> scene(WidgetTester t, String what, List<Widget> Function() screens) async {
  await t.runAsync(loadFonts);
  final found = <String>[];
  var i = 0;
  for (final s in screens()) {
    for (final line in await coveredByCorner(t, s)) {
      found.add('[#$i] $line');
    }
    i++;
  }
  expect(found, isEmpty, reason: '$what: the join corner covers play:\n${found.join('\n')}');
}

// ---------- Uljez ----------

List<UljezSeat> seats(int n, {int? turn, Set<int> done = const {}, Set<int> impostors = const {}, Set<int> out = const {}, bool votes = false}) => [
      for (var i = 0; i < n; i++)
        UljezSeat(
          id: i + 1,
          name: n > 8 ? 'Igrac${i + 1}dugo' : 'Ime${i + 1}',
          colorIndex: i,
          character: characterIds[i % characterIds.length],
          turn: turn == i + 1,
          done: done.contains(i + 1),
          impostor: impostors.contains(i + 1),
          out: out.contains(i + 1),
          voters: votes && i + 1 == 3 ? [for (var v = 1; v <= n; v++) if (v != 3) v] : const [],
        ),
    ];

void main() {
  setUpAll(() => TestWidgetsFlutterBinding.ensureInitialized());

  test('Uljez fits up to 4; Vukodlak and Objasni never', () {
    expect(joinCornerFits(Phase.uljez, 4), isTrue);
    expect(joinCornerFits(Phase.uljez, 5), isFalse);
    expect(joinCornerFits(Phase.wolf, 5), isFalse);
    expect(joinCornerFits(Phase.objasni, 4), isFalse);
  });

  for (final n in [3, 4]) {
    testWidgets('Uljez clue turn, $n players', (t) => scene(t, 'Uljez clue $n', () => [
          UljezScreen(seats: seats(n, turn: 3, done: {1, 2}), kicker: 'RUNDA 2 · TRAGOVI', headline: 'Ime3, reci trag.', clockLabel: 'Idemo glasati', clock: '2 od $n', hint: 'Ne reci riječ, samo trag.'),
        ]));
    testWidgets('Uljez vote, $n players', (t) => scene(t, 'Uljez vote $n', () => [
          UljezScreen(seats: seats(n, done: {for (var i = 1; i <= n; i++) i}), kicker: 'GLASANJE', headline: 'Tko je uljez?', clockLabel: 'Glasalo: 3 od $n'),
        ]));
    testWidgets('Uljez vote result (caught, guess) and not-impostor, $n players', (t) => scene(t, 'Uljez result $n', () => [
          UljezScreen(seats: seats(n, impostors: {3}, votes: true), kicker: 'KRAJ RUNDE', headline: 'Ime3 je uljez!', clockLabel: 'Ime3 pogađa riječ', showVotes: true),
          UljezScreen(seats: seats(n, out: {3}, votes: true), kicker: 'KRAJ RUNDE', headline: 'Ime3 nije uljez', showVotes: true),
          UljezScreen(seats: seats(n, votes: true), kicker: 'KRAJ RUNDE', headline: 'Nitko nije ispao', showVotes: true),
        ]));
    testWidgets('Uljez end with both words, $n players', (t) => scene(t, 'Uljez end $n', () => [
          UljezScreen(seats: seats(n, impostors: {3}), kicker: 'KRAJ', headline: 'Selo pobjeđuje!', villageWord: 'Spužva Bob i drugovi', impostorWord: 'Pikachu iz Pokemona'),
        ]));
  }
}
