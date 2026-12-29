import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Fora messages round trip', () {
    final ms = <Message>[
      const ForaAnswer('Zubar Mile'),
      const ForaVote(1),
      const ForaWrite(round: 1, rounds: 2, seconds: 60, prompt: 'p'),
      const ForaWrite(round: 2, rounds: 2, seconds: 12, prompt: 'p', sent: 'moj'),
      const ForaBallot(seconds: 15, prompt: 'p', answers: ['a', 'b'], canVote: true),
      const ForaBallot(seconds: 9, prompt: 'p', answers: ['a', 'b', 'c'], canVote: false, picked: 2),
      const ForaResult(points: 3, total: 5),
      const ForaResult(points: 3, total: 5, authors: [2, 0], scores: [5, 0], bonus: 0, standings: [[2, 5], [0, 0]]),
    ];
    for (final m in ms) {
      expect(Message.decode(m.encode()), m, reason: m.encode());
    }
  });

  test('bad Fora messages do not decode', () {
    expect(Message.decode('{"type":"foraAnswer","text":5}'), isNull);
    expect(Message.decode('{"type":"foraVote"}'), isNull);
    expect(Message.decode('{"type":"foraBallot","seconds":1,"prompt":"p","answers":[1],"canVote":true}'), isNull);
  });
}
