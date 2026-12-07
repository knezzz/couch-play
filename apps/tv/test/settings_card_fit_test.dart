// The home's settings card cuts no value, in real Roboto (from FLUTTER_ROOT).
// SHOTS=1 with --update-goldens writes the PNG to .claude/t63/png.
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/ui/home_screen.dart';
import 'package:tv/ui/tv_theme.dart';

Future<void> _fonts() async {
  final dir = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  Future<ByteData> f(String n) async => ByteData.sublistView(File('$dir/$n').readAsBytesSync());
  final r = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
    r.addFont(f('Roboto-$w.ttf'));
  }
  await r.load();
  await (FontLoader('MaterialIcons')..addFont(f('MaterialIcons-Regular.otf'))).load();
}

/// [legend]: the remote's ▼ (Curve's wide card with the legend); otherwise the host's phone opened it.
Future<void> _pump(WidgetTester t, GameKind game, GameSettings settings, {String? changed, bool legend = false}) async {
  t.view
    ..physicalSize = const Size(1920, 1080)
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(
    MaterialApp(
      theme: tvTheme(),
      home: HomeScreen(
        joinUrl: 'http://192.168.100.100:8080/',
        players: [for (var i = 0; i < 16; i++) PlayerInfo(i, 'P$i', i, true, 0, bot: i > 0, character: characterIds[i])],
        settings: settings,
        selected: game,
        // Only the games that have packs get the pack row.
        packs: {for (final g in GameKind.values) if (!const [GameKind.curve, GameKind.sumo, GameKind.tenkovi, GameKind.vukodlak].contains(g)) g: (ticked: 12, total: 12)},
        hostView: legend ? HostView.home : HostView.settings,
        changed: changed == null ? null : LobbyChange.setting(game, changed, 0, 1, ChangeBy.phone),
        onOpenSettings: legend ? null : () {},
        onSelect: (_) {},
        onPlay: (_) {},
      ),
    ),
  );
  await t.pump();
  if (legend) {
    await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await t.pump();
  }
}

List<String> _cut(WidgetTester t) => [
  for (final e in find.descendant(of: find.byKey(const ValueKey('game-card')), matching: find.byType(RichText)).evaluate())
    if ((e.renderObject! as RenderParagraph).didExceedMaxLines) (e.widget as RichText).text.toPlainText(),
];

void main() {
  for (final legend in [true, false]) {
    testWidgets('Curve ${legend ? 'with the legend' : 'from the phone'}: every mode and target whole', (t) async {
      await t.runAsync(_fonts);
      for (final mode in CurveMode.values) {
        for (final target in [0, 100]) {
          for (final changed in [null, 'curveMode', 'curveTarget']) {
            final why = '$mode $target $changed';
            await _pump(t, GameKind.curve, GameSettings(curveMode: mode, curveTarget: target), changed: changed, legend: legend);
            expect(_cut(t), isEmpty, reason: why);
            expect(t.takeException(), isNull, reason: why);
            final card = t.getRect(find.byKey(const ValueKey('game-card')));
            expect(card.overlaps(t.getRect(find.byKey(const ValueKey('join-panel')))), isFalse, reason: why);
            expect(card.bottom, lessThanOrEqualTo(t.getRect(find.textContaining('izlaz')).top), reason: why);
          }
        }
      }
    });
  }

  testWidgets('the legend is inside the card, texts 28 px or more', (t) async {
    await t.runAsync(_fonts);
    await _pump(t, GameKind.curve, const GameSettings(), legend: true);
    final card = t.getRect(find.byKey(const ValueKey('game-card')));
    for (final k in PowerUpKind.values) {
      final r = t.getRect(find.byKey(ValueKey('legend-${k.name}')));
      expect(card.contains(r.topLeft) && r.right <= card.right && r.bottom <= card.bottom, isTrue, reason: k.name);
    }
    for (final w in t.widgetList<Text>(find.descendant(of: find.byKey(const ValueKey('game-card')), matching: find.byType(Text)))) {
      expect(w.style?.fontSize ?? 28, greaterThanOrEqualTo(28), reason: w.data ?? w.textSpan?.toPlainText());
    }
  });

  testWidgets('every other game\'s card is whole too', (t) async {
    await t.runAsync(_fonts);
    for (final game in GameKind.values) {
      for (final map in SumoMap.values) {
        await _pump(t, game, GameSettings(sumoMap: map, sumoTarget: 0), changed: game == GameKind.sumo ? 'sumoTarget' : null);
        expect(_cut(t), isEmpty, reason: '$game $map');
        expect(t.takeException(), isNull, reason: '$game $map');
      }
    }
  });

  testWidgets('shot', (t) async {
    await t.runAsync(_fonts);
    await _pump(t, GameKind.curve, const GameSettings(curveMode: CurveMode.onlyYou), changed: 'curveTarget', legend: true);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('../../../.claude/t63/png/tv-home-curve-settings.png'));
  }, skip: Platform.environment['SHOTS'] == null);
}
