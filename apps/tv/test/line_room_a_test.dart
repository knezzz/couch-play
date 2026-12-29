import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/session/blef_match.dart' show BlefStageTv;
import 'package:tv/session/ideja_match.dart';
import 'package:tv/session/objasni_match.dart' show ObjasniStageTv;
import 'package:tv/ui/blef/blef_screen.dart';
import 'package:tv/ui/ideja/ideja_view.dart';
import 'package:tv/ui/koliko/koliko_screen.dart';
import 'package:tv/ui/objasni/objasni_screen.dart';
import 'package:tv/ui/tkobi/tkobi_screen.dart';

import 'corner_room.dart';

/// The "Pridruži se: <adresa>" line (JoinLine) inside the existing header of Blef, Koliko, Tko bi?, Ideja and
/// Objasni, at every stage, with 4 players and the most each game allows (16; Ideja 8) and long names and texts.
/// Not covered: Ideja "next" (only a big centred line, no header or footer; the line stays off it).

const _names = ['Ana-Marija Horvat', 'Marko Kovačević', 'Iva Babić', 'Luka Jurišić', 'Petra Knežević', 'Josip Vuković', 'Mia Marković', 'Ivo Matić', 'Katarina Tomić', 'Tomislav Pavlović', 'Zrinka Božić', 'Dominik Blažević', 'Lucija Grgić', 'Matija Radić', 'Ivana Perić', 'Stjepan Šimunić'];
List<PlayerInfo> _players(int n) => [for (var i = 0; i < n; i++) PlayerInfo(i, _names[i], i, true, 0, character: characterIds[i % characterIds.length])];

const _q = 'Koje je godine u Zagrebu otvoren prvi javni park za sve građane koji su tada živjeli u gradu i okolici i koliko je tada imao stabala?';
const _prompt = 'Tko će se najvjerojatnije prvi naspavati na kauču usred glasne zabave kod prijatelja koji slave rođendan?';

Future<void> _scenes(WidgetTester t, Map<String, Widget> scenes) async {
  await t.runAsync(loadFonts);
  final found = <String>[];
  for (final e in scenes.entries) {
    for (final l in await lineProblems(t, e.value)) {
      found.add('[${e.key}] $l');
    }
  }
  expect(found, isEmpty, reason: 'the address line:\n${found.join('\n')}');
}

void main() {
  setUpAll(() => TestWidgetsFlutterBinding.ensureInitialized());

  testWidgets('Blef: write, pick, reveal, many-reveal, points', (t) async {
    final scenes = <String, Widget>{};
    for (final n in [4, 16]) {
      final ps = _players(n);
      BlefBoard b(BlefStageTv st, {Set<int> sent = const {}, List<String> list = const [], List<BlefCard> shown = const [], Map<int, int>? points}) => BlefBoard(
          stage: st, number: 2, total: 7, question: _q, players: ps, sent: sent, picked: sent, secondsLeft: 40, seconds: 60, list: list, shown: shown, points: points);
      final fakes = [for (var i = 0; i < n; i++) BlefCard('Odgovor broj $i koji je dosta dugačak za kartu', false, [ps[i]], [ps[(i + 1) % n], ps[(i + 2) % n], ps[(i + 3) % n]])];
      final cards = [...fakes, BlefCard('Točan odgovor koji je vrlo dugačak', true, const [], [ps[0]])];
      scenes['write $n'] = BlefScreen(b(BlefStageTv.write, sent: {0, 2}));
      scenes['pick $n'] = BlefScreen(b(BlefStageTv.pick, sent: {1}, list: [for (var i = 0; i <= n; i++) 'Odgovor broj $i, dosta dugačak tekst za provjeru reda']));
      scenes['reveal $n'] = BlefScreen(b(BlefStageTv.reveal, shown: n > 8 ? cards.take(17).toList() : cards));
      scenes['over $n'] = BlefScreen(b(BlefStageTv.over, shown: n > 8 ? cards.take(17).toList() : cards, points: {for (var i = 0; i < n; i++) i: 100 * (i + 1)}));
    }
    await _scenes(t, scenes);
  });

  testWidgets('Tko bi?: ask and reveal', (t) async {
    final scenes = <String, Widget>{};
    for (final n in [4, 16]) {
      final ps = _players(n);
      TkobiBoard b({List<TkobiRow>? rows}) => TkobiBoard(number: 3, total: 10, prompt: _prompt, players: ps, votedCount: n ~/ 2, secondsLeft: 10, seconds: 15, rows: rows);
      scenes['ask $n'] = TkobiScreen(b());
      scenes['reveal $n'] = TkobiScreen(b(rows: [for (final p in ps) TkobiRow(p, p.id < 2 ? 3 : p.id % 3, p.id < 2)]));
    }
    await _scenes(t, scenes);
  });

  testWidgets('Koliko: ask and reveal', (t) async {
    final scenes = <String, Widget>{};
    for (final n in [4, 16]) {
      final ps = _players(n);
      for (final unit in ['m', 'stabala po hektaru parka']) {
        scenes['ask $n "$unit"'] = KolikoScreen(KolikoBoard(number: 3, total: 10, question: _q, unit: unit, players: ps, answered: {for (var i = 0; i < n; i += 2) i}, secondsLeft: 20, seconds: 30));
      }
      scenes['reveal $n'] = KolikoScreen(KolikoBoard(
          number: 3,
          total: 10,
          question: _q,
          unit: 'm',
          players: ps,
          answered: {for (var i = 1; i < n; i++) i},
          secondsLeft: 0,
          seconds: 30,
          answer: 2864,
          rows: [for (final p in ps) KolikoRow(p, p.id == 0 ? null : 1500.0 + p.id * 120, p.id == 0 ? null : p.id, p.id == 0 ? 0 : 1000 - 50 * p.id, p.id == 1, 2500 + 100 * p.id)]));
    }
    await _scenes(t, scenes);
  });

  testWidgets('Objasni: setup, ready, play, summary, over, paused', (t) async {
    final scenes = <String, Widget>{};
    for (final n in [4, 16]) {
      final ps = _players(n);
      final teams = [ps.sublist(0, n ~/ 2), ps.sublist(n ~/ 2)];
      final words = [for (var i = 0; i < 30; i++) ObjasniMarked('dugačka riječ broj $i', ObjasniMark.values[i % 3])];
      ObjasniBoard b(ObjasniStageTv st, {int? winner, int? paused, List<ObjasniMarked> w = const []}) => ObjasniBoard(
          stage: st, teams: teams, scores: const [17, 25], target: 30, turnTeam: 0, explainer: ps[0], words: w, secondsLeft: 40, turnSeconds: 60, summarySeconds: 4, winnerTeam: winner, pausedSeconds: paused);
      scenes['setup $n'] = ObjasniScreen(b(ObjasniStageTv.setup));
      scenes['ready $n'] = ObjasniScreen(b(ObjasniStageTv.ready));
      scenes['play $n'] = ObjasniScreen(b(ObjasniStageTv.play, w: words.take(5).toList()));
      scenes['play empty $n'] = ObjasniScreen(b(ObjasniStageTv.play));
      scenes['summary $n'] = ObjasniScreen(b(ObjasniStageTv.summary, w: words));
      scenes['summary empty $n'] = ObjasniScreen(b(ObjasniStageTv.summary));
      scenes['over $n'] = ObjasniScreen(b(ObjasniStageTv.over, winner: 1));
    }
    await _scenes(t, scenes);
  });

  for (final n in [4, 8]) {
    testWidgets('Ideja: every stage, $n players', (t) async {
      await t.runAsync(loadFonts);
      final ps = _players(n);
      final m = IdejaMatch(
        ids: [for (final p in ps) p.id],
        problems: IdejaProblemPack('p', 'P', [for (var i = 0; i < 60; i++) 'Susjedi svaku nedjelju kose travu točno u vrijeme popodnevnog odmora cijele ulice $i.']),
        words: IdejaWordPack('w', 'W', [for (var i = 0; i < 150; i++) 'električna četkica$i']),
        settings: const GameSettings(),
        send: (_, _) {},
        random: Random(1),
      )..start();
      final found = <String>[];
      final seen = <String>{};
      var guard = 0;
      while (true) {
        expect(guard++, lessThan(200), reason: 'stuck in ${m.stage}');
        final st = m.stage;
        final key = st == IdejaStage.standings && m.nextInvestor == null ? 'standings-last' : st.name;
        if (st != IdejaStage.next && seen.add(key)) {
          for (final l in await lineProblems(t, IdejaView(match: m, players: ps))) {
            found.add('[$key $n] $l');
          }
          if (m.stage != st) continue; // the check's own pumping moved the game on
        }
        if (st == IdejaStage.end) break;
        switch (m.stage) {
          case IdejaStage.order:
            await t.pump(IdejaMatch.orderTime);
          case IdejaStage.think:
            for (final id in m.pitchers) {
              m.onName(id, 'Samohodni usisavač za mrvice ispod kauča');
            }
          case IdejaStage.pitch:
            m.onDone(m.pitcher!);
          case IdejaStage.next:
            await t.pump(IdejaMatch.nextTime);
          case IdejaStage.invest:
            for (final (i, c) in m.game.cheques.indexed) {
              m.onPlace(m.investor, c, m.ideas[i].id);
            }
            m.onConfirm(m.investor);
          case IdejaStage.reveal:
            await t.pump(IdejaMatch.stepTime);
          case IdejaStage.standings:
            m.nextInvestor == null ? await t.pump(IdejaMatch.standingsTime) : m.onGo(m.nextInvestor!);
          case IdejaStage.end:
            break;
        }
      }
      m.dispose();
      expect(seen, containsAll(['order', 'think', 'pitch', 'invest', 'reveal', 'standings', 'standings-last', 'end']));
      expect(found, isEmpty, reason: 'the address line:\n${found.join('\n')}');
    });
  }
}
