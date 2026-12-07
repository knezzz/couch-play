import 'package:controller/app.dart';
import 'package:controller/screens/wolf_screens.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_connection.dart';

/// Task 63: the role mix counts those who would play, not a locked phone.
void main() {
  testWidgets('a dropped phone does not count toward the Vukodlak mix', (t) async {
    t.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final c = FakeConnection();
    await t.pumpWidget(App(c));
    for (final m in [
      const Welcome(0, 0, 'tok'),
      LobbyState(
        hostId: 0,
        packs: const [],
        settings: const GameSettings(),
        selected: GameKind.vukodlak,
        players: [for (var i = 0; i < 11; i++) PlayerInfo(i, 'P$i', i, i != 5, 0, character: characterIds[i])],
      ),
    ]) {
      c.inbox.add(m);
      await t.pump();
      await t.pump();
    }
    final row = find.byKey(const ValueKey('open-wolfRoles'));
    await t.scrollUntilVisible(row, 200, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(row);
    await t.pump();
    await t.tap(row);
    await t.pumpAndSettle();
    expect(t.widget<WolfRolesPickScreen>(find.byType(WolfRolesPickScreen)).players, 10);
  });
}
