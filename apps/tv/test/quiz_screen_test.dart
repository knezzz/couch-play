import 'dart:convert';
import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/strings.dart';
import 'package:tv/ui/quiz_screen.dart';
import 'package:tv/ui/tv_theme.dart';

import 'corner_room.dart';

const _svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10"><rect width="10" height="10" fill="red"/></svg>';
final _long = 'Extraordinarily long answer text that goes on and on ' * 3;

void _big(WidgetTester t) {
  t.view
    ..physicalSize = const Size(1920, 1080)
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

QuizScreen _quiz({int? correct, List<String>? choices, bool svg = true, Map<int, int>? picks, Map<int, int>? points, double remaining = 0.6, Set<int> answeredIds = const {}}) =>
    QuizScreen(
      answeredIds: answeredIds,
      question: 'Which of these is the capital of the country in the picture? ' * 2,
      packTitle: 'World Flags',
      picture: svg ? Uint8List.fromList(utf8.encode(_svg)) : null,
      pictureName: 'p.svg',
      choices: choices ?? [_long, 'Split', _long, 'Osijek'],
      number: 3,
      total: 10,
      remaining: remaining,
      answered: 2,
      expected: 4,
      correctIndex: correct,
      picks: picks ?? (correct == null ? const {} : const {0: 1, 1: 2, 2: 2}),
      points: points ?? const {0: 0, 1: 960, 2: 771, 3: 0},
      players: [for (var i = 0; i < 4; i++) PlayerInfo(i, 'Player number $i', i, true, 0, character: characterIds[i])],
      totals: const {0: 0, 1: 2710, 2: 12480, 3: 0},
    );

Future<void> _pump(WidgetTester t, QuizScreen s) async {
  await t.runAsync(loadFonts); // real widths: the strip's 40 px lines do not fit in the test font
  _big(t);
  return t.pumpWidget(MaterialApp(theme: tvTheme(), home: s));
}

double _fs(WidgetTester t, Finder f) => t.widget<Text>(f).style!.fontSize!;

Finder _face(String id) => find.byWidgetPredicate((w) => w is CharacterFace && w.id == id);

void main() {
  testWidgets('scores panel and reveal voters show the players\' characters', (t) async {
    await _pump(t, _quiz(correct: 1));
    expect(t.takeException(), isNull);
    // Everyone is in the score strip.
    for (var i = 0; i < 4; i++) {
      expect(_face(characterIds[i]), findsWidgets, reason: 'player $i');
    }
    // Player 1 voted for choice 2 (picks 0:1, 1:2, 2:2): their face is a voter mark on a tile.
    final tile2 = find.byKey(const ValueKey('tile-2'));
    expect(find.descendant(of: tile2, matching: _face(characterIds[1])), findsOneWidget);
    expect(find.descendant(of: tile2, matching: _face(characterIds[2])), findsOneWidget);
    expect(find.descendant(of: tile2, matching: _face(characterIds[0])), findsNothing);
  });

  group('question', () {
    testWidgets('header row: question N of M, pack title, answered count', (t) async {
      await _pump(t, _quiz());
      expect(t.takeException(), isNull);
      expect(find.text(Strings.questionOf(3, 10)), findsOneWidget);
      expect(find.text('World Flags'), findsOneWidget);
      expect(find.text(Strings.answered(2, 4)), findsOneWidget);
      expect(_fs(t, find.text(Strings.answered(2, 4))), 40);
    });

    testWidgets('a text-only question is 80 px, with no picture frame', (t) async {
      await _pump(t, _quiz(svg: false));
      expect(_fs(t, find.textContaining('Which of these')), 80);
      expect(find.byKey(const ValueKey('picture')), findsNothing);
    });

    testWidgets('four 200 px tiles (V2Quiz) in a 2x2 grid; long answers wrap to 3 lines inside the tile', (t) async {
      await _pump(t, _quiz(svg: false));
      for (var i = 0; i < 4; i++) {
        expect(t.getSize(find.byKey(ValueKey('tile-$i'))).height, 200);
      }
      expect(t.getTopLeft(find.byKey(const ValueKey('tile-0'))).dy, t.getTopLeft(find.byKey(const ValueKey('tile-1'))).dy);
      expect(t.getTopLeft(find.byKey(const ValueKey('tile-2'))).dy, greaterThan(t.getTopLeft(find.byKey(const ValueKey('tile-0'))).dy));
      for (final e in find.text(_long).evaluate()) {
        final h = t.getSize(find.byWidget(e.widget)).height;
        expect(h, lessThanOrEqualTo(200));
        expect((e.widget as Text).maxLines, 3);
        expect((e.widget as Text).style!.fontSize, greaterThanOrEqualTo(28));
      }
      expect(_fs(t, find.text('Split')), 64, reason: 'short answers are big (V2Quiz: 64 px, weight 900)');
      expect(t.widget<Text>(find.text('Split')).style!.fontWeight, FontWeight.w900);
      final deco = t.widget<Container>(find.byKey(const ValueKey('tile-1'))).decoration! as BoxDecoration;
      expect((deco.borderRadius! as BorderRadius).topLeft.x, 32, reason: 'radius 32');
      expect(t.getSize(find.descendant(of: find.byKey(const ValueKey('tile-1')), matching: find.byType(ShapeMark)).first).width, 60, reason: 'the shape is 60 px');
    });

    testWidgets('the tile shapes are drawn, not typed', (t) async {
      await _pump(t, _quiz());
      for (final g in ['▲', '◆', '●', '■']) {
        expect(find.text(g), findsNothing, reason: 'a glyph needs a symbol font on the TV');
      }
      expect(find.descendant(of: find.byKey(const ValueKey('tile-0')), matching: find.byType(CustomPaint)), findsWidgets);
    });

    testWidgets('answers stay at 40 px or more up to 3 lines', (t) async {
      await _pump(t, _quiz());
      expect(_fs(t, find.text('Split')), greaterThanOrEqualTo(40));
    });
  });

  // Answers that fit three in a row (long ones stack instead: village_sixteen_test).
  const fit = ['Rijeka', 'Split', 'Zagreb', 'Osijek'];

  group('reveal', () {
    testWidgets('no overflow with long text; header says The answer is', (t) async {
      await _pump(t, _quiz(correct: 2));
      expect(t.takeException(), isNull);
      expect(find.textContaining(Strings.answerIs), findsOneWidget);
      expect(find.text(Strings.answered(2, 4)), findsNothing);
    });

    testWidgets('the correct tile is large, outlined white, with a check', (t) async {
      await _pump(t, _quiz(choices: fit, correct: 2, svg: false));
      final big = find.byKey(const ValueKey('tile-2'));
      expect(t.getSize(big).height, 168);
      expect(find.descendant(of: big, matching: find.byIcon(Icons.check)), findsOneWidget);
      final deco = t.widget<Container>(big).decoration! as BoxDecoration;
      expect(deco.border!.top.color, tvText);
      for (final i in [0, 1, 3]) {
        expect(t.getSize(find.byKey(ValueKey('tile-$i'))).height, 120);
        expect(find.descendant(of: find.byKey(ValueKey('tile-$i')), matching: find.byIcon(Icons.check)), findsNothing);
      }
    });

    testWidgets('the 3 wrong tiles sit in one row as 25% tints', (t) async {
      await _pump(t, _quiz(choices: fit, correct: 2));
      final ys = [0, 1, 3].map((i) => t.getTopLeft(find.byKey(ValueKey('tile-$i'))).dy).toSet();
      expect(ys.length, 1);
      expect(ys.single, greaterThan(t.getTopLeft(find.byKey(const ValueKey('tile-2'))).dy));
      final fill = (t.widget<Container>(find.byKey(const ValueKey('tile-1'))).decoration! as BoxDecoration).color!;
      expect(fill.a, closeTo(0.25, 0.01));
      expect(find.byType(Opacity), findsNothing, reason: 'the voter dots must not be dimmed');
    });

    testWidgets('voters: white-ringed dots, 48 px on the correct tile, 44 px on wrong ones', (t) async {
      await _pump(t, _quiz(choices: fit, correct: 2)); // picks {0:1, 1:2, 2:2}
      Iterable<Size> dots(int tile) => find
          .descendant(of: find.byKey(ValueKey('tile-$tile')), matching: find.byType(PlayerDot))
          .evaluate()
          .map((e) => t.getSize(find.byWidget(e.widget)));
      expect(dots(2), [const Size(48, 48), const Size(48, 48)]);
      expect(dots(1), [const Size(44, 44)]);
      expect(dots(0), isEmpty);
      for (final e in find.byType(PlayerDot).evaluate().where((e) => (e.widget as PlayerDot).ring)) {
        final box = (find.descendant(of: find.byWidget(e.widget), matching: find.byType(Container)).evaluate().first.widget as Container)
            .decoration! as BoxDecoration;
        // A colour dot has a white border; a character sits on a white disc.
        expect(box.border?.top.color ?? box.color, Colors.white);
        expect(box.border != null ? box.color!.a : 1.0, 1.0);
      }
    });

    testWidgets('Score strip (UiScoreStrip): everyone with grouped total, +points chip green, none for 0', (t) async {
      await _pump(t, _quiz(choices: fit, correct: 2));
      expect(find.byKey(const ValueKey('score-strip')), findsOneWidget);
      expect(find.text(grouped(12480)), findsOneWidget);
      expect(find.text(grouped(2710)), findsOneWidget);
      expect(find.text('+960'), findsOneWidget);
      expect(find.text('+771'), findsOneWidget);
      expect(find.byKey(const ValueKey('strip-chip-0')), findsNothing, reason: 'player 0 scored nothing: no chip');
      expect(find.byKey(const ValueKey('strip-chip-1')), findsOneWidget);
      // The tiles sit along the bottom, in one row, under the answers.
      final tile = t.getRect(find.byKey(const ValueKey('strip-tile-1')));
      expect(tile.top, greaterThan(t.getRect(find.byKey(const ValueKey('tile-0'))).bottom));
      expect(t.getRect(find.byKey(const ValueKey('strip-tile-2'))).top, tile.top);
      // The chip goes after 3 s.
      await t.pump(const Duration(seconds: 4));
      expect(t.widget<FadeTransition>(find.ancestor(of: find.byKey(const ValueKey('strip-chip-1')), matching: find.byType(FadeTransition)).first).opacity.value, 0);
    });

    testWidgets('Score strip, 16 players: only the scorers, names 40 px, rows of 4 past 8', (t) async {
      _big(t);
      final ps = [for (var i = 0; i < 16; i++) PlayerInfo(i, 'Igrac $i', i, true, 0, character: characterIds[i % characterIds.length])];
      await t.pumpWidget(MaterialApp(
        theme: tvTheme(),
        home: QuizScreen(
          question: 'q',
          packTitle: 'P',
          choices: const ['a', 'b', 'c', 'd'],
          number: 1,
          total: 2,
          remaining: 0.5,
          answered: 16,
          expected: 16,
          correctIndex: 0,
          players: ps,
          totals: {for (var i = 0; i < 16; i++) i: 100 + i},
          points: {for (var i = 0; i < 12; i++) i: 500},
        ),
      ));
      expect(t.takeException(), isNull);
      for (var i = 0; i < 16; i++) {
        expect(find.byKey(ValueKey('strip-tile-$i')), i < 12 ? findsOneWidget : findsNothing, reason: 'player $i');
      }
      final tops = {for (var i = 0; i < 12; i++) t.getTopLeft(find.byKey(ValueKey('strip-tile-$i'))).dy};
      expect(tops, hasLength(3), reason: '12 scorers: three rows of 4');
      expect(_fs(t, find.text('Igrac 3')), 40);
    });

    testWidgets('the strip lists only players in the quiz', (t) async {
      _big(t);
      await t.pumpWidget(MaterialApp(
        theme: tvTheme(),
        home: QuizScreen(
          question: 'q',
          packTitle: 'P',
          choices: const ['a', 'b', 'c', 'd'],
          number: 1,
          total: 2,
          remaining: 0.5,
          answered: 1,
          expected: 1,
          correctIndex: 0,
          players: [
            PlayerInfo(0, 'Quizzer', 0, true, 0),
            PlayerInfo(1, 'Latecomer', 1, true, 0),
            PlayerInfo(2, 'Botty', 2, true, 0, bot: true),
          ],
          totals: const {0: 750},
          points: const {0: 750},
        ),
      ));
      expect(find.text('Quizzer'), findsOneWidget);
      expect(find.text('Latecomer'), findsNothing);
      expect(find.text('Botty'), findsNothing);
    });
  });
    testWidgets('8 voters on a wrong tile: at most 3 marks, the answer keeps its room', (t) async {
      _big(t);
      await t.pumpWidget(MaterialApp(
        theme: tvTheme(),
        home: QuizScreen(
          question: 'q',
          packTitle: 'P',
          choices: const ['The right one', 'A fairly long wrong answer here', 'c', 'd'],
          number: 1,
          total: 2,
          remaining: 0.5,
          answered: 8,
          expected: 8,
          correctIndex: 0,
          picks: {for (var i = 0; i < 8; i++) i: 1},
          points: const {},
          players: [for (var i = 0; i < 8; i++) PlayerInfo(i, 'P$i', i, true, 0)],
          totals: {for (var i = 0; i < 8; i++) i: 0},
        ),
      ));
      expect(t.takeException(), isNull);
      final tile = find.byKey(const ValueKey('tile-1'));
      expect(find.descendant(of: tile, matching: find.byType(PlayerDot)).evaluate().length, lessThanOrEqualTo(3));
      expect(find.descendant(of: tile, matching: find.text('+6')), findsOneWidget, reason: '8 voters: 2 dots and +6');
      expect(t.getRect(find.descendant(of: tile, matching: find.text('+6'))).height, greaterThanOrEqualTo(40 - 0.5), reason: 'the +N marker is drawn at 40 px');
      final answer = find.descendant(of: tile, matching: find.text('A fairly long wrong answer here'));
      expect(t.getSize(answer).width, greaterThan(150), reason: 'the answer keeps its room');
      // 1 or 2 voters never show a +N.
    });

    testWidgets('1 or 2 voters get dots and no +N', (t) async {
      await _pump(t, _quiz(choices: fit, correct: 2));
      for (final i in [1, 2]) {
        expect(find.descendant(of: find.byKey(ValueKey('tile-$i')), matching: find.textContaining('+')), findsNothing);
      }
    });

  group('V2Quiz look', () {
    testWidgets('the faces of the players who have answered sit beside the count; nobody else\'s', (t) async {
      await _pump(t, _quiz(svg: false, answeredIds: const {0, 2}));
      Finder inHeader(String id) => find.byWidgetPredicate((w) => w is CharacterFace && w.id == id && w.size == 52);
      expect(inHeader(characterIds[0]), findsOneWidget);
      expect(inHeader(characterIds[2]), findsOneWidget);
      expect(inHeader(characterIds[1]), findsNothing);
      expect(inHeader(characterIds[3]), findsNothing);
      expect(find.text(Strings.answered(2, 4)), findsOneWidget);
    });

    testWidgets('no faces before anybody has answered, and none in the reveal', (t) async {
      await _pump(t, _quiz(svg: false, answeredIds: const {}));
      expect(find.byWidgetPredicate((w) => w is CharacterFace && w.size == 52), findsNothing);
      await _pump(t, _quiz(svg: false, answeredIds: const {0}, correct: 1));
      expect(find.byWidgetPredicate((w) => w is CharacterFace && w.size == 52), findsNothing, reason: 'the reveal has its own header');
    });

    testWidgets('the question screen has the gradient background #0B0B18 to #161232', (t) async {
      await _pump(t, _quiz(svg: false));
      final box = t.widgetList<DecoratedBox>(find.byType(DecoratedBox)).firstWhere((b) => b.decoration is BoxDecoration && (b.decoration as BoxDecoration).gradient != null);
      final g = (box.decoration as BoxDecoration).gradient! as LinearGradient;
      expect(g.colors.first, const Color(0xFF0B0B18));
      expect(g.colors[1], const Color(0xFF161232));
    });
  });
}
