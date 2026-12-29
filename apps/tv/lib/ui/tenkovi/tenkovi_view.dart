import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../session/tenkovi_match.dart';
import '../../strings.dart';
import '../curve/curve_game.dart';
import '../curve/name_strip.dart';
import '../curve/winner_banner.dart';
import '../tv_theme.dart';
import 'tenkovi_text.dart';

/// Tenkovi on the TV (boards TenkoviTvAim, TenkoviTvVolley, TenkoviTvMaps,
/// TenkoviTvWinner): hills across the full width, tanks, and the volley.
///
/// PRIVACY: before the volley this reads only [TenkoviTvMatch.ready] and
/// [TenkoviTvMatch.round]'s public state. Tanks are drawn with no barrel while
/// players aim; a barrel is drawn only for a volley that has already fired
/// ([TenkoviTvMatch.volleyAims] is empty until then), and shells appear only
/// once fired.
///
/// PERFORMANCE: what costs the GPU most is made into pixels once and stamped each
/// frame ([_bake]): the sky and ground (again only when a crater changes
/// [TenkoviRound.terrainVersion]), and the names and damage numbers, whose blurred
/// shadows were a blur pass each, every frame. No per-frame text layout (names are
/// laid out once per round) and no per-frame Path building (trails grow one Path
/// per shell).
class TenkoviView extends StatefulWidget {
  const TenkoviView({required this.match, required this.players, this.joinAddress, super.key});
  final TenkoviTvMatch match;
  final List<PlayerInfo> players;

  /// "192.168.1.5:8080": shown small in the top bar between the wind and the status, off the field
  /// (board UiJoinCornerCurve's address-only line).
  final String? joinAddress;

  @override
  State<TenkoviView> createState() => _TenkoviViewState();
}

/// [draw] kept as pixels, [scale] of them per scene unit: the screen's own resolution.
@visibleForTesting
ui.Image tenkoviBake(Size size, double scale, void Function(Canvas) draw) {
  final rec = ui.PictureRecorder();
  draw(Canvas(rec)..scale(scale));
  final picture = rec.endRecording();
  // round, not ceil: a float hair over a whole size would add a pixel and resample the lot.
  final image = picture.toImageSync((size.width * scale).round(), (size.height * scale).round());
  picture.dispose();
  return image;
}

@visibleForTesting
void tenkoviStamp(Canvas canvas, ui.Image image, Offset at, double scale, Paint paint) {
  final w = image.width.toDouble(), h = image.height.toDouble();
  // On a whole screen pixel, or the letters are spread over two and go soft.
  final x = (at.dx * scale).roundToDouble() / scale, y = (at.dy * scale).roundToDouble() / scale;
  canvas.drawImageRect(image, Rect.fromLTWH(0, 0, w, h), Rect.fromLTWH(x, y, w / scale, h / scale), paint..filterQuality = FilterQuality.low);
}

/// Room round a text for its shadow (offset 2, blur 6).
const _margin = 16.0;

ui.Image _bakeText(TextPainter tp, double scale) =>
    tenkoviBake(Size(tp.width + 2 * _margin, tp.height + 2 * _margin), scale, (c) => tp.paint(c, const Offset(_margin, _margin)));

/// A tank's name with the player's shape in front of it (board UiShapes: the shape
/// stands where the colour was); [shape] null draws the bare name.
ui.Image _bakeName(TextPainter tp, double scale, String? shape, Color color) {
  final lead = _shapeLead(shape);
  return tenkoviBake(Size(tp.width + lead + 2 * _margin, tp.height + 2 * _margin), scale, (c) {
    if (shape != null) paintPlayerShape(c, shape, Offset(_margin, _margin + (tp.height - _nameShape) / 2), _nameShape, color);
    tp.paint(c, Offset(_margin + lead, _margin));
  });
}

const _nameShape = 28.0;
double _shapeLead(String? shape) => shape == null ? 0 : _nameShape + 6;

class _Blast {
  _Blast(this.x, this.y, this.r);
  final double x, y, r;
  double age = 0; // seconds
}

/// A damage number (or a Popravak's +50) over a tank: laid out once when it lands.
class _Pop {
  _Pop(this.id, String text, Color color)
    : tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontSize: 40,
            fontWeight: FontWeight.w900,
            color: color,
            shadows: const [
              Shadow(
                offset: Offset(0, 2),
                blurRadius: 6,
                color: Color(0xCC000000),
              ),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
  final int id;
  final TextPainter tp;
  ui.Image? image;
  double age = 0; // seconds
}

/// A shooter's weapon in the volley (board TenkoviTvVolleyNames): its icon and name in
/// the rarity colour on a dark pill, with a glow for epic and legendary.
class _Label {
  _Label(TenkoviShell shell)
    : rarity = Tenkovi.rarity(shell),
      color = tenkoviRarityColors[Tenkovi.rarity(shell)]!,
      icon = recordTenkoviIcon(shell, 33, tenkoviRarityColors[Tenkovi.rarity(shell)]!, const Color(0xFF14141E)),
      tp = TextPainter(
        text: TextSpan(
          text: TenkoviText.shellName(shell),
          style: TextStyle(fontSize: 33, fontWeight: FontWeight.w900, color: tenkoviRarityColors[Tenkovi.rarity(shell)]!),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
  final TenkoviRarity rarity;
  final Color color;
  final ui.Picture icon;
  final TextPainter tp;
  double get width => 14 + 33 + 8 + tp.width + 16;
  static const height = 50.0;

  void dispose() => icon.dispose();
}

/// One tank as the board draws it: a hull with tracks and a turret in the
/// player's colour, 80 wide (96 px at 1080p), its base at the origin.
/// Where the tank names go: each where it is [wanted], moved straight up while it covers a name
/// placed before it or one of the [bars].
List<Rect> tenkoviNameSpots(List<Rect> wanted, List<Rect> bars) {
  final taken = [...bars];
  return [
    for (var r in wanted)
      () {
        for (var hit = taken.where(r.overlaps).firstOrNull; hit != null; hit = taken.where(r.overlaps).firstOrNull) {
          r = r.shift(Offset(0, hit.top - r.bottom));
        }
        taken.add(r);
        return r;
      }(),
  ];
}

ui.Picture _recordTank(Color color) {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  c.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(-40, -15, 80, 15),
      const Radius.circular(7.5),
    ),
    Paint()..color = const Color(0xFF262636),
  );
  final wheel = Paint()..color = const Color(0xFF3A3A4C);
  for (final wx in const [-25.0, -8.3, 8.3, 25.0]) {
    c.drawCircle(Offset(wx, -7.5), 5.8, wheel);
  }
  final turret = Path()
    ..moveTo(-35, -15)
    ..lineTo(-25, -35)
    ..lineTo(25, -35)
    ..lineTo(35, -15)
    ..close();
  c.drawPath(turret, Paint()..color = color);
  c.drawPath(
    turret,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = const Color(0x4D14141E),
  );
  return rec.endRecording();
}

class _Trail {
  _Trail(this.color);
  final Color color;
  final path = Path();
  final dots = <Offset>[];
  bool started = false;
  int frames = 0;
}

/// Wind you can see (boards TenkoviTvWindEarthWeak/Strong, TenkoviTvWindMarsWeak/Strong):
/// things drift across the sky with the coming turn's wind, more and faster when it is
/// stronger. Zemlja: clouds and streaks, plus leaves when strong; Mars: dust specks and
/// streaks, plus a haze band when strong; Mjesec has no wind. At the strongest that is 6
/// clouds + 24 streaks + 10 leaves on Zemlja, 50 specks + 20 streaks + 1 band on Mars,
/// drawn in a few batched calls (points and lines), no blur.
class _Wind {
  _Wind(this.map, this.wind) {
    final rnd = Random(wind * 31 + map.index);
    final f = wind.abs() / (map == TenkoviMap.earth ? 5 : 10);
    double r(double a, double b) => a + rnd.nextDouble() * (b - a);
    if (map == TenkoviMap.earth) {
      clouds = [for (var i = 0; i < 2 + (4 * f).round(); i++) (r(0, 1600), r(70, 300), r(0.8, 1.4))];
      streaks = [for (var i = 0; i < (24 * f).round(); i++) (r(0, 1600), r(100, 520), r(0.8, 1.2))];
      leaves = wind.abs() >= 4 ? [for (var i = 0; i < (10 * f).round(); i++) (r(0, 1600), r(50, 220), r(0.8, 1.2))] : const [];
      _streakLen = 40 + 16 * wind.abs().toDouble();
    } else {
      specks = [for (var i = 0; i < (50 * f).round(); i++) (r(0, 1600), r(100, 720), r(0.7, 1.3))];
      streaks = [for (var i = 0; i < (20 * f).round(); i++) (r(0, 1600), r(200, 690), r(0.8, 1.2))];
      haze = f >= 0.8;
      _streakLen = 30 + 8 * wind.abs().toDouble();
    }
    _lines = Float32List(streaks.length * 4);
    _tails = Float32List(streaks.length * 4);
  }

  final TenkoviMap map;
  final int wind;
  List<(double, double, double)> clouds = const [], streaks = const [], leaves = const [], specks = const [];
  bool haze = false;
  late final double _streakLen;
  late final Float32List _lines, _tails;

  /// Particles in sight: what one frame draws (the board's budget).
  int get count => clouds.length + streaks.length + leaves.length + specks.length + (haze ? 1 : 0);

  static (double, double, double) _move((double, double, double) p, double dx) {
    var x = p.$1 + dx * p.$3;
    if (x > 1750) x -= 1900;
    if (x < -150) x += 1900;
    return (x, p.$2, p.$3);
  }

  void advance(double dt) {
    final s = wind.toDouble(); // signed: px/s scale
    for (var i = 0; i < clouds.length; i++) {
      clouds[i] = _move(clouds[i], s * 8 * dt);
    }
    for (var i = 0; i < streaks.length; i++) {
      streaks[i] = _move(streaks[i], s * 70 * dt);
    }
    for (var i = 0; i < leaves.length; i++) {
      leaves[i] = _move(leaves[i], s * 45 * dt);
    }
    for (var i = 0; i < specks.length; i++) {
      specks[i] = _move(specks[i], s * 45 * dt);
    }
  }

  static final _cloud = () {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    final p = Paint()..color = const Color(0x3DFFFFFF);
    c.drawOval(Rect.fromCenter(center: Offset.zero, width: 150, height: 56), p);
    c.drawOval(Rect.fromCenter(center: const Offset(-47, 8), width: 94, height: 44), p);
    c.drawOval(Rect.fromCenter(center: const Offset(50, 7), width: 104, height: 46), p);
    return rec.endRecording();
  }();
  static final _hazePaint = Paint()
    ..shader = ui.Gradient.linear(const Offset(0, 430), const Offset(0, 780), const [
      Color(0x00D9764F),
      Color(0x33D9764F),
      Color(0x00D9764F),
    ], const [0, 0.5, 1]);
  static final _head = Paint()
    ..strokeWidth = 3.5
    ..strokeCap = StrokeCap.round;
  static final _tail = Paint()
    ..strokeWidth = 3.5
    ..strokeCap = StrokeCap.round;
  static final _dots = Paint()..strokeCap = StrokeCap.round;
  static const _leafColors = [Color(0xFF8DBE5A), Color(0xFFC8A13A), Color(0xFF6D8F4E)];

  void paint(Canvas canvas, Float64List ground) {
    if (haze) canvas.drawRect(const Rect.fromLTWH(0, 430, 1600, 350), _hazePaint);
    for (final (x, y, k) in clouds) {
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(k, k * (wind.abs() >= 4 ? 0.8 : 1));
      canvas.drawPicture(_cloud);
      canvas.restore();
    }
    // A streak: a bright head toward where the wind blows, a fainter tail behind.
    final d = wind.sign.toDouble();
    for (var i = 0; i < streaks.length; i++) {
      final (x, y, _) = streaks[i];
      final mid = x - d * _streakLen * 0.45, end = x - d * _streakLen;
      _lines.setAll(i * 4, [x, y, mid, y]);
      _tails.setAll(i * 4, [mid, y, end, y]);
    }
    final col = map == TenkoviMap.earth ? const Color(0xFFFFFFFF) : const Color(0xFFF0B48C);
    final a = map == TenkoviMap.earth ? (wind.abs() >= 4 ? 0.45 : 0.32) : 0.45;
    canvas.drawRawPoints(ui.PointMode.lines, _lines, _head..color = col.withValues(alpha: a));
    canvas.drawRawPoints(ui.PointMode.lines, _tails, _tail..color = col.withValues(alpha: a * 0.4));
    if (specks.isNotEmpty) {
      canvas.drawPoints(
        ui.PointMode.points,
        [for (final (x, y, _) in specks) Offset(x, y)],
        _dots
          ..strokeWidth = 5
          ..color = const Color(0xFFF0B48C).withValues(alpha: haze ? 0.55 : 0.4),
      );
    }
    for (var c = 0; c < _leafColors.length; c++) {
      final pts = <Offset>[
        for (final (i, (x, dy, _)) in leaves.indexed)
          if (i % _leafColors.length == c) Offset(x, Tenkovi.h - ground[x.round().clamp(0, Tenkovi.w - 1)] - dy),
      ];
      if (pts.isNotEmpty) canvas.drawPoints(ui.PointMode.points, pts, _dots..strokeWidth = 9..color = _leafColors[c]);
    }
  }
}

/// Colors per map: sky top, sky horizon, far hills, ground, ground edge.
({Color sky0, Color sky1, Color far, Color ground, Color edge}) _palette(
  TenkoviMap m,
) => switch (m) {
  TenkoviMap.earth => (
    sky0: const Color(0xFF131A33),
    sky1: const Color(0xFF2E3F78),
    far: const Color(0xFF1F2B52),
    ground: const Color(0xFF4B3A32),
    edge: const Color(0xFF6D8F4E),
  ),
  TenkoviMap.moon => (
    sky0: const Color(0xFF03040A),
    sky1: const Color(0xFF0B0D1C),
    far: const Color(0xFF1A1B2A),
    ground: const Color(0xFF7C7C8A),
    edge: const Color(0xFFB8B8C8),
  ),
  TenkoviMap.mars => (
    sky0: const Color(0xFF2B1613),
    sky1: const Color(0xFF8C4A32),
    far: const Color(0xFF9A3E26),
    ground: const Color(0xFF6B3322),
    edge: const Color(0xFFD9764F),
  ),
};

class _TenkoviViewState extends State<TenkoviView>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _repaint = ValueNotifier<int>(0);
  Duration _last = Duration.zero;

  TenkoviRound? _round; // the round the cached pictures belong to
  int _terrainVersion = -1;
  ui.Picture? _ground;
  ui.Image? _groundImage;
  final _nameImages = <int, ui.Image>{};
  double _scale = 0; // screen pixels per scene unit, of the images
  final _names = <int, TextPainter>{};
  final _bodies =
      <
        int,
        ui.Picture
      >{}; // each tank (hull, tracks, turret), recorded once per round
  final _wrecks =
      <int, ui.Picture>{}; // the same in grey, for a tank that is out
  final _pops = <_Pop>[]; // damage numbers over a hit tank, fading
  final _trails = <TenkoviShot, _Trail>{};
  List<Offset> _oldDots = const []; // the faint dots of the last volley
  final _blasts = <_Blast>[];
  _Wind? _windFx;

  /// The volley's weapon names, one per shooter, laid out when it fires (never before).
  final _labels = <int, _Label>{};
  final _rings = <_Blast>[]; // a teleported tank's flash, from TkTeleport

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick); // started only while something moves
  }

  void _wake() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _ground?.dispose();
    for (final f in [..._bodies.values, ..._wrecks.values]) {
      f.dispose();
    }
    _clearImages();
    _clearPops();
    _clearLabels();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    final m = widget.match;
    var busy = _blasts.isNotEmpty || _pops.isNotEmpty;
    // The match flies the volley itself (so a pause or a hidden view cannot lose
    // it); the view only draws what is in the air, once a frame.
    if (m.stage == TenkoviStageTv.fly && !m.paused) {
      busy = true;
      _sampleTrails(m.round);
    }
    // The move phase draws the tanks driving every frame.
    if (m.stage == TenkoviStageTv.move && !m.paused) busy = true;
    final wind = _windOf(m);
    if (wind != null && !m.paused) {
      busy = true;
      wind.advance(min(dt, 0.1));
    }
    _drain(m);
    for (final b in [..._blasts, ..._rings]) {
      b.age += dt;
    }
    _blasts.removeWhere((b) => b.age > 0.6);
    _rings.removeWhere((b) => b.age > 0.8);
    for (final p in _pops) {
      p.age += dt;
    }
    _pops.removeWhere((p) {
      if (p.age <= 1.4) return false;
      p.image?.dispose();
      return true;
    });
    _repaint.value++;
    // Nothing moving, no wind, no blast left: stop asking for frames (the aim can last
    // minutes; on Mjesec, or with no wind, the TV is idle then).
    if (!busy && _blasts.isEmpty && _pops.isEmpty && _rings.isEmpty) _ticker.stop();
  }

  /// The wind to draw now, or null (Mjesec, no wind, or the round card is up).
  _Wind? _windOf(TenkoviTvMatch m) {
    final r = m.round;
    if (r.map == TenkoviMap.moon || r.wind == 0 || m.stage == TenkoviStageTv.end || m.stage == TenkoviStageTv.over) {
      return null;
    }
    final w = _windFx;
    if (w == null || w.map != r.map || w.wind != r.wind) _windFx = _Wind(r.map, r.wind);
    return _windFx;
  }

  void _sampleTrails(TenkoviRound r) {
    for (final p in r.projectiles) {
      if (p.wait > 0) continue; // a Granata's 2nd and 3rd shell, still in the barrel
      final t = _trails[p] ??= _Trail(_colorOf(p.owner));
      final y = Tenkovi.h - p.y;
      if (!t.started) {
        t.path.moveTo(p.x, y);
        t.started = true;
      } else {
        t.path.lineTo(p.x, y);
      }
      if (++t.frames % 3 == 0) t.dots.add(Offset(p.x, y));
    }
  }

  Color _colorOf(int id) {
    final p = widget.players.where((p) => p.id == id).firstOrNull;
    return playerColors[(p?.colorIndex ?? 0) % playerColors.length];
  }

  void _drain(TenkoviTvMatch m) {
    if (m.events.isEmpty) return;
    for (final e in m.events) {
      switch (e) {
        case TkFired(:final id, :final shell):
          // A new volley wipes the faint dots of the last one.
          if (_trails.isEmpty) _oldDots = const [];
          if (shell == TenkoviShell.repair) _pops.add(_Pop(id, TenkoviText.heal, const Color(0xFF3DDC84)));
          _labels.remove(id)?.dispose();
          _labels[id] = _Label(shell);
        case TkBlast(:final x, :final y, :final radius):
          _blasts.add(_Blast(x, y, radius));
        case TkTeleport(:final x, :final y):
          _rings.add(_Blast(x, y + 18, 70));
        case TkHurt(:final id, :final damage):
          _pops.add(_Pop(id, '−$damage', const Color(0xFFFF6B6B)));
        case TkVolleyDone():
          _oldDots = [for (final t in _trails.values) ...t.dots];
          _trails.clear();
          _clearLabels();
        default:
      }
    }
    m.events.clear();
  }

  /// The stamped pictures are made again when next painted.
  void _clearImages() {
    _groundImage?.dispose();
    _groundImage = null;
    for (final i in _nameImages.values) {
      i.dispose();
    }
    _nameImages.clear();
  }

  void _clearPops() {
    for (final p in _pops) {
      p.image?.dispose();
    }
    _pops.clear();
  }

  void _clearLabels() {
    for (final l in _labels.values) {
      l.dispose();
    }
    _labels.clear();
  }

  // --- cached layers ---

  void _ensureCaches(TenkoviTvMatch m) {
    final r = m.round;
    if (!identical(r, _round)) {
      _round = r;
      _terrainVersion = -1;
      _trails.clear();
      _oldDots = const [];
      _blasts.clear();
      _rings.clear();
      _clearPops();
      _clearImages();
      _names.clear();
      _clearLabels();
      for (final f in [..._bodies.values, ..._wrecks.values]) {
        f.dispose();
      }
      _bodies.clear();
      _wrecks.clear();
      for (final t in r.tanks) {
        final p = widget.players.where((p) => p.id == t.id).firstOrNull;
        final color = playerColors[(p?.colorIndex ?? 0) % playerColors.length];
        _bodies[t.id] = _recordTank(color);
        _wrecks[t.id] = _recordTank(const Color(0xFF55555F));
        _names[t.id] = TextPainter(
          text: TextSpan(
            text: p?.name ?? '',
            style: TextStyle(
              fontFamily: CurveGame.fontFamily,
              fontSize: 33,
              fontWeight: FontWeight.w700,
              color: playerColors[(p?.colorIndex ?? 0) % playerColors.length],
              shadows: const [
                Shadow(
                  offset: Offset(0, 2),
                  blurRadius: 6,
                  color: Color(0xB3000000),
                ),
              ],
            ),
          ),
          textDirection: TextDirection.ltr,
          maxLines: 1,
          ellipsis: '…',
        )..layout(maxWidth: 340); // the longest name (16 letters) whole
      }
    }
    _ensureGround(r);
  }

  /// Also called from paint: a crater mid-volley comes with no rebuild.
  void _ensureGround(TenkoviRound r) {
    if (_terrainVersion == r.terrainVersion) return;
    _terrainVersion = r.terrainVersion;
    _ground?.dispose();
    _ground = _paintGround(r);
    _groundImage?.dispose();
    _groundImage = null;
  }

  ui.Picture _paintGround(TenkoviRound r) {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    const w = 1600.0, h = 900.0;
    final pal = _palette(r.map);
    c.drawRect(
      const Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, const Offset(0, h * 0.75), [
          pal.sky0,
          pal.sky1,
        ]),
    );
    final rnd = Random(5);
    if (r.map != TenkoviMap.mars) {
      final star = Paint()
        ..color = Color.fromRGBO(
          255,
          255,
          255,
          r.map == TenkoviMap.moon ? 0.8 : 0.35,
        );
      for (var i = 0; i < (r.map == TenkoviMap.moon ? 70 : 18); i++) {
        c.drawCircle(
          Offset(rnd.nextDouble() * w, rnd.nextDouble() * 420),
          1.5 + rnd.nextDouble() * 1.3,
          star,
        );
      }
    } else {
      // The dust storm: a few long faint streaks.
      final dust = Paint()
        ..color = const Color(0x22FFC9A0)
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 26; i++) {
        final x = rnd.nextDouble() * w, y = 60 + rnd.nextDouble() * 520;
        c.drawLine(
          Offset(x, y),
          Offset(x + 90 + rnd.nextDouble() * 160, y + 8),
          dust,
        );
      }
    }
    if (r.map == TenkoviMap.moon) {
      // The Earth in the sky.
      c.drawCircle(
        const Offset(1250, 208),
        87,
        Paint()..color = const Color(0x245A9BFF),
      );
      c.drawCircle(
        const Offset(1250, 208),
        67,
        Paint()..color = const Color(0xFF2B6CC4),
      );
      c.drawCircle(
        const Offset(1232, 196),
        24,
        Paint()..color = const Color(0xFF4DAA5C),
      );
      c.drawCircle(
        const Offset(1274, 226),
        17,
        Paint()..color = const Color(0xFF4DAA5C),
      );
    }
    // Far hills: a calm silhouette behind the ground.
    final far = Path()..moveTo(0, h);
    for (var x = 0; x <= Tenkovi.w; x += 20) {
      far.lineTo(
        x.toDouble(),
        330 + 52 * sin(x / 310 + 1) + 26 * sin(x / 120) + 60,
      );
    }
    far
      ..lineTo(w, h)
      ..close();
    c.drawPath(far, Paint()..color = pal.far);
    final top = Path()..moveTo(0, h - r.ground[0]);
    final fill = Path()..moveTo(0, h);
    fill.lineTo(0, h - r.ground[0]);
    for (var x = 4; x < Tenkovi.w; x += 4) {
      top.lineTo(x.toDouble(), h - r.ground[x]);
      fill.lineTo(x.toDouble(), h - r.ground[x]);
    }
    top.lineTo(w, h - r.ground[Tenkovi.w - 1]);
    fill
      ..lineTo(w, h - r.ground[Tenkovi.w - 1])
      ..lineTo(w, h)
      ..close();
    c.drawPath(fill, Paint()..color = pal.ground);
    c.drawPath(
      top,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.5
        ..strokeJoin = StrokeJoin.round
        ..color = pal.edge,
    );
    return rec.endRecording();
  }

  // --- widget ---

  @override
  Widget build(BuildContext context) {
    final m = widget.match;
    _ensureCaches(m);
    if (((m.stage == TenkoviStageTv.fly || m.stage == TenkoviStageTv.move || _windOf(m) != null) && !m.paused) ||
        _blasts.isNotEmpty ||
        _pops.isNotEmpty) {
      _wake();
    }
    final r = m.round;
    final byId = {for (final p in widget.players) p.id: p};
    StripName strip(int id, {int? points, int? place}) {
      final p = byId[id];
      return StripName(
        name: p?.name ?? '',
        colorIndex: p?.colorIndex ?? 0,
        character: p?.character ?? '',
        alive: r.tank(id).alive,
        points: points,
        place: place,
      );
    }

    final ending =
        m.stage == TenkoviStageTv.end || m.stage == TenkoviStageTv.over;
    Widget? banner;
    if (ending) {
      final pts = m.lastPoints;
      final order = [...m.ids]
        ..sort((a, b) => (pts[b] ?? 0).compareTo(pts[a] ?? 0));
      final winner = m.lastWinner;
      var place = 0, prev = -1;
      final others = <StripName>[];
      for (final (i, id) in order.indexed) {
        if ((pts[id] ?? 0) != prev) place = i + 1;
        prev = pts[id] ?? 0;
        if (id != winner) {
          others.add(strip(id, points: pts[id] ?? 0, place: place));
        }
      }
      banner = WinnerBanner(
        who: winner == null
            ? [
                for (final id
                    in (m.lastSurvivors.isEmpty ? m.ids : m.lastSurvivors))
                  strip(id),
              ]
            : [strip(winner)],
        others: winner == null ? const [] : others,
        tie: winner == null,
      );
    }

    final living = r.living.where((t) => m.connected.contains(t.id)).length;
    final readyN = m.ready.where(m.connected.contains).length;
    // The move phase is part of the coming turn.
    final turn = r.volleys + (m.stage == TenkoviStageTv.aim || m.stage == TenkoviStageTv.move ? 1 : 0);
    return Scaffold(
      backgroundColor: tvBg,
      // The scene and the texts share one 16:9 box, so they line up in any window.
      body: Center(
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(
                child: CustomPaint(
                  painter: _ScenePainter(this, byId, MediaQuery.devicePixelRatioOf(context)),
                  size: Size.infinite,
                ),
              ),
              Positioned.fill(
                child: Material(
                  type: MaterialType.transparency,
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: SizedBox(
                      width: 1920,
                      height: 1080,
                      child: Stack(
                        children: [
                          Positioned(
                            left: 40,
                            top: 0,
                            height: 100,
                            child: Center(
                              child: Text(
                                '${TenkoviText.round(m.roundNo, m.rounds)} · ${TenkoviText.turn(turn)}',
                                key: const ValueKey('tenkovi-header'),
                                style: const TextStyle(
                                  fontSize: 40,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFFC9C9D8),
                                  shadows: [
                                    Shadow(
                                      offset: Offset(0, 2),
                                      blurRadius: 6,
                                      color: Color(0xB3000000),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: 660,
                            top: 10,
                            child: m.stage == TenkoviStageTv.move
                                ? _DrivePill(left: r.moveLeft)
                                : _WindPill(wind: r.wind),
                          ),
                          if (widget.joinAddress != null)
                            Positioned(
                              left: 1180,
                              top: 0,
                              width: 360,
                              height: 100,
                              child: Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    '${Strings.joinCornerCurve} ${widget.joinAddress}',
                                    key: const ValueKey('tenkovi-join'),
                                    maxLines: 1,
                                    style: const TextStyle(fontSize: 30, color: Color(0xFFA9A9BC)),
                                  ),
                                ),
                              ),
                            ),
                          Positioned(
                            right: 40,
                            top: 0,
                            height: 100,
                            child: Center(
                              child: m.stage == TenkoviStageTv.move
                                  ? const Text(
                                      TenkoviText.thenAim,
                                      key: ValueKey('tenkovi-then-aim'),
                                      style: TextStyle(
                                        fontSize: 40,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFFC9C9D8),
                                      ),
                                    )
                                  : m.stage == TenkoviStageTv.fly
                                  ? const Text(
                                      TenkoviText.volley,
                                      style: TextStyle(
                                        fontSize: 40,
                                        fontWeight: FontWeight.w900,
                                        color: tvText,
                                      ),
                                    )
                                  : m.stage == TenkoviStageTv.aim
                                  ? Text.rich(
                                      TextSpan(
                                        children: [
                                          const TextSpan(
                                            text: '✓ ',
                                            style: TextStyle(
                                              color: Color(0xFF3DDC84),
                                            ),
                                          ),
                                          TextSpan(
                                            text: TenkoviText.ready(
                                              readyN,
                                              living,
                                            ),
                                          ),
                                        ],
                                      ),
                                      key: const ValueKey('tenkovi-ready'),
                                      style: const TextStyle(
                                        fontSize: 40,
                                        fontWeight: FontWeight.w900,
                                        color: tvText,
                                        shadows: [
                                          Shadow(
                                            offset: Offset(0, 2),
                                            blurRadius: 6,
                                            color: Color(0xB3000000),
                                          ),
                                        ],
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (ending)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 8,
                  height: 70,
                  child: NameStrip(
                    names: [for (final t in r.tanks) strip(t.id)],
                  ),
                ),
              ?banner,
              // Under the round card the tank labels are not drawn (a test looks for this).
              if (ending)
                const SizedBox.shrink(key: ValueKey('tenkovi-labels-hidden')),
            ],
          ),
        ),
      ),
    );
  }
}

/// The move phase (board TenkoviTvMove): "Vožnja 3" and a bar draining over the 5 s.
class _DrivePill extends StatelessWidget {
  const _DrivePill({required this.left});

  /// Ticks of driving left.
  final int left;
  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('tenkovi-drive'),
    height: 80,
    padding: const EdgeInsets.symmetric(horizontal: 32),
    decoration: BoxDecoration(
      color: const Color(0xB814141E),
      borderRadius: BorderRadius.circular(24),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          TenkoviText.drive,
          style: TextStyle(fontSize: 44, fontWeight: FontWeight.w900, color: tvText),
        ),
        const SizedBox(width: 22),
        Text(
          '${(left / Tenkovi.tickHz).ceil()}',
          key: const ValueKey('tenkovi-drive-seconds'),
          style: const TextStyle(fontSize: 64, fontWeight: FontWeight.w900, height: 1, color: Color(0xFFFFB020)),
        ),
        const SizedBox(width: 22),
        Container(
          width: 220,
          height: 14,
          decoration: BoxDecoration(color: const Color(0xFF2A2A3A), borderRadius: BorderRadius.circular(7)),
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: (left / Tenkovi.moveTicks).clamp(0.0, 1.0),
            child: Container(
              decoration: BoxDecoration(color: const Color(0xFFFFB020), borderRadius: BorderRadius.circular(7)),
            ),
          ),
        ),
      ],
    ),
  );
}

/// "Vjetar" and the wind of the coming turn: an arrow and a number.
class _WindPill extends StatelessWidget {
  const _WindPill({required this.wind});
  final int wind;
  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('tenkovi-wind'),
    height: 80,
    padding: const EdgeInsets.symmetric(horizontal: 32),
    decoration: BoxDecoration(
      color: const Color(0xB814141E),
      borderRadius: BorderRadius.circular(24),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          TenkoviText.wind,
          style: TextStyle(fontSize: 40, color: Color(0xFFC9C9D8)),
        ),
        const SizedBox(width: 22),
        if (wind != 0) ...[
          Transform.scale(
            scaleX: wind < 0 ? -1 : 1,
            child: const SizedBox(
              width: 120,
              height: 40,
              child: CustomPaint(painter: _ArrowPainter()),
            ),
          ),
          const SizedBox(width: 22),
          Text(
            '${wind.abs()}',
            style: const TextStyle(
              fontSize: 64,
              fontWeight: FontWeight.w900,
              height: 1,
              color: tvText,
            ),
          ),
        ] else
          const Text(
            TenkoviText.noWind,
            style: TextStyle(
              fontSize: 48,
              fontWeight: FontWeight.w900,
              color: tvText,
            ),
          ),
      ],
    ),
  );
}

class _ArrowPainter extends CustomPainter {
  const _ArrowPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = tvText
      ..strokeWidth = 11
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(4, 20), const Offset(84, 20), p);
    canvas.drawPath(
      Path()
        ..moveTo(80, 2)
        ..lineTo(114, 20)
        ..lineTo(80, 38)
        ..close(),
      Paint()..color = tvText,
    );
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => false;
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.s, this.byId, this.dpr) : super(repaint: s._repaint);
  final _TenkoviViewState s;
  final double dpr;
  final Map<int, PlayerInfo> byId;

  static final _paint = Paint();
  static final _image = Paint();
  static final _fade = Paint();
  static final _shadow = Paint()..color = const Color(0x47000000);
  static final _barBack = Paint()..color = const Color(0xFF14141E);
  static final _barLine = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.7
    ..color = const Color(0xFF2A2A3A);
  static final _tickBg = Paint()..color = const Color(0xFF3DDC84);
  static final _tickRing = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.3
    ..color = const Color(0xFF14141E);
  static final _tickMark = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 5
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = const Color(0xFF14141E);
  static final _dots = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4
    ..strokeCap = StrokeCap.round
    ..color = const Color(0x33FFFFFF);
  static final _trail = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  static final _head = Paint()..color = const Color(0xFFF4F4F8);
  static final _headRing = Paint()..style = PaintingStyle.stroke;
  static final _blast = Paint()..style = PaintingStyle.stroke;
  static final _blastFill = Paint();
  static final _barrelDark = Paint()
    ..strokeWidth = 15
    ..strokeCap = StrokeCap.round
    ..color = const Color(0xFF14141E);
  static final _barrel = Paint()
    ..strokeWidth = 9
    ..strokeCap = StrokeCap.round;
  static const _maxTilt = pi / 6;
  static final _barTick = Paint()
    ..strokeWidth = 2
    ..color = const Color(0xFF14141E);
  static final _speed = Paint()
    ..strokeWidth = 4
    ..strokeCap = StrokeCap.round
    ..color = const Color(0x99C9C9D8);
  static final _shieldFill = Paint()..color = const Color(0x293D8BFF);
  static final _shieldLine = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 5
    ..color = const Color(0xCC3D8BFF);
  static final _stickyRing = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3
    ..color = const Color(0xFFF4F4F8);
  static final _beam = Paint()
    ..strokeWidth = 10
    ..strokeCap = StrokeCap.round;
  static final _beamCore = Paint()
    ..strokeWidth = 4
    ..strokeCap = StrokeCap.round
    ..color = const Color(0xFFFFFFFF);
  static final _labelBg = Paint()..color = const Color(0xE614141E);
  static final _labelLine = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;
  static final _glow = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);

  static const _check = [Offset(-8, 0), Offset(-2, 7), Offset(10, -7)];

  @override
  void paint(Canvas canvas, Size size) {
    final r = s._round;
    if (r == null) return;
    s._ensureGround(r);
    final g = s._ground;
    if (g == null) return;
    canvas.scale(size.width / Tenkovi.w, size.height / Tenkovi.h);
    final scale = size.width / Tenkovi.w * dpr;
    if (scale != s._scale) {
      s._scale = scale;
      s._clearImages();
      for (final p in s._pops) {
        p.image?.dispose();
        p.image = null;
      }
    }
    const whole = Size(1600, 900);
    tenkoviStamp(canvas, s._groundImage ??= tenkoviBake(whole, scale, (c) => c.drawPicture(g)), Offset.zero, scale, _image);
    double fy(double y) => Tenkovi.h - y;
    final m = s.widget.match;

    if (s._oldDots.isNotEmpty) {
      canvas.drawPoints(ui.PointMode.points, s._oldDots, _dots);
    }
    // The volley in the air: each shot's trail in its player's colour.
    for (final t in s._trails.values) {
      for (final (a, w) in const [(0.18, 5.0), (0.4, 6.7), (0.9, 8.3)]) {
        _trail
          ..color = t.color.withValues(alpha: a)
          ..strokeWidth = w;
        canvas.drawPath(t.path, _trail);
      }
    }

    final aiming = m.stage == TenkoviStageTv.aim;
    final moving = m.stage == TenkoviStageTv.move;
    final flying = m.stage == TenkoviStageTv.fly;
    final ending =
        m.stage == TenkoviStageTv.end || m.stage == TenkoviStageTv.over;
    final ready = m.ready;
    if (!ending) s._windFx?.paint(canvas, r.ground);

    // Mines wait on the ground (they landed in a volley everyone saw).
    for (final mine in r.mines) {
      final c = Offset(mine.x, fy(mine.y));
      canvas.drawArc(Rect.fromCircle(center: c, radius: 12), pi, pi, true, _paint..color = s._colorOf(mine.owner));
      canvas.drawCircle(c + const Offset(0, -6), 3.5, _paint..color = const Color(0xFFFF4D4D));
    }
    final named = <int>[], wanted = <Rect>[], bars = <Rect>[];
    for (final t in r.tanks) {
      final p = byId[t.id];
      final color = playerColors[(p?.colorIndex ?? 0) % playerColors.length];
      final gy = fy(t.y);
      final tx = t.fx;
      // The hull follows the slope under it; level while in the air.
      final l = r.ground[max(0, t.x - 24)],
          rt = r.ground[min(Tenkovi.w - 1, t.x + 24)];
      // Capped at 30°: on Mars walls and drill spikes the slope can be near vertical, and a
      // tank drawn on its side reads as broken (drawing only; physics unchanged).
      final tilt = t.airborne ? 0.0 : (-atan2(rt - l, 48)).clamp(-_maxTilt, _maxTilt);
      final floor = fy(r.ground[t.x]);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(tx, (t.airborne ? floor : gy) + 2), width: t.airborne ? 64 : 80, height: 13),
        _shadow,
      );
      // Speed lines behind a tank that drives.
      if (moving && t.alive && !t.airborne && t.drive != 0 && r.moveLeft > 0 && m.connected.contains(t.id)) {
        for (final (i, dy) in const [(0, 10.0), (1, 18.0), (2, 26.0)]) {
          final x0 = tx - t.drive * (52 + i * 4);
          canvas.drawLine(Offset(x0, gy - dy), Offset(x0 - t.drive * 22, gy - dy), _speed);
        }
      }
      canvas.save();
      canvas.translate(tx, gy);
      canvas.rotate(tilt);
      final body = (t.alive ? s._bodies : s._wrecks)[t.id];
      if (body != null) {
        if (!t.alive) {
          canvas.saveLayer(
            const Rect.fromLTWH(-60, -60, 120, 80),
            Paint()..color = const Color(0x59FFFFFF),
          );
        }
        canvas.drawPicture(body);
        if (!t.alive) canvas.restore();
      }
      canvas.restore();
      if (!t.alive) continue;

      // Štit: a dome over the tank until the volley is over.
      if (t.shield) {
        final dome = Rect.fromCenter(center: Offset(tx, gy - 8), width: 124, height: 104);
        canvas.drawArc(dome, pi, pi, true, _shieldFill);
        canvas.drawArc(dome, pi, pi, false, _shieldLine);
      }

      // Barrel: only for a volley that has already fired.
      final a = m.volleyAims[t.id];
      if (a != null && flying) {
        final rad = a.angle * pi / 180;
        final from = Offset(tx, gy - Tenkovi.turretUp);
        final to = from + Offset(cos(rad), -sin(rad)) * Tenkovi.barrel;
        canvas.drawLine(from, to, _barrelDark);
        canvas.drawLine(from, to, _barrel..color = color);
      }

      // The HP bar (full is 200, the tick is 100) and the name above the tank (not under
      // the round card).
      if (ending) continue;
      final f = t.hp / Tenkovi.maxHp;
      // Kept inside the screen for a tank at a side wall.
      final bx = (tx - 53).clamp(4.0, Tenkovi.w - 4 - 107.0);
      final bar = RRect.fromRectAndRadius(
        Rect.fromLTWH(bx, gy - 92, 107, 17),
        const Radius.circular(8.5),
      );
      canvas.drawRRect(bar, _barBack);
      canvas.save();
      canvas.clipRRect(bar);
      _paint.color = f > 0.5
          ? const Color(0xFF3DDC84)
          : f > 0.25
          ? const Color(0xFFFFB020)
          : const Color(0xFFFF4D6D);
      canvas.drawRect(Rect.fromLTWH(bx, gy - 92, 107 * f, 17), _paint);
      canvas.drawLine(Offset(bx + 53.5, gy - 92), Offset(bx + 53.5, gy - 75), _barTick);
      canvas.restore();
      canvas.drawRRect(bar, _barLine);
      final np = s._names[t.id];
      if (np != null) {
        named.add(t.id);
        final nw = np.width + _shapeLead(playerShapeOfColor(s._colorOf(t.id)));
        wanted.add(Offset((tx - nw / 2).clamp(4.0, Tenkovi.w - 4 - nw), gy - 138) & Size(nw, np.height));
      }
      bars.add(bar.outerRect);
      if (aiming && ready.contains(t.id)) {
        canvas.save();
        canvas.translate(tx + 82 > Tenkovi.w ? tx - 62 : tx + 62, gy - 58);
        canvas.drawCircle(Offset.zero, 20, _tickBg);
        canvas.drawCircle(Offset.zero, 20, _tickRing);
        canvas.drawPoints(ui.PointMode.polygon, _check, _tickMark);
        canvas.restore();
      }
    }

    // Names last, each stepped up clear of the others and of every HP bar (16 tanks stand close).
    for (final (i, at) in tenkoviNameSpots(wanted, bars).indexed) {
      final id = named[i];
      tenkoviStamp(canvas, s._nameImages[id] ??= _bakeName(s._names[id]!, scale, playerShapeOfColor(s._colorOf(id)), s._colorOf(id)), at.topLeft - const Offset(_margin, _margin), scale, _image);
    }

    // Ljepljive bombe: on a tank (they ride with it) or on the ground, till the next volley.
    for (final b in r.stuck) {
      final on = b.stuckTo == null ? null : r.tanks.where((t) => t.id == b.stuckTo).firstOrNull;
      final c = on == null ? Offset(b.x, fy(b.y)) : Offset(on.fx + b.stickDx, fy(on.y + b.stickDy));
      canvas.drawCircle(c, 10, _paint..color = s._colorOf(b.owner));
      canvas.drawCircle(c, 10, _stickyRing);
    }

    for (final p in r.projectiles) {
      if (p.wait > 0) continue; // still in the barrel: drawn once it leaves
      final c = Offset(p.x, fy(p.y));
      final col = s._trails[p]?.color ?? s._colorOf(p.owner);
      switch (p.shell) {
        case TenkoviShell.laser:
          // A short bright beam along its way.
          final v = Offset(p.vx, -p.vy);
          final back = c - v / max(1, v.distance) * 46;
          canvas.drawLine(back, c, _beam..color = col);
          canvas.drawLine(back, c, _beamCore);
        case TenkoviShell.airbomb:
          canvas.drawOval(Rect.fromCenter(center: c, width: 14, height: 22), _head);
          canvas.drawOval(Rect.fromCenter(center: c, width: 14, height: 22), _headRing
            ..strokeWidth = 3.3
            ..color = col);
        default:
          final rad = switch (p.shell) {
            TenkoviShell.heavy || TenkoviShell.nuke => 14.0,
            TenkoviShell.bomblet || TenkoviShell.spark => 8.0,
            _ => 10.0,
          };
          _headRing
            ..strokeWidth = rad < 9 ? 3.3 : 4.2
            ..color = col;
          canvas.drawCircle(c, rad, _head);
          canvas.drawCircle(c, rad, _headRing);
      }
    }
    // Damage numbers (and a Popravak's +50) over the tanks: they rise and fade.
    for (final pop in s._pops) {
      final t = r.tank(pop.id);
      final k = (pop.age / 1.4).clamp(0.0, 1.0);
      tenkoviStamp(
        canvas,
        pop.image ??= _bakeText(pop.tp, scale),
        Offset(t.fx - pop.tp.width / 2 - _margin, fy(t.y) - 195 - 50 * k - _margin),
        scale,
        _fade..color = Color.fromRGBO(255, 255, 255, 1 - k * k),
      );
    }
    for (final b in s._blasts) {
      final k = (b.age / 0.6).clamp(0.0, 1.0);
      _blastFill.color = Color.fromRGBO(255, 190, 80, 0.55 * (1 - k));
      canvas.drawCircle(
        Offset(b.x, fy(b.y)),
        b.r * (0.6 + 0.6 * k),
        _blastFill,
      );
      _blast
        ..strokeWidth = 4
        ..color = Color.fromRGBO(255, 255, 255, 0.8 * (1 - k));
      canvas.drawCircle(Offset(b.x, fy(b.y)), b.r * (0.8 + 0.8 * k), _blast);
    }
    // A teleported tank: a ring where it lands.
    for (final b in s._rings) {
      final k = (b.age / 0.8).clamp(0.0, 1.0);
      _blast
        ..strokeWidth = 6
        ..color = Color.fromRGBO(77, 217, 255, 1 - k);
      canvas.drawCircle(Offset(b.x, fy(b.y)), b.r * (0.4 + k), _blast);
    }

    // The volley: each shooter's weapon over its tank, in its rarity colour. Only while it
    // flies (the labels exist only from the volley's TkFired); a label that would cover
    // another goes up a row.
    if (flying && s._labels.isNotEmpty) {
      final shooters = [for (final t in r.tanks) if (s._labels.containsKey(t.id)) t]..sort((a, b) => a.fx.compareTo(b.fx));
      final placed = <Rect>[];
      for (final t in shooters) {
        final lab = s._labels[t.id]!;
        final w = lab.width;
        final left = (t.fx - w / 2).clamp(10.0, Tenkovi.w - 10 - w);
        var top = fy(t.y) - 200;
        // Up a row while it would cover a label already placed (at most 8 shooters).
        while (placed.any((p) => p.overlaps(Rect.fromLTWH(left - 4, top - 4, w + 8, _Label.height + 8)))) {
          top -= 58;
        }
        top = top.clamp(70.0, Tenkovi.h - 60.0);
        placed.add(Rect.fromLTWH(left, top, w, _Label.height));
        final box = RRect.fromRectAndRadius(Rect.fromLTWH(left, top, w, _Label.height), const Radius.circular(14));
        if (lab.rarity.index >= TenkoviRarity.epic.index) {
          canvas.drawRRect(box, _glow..color = lab.color.withValues(alpha: 0.55));
        }
        canvas.drawRRect(box, _labelBg);
        canvas.drawRRect(box, _labelLine..color = lab.color);
        canvas.save();
        canvas.translate(left + 14, top + (_Label.height - 33) / 2);
        canvas.drawPicture(lab.icon);
        canvas.restore();
        lab.tp.paint(canvas, Offset(left + 14 + 33 + 8, top + (_Label.height - lab.tp.height) / 2));
      }
    }
  }

  @override
  bool shouldRepaint(_ScenePainter old) => true;
}
