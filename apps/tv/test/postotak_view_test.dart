import 'dart:io';
import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/session/postotak_match.dart';
import 'package:tv/ui/postotak/postotak_view.dart';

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
  testWidgets('PostotakView: the true percent (73) is on screen only at the reveal', (t) async {
    await t.runAsync(_fonts);
    t.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    var at = Duration.zero;
    final m = PostotakMatch(
      ids: [1, 2, 3],
      pack: PostotakPack('t', 'T', [for (var i = 0; i < 12; i++) PostotakSurvey('Koliko $i?', 73, '100 ljudi', 2025, 'test')]),
      send: (_, __) {},
      clock: () => at,
      random: Random(1),
    )..start();
    final players = [for (var i = 1; i <= 3; i++) PlayerInfo(i, 'P$i', i, true, 0, character: characterIds[i])];
    Future<void> show() async {
      await t.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: DefaultTextStyle.merge(style: const TextStyle(fontFamily: 'Roboto'), child: PostotakView(match: m, players: players))));
      await t.pump(const Duration(seconds: 1));
    }

    await show();
    expect(find.textContaining('73'), findsNothing);
    expect(find.byKey(const ValueKey('percent')), findsNothing);
    m.onSet(m.setterId, const PostotakSet(60));
    await show();
    expect(find.text('60 %'), findsOneWidget);
    expect(find.textContaining('73'), findsNothing);
    for (final id in [1, 2, 3].where((i) => i != m.setterId)) {
      m.onGuess(id, const PostotakGuess(true));
    }
    await show();
    expect(find.text('73 %'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    m.dispose(); // its reveal timer must not outlive the test
  });
}
