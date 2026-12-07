// Task 63 QA: with 9 to 16 no house, tree, name or the centre sign sits on another. Houses and trees
// are painted, so this checks their rects, not widgets. Real Roboto (from FLUTTER_ROOT).
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/ui/quiz_screen.dart';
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
        whole(t, eight[i], 'quiz $n');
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
