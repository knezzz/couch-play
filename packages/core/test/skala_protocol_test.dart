import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Skala messages round-trip', () {
    for (final m in <Message>[
      const SkalaClue('toplo'),
      const SkalaGuess(0),
      const SkalaGuess(100),
      const SkalaAsk(number: 1, total: 5, seconds: 45, left: 'Hladno', right: 'Vruće', giverId: 2, clue: '', target: 37),
      const SkalaAsk(number: 1, total: 5, seconds: 30, left: 'a', right: 'b', giverId: 2, clue: 'x', sent: 60),
      const SkalaResult(target: 37, giverId: 2, clue: 'x', guess: null, points: 0, total: 4),
      const SkalaResult(target: 37, giverId: 2, clue: 'x', guess: 40, points: 3, total: 7),
    ]) {
      expect(Message.decode(m.encode()), m, reason: m.encode());
    }
  });

  test('bad Skala messages decode to null', () {
    expect(Message.decode('{"type":"skalaGuess","value":"5"}'), isNull);
    expect(Message.decode('{"type":"skalaClue"}'), isNull);
  });
}
