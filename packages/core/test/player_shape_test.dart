import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('slots get the shapes of board UiShapeTable, in order', () {
    expect([for (var i = 0; i < 16; i++) playerShape(i)], [
      'zvijezda', 'šesterokut', 'srce', 'križ', 'peterokut', 'mjesec', 'kap', 'munja', //
      'križ', 'peterokut', 'mjesec', 'kap', 'munja', 'zvijezda', 'šesterokut', 'srce', //
    ]);
  });

  test('each shape is used twice, and look-alike colours (board 2/10, 3/11, 5/13) differ', () {
    for (final s in playerShapes) {
      expect([for (var i = 0; i < 16; i++) playerShape(i)].where((x) => x == s).length, 2, reason: s);
    }
    for (final (a, b) in [(2, 10), (3, 11), (5, 13)]) {
      expect(playerShape(a - 1), isNot(playerShape(b - 1)));
    }
  });

  test('no player shape is a quiz tile shape', () {
    expect(playerShapes.toSet().intersection({'krug', 'kvadrat', 'trokut', 'romb'}), isEmpty);
  });
}
