import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/ui/postotak/postotak_screen.dart';

PlayerInfo _p(int i, String n) => PlayerInfo(i, n, i, true, 0, character: characterIds[i]);

final _ps = [_p(0, 'Ana'), _p(1, 'Luka'), _p(2, 'Ivana'), _p(3, 'Petra')];

PostotakBoard _b({int? said, Set<int> answered = const {}, PostotakRevealData? reveal}) => PostotakBoard(
      number: 3,
      total: 8,
      question: 'Koliko od 100 Amerikanaca jede pizzu nožem i vilicom?',
      subline: 'Anketa: YouGov, SAD, 2025',
      setter: _ps[0],
      players: _ps,
      totals: const {0: 3, 1: 2, 2: 1, 3: 0},
      seconds: 30,
      secondsLeft: 18,
      said: said,
      answered: answered,
      reveal: reveal,
    );

// Real Roboto (from FLUTTER_ROOT), so a fit check means what it says; the test font is far wider.
Future<void> _fonts() async {
  final dir = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  final r = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
    r.addFont(Future.value(ByteData.sublistView(File('$dir/Roboto-$w.ttf').readAsBytesSync())));
  }
  await r.load();
}

Future<void> _show(WidgetTester t, PostotakBoard b) async {
  await t.runAsync(_fonts);
  t.view
    ..physicalSize = const Size(1920, 1080)
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: DefaultTextStyle.merge(style: const TextStyle(fontFamily: 'Roboto'), child: PostotakScreen(b))));
  expect(t.takeException(), isNull);
}

void main() {
  testWidgets('the setter picks: question and source, no number, no percent', (t) async {
    await _show(t, _b());
    expect(find.text('Ana bira broj'), findsOneWidget);
    expect(find.textContaining('YouGov'), findsOneWidget);
    expect(find.byKey(const ValueKey('said')), findsNothing);
    expect(find.byKey(const ValueKey('percent')), findsNothing);
    expect(find.text('18 s'), findsOneWidget);
  });

  testWidgets('guessing shows the setter number and who has voted, not what', (t) async {
    await _show(t, _b(said: 58, answered: {1}));
    expect(find.text('58 %'), findsOneWidget);
    expect(find.byKey(const ValueKey('voted-1-yes')), findsOneWidget);
    expect(find.byKey(const ValueKey('voted-2-no')), findsOneWidget);
    expect(find.byKey(const ValueKey('voted-0-yes')), findsNothing, reason: 'the setter does not vote');
    expect(find.byKey(const ValueKey('percent')), findsNothing);
  });

  testWidgets('the reveal: the true percent, 62 lit figures, who said what', (t) async {
    const r = PostotakRevealData(percent: 62, setterPoints: 3, rows: []);
    final rows = [PostotakRow(_ps[1], true, 1), PostotakRow(_ps[2], false, 0), PostotakRow(_ps[3], true, 1)];
    await _show(t, _b(said: 58, reveal: PostotakRevealData(percent: r.percent, setterPoints: r.setterPoints, rows: rows)));
    expect(find.byKey(const ValueKey('fig-0-off')), findsOneWidget, reason: 'the fill starts empty');
    await t.pump(PostotakFigures.duration);
    expect(find.text('62 %'), findsOneWidget);
    expect(find.byKey(const ValueKey('fig-61-on')), findsOneWidget);
    expect(find.byKey(const ValueKey('fig-62-off')), findsOneWidget);
    expect(find.textContaining('Više: Luka, Petra'), findsOneWidget);
    expect(find.textContaining('Manje: Ivana'), findsOneWidget);
    expect(find.text('+1'), findsWidgets);
    expect(find.text('+3'), findsWidgets);
  });

  testWidgets('a setter who sent nothing: no number line, no direction', (t) async {
    await _show(t, _b(reveal: const PostotakRevealData(percent: 40, setterPoints: 0, rows: [])));
    expect(find.text('Ana nije poslao broj'), findsOneWidget);
    expect(find.textContaining('Više:'), findsNothing);
  });

  testWidgets('16 players still fit the bottom row', (t) async {
    final many = [for (var i = 0; i < 16; i++) _p(i, 'Igrac$i')];
    final b = PostotakBoard(number: 1, total: 12, question: 'q?', subline: 's', setter: many[0], players: many, totals: const {}, seconds: 30, secondsLeft: 30);
    await _show(t, b);
  });
}
