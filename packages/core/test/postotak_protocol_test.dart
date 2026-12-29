import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Postotak messages round trip', () {
    final ms = <Message>[
      const PostotakSet(0),
      const PostotakSet(100),
      const PostotakGuess(true),
      const PostotakGuess(false),
      const PostotakAsk(number: 1, total: 3, seconds: 30, q: 'q', who: '100 Hrvata', year: 2025, setterId: 2),
      const PostotakAsk(
          number: 2, total: 3, seconds: 9, q: 'q', who: 'w', year: 2024, setterId: 2, said: 40, mine: false),
      const PostotakResult(percent: 42, setterId: 2, said: 40, mine: true, points: 1, total: 4),
      const PostotakResult(percent: 42, setterId: 2, said: null, mine: null, points: 0, total: 0),
      const PostotakAsk(number: 1, total: 3, seconds: 30, q: 'q', who: 'w', year: 2025, setterId: 2, source: 'YouGov, SAD'),
      const PostotakResult(percent: 42, setterId: 2, said: 40, mine: true, points: 1, total: 4, standings: [[2, 3], [1, 1]], next: 8),
    ];
    for (final m in ms) {
      expect(Message.decode(m.encode()), m, reason: m.encode());
    }
  });

  test('the ask never carries the true percent', () {
    const a = PostotakAsk(number: 1, total: 3, seconds: 30, q: 'q', who: 'w', year: 2025, setterId: 2, said: 40);
    expect(a.encode(), isNot(contains('percent')));
  });

  test('bad Postotak messages do not decode', () {
    expect(Message.decode('{"type":"postotakSet","value":"5"}'), isNull);
    expect(Message.decode('{"type":"postotakGuess"}'), isNull);
  });
}
