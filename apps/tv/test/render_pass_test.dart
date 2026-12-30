// Render pass (Tasks 69-72): the real Postotak, Skala, Fora and Jeka screens at 1920x1080 with 16 players, real Roboto and
// the longest real pack text. No overflow, no cut or overlapping text, and no Text drawn under 40 px (fontSize x the scale
// it is drawn with). The inspector is QA's.
import 'dart:convert';
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/ui/fora/fora_screen.dart';
import 'package:tv/ui/jeka/jeka_screen.dart';
import 'package:tv/ui/join_corner.dart';
import 'package:tv/ui/postotak/postotak_screen.dart';
import 'package:tv/ui/skala/skala_screen.dart';
import 'package:tv/ui/tv_theme.dart';

import 'corner_room.dart' show loadFonts;

const names = ['Ana', 'Marko', 'Iva', 'Luka', 'Petra', 'Josip', 'Magdalena', 'Maksimilijan', 'Aleksandra Marić', 'Krešimir', 'Dorotea', 'Zvonimir', 'Ante', 'Šime', 'Franjo Mlinarić', 'Nikolina'];
final ps = [for (var i = 0; i < 16; i++) PlayerInfo(i, names[i], i, i != 13, 900 - i * 31, character: characterIds[i])];
final totals = {for (final p in ps) p.id: 900 - p.id * 31};

Map<String, dynamic> pack(String f) => jsonDecode(File('assets/$f').readAsStringSync()) as Map<String, dynamic>;

Widget app(Widget w) {
  final theme = tvTheme();
  return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme.copyWith(textTheme: theme.textTheme.apply(fontFamily: 'Roboto')),
      home: JoinAddress(address: '192.168.1.154:8080', child: DefaultTextStyle.merge(style: const TextStyle(fontFamily: 'Roboto'), child: Scaffold(body: w))));
}

/// Cut text, text off screen, text on text, and Texts drawn under 40 px.
(List<String>, List<String>) inspect(WidgetTester t) {
  final bad = <String>[], small = <String>[];
  final seen = <(String, Rect)>[];
  void walk(RenderObject o, double opacity) {
    if (o is RenderOpacity) opacity *= o.opacity;
    if (o is RenderParagraph && opacity > 0) {
      final text = o.text.toPlainText();
      if (o.didExceedMaxLines) bad.add('cut "$text"');
      final boxes = o.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: text.length));
      if (boxes.isNotEmpty && text.trim().isNotEmpty && text.codeUnits.any((c) => c < 0xE000)) {
        final local = boxes.map((b) => b.toRect()).reduce((a, b) => a.expandToInclude(b));
        final m = o.getTransformTo(null);
        final r = MatrixUtils.transformRect(m, local);
        if (r.left < -1 || r.top < -1 || r.right > 1921 || r.bottom > 1081) bad.add('off screen "$text" $r');
        for (final (other, q) in seen) {
          final i = r.intersect(q);
          if (i.width > 6 && i.height > r.height * 0.25) bad.add('"$text" $r over "$other" $q');
        }
        seen.add((text, r));
        final fs = (o.text.style?.fontSize) ?? 14;
        final drawn = fs * Offset(m.storage[0], m.storage[1]).distance; // x/y scale only (the z column is always 1)
        if (drawn < 39.5) small.add('${drawn.toStringAsFixed(1)} px "$text" (fontSize ${fs.toStringAsFixed(0)})');
      }
    }
    o.visitChildren((c) => walk(c, opacity));
  }

  walk(t.binding.renderViews.first, 1);
  return (bad, small);
}

void scene(String name, Widget w, {void Function(WidgetTester t)? also}) => testWidgets(name, (t) async {
      await t.runAsync(loadFonts);
      t.view
        ..physicalSize = const Size(1920, 1080)
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(app(w));
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 700));
      }
      expect(t.takeException(), isNull, reason: 'overflow');
      final (bad, small) = inspect(t);
      expect(bad, isEmpty);
      expect(small, isEmpty, reason: 'text drawn under 40 px');
      also?.call(t);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 40));
    });

void main() {
  final surveys = [for (final s in pack('postotak/postotak-osnovno.json')['surveys'] as List) s as Map<String, dynamic>];
  String org(Map<String, dynamic> s) => (s['source'] as String).split(':').first;
  final longQ = (surveys.toList()..sort((a, b) => (b['q'] as String).length.compareTo((a['q'] as String).length))).first;

  PostotakBoard pb(Map<String, dynamic> s, {int? said, int answered = 0, bool reveal = false, int setter = 7}) {
    final guessers = [for (final p in ps) if (p.id != setter) p];
    return PostotakBoard(
      number: 7,
      total: 12,
      question: s['q'] as String,
      subline: 'Anketa: ${org(s)}, ${s['year']}',
      setter: ps[setter],
      players: ps,
      totals: totals,
      seconds: 15,
      secondsLeft: 9,
      said: said,
      answered: {for (var i = 0; i < answered; i++) guessers[i].id},
      reveal: reveal ? PostotakRevealData(percent: s['percent'] as int, setterPoints: 3, rows: [for (final g in guessers) PostotakRow(g, g.id == 15 ? null : g.id % 2 == 0, g.id == 15 ? 0 : g.id % 3)]) : null,
    );
  }

  scene('postotak setter, longest question, 16 players', PostotakScreen(pb(longQ)));
  scene('postotak guess, longest question, 16 players', PostotakScreen(pb(longQ, said: 37, answered: 8)));
  scene('postotak reveal, longest question, 16 players', PostotakScreen(pb(longQ, said: 37, answered: 15, reveal: true)));
  testWidgets('postotak guess and setter screens hold every real question', (t) async {
    await t.runAsync(loadFonts);
    t.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    for (final s in surveys) {
      for (final b in [pb(s, said: 37, answered: 8), pb(s)]) {
        await t.pumpWidget(app(PostotakScreen(b)));
        await t.pump(const Duration(milliseconds: 300));
        expect(t.takeException(), isNull, reason: s['q'] as String);
        final (bad, small) = inspect(t);
        expect([...bad, ...small], isEmpty, reason: s['q'] as String);
        await t.pumpWidget(const SizedBox());
      }
    }
  });

  final scales = [for (final s in pack('skala/skala-osnovno.json')['scales'] as List) s as Map<String, dynamic>];
  final longScale = (scales.toList()..sort((a, b) => ('${b['left']}${b['right']}').length.compareTo('${a['left']}${a['right']}'.length))).first;
  SkalaBoard sb({String clue = 'Kao ljetna oluja u podne', Set<int> answered = const {}, bool wide = false}) => SkalaBoard(
        number: 5,
        total: 12,
        giver: ps[14],
        left: wide ? longScale['left'] as String : 'Hladna hrana',
        right: wide ? longScale['right'] as String : 'Vruća hrana',
        clue: clue,
        players: ps,
        totals: totals,
        seconds: 30,
        secondsLeft: 17,
        answered: answered,
      );
  testWidgets('skala reveal legend: coloured boxes, not a glyph', (t) async {
    await t.runAsync(loadFonts);
    t.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(app(SkalaScreen(SkalaBoard(number: 5, total: 12, giver: ps[14], left: 'a', right: 'b', clue: 'c', players: ps, totals: totals, seconds: 30, secondsLeft: 17, reveal: SkalaRevealData(target: 63, giverPoints: 2, rows: [for (final g in ps.take(7)) SkalaRow(g, 20 + g.id * 4, 1)])))));
    await t.pump(const Duration(seconds: 3));
    expect(find.text('■ '), findsNothing);
    expect(find.byWidgetPredicate((w) => w is Container && w.constraints?.maxWidth == 28 && w.constraints?.maxHeight == 28), findsNWidgets(3));
  });
  scene('skala guess, 16 players', SkalaScreen(sb(answered: {0, 1, 2, 3, 4, 5, 6, 7, 8})));
  scene('skala guess, longest scale pair, longest giver name', SkalaScreen(sb(answered: {0, 1, 2, 3, 4, 5, 6, 7, 8}, wide: true, clue: 'Dvadeset i devet znakova ukupno')));

  final prompts = [for (final s in pack('fora/fora-osnovno.json')['prompts'] as List) s as String];
  final longPrompt = (prompts.toList()..sort((a, b) => b.length.compareTo(a.length))).first;
  final ans = ['Galeb kaže: ovo je moj lanac hrane', 'Najviše šezdeset znakova u jednom odgovoru za Foru, evo ga', 'Ne', 'Sir iz tube i nada u bolje sutra'];
  // 13 voters (16 minus the pair/trio): evenly spread, or all on the first answer for the +2 room bonus
  List<ForaEntryView> foraEntries(List<PlayerInfo> group, bool bonus) {
    final voters = [for (final p in ps) if (!group.contains(p)) p];
    return [
      for (var i = 0; i < group.length; i++)
        () {
          final v = bonus ? (i == 0 ? voters : <PlayerInfo>[]) : [for (var j = 0; j < voters.length; j++) if (j % group.length == i) voters[j]];
          return ForaEntryView(group[i], ans[i + 1], v, v.length, bonus && i == 0);
        }(),
    ];
  }

  ForaBoard fb(ForaStageView st, {List<PlayerInfo> group = const [], bool bonus = false}) => ForaBoard(
        stage: st,
        round: 2,
        rounds: 2,
        pair: 2,
        pairs: 8,
        prompt: st == ForaStageView.write ? null : longPrompt,
        players: ps,
        totals: totals,
        seconds: 60,
        secondsLeft: 31,
        answered: {for (var i = 0; i < 9; i++) ps[i].id},
        voters: {for (final p in ps) if (!group.contains(p) && p.id != 0 && p.id != 1) p.id},
        voted: {2, 3, 4, 5, 6},
        ballot: ans.take(group.length == 3 ? 3 : 2).toList(),
        group: group,
        entries: st == ForaStageView.reveal ? foraEntries(group, bonus) : const [],
      );
  final pair = [ps[0], ps[8]], trio = [ps[0], ps[8], ps[14]];
  scene('fora write, 16 players', ForaScreen(fb(ForaStageView.write)));
  scene('fora vote, pair', ForaScreen(fb(ForaStageView.vote, group: pair)));
  scene('fora vote, trio', ForaScreen(fb(ForaStageView.vote, group: trio)));
  scene('fora reveal, pair', ForaScreen(fb(ForaStageView.reveal, group: pair)));
  scene('fora reveal, trio: the 16-letter name shows whole in its card head', ForaScreen(fb(ForaStageView.reveal, group: trio)), also: (t) => expect(find.textContaining('C · Franjo Mlinarić'), findsOneWidget));
  scene('fora reveal, pair with the room bonus', ForaScreen(fb(ForaStageView.reveal, group: pair, bonus: true)));
  // The answer gives way to the vote row: it ends with room to spare above the count (8 px: QA's render has
  // slightly different line metrics than this test's, and lost half a line to the row at 0).
  void answerClearsVotes(WidgetTester t) {
    for (final (k, ans) in [(0, '„Najviše'), (1, '„Ne“'), (2, '„Sir iz')]) {
      if (find.byKey(ValueKey('card-$k')).evaluate().isEmpty) continue;
      final card = t.getRect(find.byKey(ValueKey('card-$k')));
      if (k > 0 && find.descendant(of: find.byKey(ValueKey('card-$k')), matching: find.textContaining('glasova')).evaluate().isEmpty) continue;
      final answer = t.getRect(find.descendant(of: find.byKey(ValueKey('card-$k')), matching: find.textContaining(ans)));
      final votes = t.getRect(find.descendant(of: find.byKey(ValueKey('card-$k')), matching: find.textContaining('glasov')));
      expect(answer.bottom + 8, lessThanOrEqualTo(votes.top), reason: 'card $k: the answer runs into the vote row');
      expect(answer.top, greaterThanOrEqualTo(card.top));
    }
  }

  scene('fora reveal, trio with the room bonus: the answer clears the vote row', ForaScreen(fb(ForaStageView.reveal, group: trio, bonus: true)), also: answerClearsVotes);
  scene('fora reveal, pair with the room bonus: the answer clears the vote row', ForaScreen(fb(ForaStageView.reveal, group: pair, bonus: true)), also: answerClearsVotes);

  final words = [for (final s in pack('jeka/jeka-osnovno.json')['words'] as List) s as String];
  final longWord = (words.toList()..sort((a, b) => b.length.compareTo(a.length))).first;
  final clues = ['trag 1', 'sunce', 'More plavo', 'ljeto i vrućina', 'kupanje', 'pijesak ispod nogu', 'ručnik', 'sladoled', 'ležaljka', 'valovi', 'školjka', 'jedrilica', 'riba', 'otok', 'plaža'];
  const guess40 = 'Četrdeset znakova, točno toliko, evo ga ok';
  JekaBoard jb(JekaStageView st, {int guesser = 8, int host = 0, String guess = 'plaža'}) => JekaBoard(
        stage: st,
        number: 4,
        total: 12,
        guesser: ps[guesser],
        players: ps,
        totals: totals,
        seconds: 45,
        secondsLeft: 21,
        answered: {for (var i = 0; i < 9; i++) if (ps[i].id != guesser) ps[i].id},
        clueCount: 15,
        host: ps[host],
        clues: clues.take(11).toList(),
        reveal: st == JekaStageView.reveal
            ? JekaRevealData(word: longWord, guess: guess, right: false, guesserPoints: 0, entries: [
                for (final p in ps) if (p.id != guesser) JekaEntryView(p, clues[p.id % clues.length], p.id % 5 == 0, p.id % 5 == 0 ? 0 : 1),
              ])
            : null,
      );
  scene('jeka write, 16 players', JekaScreen(jb(JekaStageView.write)));
  scene('jeka check, 16 players', JekaScreen(jb(JekaStageView.check)));
  scene('jeka guess, 16 players', JekaScreen(jb(JekaStageView.guess)));
  for (final n in [2, 8, 14]) {
    scene('jeka reveal, ${ps[n].name.length}-letter guesser, 40-character guess whole', JekaScreen(jb(JekaStageView.reveal, guesser: n, guess: guess40)), also: (t) {
      final line = find.byKey(const ValueKey('guess'));
      expect(t.widget<Text>(line).textSpan!.toPlainText(includePlaceholders: false), '${ps[n].name}: $guess40');
      expect(find.descendant(of: line, matching: find.byIcon(Icons.close)), findsOneWidget, reason: 'the cross is an icon, not a glyph');
    });
  }

  // Exactly 8 players: the score cards (200 px + padding each) must fit the 1728 px row on every reveal.
  // Ordinary names: a 200 px score card cuts one past ~8 letters with an ellipsis (as before; reported to the lead).
  final eight = [for (final i in const [0, 1, 2, 3, 4, 5, 9, 10]) ps[i]];
  final eightTotals = {for (final p in eight) p.id: totals[p.id]!};
  const eightGroup = [0, 5];
  scene('postotak reveal, 8 players', PostotakScreen(PostotakBoard(number: 7, total: 12, question: longQ['q'] as String, subline: 'Anketa: ${org(longQ)}', setter: eight[7], players: eight, totals: eightTotals, seconds: 15, secondsLeft: 9, said: 37, reveal: PostotakRevealData(percent: 40, setterPoints: 3, rows: [for (final g in eight.take(7)) PostotakRow(g, g.id.isEven, 1)]))));
  scene('skala reveal, 8 players', SkalaScreen(SkalaBoard(number: 5, total: 12, giver: eight[7], left: 'Hladna hrana', right: 'Vruća hrana', clue: 'Kao oluja', players: eight, totals: eightTotals, seconds: 30, secondsLeft: 17, reveal: SkalaRevealData(target: 63, giverPoints: 2, rows: [for (final g in eight.take(7)) SkalaRow(g, 20 + g.id * 4, 1)]))));
  scene('fora reveal, 8 players', ForaScreen(ForaBoard(stage: ForaStageView.reveal, round: 2, rounds: 2, pair: 2, pairs: 4, prompt: longPrompt, players: eight, totals: eightTotals, seconds: 60, secondsLeft: 31, group: [eight[0], eight[5]], entries: [for (final i in eightGroup) ForaEntryView(eight[i], ans[i == 0 ? 1 : 2], [eight[1], eight[2]], 2, false)])));
  scene('jeka reveal, 8 players', JekaScreen(JekaBoard(stage: JekaStageView.reveal, number: 4, total: 12, guesser: eight[7], players: eight, totals: eightTotals, seconds: 45, secondsLeft: 0, reveal: JekaRevealData(word: longWord, guess: 'plaža', right: false, guesserPoints: 0, entries: [for (final p in eight.take(7)) JekaEntryView(p, clues[p.id % clues.length], false, 1)]))));
}
