import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/ui/join_corner.dart';
import 'package:tv/ui/tv_theme.dart';

/// The SDK the tests run under: FLUTTER_ROOT, else the folder above `bin/cache` on the test runner's path.
String _flutterRoot() {
  final env = Platform.environment['FLUTTER_ROOT'];
  if (env != null && env.isNotEmpty) return env;
  var d = File(Platform.resolvedExecutable).parent;
  while (d.path != d.parent.path) {
    if (Directory('${d.path}/bin/cache/artifacts/material_fonts').existsSync()) return d.path;
    d = d.parent;
  }
  throw StateError('Flutter SDK not found: set FLUTTER_ROOT');
}

/// The real fonts, so text measures as on the TV (the test font is far wider).
Future<void> loadFonts() async {
  final dir = '${_flutterRoot()}/bin/cache/artifacts/material_fonts';
  Future<ByteData> f(String n) async => ByteData.sublistView(File('$dir/$n').readAsBytesSync());
  final r = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
    r.addFont(f('Roboto-$w.ttf'));
  }
  await r.load();
  await (FontLoader('MaterialIcons')..addFont(f('MaterialIcons-Regular.otf'))).load();
}

const cornerSizes = [Size(1920, 1080), Size(960, 540)];

/// Shows [screen] under the join corner at each size in [sizes] and returns what the corner covers:
/// every visible Text, and every `tile-*` / `timer*` / `score*` keyed box, that its rect touches.
/// Empty = the corner never covers play.
Future<List<String>> coveredByCorner(WidgetTester t, Widget screen, {List<Size> sizes = cornerSizes}) async {
  final out = <String>[];
  for (final s in sizes) {
    t.view
      ..physicalSize = s
      ..devicePixelRatio = 1;
    await t.pumpWidget(MaterialApp(
      theme: tvTheme(),
      home: Stack(fit: StackFit.expand, children: [Positioned.fill(child: screen), const JoinCorner('http://192.168.100.100:8080/')]),
    ));
    await t.pump(const Duration(milliseconds: 600));
    final corner = t.getRect(find.byKey(const ValueKey('join-corner')));
    final inCorner = find.descendant(of: find.byKey(const ValueKey('join-corner')), matching: find.byType(Text));
    final skip = {for (final e in inCorner.evaluate()) e.widget};
    for (final e in find.byType(Text).evaluate()) {
      final w = e.widget as Text;
      if (skip.contains(w) || (w.data ?? w.textSpan?.toPlainText() ?? '').trim().isEmpty) continue;
      final r = t.getRect(find.byWidget(w).first);
      if (r.overlaps(corner)) out.add('${s.width.toInt()}: text "${(w.data ?? w.textSpan?.toPlainText())}" $r vs corner $corner');
    }
    for (final e in find.byWidgetPredicate((w) {
      final k = w.key;
      return k is ValueKey<String> && RegExp(r'^(tile|timer|score)').hasMatch(k.value);
    }).evaluate()) {
      final r = t.getRect(find.byElementPredicate((x) => x == e));
      if (r.overlaps(corner)) out.add('${s.width.toInt()}: ${(e.widget.key as ValueKey).value} $r vs corner $corner');
    }
  }
  t.view.reset();
  return out;
}

/// `expect(await coveredByCorner(...), isEmpty)` with a readable failure.
Future<void> expectCornerClear(WidgetTester t, Widget screen, {List<Size> sizes = cornerSizes}) async {
  final c = await coveredByCorner(t, screen, sizes: sizes);
  expect(c, isEmpty, reason: 'the join corner covers play:\n${c.join('\n')}');
}

/// The address line (JoinLine) inside [screen]: shown once, on screen, never over another text, key box or
/// tile, at 1920x1080 and 960x540. [sizes] to narrow it.
Future<List<String>> lineProblems(WidgetTester t, Widget screen, {List<Size> sizes = cornerSizes}) async {
  final out = <String>[];
  for (final s in sizes) {
    t.view
      ..physicalSize = s
      ..devicePixelRatio = 1;
    await t.pumpWidget(MaterialApp(theme: tvTheme(), home: JoinAddress(address: '192.168.100.100:8080', child: screen)));
    await t.pump(const Duration(milliseconds: 600));
    final w = '${s.width.toInt()}';
    final line = find.byKey(const ValueKey('join-line'));
    if (line.evaluate().length != 1) {
      out.add('$w: ${line.evaluate().length} address lines, want 1');
      continue;
    }
    final r = t.getRect(line);
    // 40 px is the TV floor: the rendered line (a FittedBox scales it down in a narrow slot) must be 40 px tall at this scale.
    final want = 40 * 1.15 * s.width / 1920;
    if (r.height < want - 0.5) out.add('$w: the line is ${r.height.toStringAsFixed(1)} px tall, want at least ${want.toStringAsFixed(1)} (40 px text)');
    final screenRect = Offset.zero & s;
    if (!screenRect.inflate(0.5).contains(r.topLeft) || !screenRect.inflate(0.5).contains(r.bottomRight)) out.add('$w: the line $r leaves the screen');
    for (final e in find.byType(Text).evaluate()) {
      final tw = e.widget as Text;
      if (tw.key == const ValueKey('join-line') || (tw.data ?? tw.textSpan?.toPlainText() ?? '').trim().isEmpty) continue;
      final o = t.getRect(find.byWidget(tw).first);
      if (o.deflate(1).overlaps(r.deflate(1))) out.add('$w: the line $r touches text "${tw.data ?? tw.textSpan?.toPlainText()}" $o');
    }
    for (final e in find.byWidgetPredicate((x) => x.key is ValueKey<String> && RegExp(r'^(tile|timer|score)').hasMatch((x.key! as ValueKey<String>).value)).evaluate()) {
      final o = t.getRect(find.byElementPredicate((x) => x == e));
      if (o.deflate(1).overlaps(r.deflate(1))) out.add('$w: the line $r touches ${(e.widget.key! as ValueKey).value} $o');
    }
    if (t.takeException() != null) out.add('$w: exception while drawing');
  }
  t.view.reset();
  return out;
}

Future<void> expectLineClear(WidgetTester t, Widget screen, {List<Size> sizes = cornerSizes}) async {
  final p = await lineProblems(t, screen, sizes: sizes);
  expect(p, isEmpty, reason: 'the address line:\n${p.join('\n')}');
}
