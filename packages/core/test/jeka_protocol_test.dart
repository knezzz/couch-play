import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Jeka messages round trip', () {
    final ms = <Message>[
      const JekaClue('čaša'),
      const JekaCross(0, 3),
      const JekaDone(),
      const JekaGuess('Šećer'),
      const JekaWrite(number: 1, total: 4, seconds: 45, guesserId: 2, word: 'Jezero'),
      const JekaWrite(number: 1, total: 4, seconds: 40, guesserId: 2),
      const JekaWrite(number: 2, total: 4, seconds: 9, guesserId: 3, word: 'More', sent: 'plavo'),
      const JekaCheck(seconds: 15, canCheck: true, clues: ['a', 'b']),
      const JekaCheck(seconds: 15, canCheck: false, clues: []),
      const JekaGuessAsk(seconds: 30, canGuess: true, clues: ['a']),
      const JekaGuessAsk(seconds: 20, canGuess: false, clues: ['a'], sent: 'x'),
      const JekaResult(word: 'More', guess: 'more', right: true, points: 2, total: 5),
      const JekaResult(word: 'More', guess: null, right: false, points: 0, total: 0),
    ];
    for (final m in ms) {
      expect(Message.decode(m.encode()), m, reason: m.encode());
    }
  });

  test('bad Jeka messages do not decode', () {
    expect(Message.decode('{"type":"jekaClue","text":1}'), isNull);
    expect(Message.decode('{"type":"jekaCross","a":1}'), isNull);
    expect(Message.decode('{"type":"jekaCheck","seconds":1,"canCheck":true,"clues":[1]}'), isNull);
  });
}
