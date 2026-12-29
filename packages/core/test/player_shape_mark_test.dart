import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The real extent of the outline (Path.getBounds is loose for arcs).
Rect _outline(Path path) {
  var r = Rect.zero;
  var first = true;
  for (final m in path.computeMetrics()) {
    for (var d = 0.0; d <= m.length; d += 0.5) {
      final p = m.getTangentForOffset(d)!.position;
      r = first ? Rect.fromPoints(p, p) : r.expandToInclude(Rect.fromPoints(p, p));
      first = false;
    }
  }
  return r;
}

void main() {
  test('every player shape has a path inside its box', () {
    for (final name in playerShapes) {
      final b = _outline(playerShapePath(name, 100));
      expect(b.width, greaterThan(40), reason: name);
      expect(b.height, greaterThan(40), reason: name);
      expect(Rect.fromLTWH(-1, -1, 102, 102).contains(b.topLeft) && Rect.fromLTWH(-1, -1, 102, 102).contains(b.bottomRight), isTrue,
          reason: '$name $b');
    }
  });

  test('the path scales with the size', () {
    final big = _outline(playerShapePath('srce', 200)), small = _outline(playerShapePath('srce', 100));
    expect(big.width, closeTo(small.width * 2, 0.5));
  });

  test('an unknown shape throws', () {
    expect(() => playerShapePath('krug', 10), throwsArgumentError);
  });

  testWidgets('the mark and the badge draw', (t) async {
    await t.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(children: const [
        SizedBox(width: 100, height: 100),
        ShapeBadge(shape: 'munja', color: Color(0xFFFF7A2F), size: 100),
        PlayerShapeMark('kap', 40, Color(0xFFF5E94B), outline: Color(0xFF14141E)),
      ]),
    ));
    expect(find.byType(PlayerShapeMark), findsNWidgets(2));
  });

  testWidgets('PlayerFace: badge from 40 px, shape alone without a character, nothing for a stray colour', (t) async {
    Widget host(Widget w) => Directionality(textDirection: TextDirection.ltr, child: Center(child: w));
    await t.pumpWidget(host(PlayerFace('fox', 40, playerColors[3])));
    expect(find.byType(ShapeBadge), findsOneWidget);
    await t.pumpWidget(host(PlayerFace('fox', 30, playerColors[3])));
    expect(find.byType(ShapeBadge), findsNothing);
    await t.pumpWidget(host(PlayerFace('', 40, playerColors[3])));
    expect(t.widget<PlayerShapeMark>(find.byType(PlayerShapeMark)).name, playerShape(3));
    await t.pumpWidget(host(const PlayerFace('fox', 40, Color(0xFF123456))));
    expect(find.byType(ShapeBadge), findsNothing);
  });

  testWidgets('paintPlayerShape draws the shape in the colour, outline first', (t) async {
    await t.pumpWidget(CustomPaint(
      painter: _Probe(),
      size: const Size(50, 50),
    ));
    expect(
        find.byType(CustomPaint).first,
        paints
          ..path(color: const Color(0xFF14141E))
          ..path(color: const Color(0xFFFF4D6D)));
    expect(playerShapeOfColor(playerColors[4]), playerShape(4));
    expect(playerShapeOfColor(const Color(0xFF123456)), isNull);
  });
}

class _Probe extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) =>
      paintPlayerShape(canvas, 'kap', const Offset(5, 5), 40, const Color(0xFFFF4D6D), outline: const Color(0xFF14141E));
  @override
  bool shouldRepaint(_Probe old) => false;
}
