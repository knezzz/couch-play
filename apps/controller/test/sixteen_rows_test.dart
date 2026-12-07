import 'package:controller/screens/home_rows.dart';
import 'package:controller/screens/wolf_screens.dart';
import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

/// Task 63: the host's rows with up to 16 players.
LobbyState _lobby(int players, [GameSettings s = const GameSettings()]) => LobbyState(
  hostId: 0,
  packs: const [],
  settings: s,
  players: [for (var i = 0; i < players; i++) PlayerInfo(i, 'P$i', i, true, 0)],
);

HomeRow _row(GameKind k, String key, LobbyState l) => homeRows(k, l).firstWhere((r) => r.key == key);

void main() {
  test('bots fill up to 16', () {
    expect(_row(GameKind.curve, 'bots', _lobby(2)).values, [for (var i = 0; i <= 14; i++) i]);
  });

  test('Uljez offers the impostor counts that fit the group', () {
    HomeRow row(int n, [int wanted = 1]) =>
        _row(GameKind.uljez, 'uljezImpostors', _lobby(n, GameSettings(uljezImpostors: wanted)));
    expect(row(6).values, [1]);
    expect(row(6, 2).raw, 1);
    expect(row(7).values, [1, 2]);
    expect(row(10, 3).raw, 2);
    expect(row(11).values, [2, 3]);
    expect(row(11).raw, 2);
    expect(row(16, 3).raw, 3);
  });

  test('the role mix counts 3 werewolves from 11', () {
    expect(WolfRolesPickScreen.mix(10, {}).$1, 2);
    expect(WolfRolesPickScreen.mix(11, {}).$1, 3);
    expect(WolfRolesPickScreen.mix(16, {}), (3, 0, 13));
  });
}
