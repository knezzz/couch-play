import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/ui/tv_theme.dart';

void main() {
  // main.dart rebuilds MaterialApp(theme: tvTheme()) on every session change (60 a second
  // in a Tenkovi drive or volley). A theme that is not equal to the last one restarts
  // AnimatedTheme and Material's text-style animations each time.
  testWidgets('rebuilding the app with tvTheme() starts no theme animation', (t) async {
    Widget app() => MaterialApp(theme: tvTheme(), home: const Scaffold(body: Text('x')));
    await t.pumpWidget(app());
    await t.pumpAndSettle();
    await t.pumpWidget(app());
    expect(t.binding.hasScheduledFrame, isFalse);
  });
}
