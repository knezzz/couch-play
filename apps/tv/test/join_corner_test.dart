import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:tv/ui/curve/name_strip.dart';
import 'package:tv/ui/join_corner.dart';

void main() {
  test('the address is the URL without scheme and slash', () {
    expect(joinAddress('http://192.168.1.5:8080/'), '192.168.1.5:8080');
    expect(joinAddress('http://192.168.1.5:8080'), '192.168.1.5:8080');
  });

  testWidgets('the corner sits bottom right, small, with the QR and the address; it takes no touches', (t) async {
    t.view.physicalSize = const Size(1920, 1080);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: Stack(children: [JoinCorner('http://192.168.1.5:8080/')])));
    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.text('192.168.1.5:8080'), findsOneWidget);
    expect(find.text('Pridruži se'), findsOneWidget);
    final r = t.getRect(find.byKey(const ValueKey('join-corner')));
    expect(r.right, closeTo(1920 - 48, 1));
    expect(r.bottom, closeTo(1080 - 40, 1));
    expect(t.getSize(find.byType(QrImageView)).width, lessThanOrEqualTo(160), reason: 'small: it must never cover play (the test font is wide, so no width check)');
    expect(r.height, lessThan(1080 * 0.25));
    expect(t.widget<IgnorePointer>(find.ancestor(of: find.byKey(const ValueKey('join-corner')), matching: find.byType(IgnorePointer)).first).ignoring, isTrue);
  });

  testWidgets('smaller window: the corner scales with it', (t) async {
    t.view.physicalSize = const Size(960, 540);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: Stack(children: [JoinCorner('http://10.0.0.2:8080/')])));
    final r = t.getRect(find.byKey(const ValueKey('join-corner')));
    expect(r.right, closeTo(960 - 24, 1));
    expect(r.bottom, closeTo(540 - 20, 1));
  });

  testWidgets('Curve and Sumo: the address ends the name strip, on its last line', (t) async {
    t.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    const names = [StripName(name: 'Ana', colorIndex: 0, alive: true), StripName(name: 'Luka', colorIndex: 1, alive: true)];
    await t.pumpWidget(const MaterialApp(home: SizedBox(width: 1920, height: 80, child: NameStrip(names: names, address: '192.168.1.5:8080'))));
    expect(find.text('Pridruži se: 192.168.1.5:8080'), findsOneWidget);
    await t.pumpWidget(const MaterialApp(home: SizedBox(width: 1920, height: 80, child: NameStrip(names: names))));
    expect(find.textContaining('Pridruži se'), findsNothing);
    final many = [for (var i = 0; i < 10; i++) StripName(name: 'P$i', colorIndex: i, alive: true)];
    await t.pumpWidget(MaterialApp(home: SizedBox(width: 1920, height: 160, child: NameStrip(names: many, address: 'x:1'))));
    expect(find.textContaining('Pridruži se'), findsOneWidget, reason: 'once, not on both lines');
  });
}
