// Task 63: every TV screen with 16 players and long names, in real Roboto (from FLUTTER_ROOT):
// nothing overflows, no text is cut, off the screen or on top of other text.
// SHOTS=1 with --update-goldens also writes the PNGs to .claude/t63/png.
import 'dart:io';
import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/main.dart';
import 'package:tv/session/blef_match.dart';
import 'package:tv/session/ideja_match.dart';
import 'package:tv/session/session.dart';
import 'package:tv/session/objasni_match.dart';
import 'package:tv/ui/blef/blef_screen.dart';
import 'package:tv/ui/curve/curve_game.dart';
import 'package:tv/ui/curve/name_strip.dart';
import 'package:tv/ui/curve/round_break_card.dart';
import 'package:tv/ui/curve/winner_banner.dart';
import 'package:tv/ui/koliko/koliko_screen.dart';
import 'package:tv/ui/objasni/objasni_screen.dart';
import 'package:tv/ui/pause_card.dart';
import 'package:tv/ui/quiz_screen.dart';
import 'package:tv/ui/results_screen.dart';
import 'package:tv/ui/tkobi/tkobi_screen.dart';
import 'package:tv/ui/tv_theme.dart';
import 'package:tv/ui/uljez/uljez_screen.dart';
import 'package:tv/ui/wolf/end_screen.dart';
import 'package:tv/ui/wolf/village_screen.dart';
import 'package:tv/ui/wolf/vote_screen.dart';

import 'session_test.dart' show FakePeer, join;

const names = ['Ana', 'Marko', 'Iva', 'Luka', 'Petra', 'Josip', 'Magdalena', 'Maksimilijan', 'Aleksandra Marić', 'Krešimir', 'Dorotea', 'Zvonimir', 'Ante', 'Šime', 'Franjo Mlinarić', 'Nikolina'];
final ps = [for (var i = 0; i < 16; i++) PlayerInfo(i, names[i], i, i != 13, 900 - i * 31, character: characterIds[i])];

final _svg = Uint8List.fromList('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 16 9"><rect width="16" height="9" fill="#357"/></svg>'.codeUnits);

Future<void> fonts() async {
  final dir = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  Future<ByteData> f(String n) async => ByteData.sublistView(File('$dir/$n').readAsBytesSync());
  final r = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
    r.addFont(f('Roboto-$w.ttf'));
  }
  await r.load();
  await (FontLoader('MaterialIcons')..addFont(f('MaterialIcons-Regular.otf'))).load();
}

final _shots = Platform.environment['SHOTS'] != null;

/// What is wrong with the screen as laid out: cut text, text off the screen, text on text.
List<String> faults(WidgetTester t) {
  final bad = <String>[];
  final seen = <(String, Rect)>[];
  void walk(RenderObject o, double opacity) {
    if (o is RenderOpacity) opacity *= o.opacity;
    if (o is RenderParagraph && opacity > 0) {
      final text = o.text.toPlainText();
      if (o.didExceedMaxLines) bad.add('cut "$text"');
      // The glyphs, not the box: a stretched or padded box may be wider than what is painted.
      final boxes = o.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: text.length));
      if (boxes.isNotEmpty && text.codeUnits.any((c) => c < 0xE000)) {
        final local = boxes.map((b) => b.toRect()).reduce((a, b) => a.expandToInclude(b));
        final r = MatrixUtils.transformRect(o.getTransformTo(null), local);
        if (r.left < -1 || r.top < -1 || r.right > 1921 || r.bottom > 1081) bad.add('off screen "$text" $r');
        for (final (other, q) in seen) {
          final i = r.intersect(q);
          if (i.width > 6 && i.height > r.height * 0.25) bad.add('"$text" $r over "$other" $q');
        }
        seen.add((text, r));
      }
    }
    o.visitChildren((c) => walk(c, opacity));
  }

  walk(t.binding.renderViews.first, 1);
  return bad;
}

Widget app(Widget w) {
  final theme = tvTheme();
  return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme.copyWith(textTheme: theme.textTheme.apply(fontFamily: 'Roboto')),
      home: DefaultTextStyle.merge(style: const TextStyle(fontFamily: 'Roboto'), child: Scaffold(body: w)));
}

Future<void> check(WidgetTester t, String name) async {
  expect(t.takeException(), isNull, reason: name);
  expect(faults(t), isEmpty, reason: name);
  if (_shots) await expectLater(find.byType(MaterialApp), matchesGoldenFile('../../../.claude/t63/png/tv-$name.png'));
}

void shot(String name, Widget w, {Duration settle = const Duration(milliseconds: 5600), void Function(WidgetTester t)? also}) => testWidgets(name, (t) async {
      await t.runAsync(fonts);
      t.view
        ..physicalSize = const Size(1920, 1080)
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(app(w));
      for (var i = 0; i < 8; i++) {
        await t.pump(settle ~/ 8);
      }
      also?.call(t);
      await check(t, name);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 40));
    });

void main() {
  testWidgets('ideja: every stage with 16', (t) async {
    await t.runAsync(fonts);
    CurveGame.fontFamily = 'Roboto';
    t.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    var at = Duration.zero;
    final s = Session(random: Random(1), clock: () => at)
      ..idejaProblemPacks = [IdejaProblemPack('p', 'P', [for (var i = 0; i < 60; i++) 'Susjedi kose travu baš kad se spava, $i.'])]
      ..idejaWordPacks = [IdejaWordPack('w', 'W', [for (var i = 0; i < 150; i++) 'četkica$i'])];
    await t.pumpWidget(TvApp(session: s, serve: false));
    final peers = [for (var i = 0; i < 16; i++) join(s, names[i], token: 't$i')];
    FakePeer peer(int id) => peers.firstWhere((p) => p.sent.whereType<Welcome>().first.playerId == id);
    Future<void> wait(Duration d) async {
      for (var left = d; left > Duration.zero; left -= const Duration(seconds: 1)) {
        at += const Duration(seconds: 1);
        await t.pump(const Duration(seconds: 1));
      }
    }

    peers[0].say(const StartGame(GameKind.ideja, null));
    await t.pump();
    final m = s.ideja!;
    await check(t, 'ideja-order');
    await wait(IdejaMatch.orderTime);
    peer(m.pitchers.first).say(const IdejaName('Samohodni usisavač za mrvice ispod kauča'));
    await t.pump();
    await check(t, 'ideja-think');
    for (final id in m.pitchers.skip(1)) {
      peer(id).say(const IdejaName('Samohodni usisavač za mrvice ispod kauča'));
      await t.pump();
    }
    await check(t, 'ideja-pitch');
    for (var guard = 0; m.stage != IdejaStage.invest && guard < 60; guard++) {
      if (m.stage == IdejaStage.pitch) {
        peer(m.pitcher!).say(const IdejaDone());
        await t.pump();
        if (m.stage == IdejaStage.next && m.ideas.length == 14) await check(t, 'ideja-next');
      } else {
        await wait(IdejaMatch.nextTime);
        if (m.stage == IdejaStage.pitch && m.ideas.length == 15) await check(t, 'ideja-pitch-last');
      }
    }
    await check(t, 'ideja-invest');
    for (final (i, cheque) in const [3, 2, 1].indexed) {
      peer(m.investor).say(IdejaPlace(cheque, m.ideas[i].id));
    }
    peer(m.investor).say(const IdejaConfirm());
    await t.pump();
    await wait(IdejaMatch.stepTime * 2);
    await check(t, 'ideja-reveal');
    await wait(IdejaMatch.stepTime);
    await check(t, 'ideja-standings');
    s.dispose();
  });

  final seats = [for (final p in ps) VillagePlayer(id: p.id, name: p.name, colorIndex: p.colorIndex, character: p.character, out: p.id == 4, lit: p.id == 2)];
  shot('wolf-night', VillageScreen(players: seats, night: true, kicker: 'Noć 2', story: 'Selo spava. Vukodlaci biraju žrtvu.', clock: '0:30'));
  shot('wolf-day', VillageScreen(players: seats, night: false, kicker: 'Dan 2', story: 'Jutro je. Selo se budi i saznaje da je noćas netko stradao.', clock: '3:00'));
  shot('wolf-vote', WolfVoteScreen(players: seats, day: 2, voted: 9, expected: 15));
  shot('wolf-vote-result', WolfVoteScreen(players: seats, day: 2, voted: 15, expected: 15, outId: 8, result: 'Selo je izbacilo: Aleksandra Marić', role: 'Seljanin'));
  shot('wolf-end', WolfEndScreen(players: seats, roles: {for (final p in ps) p.id: p.id < 3 ? WolfRole.wolf : WolfRole.villager}, headline: 'Selo je pobijedilo!'));

  List<UljezSeat> useats({bool votes = false}) => [
        for (final p in ps)
          UljezSeat(id: p.id, name: p.name, colorIndex: p.colorIndex, character: p.character, turn: p.id == 8, done: p.id < 8, impostor: votes && (p.id == 3 || p.id == 8 || p.id == 14), voters: votes ? [for (final v in ps) if (v.id % 4 == 0 && p.id == 8 || v.id % 4 != 0 && p.id == 3) v.id] : const [])
      ];
  shot('uljez-clues', UljezScreen(seats: useats(), kicker: 'Krug 1', headline: 'Na redu: Aleksandra Marić', hint: 'Reci jednu riječ kao trag.'));
  shot('uljez-over', UljezScreen(seats: useats(votes: true), kicker: 'Kraj', headline: 'Uljezi su pobijedili', villageWord: 'Spužva Bob', impostorWord: 'Pikachu', showVotes: true));

  final teams = [ps.sublist(0, 8), ps.sublist(8)];
  for (final st in ObjasniStageTv.values) {
    shot('objasni-${st.name}', ObjasniScreen(ObjasniBoard(stage: st, teams: teams, scores: const [14, 11], target: 30, turnTeam: 1, explainer: ps[8], words: const [], secondsLeft: 34, turnSeconds: 60, summarySeconds: 5, winnerTeam: st == ObjasniStageTv.over ? 0 : null, pausedSeconds: null)));
  }

  shot('koliko-ask', KolikoScreen(KolikoBoard(number: 3, total: 10, question: 'Koliko je visok Triglav?', unit: 'm', players: ps, answered: {0, 1, 2, 5, 9}, secondsLeft: 20, seconds: 30)));
  shot('koliko-reveal', KolikoScreen(KolikoBoard(number: 3, total: 10, question: 'Koliko je visok Triglav?', unit: 'm', players: ps, answered: {for (final p in ps) p.id}, secondsLeft: 0, seconds: 30, answer: 2864, rows: [for (final p in ps) KolikoRow(p, p.id == 15 ? null : 2800 + p.id * 23, p.id == 15 ? null : p.id + 1, p.id < 3 ? 1500 - p.id * 500 : 0, p.id == 0, 4000 - p.id * 200)])));

  final answers = [for (var i = 0; i < 17; i++) i.isEven ? 'trideset i osam minuta $i' : 'tri duga dana i jedna noć više $i'];
  shot('blef-write', BlefScreen(BlefBoard(stage: BlefStageTv.write, number: 2, total: 7, question: 'Koliko je trajao najkraći rat u povijesti?', players: ps, sent: {0, 3}, picked: const {}, secondsLeft: 40, seconds: 60)));
  shot('blef-pick', BlefScreen(BlefBoard(stage: BlefStageTv.pick, number: 2, total: 7, question: 'Koliko je trajao najkraći rat u povijesti?', players: ps, sent: const {}, picked: {1, 2}, secondsLeft: 20, seconds: 30, list: answers)), also: (t) {
    // The faces are not text: check the last answers end above them.
    final faces = t.getRect(find.byKey(const ValueKey('who-0-no'))).top;
    expect(t.getRect(find.byKey(const ValueKey('option-16'))).bottom, lessThanOrEqualTo(faces));
    expect(t.getRect(find.byKey(const ValueKey('option-15'))).bottom, lessThanOrEqualTo(faces));
  });
  shot('blef-reveal', BlefScreen(BlefBoard(stage: BlefStageTv.reveal, number: 2, total: 7, question: 'Koliko je trajao najkraći rat u povijesti?', players: ps, sent: const {}, picked: const {}, secondsLeft: 0, seconds: 30, list: answers, shown: [for (var i = 0; i < 17; i++) BlefCard(answers[i], i == 16, i == 16 ? const [] : [ps[i]], i == 16 ? ps.sublist(0, 6) : i == 0 ? ps.sublist(6, 10) : const [])], points: {for (final p in ps) p.id: 500 + p.id * 100})), settle: const Duration(seconds: 2), also: (t) => expect(find.byKey(const ValueKey('card-16-truth')), findsOneWidget));
  shot('blef-points', BlefScreen(BlefBoard(stage: BlefStageTv.reveal, number: 2, total: 7, question: 'Koliko je trajao najkraći rat u povijesti?', players: ps, sent: const {}, picked: const {}, secondsLeft: 0, seconds: 30, list: answers, shown: [for (var i = 0; i < 17; i++) BlefCard(answers[i], i == 16, i == 16 ? const [] : [ps[i]], i == 16 ? ps.sublist(0, 6) : i == 0 ? ps.sublist(6, 10) : const [])], points: {for (final p in ps) p.id: 500 + p.id * 100})), also: (t) => expect(find.text('+2000'), findsOneWidget));

  shot('tkobi-ask', TkobiScreen(TkobiBoard(number: 3, total: 10, prompt: 'Tko će se najvjerojatnije prvi naspavati?', players: ps, votedCount: 7, secondsLeft: 10, seconds: 15)));
  shot('tkobi-reveal', TkobiScreen(TkobiBoard(number: 3, total: 10, prompt: 'Tko će se najvjerojatnije prvi naspavati?', players: ps, votedCount: 16, secondsLeft: 0, seconds: 15, rows: [for (final p in ps) TkobiRow(p, p.id == 8 ? 5 : p.id % 3, p.id == 8)])));

  shot('quiz-ask', QuizScreen(question: 'Koji je glavni grad Australije?', choices: const ['Sydney', 'Canberra', 'Melbourne', 'Perth'], number: 3, total: 10, remaining: 12, answered: 9, expected: 16, answeredIds: {for (var i = 0; i < 9; i++) i}, players: ps, packTitle: 'Svi paketi'));
  shot('quiz-reveal', QuizScreen(question: 'Koji je glavni grad Australije?', choices: const ['Sydney', 'Canberra', 'Melbourne', 'Perth'], number: 3, total: 10, remaining: 0, answered: 16, expected: 16, players: ps, packTitle: 'Svi paketi', correctIndex: 1, picks: {for (final p in ps) p.id: p.id < 13 ? 1 : p.id % 4}, points: {for (final p in ps) p.id: p.id < 13 ? 900 - p.id * 20 : 0}, totals: {for (final p in ps) p.id: 12000 - p.id * 300}));

  shot('quiz-reveal-picture', QuizScreen(question: 'Koji je ovo grad snimljen iz zraka u rano jutro?', choices: const ['Sydney', 'Dubrovnik s Lokrumom', 'Melbourne', 'Perth'], number: 3, total: 10, remaining: 0, answered: 16, expected: 16, players: ps, picture: _svg, pictureName: 'p.svg', correctIndex: 1, picks: {for (final p in ps) p.id: 1}, points: {for (final p in ps) p.id: 900}, totals: {for (final p in ps) p.id: 12000 - p.id * 300}));
  // QA's cuts, with the longest of each in the bundled packs.
  const longQ = 'Koliko protivničkih igrača, računajući vratara, mora biti u ravnini s napadačem ili bliže gol-liniji da napadač ne bi bio u zaleđu?';
  const longPicQ = 'Kojem se ruskom slikaru tradicionalno pripisuje izgled prve ovakve lutke, s kraja 1890-ih?';
  const qa = ['Dva protivnička igrača', 'Jedan', 'Tri', 'Četiri'];
  final everyone = {for (final p in ps) p.id};
  shot('quiz-ask-longpack', QuizScreen(question: longQ, choices: qa, number: 10, total: 10, remaining: 12, answered: 16, expected: 16, answeredIds: everyone, players: ps, packTitle: 'Hrvatska – kultura i sport'));
  shot('quiz-reveal-long', QuizScreen(question: longQ, choices: qa, number: 10, total: 10, remaining: 0, answered: 16, expected: 16, players: ps, correctIndex: 0, picks: {for (final p in ps) p.id: p.id % 4}, points: {for (final p in ps) p.id: 900}, totals: {for (final p in ps) p.id: 12000 - p.id * 300}));
  shot('quiz-reveal-long-picture', QuizScreen(question: longPicQ, choices: qa, number: 10, total: 10, remaining: 0, answered: 16, expected: 16, players: ps, picture: _svg, pictureName: 'p.svg', correctIndex: 0, picks: {for (final p in ps) p.id: p.id % 4}, points: {for (final p in ps) p.id: 900}, totals: {for (final p in ps) p.id: 12000 - p.id * 300}));
  // The long names in first place (the biggest row) and a 16-letter one-word name.
  final winners = [ps[8], ps[14], PlayerInfo(99, 'Wwwwwwwwwwwwwwww', 0, true, 40, character: characterIds[0])];
  for (var w = 0; w < winners.length; w++) {
    final order = [winners[w], ...[for (final p in ps) if (p.id != winners[w].id) p].take(15)];
    shot('results-winner-$w', ResultsScreen(placements: [for (var i = 0; i < 16; i++) Placement(order[i].id, i + 1, 12000 - i * 300, 16 - i)], players: order, label: 'Kviz'), settle: resultsHold * 0.3, also: (t) => expect(find.byKey(ValueKey('place-${order.first.id}')), findsOneWidget));
    shot('results-winner-$w-tonight', ResultsScreen(placements: [for (var i = 0; i < 16; i++) Placement(order[i].id, i + 1, 12000 - i * 300, 16 - i)], players: order, label: 'Kviz'), settle: resultsHold * 0.8);
  }
  shot('results', ResultsScreen(placements: [for (final p in ps) Placement(p.id, p.id + 1, 12000 - p.id * 300, 16 - p.id)], players: ps, label: 'Kviz'));
  // Halfway through the hold the evening's board takes over.
  shot('results-tonight', ResultsScreen(placements: [for (final p in ps) Placement(p.id, p.id + 1, 12000 - p.id * 300, 16 - p.id)], players: ps, label: 'Kviz'), settle: resultsHold * 0.8, also: (t) => expect(find.byKey(const ValueKey('tonight')), findsOneWidget));
  shot('pause', PauseCard(who: ps[8], remaining: () => const Duration(seconds: 20)));

  final strip = [for (final p in ps) StripName(name: p.name, colorIndex: p.colorIndex, character: p.character, alive: p.id % 3 != 0)];
  shot('curve-strip', Stack(children: [Positioned(left: 0, right: 0, bottom: 0, height: 1080 * CurveGame.bandFor(16), child: NameStrip(names: strip))]));
  shot('curve-winner', WinnerBanner(who: [strip[8]], others: [for (final p in ps) if (p.id != 8) StripName(name: p.name, colorIndex: p.colorIndex, character: p.character, alive: false, points: 15 - p.id, place: p.id + 2)]));
  shot('curve-break', RoundBreakCard(round: 3, target: 150, remaining: () => const Duration(seconds: 3), players: [for (final p in ps) BreakPlayer(name: p.name, colorIndex: p.colorIndex, character: p.character, score: 60 - p.id * 3)]));

}
