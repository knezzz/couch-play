import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Message trip(Message m) => Message.decode(m.encode())!;

  test('every phone message survives the wire', () {
    for (final m in const <Message>[
      IdejaSwap(1),
      IdejaName('Baka-balon za brokulu'),
      IdejaDone(),
      IdejaPlace(3, 2),
      IdejaConfirm(),
      IdejaGo(),
    ]) {
      final back = trip(m);
      expect(back.runtimeType, m.runtimeType);
      expect(back.encode(), m.encode());
    }
  });

  test('the state keeps every field', () {
    const m = IdejaState(
      stage: IdejaStage.invest,
      number: 2,
      total: 5,
      seconds: 7,
      problem: 'Djeca neće jesti povrće.',
      investor: 4,
      words: ['balon', 'baka'],
      name: 'Baka-balon',
      canSwap: true,
      who: 1,
      ideas: [IdejaIdea(1, 'Baka-balon', ['balon', 'baka'])],
      cheques: [3, 1],
      placed: {3: 1},
      got: 3,
      money: 7,
      nextInvestor: 2,
      waiting: true,
      skipped: true,
    );
    final back = trip(m) as IdejaState;
    expect(back.encode(), m.encode());
    expect(back.ideas.single.words, ['balon', 'baka']);
    expect(back.placed, {3: 1});
    expect([back.stage, back.got, back.money, back.nextInvestor], [IdejaStage.invest, 3, 7, 2]);
  });

  test('settings: defaults, steps, off packs, and an old message without them', () {
    const s = GameSettings();
    expect([s.idejaRounds, s.idejaThink, s.idejaPitch], [1, 90, 45]);
    final c = const GameSettings(idejaRounds: 9, idejaThink: 10, idejaPitch: 100).clamped();
    expect([c.idejaRounds, c.idejaThink, c.idejaPitch], [2, 60, 60]);
    final off = s.withOffPacks({GameKind.ideja: {'x'}});
    expect(GameSettings.fromJson(off.toJson()).offPacks(GameKind.ideja), {'x'});
    final old = s.toJson()..removeWhere((k, _) => k.startsWith('ideja'));
    expect(GameSettings.fromJson(Map<String, dynamic>.from(old)), s);
  });

  test('the lobby carries the pack list', () {
    const lobby = LobbyState(players: [], packs: [], hostId: 1, idejaPacks: [PackInfo('p', 'Svijet', 60)]);
    expect((trip(lobby) as LobbyState).idejaPacks, const [PackInfo('p', 'Svijet', 60)]);
  });
}
