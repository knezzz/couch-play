// Draws the app icon (docs/design/icon/couchplay-icon.svg, 100x100 units) at every size the platforms need.
// Run from apps/tv:  fvm flutter test tool/make_icons_test.dart
// It overwrites the icon PNGs/.ico of the Mac, Android TV, Windows and controller apps.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

const _bg = Color(0xFF14141E), _red = Color(0xFFFF4D6D), _seat = Color(0xFFD7263D), _play = Color(0xFFF4F4F8);

// The couch and play button as in the SVG; the caller has scaled the canvas to 100 units.
void _couch(Canvas c) {
  void r(double x, double y, double w, double h, double rx, Color col) =>
      c.drawRRect(RRect.fromLTRBR(x, y, x + w, y + h, Radius.circular(rx)), Paint()..color = col..isAntiAlias = true);
  r(18, 28, 64, 32, 13, _red);
  r(8, 46, 21, 32, 10, _red);
  r(71, 46, 21, 32, 10, _red);
  r(24, 58, 52, 17, 6, _seat);
  c.drawPath(Path()..moveTo(44, 35)..lineTo(44, 53)..lineTo(59, 44)..close(), Paint()..color = _play..isAntiAlias = true);
}

/// [margin]: fraction of the canvas left empty around the tile. [rounded]: false = full-bleed square.
/// [couchWidth]: when set, no tile shape of its own: the couch alone (or on [fill]) at that fraction of the canvas.
typedef _Draw = void Function(Canvas c, double s);

Future<Uint8List> _png(int w, int h, _Draw draw) async {
  final rec = PictureRecorder();
  draw(Canvas(rec), 1);
  final img = await rec.endRecording().toImage(w, h);
  return (await img.toByteData(format: ImageByteFormat.png))!.buffer.asUint8List();
}

_Draw _tile(int size, {double margin = 0, bool rounded = true, double couch = 1}) => (c, _) {
      final box = size * (1 - 2 * margin);
      c.translate(size * margin, size * margin);
      c.scale(box / 100);
      if (rounded) {
        c.drawRRect(RRect.fromLTRBR(0, 0, 100, 100, const Radius.circular(22)), Paint()..color = _bg..isAntiAlias = true);
      } else {
        c.drawRect(const Rect.fromLTWH(0, 0, 100, 100), Paint()..color = _bg);
      }
      // The couch spans x 8..92, y 28..78; scale it about its centre.
      c.translate(50, 53);
      c.scale(couch);
      c.translate(-50, -53);
      _couch(c);
    };

/// The couch alone on a transparent layer ([size] square), [frac] of the layer wide (Android adaptive foreground).
_Draw _layer(int size, double frac) => (c, _) {
      final k = size * frac / 84;
      c.translate(size / 2, size / 2);
      c.scale(k);
      c.translate(-50, -53);
      _couch(c);
    };

/// The TV banner: the couch on the dark background.
_Draw _banner(int w, int h) => (c, _) {
      c.drawRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), Paint()..color = _bg);
      final k = h * 0.62 / 50;
      c.translate(w / 2, h / 2);
      c.scale(k);
      c.translate(-50, -53);
      _couch(c);
    };

void main() {
  testWidgets('make the icons', (t) async {
    await t.runAsync(() async {
      final root = Directory.current.parent.parent.path; // apps/tv -> repo root
      Future<void> put(String path, int w, int h, _Draw d) async => File('$root/$path').writeAsBytes(await _png(w, h, d));

      // macOS: Apple's grid, the tile 824 of 1024 with the shadow-free margin around it.
      const mac = 'apps/tv/macos/Runner/Assets.xcassets/AppIcon.appiconset';
      for (final s in [16, 32, 64, 128, 256, 512, 1024]) {
        await put('$mac/app_icon_$s.png', s, s, _tile(s, margin: 100 / 1024));
      }

      // Android TV: legacy square-ish icon, the adaptive foreground (couch inside the 66/108 safe zone), the banner.
      const res = 'apps/tv/android/app/src/main/res';
      for (final (d, legacy, layer) in [('mdpi', 48, 108), ('hdpi', 72, 162), ('xhdpi', 96, 216), ('xxhdpi', 144, 324), ('xxxhdpi', 192, 432)]) {
        await put('$res/mipmap-$d/ic_launcher.png', legacy, legacy, _tile(legacy));
        await put('$res/mipmap-$d/ic_launcher_foreground.png', layer, layer, _layer(layer, 0.6));
      }
      await put('$res/drawable/banner.png', 320, 180, _banner(320, 180));
      await put('$res/drawable-xhdpi/banner.png', 640, 360, _banner(640, 360));

      // Windows: PNG entries in one .ico (Vista and later read PNG frames).
      final sizes = [16, 24, 32, 48, 64, 128, 256];
      final frames = [for (final s in sizes) await _png(s, s, _tile(s))];
      final b = BytesBuilder()
        ..add(Uint8List.fromList([0, 0, 1, 0, sizes.length, 0]));
      var offset = 6 + 16 * sizes.length;
      for (var i = 0; i < sizes.length; i++) {
        final s = sizes[i], n = frames[i].length;
        b.add(Uint8List.fromList([s == 256 ? 0 : s, s == 256 ? 0 : s, 0, 0, 1, 0, 32, 0, n & 255, (n >> 8) & 255, (n >> 16) & 255, n >> 24, offset & 255, (offset >> 8) & 255, (offset >> 16) & 255, offset >> 24]));
        offset += n;
      }
      for (final f in frames) {
        b.add(f);
      }
      await File('$root/apps/tv/windows/runner/resources/app_icon.ico').writeAsBytes(b.toBytes());

      // The phone page: favicon, home-screen icons, maskable ones (full-bleed, couch inside the safe circle).
      const web = 'apps/controller/web';
      await put('$web/favicon.png', 32, 32, _tile(32));
      for (final s in [192, 512]) {
        await put('$web/icons/Icon-$s.png', s, s, _tile(s));
        await put('$web/icons/Icon-maskable-$s.png', s, s, _tile(s, rounded: false, couch: 0.75));
      }
    });
  });
}
