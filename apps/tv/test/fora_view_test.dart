import 'dart:io';
import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/session/fora_match.dart';
import 'package:tv/ui/fora/fora_view.dart';

// Real Roboto (from FLUTTER_ROOT): the test font is far wider than the real one.
Future<void> _fonts() async {
  final dir = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  final r = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
    r.addFont(Future.value(ByteData.sublistView(File('$dir/Roboto-$w.ttf').readAsBytesSync())));
  }
  await r.load();
}

void main() {
  testWidgets('ForaView: no prompt or answer names until the votes are in, then names and voters', (t) async {
    await t.runAsync(_fonts);
    t.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final m = ForaMatch(
      ids: [1, 2, 3, 4, 5, 6],
      pack: ForaPack('p', 'P', [for (var i = 0; i < 30; i++) 'Zadatak broj $i']),
      rounds: 1,
      send: (_, __) {},
      clock: () => Duration.zero,
      random: Random(1),
    )..start();
    final players = [for (var i = 1; i <= 6; i++) PlayerInfo(i, 'Igrac$i', i, true, 0, character: characterIds[i])];
    Future<void> show() async {
      await t.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: DefaultTextStyle.merge(style: const TextStyle(fontFamily: 'Roboto'), child: ForaView(match: m, players: players))));
      await t.pump(const Duration(seconds: 1));
      expect(t.takeException(), isNull);
    }

    await show();
    expect(find.text('Svaki par ima svoj zadatak'), findsOneWidget, reason: 'every group has its own prompt, the TV names none');
    expect(find.textContaining('Zadatak broj'), findsNothing);
    for (final id in m.ids) {
      m.onAnswer(id, ForaAnswer('Odgovor $id'));
    }
    await show();
    expect(find.textContaining('Odgovor'), findsWidgets, reason: 'the ballot is up');
    expect(find.textContaining('Igrac'), findsNothing, reason: 'no name anywhere while voting: not the pair, not the authors');
    for (final v in m.voters) {
      m.onVote(v, const ForaVote(0));
    }
    await show();
    expect(find.textContaining('A · Igrac'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    m.dispose();
  });
}
