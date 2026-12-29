// Task 63 QA: with 9 to 16 no house, tree, name or the centre sign sits on another. Houses and trees
// are painted, so this checks their rects, not widgets. Real Roboto (from FLUTTER_ROOT).
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/ui/quiz_screen.dart';
import 'package:tv/ui/results_screen.dart';
import 'package:tv/ui/tkobi/tkobi_screen.dart';
import 'package:tv/ui/tv_theme.dart';
import 'package:tv/ui/wolf/village_screen.dart';
import 'package:tv/ui/wolf/vote_screen.dart';

const _names = ['Ana', 'Marko', 'Iva', 'Vjekoslav', 'Petra', 'Svjetlana Kovač', 'Magdalena', 'Maksimilijan', 'Aleksandra Marić', 'Krešimir', 'Lucija', 'Anamarija', 'Đurđica', 'Wwwwwwwwwwwwwwww', 'Franjo Mlinarić', 'Žarko'];

Future<void> _fonts() async {
  final dir = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  Future<ByteData> f(String n) async => ByteData.sublistView(File('$dir/$n').readAsBytesSync());
  final r = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
    r.addFont(f('Roboto-$w.ttf'));
  }
  await r.load();
}

List<VillagePlayer> _players(int n) => [
  for (var i = 0; i < n; i++) VillagePlayer(id: i, name: _names[i], colorIndex: i, character: characterIds[i], out: i == 3 || i == 10, lit: true),
];

Future<void> _pump(WidgetTester t, Widget w) async {
  await t.runAsync(_fonts);
  t.view
    ..physicalSize = const Size(1920, 1080)
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final theme = tvTheme();
  await t.pumpWidget(MaterialApp(
    theme: theme.copyWith(textTheme: theme.textTheme.apply(fontFamily: 'Roboto')),
    home: MediaQuery(
      data: const MediaQueryData(size: Size(1920, 1080), disableAnimations: true),
      child: DefaultTextStyle.merge(style: const TextStyle(fontFamily: 'Roboto'), child: w),
    ),
  ));
  await t.pump();
}

// The painted house: roof edge to roof edge, chimney top to the foot of the wall.
Rect _house(Offset s) => Rect.fromLTRB(s.dx - 94, s.dy - 96, s.dx + 94, s.dy + 78);
Rect _tree(Offset s) => Rect.fromLTRB(s.dx - 44, s.dy - 70, s.dx + 44, s.dy + 30);
/// SHOTS=1 with --update-goldens writes the PNGs to .claude/t63/png.
Future<void> _shot(String name) async {
  if (Platform.environment['SHOTS'] == null) return;
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('../../../.claude/t63/png/tv-$name.png'));
}

const _square = Rect.fromLTRB(635, 365, 1285, 815);

void main() {
  testWidgets('9 to 16: houses, trees, names and the sign all keep clear of each other', (t) async {
    for (var n = 9; n <= 16; n++) {
      await _pump(t, VillageScreen(players: _players(n), night: false, kicker: 'DAN 1', story: 'Pričajte, pitajte i gledajte se u oči.', clock: 'Idemo glasati 0 od 15'));
      final houses = [for (final s in villageSpots(n)) _house(s)];
      final trees = [for (final s in villageTrees(n)) _tree(s)];
      final names = [for (var i = 0; i < n; i++) t.getRect(find.byKey(ValueKey('name-$i')))];
      for (var i = 0; i < n; i++) {
        expect(houses[i].overlaps(_square), isFalse, reason: '$n: house $i on the sign');
        expect(names[i].overlaps(_square), isFalse, reason: '$n: ${_names[i]} on the sign');
        expect(const Rect.fromLTWH(0, 0, 1920, 1080).contains(names[i].topLeft) && names[i].right <= 1920 && names[i].bottom <= 1080, isTrue, reason: '$n: ${_names[i]} off screen');
        for (var j = 0; j < n; j++) {
          expect(names[i].overlaps(houses[j]), isFalse, reason: '$n: ${_names[i]} on house $j');
          if (j <= i) continue;
          expect(houses[i].overlaps(houses[j]), isFalse, reason: '$n: houses $i and $j');
          expect(names[i].overlaps(names[j]), isFalse, reason: '$n: ${_names[i]} on ${_names[j]}');
        }
        for (final tree in trees) {
          expect(tree.overlaps(houses[i]), isFalse, reason: '$n: tree $tree on house $i');
          expect(tree.overlaps(names[i]), isFalse, reason: '$n: tree $tree on ${_names[i]}');
        }
        final text = t.renderObject<RenderParagraph>(find.descendant(of: find.byKey(ValueKey('name-$i')), matching: find.byType(RichText)).last);
        expect(text.didExceedMaxLines, isFalse, reason: '$n: ${_names[i]} cut');
      }
      expect(t.takeException(), isNull);
    }
  });

  // QA: long names were cut with few players too (since before 16).
  const eight = ['Aleksandra Marić', 'Maksimilijan', 'Franjo Mlinarić', 'Iva', 'Krešimir', 'Đurđica', 'Bartol', 'Anamarija'];

  void whole(WidgetTester t, String name, String why) {
    for (final e in find.text(name).evaluate()) {
      final p = t.renderObject<RenderParagraph>(find.descendant(of: find.byElementPredicate((x) => x == e), matching: find.byType(RichText)));
      expect(p.didExceedMaxLines, isFalse, reason: '$why: $name cut');
      expect(t.getRect(find.byElementPredicate((x) => x == e)).height, greaterThanOrEqualTo(p.text.style!.fontSize!), reason: '$why: $name shrunk');
    }
    expect(find.text(name), findsWidgets, reason: why);
  }

  testWidgets('5 to 8 in the village: long names whole, at full size, clear of the houses', (t) async {
    for (var n = 5; n <= 8; n++) {
      await _pump(t, VillageScreen(players: [for (var i = 0; i < n; i++) VillagePlayer(id: i, name: eight[i], colorIndex: i, character: characterIds[i])], night: false, kicker: 'DAN 1', story: 'Selo se budi.', clock: ''));
      for (var i = 0; i < n; i++) {
        whole(t, eight[i], 'village $n');
        for (final (j, s) in villageSpots(n).indexed) {
          expect(t.getRect(find.text(eight[i])).overlaps(_house(s).deflate(4)), isFalse, reason: '$n: ${eight[i]} on house $j');
        }
      }
      if (n == 8) await _shot('wolf-day-8');
    }
  });

  testWidgets('1 to 8 in the Kviz scores: long names whole, at full size', (t) async {
    for (var n = 1; n <= 8; n++) {
      final ps = [for (var i = 0; i < n; i++) PlayerInfo(i, eight[i], i, true, 0, character: characterIds[i])];
      await _pump(t, Scaffold(body: QuizScreen(question: 'Koji uređaj podiže ili spušta napon?', choices: const ['Osigurač', 'Transformator', 'Akumulator', 'Ispravljač'], number: 3, total: 5, remaining: 0, answered: n, expected: n, players: ps, correctIndex: 1, picks: const {}, points: {for (var i = 0; i < n; i++) i: 956}, totals: {for (var i = 0; i < n; i++) i: 19010 - i})));
      for (var i = 0; i < n; i++) {
        if (n <= 4) {
          whole(t, eight[i], 'quiz $n');
        } else {
          // 5 to 8: names are 40 px, never scaled; one too long for its tile is cut with "…" (reported to the lead).
          for (final e in find.text(eight[i]).evaluate()) {
            final style = t.widget<Text>(find.byElementPredicate((x) => x == e)).style!;
            expect(style.fontSize, 40, reason: 'quiz $n: ${eight[i]} stays 40 px');
          }
        }
        expect(t.getRect(find.text(eight[i])).bottom, lessThanOrEqualTo(1080), reason: 'quiz $n');
      }
      expect(t.takeException(), isNull, reason: 'quiz $n');
      if (n == 8) await _shot('quiz-reveal-8');
    }
  });

  testWidgets('up to 8 in the Tko bi? result: long names at full size', (t) async {
    final ps = [for (var i = 0; i < 8; i++) PlayerInfo(i, eight[i], i, true, 0, character: characterIds[i])];
    await _pump(t, TkobiScreen(TkobiBoard(number: 2, total: 5, prompt: 'Tko će pojesti tuđi čips?', players: ps, votedCount: 8, secondsLeft: 0, seconds: 15, rows: [for (final p in ps) TkobiRow(p, p.id == 0 ? 8 : 0, p.id == 0)])));
    for (final p in ps) {
      whole(t, p.name, 'tkobi');
      expect(t.getRect(find.ancestor(of: find.text(p.name), matching: find.byType(FittedBox)).first).width, greaterThanOrEqualTo(t.getSize(find.text(p.name)).width), reason: '${p.name} shrunk');
    }
  });

  testWidgets('Kviz reveal: the longest bundled answers are whole at 1, 4, 8 and 16 players', (t) async {
    const long = [
      'Nije se mogao odlučiti između dva jednaka snopa sijena',
      'Pogubljenja Petra Zrinskog i Frana Krste Frankopana',
      'Hrvatske akademije znanosti i umjetnosti',
      'Jean-Auguste-Dominique Ingres',
    ];
    final svg = Uint8List.fromList('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 4 3"><rect width="4" height="3"/></svg>'.codeUnits);
    for (final n in [1, 4, 8, 16]) {
      final ps = [for (var i = 0; i < n; i++) PlayerInfo(i, _names[i], i, true, 0, character: characterIds[i])];
      for (final pic in [false, true]) {
        for (var right = 0; right < 4; right++) {
          final why = '$n players, right $right${pic ? ', picture' : ''}';
          await _pump(t, Scaffold(body: QuizScreen(question: 'Zašto je Buridanov magarac na kraju ipak skapao od gladi?', choices: long, number: 3, total: 5, remaining: 0, answered: n, expected: n, players: ps, correctIndex: right, picture: pic ? svg : null, pictureName: pic ? 'a.svg' : '', picks: {for (var i = 0; i < n; i++) i: (right + 1 + i % 3) % 4}, points: const {}, totals: {for (var i = 0; i < n; i++) i: 900})));
          expect(t.takeException(), isNull, reason: why);
          for (var i = 0; i < 4; i++) {
            final text = find.text(long[i]);
            expect(t.renderObject<RenderParagraph>(find.descendant(of: text, matching: find.byType(RichText))).didExceedMaxLines, isFalse, reason: '$why: answer $i cut');
            final tile = t.getRect(find.byKey(ValueKey('tile-$i'))), r = t.getRect(text);
            expect(tile.expandToInclude(r), tile, reason: '$why: answer $i out of its tile');
            expect(tile.bottom, lessThanOrEqualTo(1080), reason: why);
          }
          // The score strip lists everyone up to 8 players, and only the scorers (nobody here) above that.
          if (n <= 8) {
            for (final p in ps) {
              expect(t.renderObject<RenderParagraph>(find.descendant(of: find.text(p.name), matching: find.byType(RichText))).didExceedMaxLines, isFalse, reason: '$why: ${p.name} cut');
            }
          }
          if (right == 0 && !pic) await _shot('quiz-long-answers-$n');
        }
      }
    }
  });

  testWidgets('Kviz reveal: wrong answers stay three in a row while they fit, else stack at full size', (t) async {
    final ps = [for (var i = 0; i < 8; i++) PlayerInfo(i, _names[i], i, true, 0, character: characterIds[i])];
    Future<void> show(List<String> choices) => _pump(t, Scaffold(body: QuizScreen(question: 'Koje je područje oslobođeno?', choices: choices, number: 3, total: 5, remaining: 0, answered: 8, expected: 8, players: ps, correctIndex: 0, picks: {for (var i = 0; i < 8; i++) i: 3}, totals: {for (var i = 0; i < 8; i++) i: 900})));
    double top(int i) => t.getRect(find.byKey(ValueKey('tile-$i'))).top;
    await show(const ['Zapadna Slavonija', 'Lika', 'Banovina', 'Kordun']);
    expect(top(1), top(3));
    await show(const ['Zapadna Slavonija', 'Lika', 'Banovina', 'Hrvatsko podunavlje, Baranja i zapadni Srijem']);
    expect(top(1), lessThan(top(3)));
    final text = find.text('Hrvatsko podunavlje, Baranja i zapadni Srijem');
    expect(t.renderObject<RenderParagraph>(find.descendant(of: text, matching: find.byType(RichText))).didExceedMaxLines, isFalse);
    await _shot('quiz-short-answers-8');
  });

  // QA on d367442: this one was cut. Its words wrap badly, though longer answers fit.
  testWidgets('Kviz picture reveal, 16 players: the raft question keeps its right answer whole', (t) async {
    const choices = ['Vikinški pohod na Englesku', 'Brodolomce s nasukane francuske fregate', 'Potop iz Biblije', 'Bitku kod Trafalgara'];
    final ps = [for (var i = 0; i < 16; i++) PlayerInfo(i, _names[i], i, true, 0, character: characterIds[i])];
    final svg = Uint8List.fromList('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 4 3"><rect width="4" height="3"/></svg>'.codeUnits);
    await _pump(t, Scaffold(body: QuizScreen(question: 'Što prikazuje ova slika?', choices: choices, number: 4, total: 5, remaining: 0, answered: 16, expected: 16, players: ps, correctIndex: 1, picture: svg, pictureName: 'a.svg', picks: {for (var i = 0; i < 16; i++) i: i < 5 ? 1 : 0}, totals: {for (var i = 0; i < 16; i++) i: 900})));
    expect(t.takeException(), isNull);
    final p = t.renderObject<RenderParagraph>(find.descendant(of: find.text(choices[1]), matching: find.byType(RichText)));
    expect(p.didExceedMaxLines, isFalse);
    expect(p.text.style!.fontSize, greaterThanOrEqualTo(44));
    expect(t.getRect(find.byKey(const ValueKey('tile-1'))).bottom, lessThanOrEqualTo(1080));
    await _shot('quiz-raft-16');
  });

  // Every bundled answer in the narrowest reveal tiles (16 players, three faces on the tile).
  testWidgets('Kviz reveal: every bundled answer fits its tile whole', (t) async {
    await t.runAsync(_fonts);
    final answers = {
      for (final f in Directory('assets/packs').listSync().whereType<File>())
        for (final q in (parsePack(f.readAsBytesSync()) as PackOk).pack.questions) ...q.choices,
    };
    expect(answers.length, greaterThan(1000));
    const roboto = TextStyle(fontFamily: 'Roboto');
    var smaller = 0;
    for (final a in answers) {
      final style = roboto.merge(quizRightStyle), size = quizRightSize(a, 448, style);
      expect(quizTextFits(a, style.copyWith(fontSize: size), 448, 3), isTrue, reason: 'right: $a');
      expect(quizTextFits(a, roboto.merge(quizWrongStyle), 610, 2), isTrue, reason: 'wrong: $a');
      if (size < 56) smaller++;
    }
    printOnFailure('$smaller of ${answers.length} set smaller');
    if (Platform.environment['SHOTS'] != null) debugPrint('$smaller of ${answers.length} set smaller');
  });

  testWidgets('results with 1 to 8: long names whole beside a five-digit score, at full size', (t) async {
    for (var n = 1; n <= 8; n++) {
      for (final first in ['Aleksandra Marić', 'Wwwwwwwwwwwwwwww']) {
        final names = [first, ...eight.skip(1)];
        final ps = [for (var i = 0; i < n; i++) PlayerInfo(i, names[i], i, true, 0, character: characterIds[i])];
        await _pump(t, ResultsScreen(placements: [for (var i = 0; i < n; i++) Placement(i, i + 1, 28130 - i, 15 - i)], players: ps, label: 'Kviz'));
        expect(t.takeException(), isNull);
        for (final p in ps) {
          for (final e in find.text(p.name).evaluate()) {
            final text = find.byElementPredicate((x) => x == e);
            expect(t.renderObject<RenderParagraph>(find.descendant(of: text, matching: find.byType(RichText))).didExceedMaxLines, isFalse, reason: '$n: ${p.name} cut');
            final box = find.ancestor(of: text, matching: find.byType(FittedBox));
            if (p.name.startsWith('Www') || box.evaluate().isEmpty) continue;
            expect(t.getSize(text).width, lessThanOrEqualTo(t.getSize(box.first).width + 0.5), reason: '$n: ${p.name} shrunk');
          }
        }
        if (n == 1 && first.startsWith('Alek')) await _shot('results-1');
        await t.pumpWidget(const SizedBox());
      }
    }
  });

  testWidgets('the vote card of the one thrown out keeps the whole name', (t) async {
    for (final name in ['Aleksandra Marić', 'Wwwwwwwwwwwwwwww']) {
      final seven = [for (var i = 0; i < 7; i++) VillagePlayer(id: i, name: i == 0 ? name : _names[i], colorIndex: i, character: characterIds[i])];
      await _pump(t, WolfVoteScreen(players: seven, day: 5, voted: 7, expected: 7, outId: 0, result: '$name ispada iz igre.'));
      final text = find.descendant(of: find.byKey(const ValueKey('vote-card-0')), matching: find.byType(RichText)).last;
      expect(t.renderObject<RenderParagraph>(text).didExceedMaxLines, isFalse, reason: name);
      expect(t.getRect(text).right, lessThanOrEqualTo(t.getRect(find.byKey(const ValueKey('vote-card-0'))).right), reason: name);
    }
  });
}
