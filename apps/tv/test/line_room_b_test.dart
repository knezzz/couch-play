import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/session/wolf_text.dart';
import 'package:tv/ui/postotak/postotak_screen.dart';
import 'package:tv/ui/skala/skala_screen.dart';
import 'package:tv/ui/uljez/uljez_screen.dart';
import 'package:tv/ui/wolf/end_screen.dart';
import 'package:tv/ui/wolf/village_screen.dart';
import 'package:tv/ui/wolf/vote_screen.dart';

import 'corner_room.dart';

/// Vukodlak, Uljez, Postotak and Skala: the "Pridruži se: <adresa>" line (JoinLine) in each screen's own
/// header, at every stage, with 4 and 16 players and long names. All scenes of a test run; one expect.

const _long = ['Aleksandra Horvat', 'Bartolomej Kovačević', 'Ljubomirka Šimunić-Babić', 'Željko Đurđević'];
String _name(int i, int n) => n > 8 ? 'Igrač${i + 1}' : _long[i % _long.length];

Future<void> _scene(WidgetTester t, Map<String, Widget> scenes) async {
  await t.runAsync(loadFonts);
  final found = <String>[];
  for (final e in scenes.entries) {
    found.addAll((await lineProblems(t, e.value)).map((l) => '[${e.key}] $l'));
  }
  expect(found, isEmpty, reason: 'the address line:\n${found.join('\n')}');
}

List<VillagePlayer> _village(int n) => [
      for (var i = 0; i < n; i++) VillagePlayer(id: i + 1, name: _name(i, n), colorIndex: i, character: characterIds[i % characterIds.length], out: i == 2, lit: i == 1),
    ];

List<UljezSeat> _seats(int n, {int? turn, Set<int> impostors = const {}, bool votes = false}) => [
      for (var i = 0; i < n; i++)
        UljezSeat(
          id: i + 1,
          name: _name(i, n),
          colorIndex: i,
          character: characterIds[i % characterIds.length],
          turn: turn == i + 1,
          done: i == 0,
          impostor: impostors.contains(i + 1),
          voters: votes && i == 2 ? [for (var v = 1; v <= n; v++) if (v != 3) v] : const [],
        ),
    ];

List<PlayerInfo> _players(int n) => [for (var i = 0; i < n; i++) PlayerInfo(i + 1, _name(i, n), i, true, 0, character: characterIds[i % characterIds.length])];

const _q = 'Koliko posto Hrvata je barem jednom bilo na otoku Visu?';

PostotakBoard _pb(int n, {int? said, PostotakRevealData? reveal}) {
  final ps = _players(n);
  return PostotakBoard(
    number: 3,
    total: 12,
    question: _q,
    subline: 'Postotak ispitanika iz ankete Ministarstva turizma',
    setter: ps[0],
    players: ps,
    totals: {for (final p in ps) p.id: 12 + p.id},
    seconds: 30,
    secondsLeft: 17,
    said: said,
    answered: {for (final p in ps.skip(1).take(n ~/ 2)) p.id},
    reveal: reveal,
  );
}

PostotakRevealData _pr(int n) => PostotakRevealData(
      percent: 62,
      setterPoints: 3,
      rows: [for (final p in _players(n).skip(1)) PostotakRow(p, p.id > 7 || p.id % 3 == 0 ? null : p.id.isEven, p.id.isEven ? 1 : 0)],
    );

SkalaBoard _sb(int n, {String clue = 'juha od rajčice s bosiljkom', SkalaRevealData? reveal}) {
  final ps = _players(n);
  return SkalaBoard(
    number: 3,
    total: 12,
    giver: ps[0],
    left: 'Hladno i bezukusno',
    right: 'Vruće i prezačinjeno',
    clue: clue,
    players: ps,
    totals: {for (final p in ps) p.id: 12 + p.id},
    seconds: 30,
    secondsLeft: 17,
    answered: {for (final p in ps.skip(1).take(n ~/ 2)) p.id},
    reveal: reveal,
  );
}

SkalaRevealData _sr(int n) => SkalaRevealData(target: 71, giverPoints: 2, rows: [for (final p in _players(n).skip(1)) SkalaRow(p, p.id == 3 ? null : (p.id * 13) % 100, p.id % 4)]);

void main() {
  setUpAll(() => TestWidgetsFlutterBinding.ensureInitialized());

  for (final n in [4, 16]) {
    testWidgets('Vukodlak: village (night, day, ready), $n players', (t) => _scene(t, {
          'night': VillageScreen(players: _village(n), night: true, kicker: 'NOĆ 2', story: 'Selo spava. Vukodlaci biraju žrtvu, a vidovnjak gleda u kristalnu kuglu. Preostalo svjetala: 3', clock: ''),
          'day': VillageScreen(players: _village(n), night: false, kicker: 'DAN 2', story: 'Jutro je. Selo se budi i saznaje da je noćas netko stradao. Pričajte, pitajte i gledajte se u oči.', clock: 'Idemo glasati 2 od ${n - 1}'),
          'ready': VillageScreen(players: _village(n), night: false, kicker: 'ULOGE SU NA MOBITELIMA', story: 'Spremno 3 od $n', clock: ''),
        }));
    testWidgets('Vukodlak: vote, result and end, $n players', (t) {
      final roles = {for (var i = 0; i < n; i++) i + 1: WolfRole.values[i % WolfRole.values.length]};
      return _scene(t, {
        'vote': WolfVoteScreen(players: _village(n), day: 3, voted: 3, expected: n - 1),
        'result': WolfVoteScreen(players: _village(n), day: 3, voted: n - 1, expected: n - 1, outId: 2, result: '${_name(1, n)} napušta selo.', role: WolfText.roleNames[WolfRole.seer], extra: 'Vukodlaka je ostalo: 2'),
        'end': WolfEndScreen(players: _village(n), roles: roles, headline: 'Selo je pobijedilo, vukodlaci su uhvaćeni prije zore.'),
      });
    });

    testWidgets('Uljez at $n players (corner hidden from 5 up), every stage', (t) => _scene(t, {
          'clue': UljezScreen(seats: _seats(n, turn: 3), kicker: 'RUNDA 2 · TRAGOVI', headline: '${_name(2, n)}, reci trag.', clockLabel: 'Idemo glasati', clock: '2 od $n', hint: 'Ne reci riječ, samo trag.'),
          'vote': UljezScreen(seats: _seats(n), kicker: 'GLASANJE', headline: 'Tko je uljez?', clockLabel: 'Glasalo: 3 od $n'),
          'caught': UljezScreen(seats: _seats(n, impostors: {3}, votes: true), kicker: 'KRAJ RUNDE', headline: '${_name(2, n)} je uljez!', clockLabel: '${_name(2, n)} pogađa riječ', showVotes: true),
          'end': UljezScreen(seats: _seats(n, impostors: {3}), kicker: 'KRAJ IGRE', headline: 'Selo pobjeđuje!', villageWord: 'Spužva Bob i drugovi', impostorWord: 'Pikachu iz Pokemona'),
        }));

    testWidgets('Postotak: setter, guess, reveal, $n players', (t) => _scene(t, {
          'setter': PostotakScreen(_pb(n)),
          'guess': PostotakScreen(_pb(n, said: 58)),
          'reveal': PostotakScreen(_pb(n, said: 58, reveal: _pr(n))),
          'reveal-nosaid': PostotakScreen(_pb(n, reveal: _pr(n))),
        }));

    testWidgets('Skala: typing, round, reveal, $n players', (t) => _scene(t, {
          'typing': SkalaScreen(_sb(n, clue: '')),
          'round': SkalaScreen(_sb(n)),
          'reveal': SkalaScreen(_sb(n, reveal: _sr(n))),
          'reveal-noclue': SkalaScreen(_sb(n, clue: '', reveal: _sr(n))),
        }));
  }
}
