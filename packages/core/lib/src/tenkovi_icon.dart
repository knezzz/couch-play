import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'tenkovi.dart';

// The Tenkovi weapon icons (boards TenkoviWeaponIcons and TenkoviWeaponIcons2): one ink
// colour on a 28 x 28 grid, with a few cut-outs in the tile's colour. One drawing for the
// phone's offer cards and the TV's volley names.

/// The rarity colours (board TenkoviWeaponIcons2): border, glow and the TV name.
const tenkoviRarityColors = {
  TenkoviRarity.common: Color(0xFFB8B8C8),
  TenkoviRarity.rare: Color(0xFF3D8BFF),
  TenkoviRarity.epic: Color(0xFFB565FF),
  TenkoviRarity.legendary: Color(0xFFFFC83D),
};

/// One drawing step: fill or stroke an SVG path, a circle, an ellipse or a rounded box.
/// [cut] draws in the tile's colour instead of the ink; [dash] is an on/off pattern.
class _Op {
  const _Op(this.kind, this.v, {this.w = 0, this.cut = false, this.dash});
  final String kind; // f: fill path, s: stroke path, c: circle, o: ring, e: ellipse, r: rounded box
  final Object v; // the path's d, or the numbers of the shape
  final double w;
  final bool cut;
  final List<double>? dash;
}

_Op _f(String d, {bool cut = false}) => _Op('f', d, cut: cut);
_Op _s(String d, double w, {bool cut = false, List<double>? dash}) => _Op('s', d, w: w, cut: cut, dash: dash);
_Op _c(double x, double y, double r, {bool cut = false}) => _Op('c', [x, y, r], cut: cut);

const _ground = 'M1.5 26 H26.5';

final Map<TenkoviShell, List<_Op>> _icons = {
  TenkoviShell.grenade: [_c(5, 19, 4.2), _c(14, 14, 4.2), _c(23, 9, 4.2)], // a burst of 3
  TenkoviShell.heavy: [_c(13, 16, 11), _s('M19 7 L24 2', 3)],
  TenkoviShell.cluster: [_c(14, 6, 5), _c(6, 20, 5), _c(22, 20, 5)],
  TenkoviShell.bomblet: [_c(14, 14, 6)],
  TenkoviShell.digger: [_f('M6 3 H22 L14 26 Z'), _s('M9.6 9 H18.4 M11.4 14.6 H16.6', 2.4, cut: true)],
  TenkoviShell.dirt: [
    _f('M2 26 C2 14 8 10 14 10 C20 10 26 14 26 26 Z'),
    _c(14, 5.5, 3.6),
    const _Op('o', [14.0, 5.5, 3.6], w: 1.6, cut: true),
  ],
  TenkoviShell.bouncer: [
    _s('M2 22 C4.5 5 10 5 13 22 C14.8 13 18.2 13 20 22', 3),
    _c(24.4, 21.4, 3.4),
    _s('M1.5 26.5 H27', 2),
  ],
  TenkoviShell.roller: [
    _s('M2 11 L26 25', 3),
    _c(17.6, 13, 6.4),
    _s('M3 4 L8 6.8 M8 1.5 L12 3.8', 2.4),
  ],
  TenkoviShell.napalm: [
    _f('M14 1.5 C15 8 22 11 22 18 C22 23 18.5 26.5 14 26.5 C9.5 26.5 6 23 6 18 C6 13 10 11 11 6 C12 9 13 9.5 14 1.5 Z'),
    _f('M14 13 C16 16 18 17 18 20.4 C18 22.8 16.2 24.4 14 24.4 C11.8 24.4 10 22.8 10 20.4 C10 17 13 16 14 13 Z', cut: true),
  ],
  TenkoviShell.nuke: [
    _f('M2.5 13 C2.5 3 25.5 3 25.5 13 C25.5 16.4 21.4 16.4 19.2 15.2 L19.2 24 L8.8 24 L8.8 15.2 C6.6 16.4 2.5 16.4 2.5 13 Z'),
    _s('M5 26.5 H23', 2),
  ],
  TenkoviShell.homing: [
    _s('M3 25 C4 8 14 2 20 12', 3),
    _f('M22.6 16.3 L23.6 9.6 L16.4 14.2 Z'),
    const _Op('o', [22.0, 23.0, 3.6], w: 2.2),
    _c(22, 23, 1.2),
  ],
  TenkoviShell.firework: [
    _s('M18.5 14.9 L22.8 15.8 M16.5 17.8 L19 21.5 M13.1 18.5 L12.2 22.8 M10.2 16.5 L6.5 19 '
        'M9.5 13.1 L5.2 12.2 M11.5 10.2 L9 6.5 M14.9 9.5 L15.8 5.2 M17.8 11.5 L21.5 9', 2.6),
    for (final (x, y) in const [(26.0, 16.4), (20.7, 24.2), (11.6, 26.0), (3.8, 20.7), (2.0, 11.6), (7.3, 3.8), (16.4, 2.0), (24.2, 7.3)])
      _c(x, y, 1.7),
    _c(14, 14, 2.4),
  ],
  TenkoviShell.spark: [_c(14, 14, 4)],
  TenkoviShell.mine: [
    _f('M5 22 A9 9 0 0 1 23 22 Z'),
    _s('M14 8.5 V4 M7.6 11.6 L4.6 8.6 M20.4 11.6 L23.4 8.6', 2.6),
    _c(14, 17, 2.4, cut: true),
    _s('M2 25.5 H26', 2),
  ],
  TenkoviShell.airstrike: [
    for (final (x, y) in const [(5.5, 7.0), (14.0, 12.0), (22.5, 17.0)]) _Op('e', [x, y, 3.0, 4.4]),
    _s('M3.5 1.5 H7.5 M12 6.5 H16 M20.5 11.5 H24.5', 2),
    _s('M2 26 H26', 2),
  ],
  TenkoviShell.airbomb: [const _Op('e', [14.0, 14.0, 4.5, 7.0])],
  TenkoviShell.laser: [
    _s('M3 23 L22 8', 3.4),
    _c(3.6, 22.6, 3),
    _s('M24.5 6 L27 3.5 M24.5 10 L27.5 11 M20.5 4 L21.5 1', 2.2),
  ],
  TenkoviShell.shotgun: [
    _s('M3 25 L9 11 M3 25 L16 14.5 M3 25 L18 22', 2.2, dash: const [2.5, 2.5]),
    _c(10.5, 6.5, 3.6),
    _c(20.5, 11, 3.6),
    _c(23, 21.5, 3.6),
  ],
  TenkoviShell.drill: [
    const _Op('r', [9.0, 1.5, 10.0, 7.0, 2.0]),
    _f('M8 10 H20 L14 26.5 Z'),
    _s('M9.8 13.5 L18 11.6 M11 17.5 L17 16 M12.2 21.5 L15.8 20.6', 1.8, cut: true),
    _s('M1.5 18 H6 M22 18 H26.5', 2),
  ],
  TenkoviShell.sticky: [
    _c(14, 11.5, 8),
    _s('M19 4.5 L22.5 1.2', 2.6),
    _f('M3 23.5 C6 23.5 7 18.5 10 18.5 C12 18.5 12.5 21 14 21 C15.5 21 16 18.5 18 18.5 C21 18.5 22 23.5 25 23.5 Z'),
    _s(_ground, 2),
  ],
  TenkoviShell.teleport: [
    const _Op('o', [7.0, 18.0, 5.0], w: 2.2, dash: [2.6, 2.2]),
    _c(21, 18, 5),
    _s('M7 10 C9 3 19 3 21 9.5', 2.6),
    _f('M23.5 6.5 L21.5 11 L17.6 8 Z'),
    _s(_ground, 2),
  ],
  TenkoviShell.shield: [
    _f('M14 1.5 L24.5 5.5 V13 C24.5 19.5 20 24 14 26.5 C8 24 3.5 19.5 3.5 13 V5.5 Z'),
    _s('M14 6 V22', 2.4, cut: true),
  ],
  TenkoviShell.repair: [
    const _Op('r', [2.0, 2.0, 24.0, 24.0, 7.0]),
    _s('M14 7.5 V20.5 M7.5 14 H20.5', 4, cut: true),
  ],
};

final _paths = <String, Path>{};

/// An SVG path's d, absolute M L H V C A Z only (all the icons use).
Path _path(String d) => _paths.putIfAbsent(d, () {
      final tok = RegExp(r'[MLHVCAZ]|-?\d*\.?\d+').allMatches(d).map((m) => m[0]!).toList();
      final p = Path();
      var i = 0, cmd = 'M';
      double x = 0, y = 0;
      double n() => double.parse(tok[i++]);
      while (i < tok.length) {
        if (RegExp('[A-Z]').hasMatch(tok[i])) cmd = tok[i++];
        switch (cmd) {
          case 'M':
            p.moveTo(x = n(), y = n());
            cmd = 'L'; // more pairs after an M are lines
          case 'L':
            p.lineTo(x = n(), y = n());
          case 'H':
            p.lineTo(x = n(), y);
          case 'V':
            p.lineTo(x, y = n());
          case 'C':
            final (a, b, c, e) = (n(), n(), n(), n());
            p.cubicTo(a, b, c, e, x = n(), y = n());
          case 'A':
            final (rx, ry) = (n(), n());
            n(); // rotation: none in the icons
            final large = n() != 0, sweep = n() != 0;
            p.arcToPoint(Offset(x = n(), y = n()), radius: Radius.elliptical(rx, ry), largeArc: large, clockwise: sweep);
          case 'Z':
            p.close();
        }
      }
      return p;
    });

Path _dashed(Path src, List<double> on) {
  final out = Path();
  for (final m in src.computeMetrics()) {
    var d = 0.0, k = 0;
    while (d < m.length) {
      final len = on[k % on.length];
      if (k.isEven) out.addPath(m.extractPath(d, d + len), Offset.zero);
      d += len;
      k++;
    }
  }
  return out;
}

final _fill = Paint();
final _line = Paint()
  ..style = PaintingStyle.stroke
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

/// [shell]'s icon on [canvas], [size] px square with its top left at [at]: [ink] for the
/// drawing, [cut] (the tile's colour) for the cut-outs.
void paintTenkoviIcon(Canvas canvas, TenkoviShell shell, Offset at, double size, Color ink, Color cut) {
  canvas.save();
  canvas.translate(at.dx, at.dy);
  canvas.scale(size / 28);
  for (final op in _icons[shell]!) {
    final col = op.cut ? cut : ink;
    final v = op.v;
    switch (op.kind) {
      case 'f':
        canvas.drawPath(_path(v as String), _fill..color = col);
      case 's':
        final p = _path(v as String);
        canvas.drawPath(op.dash == null ? p : _dashed(p, op.dash!), _line
          ..color = col
          ..strokeWidth = op.w);
      case 'c':
        final g = v as List<double>;
        canvas.drawCircle(Offset(g[0], g[1]), g[2], _fill..color = col);
      case 'o':
        final g = v as List<double>;
        final circle = Path()..addOval(Rect.fromCircle(center: Offset(g[0], g[1]), radius: g[2]));
        canvas.drawPath(op.dash == null ? circle : _dashed(circle, op.dash!), _line
          ..color = col
          ..strokeWidth = op.w);
      case 'e':
        final g = v as List<double>;
        canvas.drawOval(Rect.fromCenter(center: Offset(g[0], g[1]), width: g[2] * 2, height: g[3] * 2), _fill..color = col);
      case 'r':
        final g = v as List<double>;
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(g[0], g[1], g[2], g[3]), Radius.circular(g[4])), _fill..color = col);
    }
  }
  canvas.restore();
}

/// A recorded icon, for a painter that draws the same one every frame (the TV).
ui.Picture recordTenkoviIcon(TenkoviShell shell, double size, Color ink, Color cut) {
  final rec = ui.PictureRecorder();
  paintTenkoviIcon(Canvas(rec), shell, Offset.zero, size, ink, cut);
  return rec.endRecording();
}

/// The icon as a widget (the phone's cards).
class TenkoviIcon extends StatelessWidget {
  const TenkoviIcon(this.shell, {required this.size, required this.ink, required this.cut, super.key});
  final TenkoviShell shell;
  final double size;
  final Color ink, cut;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _IconPainter(shell, ink, cut));
}

class _IconPainter extends CustomPainter {
  const _IconPainter(this.shell, this.ink, this.cut);
  final TenkoviShell shell;
  final Color ink, cut;

  @override
  void paint(Canvas canvas, Size size) => paintTenkoviIcon(canvas, shell, Offset.zero, size.width, ink, cut);

  @override
  bool shouldRepaint(_IconPainter old) => old.shell != shell || old.ink != ink || old.cut != cut;
}
