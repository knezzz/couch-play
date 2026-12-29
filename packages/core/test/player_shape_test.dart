import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('colour + shape is unique for all 16 players', () {
    final pairs = {for (var i = 0; i < playerColors.length; i++) '${playerColors[i]}/${playerShape(i)}'};
    expect(pairs.length, 16);
    expect(playerShapes.length, 8);
  });

  test('a slot always gets the same shape, so a rejoin keeps it', () {
    expect(playerShape(3), playerShape(3));
    expect(playerShape(0), 'krug');
    expect(playerShape(8), playerShape(0));
  });
}
