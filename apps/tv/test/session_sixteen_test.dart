import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/packs/party_packs.dart';
import 'package:tv/packs/uljez_packs.dart';
import 'package:tv/session/session.dart';

import 'session_test.dart' show FakePeer, full, join;

/// Task 63: the session takes 16, and every game starts with all of them.
void main() {
  test('16 join with their own colours, the 17th is turned away', () {
    final s = Session(random: Random(1));
    for (var i = 0; i < 16; i++) {
      join(s, 'P$i');
    }
    expect(s.players.map((p) => p.colorIndex).toSet(), {for (var i = 0; i < 16; i++) i});
    final late = join(s, 'Late');
    expect(late.sent, contains(full));
    expect(s.players.length, 16);
    s.dispose();
  });

  test('bots count toward the 16', () {
    final s = Session(random: Random(1));
    join(s, 'A');
    join(s, 'B');
    s.setBotCount(99);
    expect(s.players.length, 16);
    expect(s.players.where((p) => p.bot).length, 14);
    s.dispose();
  });

  // Ideja za milijun stays at 8 (person, 12-07); session_ideja_test holds its refusal.
  for (final kind in GameKind.values.where((k) => k != GameKind.ideja && k != GameKind.postotak && k != GameKind.skala && k != GameKind.fora && k != GameKind.jeka)) {
    testWidgets('${kind.name} starts with 16', (t) async {
      final s = Session(random: Random(1));
      await t.runAsync(() async {
        s.uljezPacks = await loadUljezPacks(rootBundle);
        s.objasniPacks = await loadObjasniPacks(rootBundle);
        s.kolikoPacks = await loadKolikoPacks(rootBundle);
        s.blefPacks = await loadBlefPacks(rootBundle);
        s.tkobiPacks = await loadTkobiPacks(rootBundle);
        s.idejaProblemPacks = await loadIdejaProblemPacks(rootBundle);
        s.idejaWordPacks = await loadIdejaWordPacks(rootBundle);
      });
      final ps = <FakePeer>[for (var i = 0; i < 16; i++) join(s, 'P$i')];
      ps.first.say(StartGame(kind, null));
      expect(ps.first.last<ErrorMsg>(), isNull);
      expect(s.phase, isNot(Phase.lobby));
      s.dispose();
    });
  }
}
