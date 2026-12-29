import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/ui/home_screen.dart';
import 'package:tv/ui/tv_theme.dart';

import 'corner_room.dart';

/// Board UiHomeCard: under the settings line the card says who picks the game, with their character.
/// (Deviation from the board, agreed with the lead: the range and "~X min" share the existing settings
/// line, and gameFit's own line says "Treba ... igrača" when the count is wrong.)
void main() {
  Future<void> pump(WidgetTester t, GameKind game, {int? hostId = 0, bool hostConnected = true, HostView view = HostView.home}) async {
    t.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(MaterialApp(
      theme: tvTheme(),
      home: HomeScreen(
        joinUrl: 'http://192.168.100.100:8080/',
        players: [for (var i = 0; i < 5; i++) PlayerInfo(i, 'Luka$i', i, i != 0 || hostConnected, 0, character: characterIds[i])],
        settings: const GameSettings(),
        selected: game,
        hostId: hostId,
        hostView: view,
        onOpenSettings: view == HostView.settings ? () {} : null,
        onSelect: (_) {},
        onPlay: (_) {},
      ),
    ));
    await t.pump();
  }

  testWidgets('every game: the host line and the length are on the card, the card stays whole', (t) async {
    await t.runAsync(loadFonts);
    for (final g in homeGames) {
      for (final view in [HostView.home, HostView.settings]) {
        await pump(t, g, view: view);
        expect(find.text('Luka0 bira igru i pokreće'), findsOneWidget, reason: '$g');
        expect(find.byKey(const ValueKey('host-line')), findsOneWidget, reason: '$g');
        expect(find.textContaining(' min'), findsWidgets, reason: '$g: the length is in the settings line');
        expect(t.takeException(), isNull, reason: '$g $view');
        if (view == HostView.settings) {
          final card = t.getRect(find.byKey(const ValueKey('game-card')));
          expect(t.getRect(find.byKey(const ValueKey('host-line'))).bottom, lessThanOrEqualTo(card.bottom), reason: '$g: the host line is inside the card');
          expect(card.overlaps(t.getRect(find.byKey(const ValueKey('join-panel')))), isFalse, reason: '$g: the card clears the panel');
        }
      }
    }
  });

  testWidgets('no host in the room, no host line', (t) async {
    await t.runAsync(loadFonts);
    await pump(t, GameKind.quiz, hostId: null);
    expect(find.byKey(const ValueKey('host-line')), findsNothing);
    await pump(t, GameKind.quiz, hostConnected: false);
    expect(find.byKey(const ValueKey('host-line')), findsNothing);
  });
}
