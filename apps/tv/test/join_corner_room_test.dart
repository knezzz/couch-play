import 'dart:convert';
import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/ui/quiz_screen.dart';

import 'package:tv/session/session.dart' show Phase;
import 'package:tv/ui/join_corner.dart';

import 'corner_room.dart';

const _svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10"><rect width="10" height="10" fill="red"/></svg>';

QuizScreen quiz({int players = 4, int? correct, bool picture = true}) => QuizScreen(
      answeredIds: const {},
      question: 'Which of these is the capital of the country in the picture?',
      packTitle: 'World Flags',
      picture: picture ? Uint8List.fromList(utf8.encode(_svg)) : null,
      pictureName: 'p.svg',
      choices: const ['Zagreb', 'Split', 'Rijeka', 'Osijek'],
      number: 3,
      total: 10,
      remaining: 0.6,
      answered: 2,
      expected: players,
      correctIndex: correct,
      picks: correct == null ? const {} : {for (var i = 0; i < players; i++) i: i % 4},
      points: {for (var i = 0; i < players; i++) i: 500},
      players: [for (var i = 0; i < players; i++) PlayerInfo(i, 'Igrac $i', i, true, 0, character: characterIds[i % characterIds.length])],
      totals: {for (var i = 0; i < players; i++) i: 1000 + i},
    );

/// Every screen that shows the join corner (main.dart `_cornerPhases`): the corner must leave play alone.
void main() {
  setUpAll(() => TestWidgetsFlutterBinding.ensureInitialized());

  // At full answer width the corner covers a tile or a score in every Quiz state but one (4 players, text,
  // reveal), and narrowing the tiles cut real answers (quiz_answer_fit_test): so the Quiz has no corner.
  test('the Quiz never shows the corner', () {
    for (final n in [1, 4, 8, 16]) {
      expect(joinCornerFits(Phase.quiz, n), isFalse);
    }
  });
}
