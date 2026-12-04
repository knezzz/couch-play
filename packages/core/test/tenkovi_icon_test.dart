import 'dart:ui' as ui;

import 'package:core/core.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ink pixels (alpha) of [shell]'s icon drawn white at 28 px on black.
Future<int> _ink(TenkoviShell shell) async {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  paintTenkoviIcon(c, shell, Offset.zero, 28, const Color(0xFFFFFFFF), const Color(0xFF000000));
  final img = rec.endRecording().toImageSync(28, 28);
  final bytes = (await img.toByteData())!;
  var n = 0;
  for (var i = 0; i < bytes.lengthInBytes; i += 4) {
    if (bytes.getUint8(i) > 128) n++;
  }
  return n;
}

void main() {
  test('every weapon, also the ones born in the air, has an icon that draws something', () async {
    for (final s in TenkoviShell.values) {
      expect(await _ink(s), greaterThan(20), reason: '${s.name} draws ink');
    }
  });

  test('the icons differ (no two weapons share one), so a card can be told apart', () async {
    final seen = <String, TenkoviShell>{};
    for (final s in Tenkovi.offerable) {
      final rec = ui.PictureRecorder();
      paintTenkoviIcon(Canvas(rec), s, Offset.zero, 28, const Color(0xFFFFFFFF), const Color(0xFF000000));
      final bytes = (await rec.endRecording().toImageSync(28, 28).toByteData())!;
      final key = String.fromCharCodes([for (var i = 0; i < bytes.lengthInBytes; i += 4) bytes.getUint8(i) > 128 ? 49 : 48]);
      expect(seen[key], isNull, reason: '${s.name} looks like ${seen[key]?.name}');
      seen[key] = s;
    }
  });

  test('every tier has its colour', () {
    for (final r in TenkoviRarity.values) {
      expect(tenkoviRarityColors[r], isNotNull);
    }
  });
}
