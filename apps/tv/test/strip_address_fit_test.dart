import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/ui/curve/name_strip.dart';

import 'corner_room.dart';

/// Board UiJoinCornerCurve: the address ends the name strip. With 16 long names the last line must
/// still fit the band, and the names must stay readable (TV text at least 40 px, not scaled below).
void main() {
  List<StripName> names(int n, String Function(int) name) => [for (var i = 0; i < n; i++) StripName(name: name(i), colorIndex: i, alive: true)];

  /// The height the first name is drawn at (FittedBox scales a long line down), and whether all of it sits in the band.
  Future<double> nameHeight(WidgetTester t, List<StripName> ns, double bandH, {String? address}) async {
    t.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: Align(alignment: Alignment.bottomCenter, child: SizedBox(width: 1920, height: bandH, child: NameStrip(names: ns, address: address)))));
    expect(t.takeException(), isNull);
    final band = t.getRect(find.byType(NameStrip)).inflate(1);
    for (final f in [for (final n in ns) find.text(n.name), if (address != null && find.textContaining('Pridruži se').evaluate().isNotEmpty) find.textContaining('Pridruži se')]) {
      final r = t.getRect(f);
      expect(band.contains(r.topLeft) && band.contains(r.bottomRight), isTrue, reason: '$r inside the band $band');
    }
    return t.getRect(find.text(ns.first.name)).height;
  }

  /// The address never costs the names any size: it is shown only if the line fits with it.
  Future<void> check(WidgetTester t, List<StripName> ns, double bandH) async {
    final without = await nameHeight(t, ns, bandH);
    final withAddr = await nameHeight(t, ns, bandH, address: '192.168.100.100:8080');
    expect(withAddr, greaterThanOrEqualTo(without * 0.99), reason: 'names $without px without the address, $withAddr with it');
  }

  testWidgets('Curve, 16 long names + address', (t) async {
    await t.runAsync(loadFonts);
    await check(t, names(16, (i) => 'Konstantina$i'), 1080 * 0.116);
  });

  testWidgets('Curve, 8 long names + address (one line)', (t) async {
    await t.runAsync(loadFonts);
    await check(t, names(8, (i) => 'Konstantina-Marija$i'), 1080 * 0.058);
  });

  testWidgets('Sumo, 8 long names + address', (t) async {
    await t.runAsync(loadFonts);
    await check(t, names(8, (i) => 'Aleksandar$i'), 1080 * 0.058);
  });

  testWidgets('short names keep full size with the address', (t) async {
    await t.runAsync(loadFonts);
    final h = await nameHeight(t, names(8, (i) => 'Ana$i'), 1080 * 0.058, address: '192.168.1.5:8080');
    expect(h, greaterThanOrEqualTo(44), reason: 'a 44 px name is at least 44 px tall');
    expect(find.textContaining('192.168.1.5:8080'), findsOneWidget, reason: 'room enough: the address is there');
  });
}
