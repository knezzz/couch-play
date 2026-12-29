import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/ui/skala/skala_screen.dart';

PlayerInfo _p(int i, String n) => PlayerInfo(i, n, i, true, 0, character: characterIds[i]);

final _ps = [_p(0, 'Marko'), _p(1, 'Luka'), _p(2, 'Ana'), _p(3, 'Ivana')];

SkalaBoard _b({String clue = 'juha od rajčice', Set<int> answered = const {}, SkalaRevealData? reveal, List<PlayerInfo>? players}) => SkalaBoard(
      number: 2,
      total: 8,
      giver: _ps[0],
      left: 'Hladno',
      right: 'Vruće',
      clue: clue,
      players: players ?? _ps,
      totals: const {0: 21, 1: 6},
      seconds: 45,
      secondsLeft: 31,
      answered: answered,
      reveal: reveal,
    );

// Real Roboto (from FLUTTER_ROOT): the test font is far wider than the real one.
Future<void> _fonts() async {
  final dir = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  final r = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
    r.addFont(Future.value(ByteData.sublistView(File('$dir/Roboto-$w.ttf').readAsBytesSync())));
  }
  await r.load();
}

Future<void> _show(WidgetTester t, SkalaBoard b) async {
  await t.runAsync(_fonts);
  t.view
    ..physicalSize = const Size(1920, 1080)
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: DefaultTextStyle.merge(style: const TextStyle(fontFamily: 'Roboto'), child: SkalaScreen(b))));
  expect(t.takeException(), isNull);
}

void main() {
  testWidgets('the round: scale ends, the clue and who has sent; no target, no guesses', (t) async {
    await _show(t, _b(answered: {1}));
    expect(find.text('Hladno'), findsOneWidget);
    expect(find.text('Vruće'), findsOneWidget);
    expect(find.text('„juha od rajčice“'), findsOneWidget);
    expect(find.byKey(const ValueKey('sent-1-yes')), findsOneWidget);
    expect(find.byKey(const ValueKey('sent-2-no')), findsOneWidget);
    expect(find.byKey(const ValueKey('target')), findsNothing);
    expect(find.byKey(const ValueKey('guess-1')), findsNothing);
  });

  testWidgets('while the giver types: a waiting line, no clue', (t) async {
    await _show(t, _b(clue: ''));
    expect(find.text('Marko smišlja trag…'), findsOneWidget);
    expect(find.byKey(const ValueKey('clue')), findsNothing);
  });

  testWidgets('the reveal: target, every guess as a face, points chips', (t) async {
    final rows = [SkalaRow(_ps[1], 70, 3), SkalaRow(_ps[2], 40, 0), SkalaRow(_ps[3], null, 0)];
    await _show(t, _b(reveal: SkalaRevealData(target: 71, giverPoints: 2, rows: rows)));
    expect(find.byKey(const ValueKey('target')), findsOneWidget);
    expect(find.byKey(const ValueKey('guess-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('guess-2')), findsOneWidget);
    expect(find.byKey(const ValueKey('guess-3')), findsNothing, reason: 'no guess, no face on the bar');
    expect(find.text('+3'), findsOneWidget);
    expect(find.text('+2'), findsOneWidget);
    expect(find.text('Trag: „juha od rajčice“'), findsOneWidget);
  });

  testWidgets('16 players: guesses all on the bar and the cards still fit', (t) async {
    final many = [for (var i = 0; i < 16; i++) _p(i, 'Igrac$i')];
    final rows = [for (var i = 1; i < 16; i++) SkalaRow(many[i], 40 + i, i % 4)];
    await _show(t, _b(players: many, reveal: SkalaRevealData(target: 48, giverPoints: 2, rows: rows)));
    expect(find.byKey(const ValueKey('guess-15')), findsOneWidget);
  });
}
