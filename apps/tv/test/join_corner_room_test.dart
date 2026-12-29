import 'dart:convert';
import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/ui/quiz_screen.dart';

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

  testWidgets('Quiz: asking and revealing, 4 and 16 players', (t) async {
    await t.runAsync(loadFonts);
    for (final n in [4, 16]) {
      await expectCornerClear(t, quiz(players: n));
      await expectCornerClear(t, quiz(players: n, correct: 1));
      await expectCornerClear(t, quiz(players: n, picture: false));
    }
  });
}
