// Task 63: the phone screens that list players, with 16 long names at 360x640 and 390x844, in real
// Roboto (from FLUTTER_ROOT): nothing overflows and no text is cut.
// SHOTS=1 with --update-goldens also writes the PNGs to .claude/t63/png.
import 'dart:io';

import 'package:controller/app.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_connection.dart';

const names = ['Ana', 'Marko', 'Iva', 'Luka', 'Petra', 'Josip', 'Magdalena', 'Maksimilijan', 'Aleksandra Marić', 'Krešimir', 'Dorotea', 'Zvonimir', 'Ante', 'Šime', 'Franjo Mlinarić', 'Nikolina'];
final ids = [for (var i = 0; i < 16; i++) i];
final others = [for (var i = 0; i < 16; i++) if (i != 1) i];

LobbyState lobby({GameKind? selected, int host = 0}) => LobbyState(
  hostId: host,
  packs: const [],
  settings: const GameSettings(),
  selected: selected,
  players: [for (var i = 0; i < 16; i++) PlayerInfo(i, names[i], i, i != 13, 900 - i * 31, character: characterIds[i])],
);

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

List<String> cuts(WidgetTester t) {
  final bad = <String>[];
  void walk(RenderObject o) {
    if (o is RenderParagraph && o.didExceedMaxLines) bad.add('${o.text.toPlainText()} @ ${o.constraints.maxWidth} ${o.debugCreator}');
    o.visitChildren(walk);
  }

  walk(t.binding.renderViews.first);
  return bad;
}

void phone(String name, List<Message> messages, {int me = 1, Future<void> Function(WidgetTester t)? then}) {
  for (final size in const [Size(360, 640), Size(390, 844)]) {
    final tag = 'ph-$name-${size.width.toInt()}';
    testWidgets(tag, (t) async {
      await t.runAsync(fonts);
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final c = FakeConnection();
      await t.pumpWidget(App(c));
      for (final m in [Welcome(me, me, 'tok'), ...messages]) {
        c.inbox.add(m);
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
      }
      await then?.call(t);
      await t.pump(const Duration(milliseconds: 600));
      expect(t.takeException(), isNull, reason: tag);
      expect(cuts(t), isEmpty, reason: tag);
      if (Platform.environment['SHOTS'] != null) {
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('../../../.claude/t63/png/$tag.png'));
      }
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 90));
    });
  }
}

void main() {
  phone('lobby', [lobby()]);
  phone('lobby-host', [lobby(host: 1, selected: GameKind.curve)]);
  phone('kick', [lobby(host: 1, selected: GameKind.curve)], then: (t) async {
    final open = find.byKey(const ValueKey('kick-open'));
    if (open.evaluate().isNotEmpty) {
      await t.ensureVisible(open);
      await t.tap(open);
      await t.pump(const Duration(seconds: 1));
    }
  });
  phone('wolf-vote', [lobby(), const RoleMsg(WolfRole.villager, [], [], hide: false), VotePrompt(day: 2, seconds: 60, ids: others)]);
  phone('wolf-night', [lobby(), const RoleMsg(WolfRole.seer, [], [], hide: false), NightPrompt(night: 2, text: 'Koga želiš provjeriti?', choices: [for (final i in others) names[i]], ids: others)]);
  phone('wolf-end', [lobby(), const RoleMsg(WolfRole.villager, [], [], hide: false), WolfEnd(WolfWinner.village, {for (final i in ids) i: i < 3 ? WolfRole.wolf : WolfRole.villager})]);
  phone('uljez-vote', [lobby(), const UljezWord('Pikachu'), VotePrompt(day: 1, seconds: 60, ids: others)]);
  phone('uljez-end', [lobby(), const UljezWord('Pikachu'), const UljezEnd(UljezWinner.impostors, 'Spužva Bob', 'Pikachu', [3, 8, 14])]);
  phone('tkobi-ask', [lobby(), TkobiAsk(number: 3, total: 10, seconds: 15, text: 'Tko će se najvjerojatnije prvi naspavati?', ids: ids)]);
  phone('tkobi-result', [lobby(), TkobiResult(counts: {for (final i in ids) i: i % 3}, crowned: const [8], votedRight: true, points: 1, total: 4)]);
  phone('blef-list', [lobby(), BlefList(seconds: 20, options: [for (var i = 0; i < 16; i++) 'tri duga dana i jedna noć više $i'], ids: [for (var i = 0; i < 16; i++) i])]);
  phone('blef-result', [lobby(), const BlefResult(points: 2500, total: 9000, foundTruth: true, fooled: 15)]);
  phone('koliko-result', [lobby(), const KolikoResult(answer: 2864, value: 3099, rank: 14, points: 0, total: 1400, unit: 'm')]);
  phone('objasni-teams', [lobby(), const ObjasniTeams(team: 1, teams: [[0, 2, 4, 6, 8, 10, 12, 14], [1, 3, 5, 7, 9, 11, 13, 15]])]);
  phone('results', [lobby(), Results([for (final i in ids) Placement(i, i + 1, 1000 - i, 16 - i)])]);
  phone('ideja-invest', [
    lobby(),
    IdejaState(stage: IdejaStage.invest, number: 1, total: 16, investor: 1, problem: 'Susjedi kose travu baš kad se spava.', cheques: const [3, 2, 1], ideas: [for (final i in others) IdejaIdea(i, 'Samohodni usisavač za mrvice ispod kauča', const ['četkica', 'kišobran'])]),
  ]);
}
