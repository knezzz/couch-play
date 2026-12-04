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

  group('the ground line and your tank\'s x (aim close-up, Q4)', () {
    final line = [for (var i = 0; i < TenkoviTurn.groundLength; i++) 300 + i % 7];
    TenkoviTurn aim({List<int>? ground, int? x = 1210}) => TenkoviTurn(
        stage: 'aim', round: 1, rounds: 3, map: TenkoviMap.earth, wind: 0, alive: true,
        hp: 200, ready: 0, total: 2, ground: ground ?? line, x: x);

    test('one height per 10 px over the whole board, and your tank\'s x, round-trip', () {
      expect(TenkoviTurn.groundLength, 160);
      final m = aim();
      expect(round(m), m);
      expect((round(m)! as TenkoviTurn).x, 1210);
      expect((round(m)! as TenkoviTurn).ground, line);
      expect(m.encode().length, lessThan(1500), reason: 'kept small');
    });

    test('a wrong length, type or range drops the message', () {
      final ok = aim().encode();
      expect(Message.decode(ok), isNotNull);
      expect(Message.decode(aim(ground: line.sublist(1)).encode()), isNull, reason: 'too short');
      expect(Message.decode(aim(ground: [...line.sublist(1), 901]).encode()), isNull, reason: 'above the board');
      expect(Message.decode(aim(ground: [...line.sublist(1), -1]).encode()), isNull, reason: 'below the board');
      expect(Message.decode(ok.replaceFirst('"ground":[300', '"ground":["300"')), isNull, reason: 'not an int');
      expect(Message.decode(aim(x: 1600).encode()), isNull, reason: 'off the board');
      expect(Message.decode(aim(x: -1).encode()), isNull, reason: 'off the board');
    });

    test('outside the firing round: no ground, no x; old messages without them decode', () {
      const bare = TenkoviTurn(
          stage: 'move', round: 1, rounds: 3, map: TenkoviMap.earth, wind: 0, alive: true,
          hp: 200, ready: 0, total: 2);
      expect(bare.ground, isEmpty);
      expect(bare.x, isNull);
      expect(round(bare), bare);
      final old = bare.encode().replaceFirst(',"ground":[]', '').replaceFirst(',"x":null', '');
      expect(old, isNot(contains('ground')));
      expect(Message.decode(old), bare);
    });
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
