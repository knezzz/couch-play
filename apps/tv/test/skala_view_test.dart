import 'dart:io';
import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/session/skala_match.dart';
import 'package:tv/ui/skala/skala_view.dart';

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
  testWidgets('SkalaView: no target or guess on the TV until the reveal, then both', (t) async {
    await t.runAsync(_fonts);
    t.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final sent = <int, List<Message>>{};
    var at = Duration.zero;
    final m = SkalaMatch(
      ids: [1, 2, 3, 4],
      pack: SkalaPack('p', 'P', [for (var i = 0; i < 12; i++) SkalaScale('l$i', 'r$i')]),
      send: (id, msg) => (sent[id] ??= []).add(msg),
      clock: () => at,
      random: Random(1),
    )..start();
    final players = [for (var i = 1; i <= 4; i++) PlayerInfo(i, 'P$i', i, true, 0, character: characterIds[i])];
    await t.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: DefaultTextStyle.merge(style: const TextStyle(fontFamily: 'Roboto'), child: SkalaView(match: m, players: players))));
    expect(find.text(m.left), findsOneWidget);
    m.onClue(m.giverId, const SkalaClue('toplo'));
    final guesser = [1, 2, 3, 4].firstWhere((i) => i != m.giverId);
    m.onGuess(guesser, const SkalaGuess(33));
    await t.pump(const Duration(seconds: 1)); // the view redraws on its clock
    expect(find.text('„toplo“'), findsOneWidget);
    expect(find.byKey(ValueKey('sent-$guesser-yes')), findsOneWidget);
    expect(find.byKey(const ValueKey('target')), findsNothing);
    expect(find.byKey(ValueKey('guess-$guesser')), findsNothing);
    for (final id in [1, 2, 3, 4].where((i) => i != m.giverId)) {
      m.onGuess(id, const SkalaGuess(40));
    }
    await t.pump(const Duration(seconds: 1)); // the view redraws on its clock
    expect(find.byKey(const ValueKey('target')), findsOneWidget);
    expect(find.byKey(ValueKey('guess-$guesser')), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    m.dispose(); // its reveal timer must not outlive the test
  });
}
