import 'package:flutter/widgets.dart';

import 'character_face.dart';
import 'palette.dart';

/// The 8 player shapes of board UiShapes, in its 100 x 100 box. Painted, not
/// typed (no symbol fonts on a TV). [name] is one of [playerShapes].
Path playerShapePath(String name, double size) {
  final k = size / 100;
  Path poly(List<double> xy) {
    final p = Path()..moveTo(xy[0] * k, xy[1] * k);
    for (var i = 2; i < xy.length; i += 2) {
      p.lineTo(xy[i] * k, xy[i + 1] * k);
    }
    return p..close();
  }

  Offset o(double x, double y) => Offset(x * k, y * k);
  switch (name) {
    case 'zvijezda':
      return poly([50, 8, 61.8, 37.8, 93.7, 39.8, 69, 60.2, 77, 91.2, 50, 74, 23, 91.2, 31, 60.2, 6.3, 39.8, 38.2, 37.8]);
    case 'šesterokut':
      return poly([88.1, 72, 50, 94, 11.9, 72, 11.9, 28, 50, 6, 88.1, 28]);
    case 'srce':
      return Path()
        ..moveTo(50 * k, 88 * k)
        ..cubicTo(10 * k, 58 * k, 6 * k, 36 * k, 22 * k, 22 * k)
        ..cubicTo(34 * k, 12 * k, 46 * k, 20 * k, 50 * k, 30 * k)
        ..cubicTo(54 * k, 20 * k, 66 * k, 12 * k, 78 * k, 22 * k)
        ..cubicTo(94 * k, 36 * k, 90 * k, 58 * k, 50 * k, 88 * k)
        ..close();
    case 'križ':
      return poly([36, 8, 64, 8, 64, 36, 92, 36, 92, 64, 64, 64, 64, 92, 36, 92, 36, 64, 8, 64, 8, 36, 36, 36]);
    case 'peterokut':
      return poly([50, 10, 91.8, 40.4, 75.9, 89.6, 24.1, 89.6, 8.2, 40.4]);
    case 'mjesec': // SVG sweep 1 = clockwise
      return Path()
        ..moveTo(64 * k, 8 * k)
        ..arcToPoint(o(92, 66), radius: Radius.circular(44 * k), largeArc: true, clockwise: false)
        ..arcToPoint(o(64, 8), radius: Radius.circular(34 * k), clockwise: true)
        ..close();
    case 'kap':
      return Path()
        ..moveTo(50 * k, 6 * k)
        ..cubicTo(50 * k, 6 * k, 20 * k, 42 * k, 20 * k, 64 * k)
        ..arcToPoint(o(80, 64), radius: Radius.circular(30 * k), clockwise: false)
        ..cubicTo(80 * k, 42 * k, 50 * k, 6 * k, 50 * k, 6 * k)
        ..close();
    case 'munja':
      return poly([60, 4, 20, 56, 46, 56, 36, 96, 80, 40, 54, 40]);
  }
  throw ArgumentError('no such player shape: $name');
}

/// Draws [name]'s shape with its top-left at [at] on a canvas (for painters that
/// bake a label), the same drawing as [PlayerShapeMark]. A colour that is not a
/// player colour draws nothing: use [playerShapeOfColor] to tell.
void paintPlayerShape(Canvas canvas, String name, Offset at, double size, Color color, {Color? outline}) {
  final path = playerShapePath(name, size).shift(at);
  if (outline != null) {
    canvas.drawPath(
        path,
        Paint()
          ..color = outline
          ..style = PaintingStyle.stroke
          ..strokeWidth = size * 0.1
          ..strokeJoin = StrokeJoin.round);
  }
  canvas.drawPath(path, Paint()..color = color);
}

/// The shape of a player colour (null if [color] is not one of [playerColors]).
String? playerShapeOfColor(Color color) {
  final i = playerColors.indexOf(color);
  return i < 0 ? null : playerShape(i);
}

/// A player's shape in the player's colour. [outline] draws a dark rim (the
/// board's "Igrači 1-16" look) so it reads on a light background.
class PlayerShapeMark extends StatelessWidget {
  const PlayerShapeMark(this.name, this.size, this.color, {super.key, this.outline});
  final String name;
  final double size;
  final Color color;
  final Color? outline;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _ShapePainter(name, color, outline));
}

class _ShapePainter extends CustomPainter {
  _ShapePainter(this.name, this.color, this.outline);
  final String name;
  final Color color;
  final Color? outline;

  @override
  void paint(Canvas canvas, Size s) {
    final path = playerShapePath(name, s.width);
    if (outline != null) {
      canvas.drawPath(
          path,
          Paint()
            ..color = outline!
            ..style = PaintingStyle.stroke
            ..strokeWidth = s.width * 0.1
            ..strokeJoin = StrokeJoin.round);
    }
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_ShapePainter old) => old.name != name || old.color != color || old.outline != outline;
}

/// The badge on a character (board UiShapes, "Značka na liku"): a dark disc
/// with a light rim in the bottom-right corner of the [size] x [size] face,
/// the player's shape inside. The badge is 46 % of the face; it hangs a little
/// outside it, as drawn, so give the parent room (or [Clip.none]).
class ShapeBadge extends StatelessWidget {
  const ShapeBadge({super.key, required this.shape, required this.color, required this.size});
  final String shape;
  final Color color;

  /// The face's size, not the badge's.
  final double size;

  @override
  Widget build(BuildContext context) {
    final d = size * 0.46;
    return Positioned(
      right: -size * 0.057,
      bottom: -size * 0.057,
      child: Container(
        width: d,
        height: d,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF14141E),
          border: Border.all(color: const Color(0xFFF4F4F8), width: (size * 0.028).clamp(1.5, 4)),
        ),
        child: PlayerShapeMark(shape, d * 0.69, color),
      ),
    );
  }
}

/// A player's character with the shape badge on it (board UiShapesPhone: a 40 px
/// face carries an 18 px badge). Without a character the shape stands in for
/// the old colour dot. A colour that is not a player colour gets no shape.
class PlayerFace extends StatelessWidget {
  const PlayerFace(this.character, this.size, this.color, {super.key, this.badgeMin = 40});
  final String character;
  final double size;
  final Color color;

  /// Faces smaller than this carry no badge.
  final double badgeMin;

  @override
  Widget build(BuildContext context) {
    final i = playerColors.indexOf(color);
    final shape = i < 0 ? null : playerShape(i);
    if (character.isEmpty) {
      return SizedBox(
        width: size,
        height: size,
        child: Center(
          child: shape == null
              ? Container(width: size * 0.6, height: size * 0.6, decoration: BoxDecoration(color: color, shape: BoxShape.circle))
              : PlayerShapeMark(shape, size * 0.7, color),
        ),
      );
    }
    final face = CharacterFace(character, size, color);
    if (shape == null || size < badgeMin) return face;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(clipBehavior: Clip.none, children: [face, ShapeBadge(shape: shape, color: color, size: size)]),
    );
  }
}
