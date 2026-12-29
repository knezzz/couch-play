import 'package:flutter_test/flutter_test.dart';

import 'corner_room.dart';
import 'join_corner_room_test.dart' show quiz;

/// The Quiz has no corner; its address is a line in the header (asking) and the label row (reveal).
void main() {
  testWidgets('Quiz: the address line clears everything, every state', (t) async {
    await t.runAsync(loadFonts);
    final found = <String>[];
    for (final n in [4, 8, 16]) {
      for (final picture in [true, false]) {
        for (final correct in [null, 1]) {
          for (final l in await lineProblems(t, quiz(players: n, correct: correct, picture: picture))) {
            found.add('[$n players, ${picture ? 'picture' : 'text'}, ${correct == null ? 'asking' : 'reveal'}] $l');
          }
        }
      }
    }
    expect(found, isEmpty, reason: found.join('\n'));
  });
}
