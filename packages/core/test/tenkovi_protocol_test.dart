import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Message? round(Message m) => Message.decode(m.encode());

  test('TenkoviFire round-trips', () {
    const m = TenkoviFire(135, 62, TenkoviShell.cluster);
    expect(round(m), m);
    expect(Message.decode('{"type":"tkFire","angle":1,"power":2,"shell":"nope"}'), isNull);
  });

  test('TenkoviTurn round-trips, with and without the phone\'s own aim', () {
    const aim = TenkoviTurn(
      stage: 'aim',
      round: 2,
      rounds: 3,
      turn: 4,
      map: TenkoviMap.mars,
      wind: -7,
      alive: true,
      hp: 64,
      offer: [(TenkoviShell.napalm, TenkoviRarity.epic), (TenkoviShell.grenade, TenkoviRarity.common), (TenkoviShell.nuke, TenkoviRarity.legendary)],
      ready: 2,
      total: 5,
      sent: [45, 70, 1],
      last: [50, 60],
      waiting: [1, 3],
    );
    expect(round(aim), aim);
    const bare = TenkoviTurn(
      stage: 'end',
      round: 1,
      rounds: 3,
      map: TenkoviMap.moon,
      wind: 0,
      alive: false,
      hp: 0,
      ready: 0,
      total: 4,
      points: 3,
      score: 3,
      winner: 2,
    );
    expect(round(bare), bare);
  });

  test('the turn has the same keys for every phone: no other aim in it', () {
    const a = TenkoviTurn(
        stage: 'aim', round: 1, rounds: 3, map: TenkoviMap.earth, wind: 3, alive: true,
        hp: 100, ready: 1, total: 3);
    const b = TenkoviTurn(
        stage: 'aim', round: 1, rounds: 3, map: TenkoviMap.earth, wind: 3, alive: true,
        hp: 100, ready: 1, total: 3, sent: [10, 20, 0], last: [30, 40],
        offer: [(TenkoviShell.heavy, TenkoviRarity.rare), (TenkoviShell.dirt, TenkoviRarity.common), (TenkoviShell.roller, TenkoviRarity.rare)]);
    expect(a.toJson().keys.toSet(), b.toJson().keys.toSet());
    expect(a.toJson().keys, isNot(contains('aims')));
  });

  test('the move phase: drive and jump round-trip; a bad drive is dropped', () {
    for (final d in [-1, 0, 1]) {
      expect(round(TenkoviDrive(d)), TenkoviDrive(d));
    }
    expect(round(const TenkoviJump()), const TenkoviJump());
    expect(Message.decode('{"type":"tkDrive","dir":5}'), isNull);
    const move = TenkoviTurn(
        stage: 'move', round: 1, rounds: 3, map: TenkoviMap.moon, wind: 0, alive: true,
        hp: 180, ready: 0, total: 3, seconds: 4);
    expect(round(move), move);
    expect((round(move)! as TenkoviTurn).seconds, 4);
    expect(move.maxHp, Tenkovi.maxHp);
  });

  test('an offer with an unknown weapon or tier drops the whole message', () {
    const ok = TenkoviTurn(
        stage: 'aim', round: 1, rounds: 3, map: TenkoviMap.earth, wind: 0, alive: true,
        hp: 200, ready: 0, total: 2, offer: [(TenkoviShell.napalm, TenkoviRarity.epic)]);
    final bad = ok.encode().replaceFirst('"epic"', '"mythic"');
    expect(Message.decode(bad), isNull);
  });

  test('Tenkovi settings: defaults, round trip, clamp, old messages', () {
    expect(const GameSettings().tenkoviMap, TenkoviMapPick.random);
    expect(const GameSettings().tenkoviRounds, 3);
    const s = GameSettings(tenkoviMap: TenkoviMapPick.mars, tenkoviRounds: 5);
    expect(GameSettings.fromJson(s.toJson()), s);
    expect(const GameSettings(tenkoviRounds: 4).clamped().tenkoviRounds, anyOf(3, 5));
    expect(const GameSettings(tenkoviRounds: 9).clamped().tenkoviRounds, 5);
    final old = const GameSettings().toJson()
      ..remove('tenkoviMap')
      ..remove('tenkoviRounds');
    expect(GameSettings.fromJson(old).tenkoviRounds, 3);
    expect(GameSettings.fromJson({...old, 'tenkoviMap': 'pluto'}).tenkoviMap, TenkoviMapPick.random);
  });

  test('the game kind travels', () {
    expect(round(const StartGame(GameKind.tenkovi, null)), const StartGame(GameKind.tenkovi, null));
    expect(round(const SelectGame(GameKind.tenkovi)), const SelectGame(GameKind.tenkovi));
  });
}
