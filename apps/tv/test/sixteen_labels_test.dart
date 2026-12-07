import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:tv/ui/curve/curve_game.dart';
import 'package:tv/ui/tenkovi/tenkovi_view.dart';

/// Task 63: with 16 on the field the name labels stay off each other.
void main() {
  test('Curve countdown: a name pill avoids the pills already placed', () {
    Rect place(List<Rect> taken) => CurveGame.nameRect(500, 500, 0, 5, 240, 68, 1600, 900, taken: taken);
    final first = place(const []);
    final second = place([first]);
    expect(second.overlaps(first), isFalse);
  });

  test('Tenkovi: a name steps up past the names and bars in its way', () {
    const a = Rect.fromLTWH(100, 500, 200, 40);
    const b = Rect.fromLTWH(180, 510, 200, 40);
    const far = Rect.fromLTWH(900, 500, 200, 40);
    final placed = tenkoviNameSpots(const [a, b, far], const []);
    expect(placed[0], a);
    expect(placed[1].overlaps(placed[0]), isFalse);
    expect(placed[1].left, b.left, reason: 'straight up, still over its tank');
    expect(placed[1].bottom, lessThanOrEqualTo(b.bottom));
    expect(placed[2], far);
    expect(tenkoviNameSpots(const [far], const [far]).single.overlaps(far), isFalse, reason: 'bars count too');
  });
}
