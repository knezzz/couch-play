import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/session/blef_match.dart' show BlefStageTv;
import 'package:tv/session/objasni_match.dart' show ObjasniStageTv;
import 'package:tv/session/tenkovi_match.dart';
import 'package:tv/session/uljez_match.dart';
import 'package:tv/session/wolf_match.dart';
import 'package:tv/strings.dart';
import 'package:tv/ui/back_guard.dart';
import 'package:tv/ui/blef/blef_screen.dart';
import 'package:tv/ui/curve/name_strip.dart';
import 'package:tv/ui/curve/round_break_card.dart';
import 'package:tv/ui/curve/winner_banner.dart';
import 'package:tv/ui/home_screen.dart';
import 'package:tv/ui/koliko/koliko_screen.dart';
import 'package:tv/ui/objasni/objasni_screen.dart';
import 'package:tv/ui/pause_card.dart';
import 'package:tv/ui/quiz_screen.dart';
import 'package:tv/ui/results_screen.dart';
import 'package:tv/ui/tenkovi/tenkovi_view.dart';
import 'package:tv/ui/tkobi/tkobi_screen.dart';
import 'package:tv/ui/tv_theme.dart';
import 'package:tv/ui/uljez/uljez_view.dart';
import 'package:tv/ui/wolf/wolf_view.dart';

/// Task 66: the TV window resizes freely. Every screen draws on the 1920x1080 canvas scaled into the window:
/// no exception, and no text outside the window, at 16:9, wider and taller landscape sizes.
void main() {
  final eight = [for (var i = 0; i < 8; i++) PlayerInfo(i + 1, 'Igrac${i + 1}-duže', i, true, 0, character: characterIds[i])];
  const longQ = 'Koje je godine u Zagrebu otvoren prvi javni park za sve građane koji su tada živjeli u gradu i okolici?';

  final screens = <String, Widget Function()>{
    'home': () => HomeScreen(joinUrl: 'http://192.168.1.5:8080/', players: eight, settings: const GameSettings(), selected: GameKind.curve, onSelect: (_) {}, onPlay: (_) {}),
    'quiz': () => QuizScreen(
          question: longQ,
          packTitle: 'Zastave',
          choices: const ['Zagreb', 'Split', 'Osijek', 'Rijeka'],
          number: 3,
          total: 10,
          remaining: 0.6,
          answered: 2,
          expected: 8,
          answeredIds: const {1, 2},
          players: eight,
          totals: const {1: 2710},
        ),
    'results': () => ResultsScreen(placements: [for (var i = 0; i < 4; i++) Placement(i + 1, i + 1, 8000 - i * 500, 4 - i)], players: eight.sublist(0, 4), label: 'Kviz: Zastave'),
    'pause': () => PauseCard(who: eight[0], remaining: () => const Duration(seconds: 22)),
    'round break': () => RoundBreakCard(round: 3, target: 30, players: [for (var i = 0; i < 8; i++) BreakPlayer(name: eight[i].name, colorIndex: i, character: characterIds[i], score: 9 - i)], remaining: () => const Duration(seconds: 3)),
    'winner banner': () => WinnerBanner(who: const [StripName(name: 'Ana', colorIndex: 2, alive: true, character: 'fox')], others: [for (var i = 0; i < 7; i++) StripName(name: eight[i].name, colorIndex: i, alive: true, character: characterIds[i], points: 3, place: 2)]),
    'objasni': () => ObjasniScreen(ObjasniBoard(
          stage: ObjasniStageTv.play,
          teams: [eight.sublist(0, 4), eight.sublist(4)],
          scores: const [12, 9],
          target: 30,
          turnTeam: 0,
          explainer: eight[0],
          words: [for (var i = 0; i < 9; i++) ObjasniMarked('riječ $i', ObjasniMark.values[i % 3])],
          secondsLeft: 30,
          turnSeconds: 60,
          summarySeconds: 4,
          winnerTeam: null,
          pausedSeconds: null,
        )),
    'blef': () => BlefScreen(BlefBoard(
          stage: BlefStageTv.pick, number: 1, total: 7, question: longQ, players: eight, sent: const {0, 1}, picked: const {2}, secondsLeft: 30, seconds: 60,
          list: [for (var i = 0; i < 9; i++) 'odgovor $i s malo duljim tekstom'], shown: const [], points: const {0: 500})),
    'tkobi': () => TkobiScreen(TkobiBoard(number: 1, total: 5, prompt: longQ, players: eight, votedCount: 3, secondsLeft: 9, seconds: 15, rows: null)),
    'koliko': () => KolikoScreen(KolikoBoard(number: 3, total: 10, question: 'Koliko je visok Triglav?', unit: 'm', players: eight, answered: const {1}, secondsLeft: 20, seconds: 30)),
  };

  for (final size in [const Size(1920, 1080), const Size(1280, 720), const Size(2560, 900), const Size(1200, 900), const Size(640, 360)]) {
    for (final e in screens.entries) {
      testWidgets('${size.width.toInt()}x${size.height.toInt()}: ${e.key} stays inside the window', (t) async {
        t.view
          ..physicalSize = size
          ..devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.pumpWidget(MaterialApp(theme: tvTheme(), home: e.value()));
        await t.pump();
        expect(t.takeException(), isNull);
        // The home's game carousel keeps its off-list tiles beyond the side edges on purpose: no rect check there.
        for (final w in e.key == 'home' ? <Widget>[] : t.widgetList(find.byType(Text))) {
          final r = t.getRect(find.byWidget(w));
          final what = '${e.key}: ${(w as Text).data} $r';
          expect(r.left, greaterThanOrEqualTo(-1), reason: what);
          expect(r.top, greaterThanOrEqualTo(-1), reason: what);
          expect(r.right, lessThanOrEqualTo(size.width + 1), reason: what);
          expect(r.bottom, lessThanOrEqualTo(size.height + 1), reason: what);
        }
      });
    }

    testWidgets('${size.width.toInt()}x${size.height.toInt()}: Vukodlak, Uljez and Tenkovi stay inside the window', (t) async {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      void inside(String what) {
        expect(t.takeException(), isNull, reason: what);
        for (final w in t.widgetList(find.byType(Text))) {
          final r = t.getRect(find.byWidget(w));
          expect(r.left, greaterThanOrEqualTo(-1), reason: '$what: ${(w as Text).data} $r');
          expect(r.top, greaterThanOrEqualTo(-1), reason: '$what: ${w.data} $r');
          expect(r.right, lessThanOrEqualTo(size.width + 1), reason: '$what: ${w.data} $r');
          expect(r.bottom, lessThanOrEqualTo(size.height + 1), reason: '$what: ${w.data} $r');
        }
      }

      final wolf = WolfMatch(
        ids: [for (var i = 1; i <= 8; i++) i],
        nameOf: (id) => 'Igrac$id-duže',
        settings: const GameSettings(),
        send: (_, _) {},
        clock: () => Duration.zero,
        random: Random(1),
      )..start();
      await t.pumpWidget(MaterialApp(theme: tvTheme(), home: WolfView(match: wolf, players: eight)));
      await t.pump();
      inside('wolf');
      await t.pumpWidget(const SizedBox());
      wolf.dispose();

      final uljez = UljezMatch(
        ids: [for (var i = 1; i <= 8; i++) i],
        pack: const UljezPack('p', 'Probni', [WordPair('Lubenica', 'Dinja'), WordPair('Pas', 'Vuk')]),
        settings: const GameSettings(),
        send: (_, _) {},
        clock: () => Duration.zero,
        random: Random(2),
      )..start();
      await t.pumpWidget(MaterialApp(theme: tvTheme(), home: UljezView(match: uljez, players: eight)));
      await t.pump();
      inside('uljez');
      await t.pumpWidget(const SizedBox());
      uljez.dispose();

      final tenkovi = TenkoviTvMatch(notify: () {}, clock: () => Duration.zero, ids: [for (var i = 1; i <= 4; i++) i], settings: const GameSettings(), send: (_, _) {}, random: Random(3))..start();
      await t.pumpWidget(MaterialApp(theme: tvTheme(), home: TenkoviView(match: tenkovi, players: eight.sublist(0, 4))));
      await t.pump();
      inside('tenkovi');
      await t.pumpWidget(const SizedBox());
      tenkovi.dispose();
    });

    testWidgets('${size.width.toInt()}x${size.height.toInt()}: the Back dialogs (end, kick list, kick confirm) stay inside the window', (t) async {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final nav = GlobalKey<NavigatorState>();
      await t.pumpWidget(MaterialApp(
        theme: tvTheme(),
        navigatorKey: nav,
        builder: (_, child) => BackGuard(navigatorKey: nav, active: () => true, changes: ValueNotifier(0), onEnd: () {}, players: () => eight, onKick: (_) {}, child: child!),
        home: const Scaffold(body: Center(child: Text('game'))),
      ));
      void inside(String what, List<Finder> finders) {
        expect(t.takeException(), isNull, reason: what);
        for (final f in finders) {
          expect(f, findsWidgets, reason: what);
          final r = t.getRect(f.first);
          expect(r.left, greaterThanOrEqualTo(-1), reason: '$what $r');
          expect(r.top, greaterThanOrEqualTo(-1), reason: '$what $r');
          expect(r.right, lessThanOrEqualTo(size.width + 1), reason: '$what $r');
          expect(r.bottom, lessThanOrEqualTo(size.height + 1), reason: '$what $r');
        }
      }

      Future<void> settle() async {
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
      }

      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle();
      inside('end dialog', [find.text(Strings.endGameTitle), find.text(Strings.no), find.text(Strings.yes), find.text(Strings.kickPlayer).last]);
      await t.tap(find.text(Strings.kickPlayer).last);
      await settle();
      inside('kick list', [find.text(Strings.kickPlayer).first, find.textContaining('Igrac1'), find.textContaining('Igrac8')]);
      await t.tap(find.textContaining('Igrac1'));
      await settle();
      inside('kick confirm', [find.textContaining('Igrac1'), find.text(Strings.no), find.text(Strings.yes)]);
    });
  }
}
