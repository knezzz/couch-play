import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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

Future<void> _show(WidgetTester t, PostotakBoard b, {Size size = const Size(1920, 1080)}) async {
  await t.runAsync(_fonts);
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: DefaultTextStyle.merge(style: const TextStyle(fontFamily: 'Roboto'), child: PostotakScreen(b))));
  final ex = t.takeException();
  expect(ex, isNull, reason: '$ex');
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

  testWidgets('the 16-player reveal: 15 guessers with 16-character names fit at both sizes, counts instead of names', (t) async {
    final many = [for (var i = 0; i < 16; i++) _p(i, 'Igrac${'W' * 11}$i')];
    final rows = [for (var i = 1; i < 16; i++) PostotakRow(many[i], i % 2 == 0, i % 3 == 0 ? 1 : 0)];
    final b = PostotakBoard(
        number: 1,
        total: 12,
        question: 'Koliko posto Hrvata zna plivati i ne boji se dubine mora?',
        subline: 'Anketa: Hrvatski zavod za statistiku, 2021',
        setter: many[0],
        players: many,
        totals: const {},
        seconds: 30,
        secondsLeft: 30,
        said: 40,
        reveal: PostotakRevealData(percent: 60, setterPoints: 1, rows: rows));
    for (final size in const [Size(1920, 1080), Size(960, 540)]) {
      await _show(t, b, size: size);
      expect(find.textContaining('Više: 7 · Manje: 8'), findsOneWidget, reason: '15 guessers: counts, 7 even ids, 8 odd');
      expect(find.descendant(of: find.byKey(const ValueKey('votes-line')), matching: find.textContaining('WWWWW')), findsNothing, reason: 'no names in the votes line');
    }
  });

  testWidgets('up to 4 guessers the reveal still names them, long names included', (t) async {
    // 16 characters of ordinary letters (Roboto widths); the 16-player test above uses the very widest letters.
    const long = ['Bartolomej Ivank', 'Marijana Horvati', 'Domagoj Kovačevi', 'Tihomir Jurišić', 'Antonija Perkov', 'Slavenka Mrkonji'];
    final ps = [_p(0, 'Setter'), for (var i = 0; i < 4; i++) _p(i + 1, long[i])];
    final rows = [for (var i = 1; i <= 4; i++) PostotakRow(ps[i], i % 2 == 0, 0)];
    final b = PostotakBoard(number: 1, total: 12, question: 'Koliko posto Hrvata zna plivati i ne boji se dubine mora?', subline: 'Anketa: HZS, 2021', setter: ps[0], players: ps, totals: const {}, seconds: 30, secondsLeft: 30, said: 40, reveal: PostotakRevealData(percent: 60, setterPoints: 1, rows: rows));
    await _show(t, b);
    expect(find.textContaining('Više: ${ps[2].name}'), findsOneWidget);
    expect(find.textContaining(ps[4].name), findsWidgets);
  });

  testWidgets('an ordinary 16-character setter name is not ellipsized in the header at 1920', (t) async {
    final ps = [_p(0, 'Konstantina Mari'), _p(1, 'Ana')];
    final b = PostotakBoard(number: 1, total: 12, question: 'q?', subline: 's', setter: ps[0], players: ps, totals: const {}, seconds: 30, secondsLeft: 30);
    await _show(t, b);
    final p = t.renderObject<RenderParagraph>(find.byKey(const ValueKey('setter-name')));
    expect(p.didExceedMaxLines, isFalse);
    expect(find.text('Konstantina Mari'), findsOneWidget);
  });
}
