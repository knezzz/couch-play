import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/ui/quiz_screen.dart';

import 'corner_room.dart';

const _svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10"><rect width="10" height="10" fill="red"/></svg>';

/// The longest real answers of every bundled quiz pack must show whole in a tile (no "…"), small window
/// and big, with and without a picture. A layout change that squeezes the tiles fails here.
void main() {
  List<String> longestAnswers(int count) {
    final all = <String>{};
    for (final f in Directory('assets/packs').listSync().whereType<File>()) {
      final r = parsePack(f.readAsBytesSync());
      if (r is! PackOk) continue;
      for (final q in r.pack.questions) {
        all.addAll(q.choices);
      }
    }
    return (all.toList()..sort((a, b) => b.length.compareTo(a.length))).take(count).toList();
  }

  QuizScreen screen(List<String> choices, {required bool picture, int? correct}) => QuizScreen(
        answeredIds: const {},
        question: 'Pitanje?',
        packTitle: 'Paket',
        picture: picture ? Uint8List.fromList(utf8.encode(_svg)) : null,
        pictureName: 'p.svg',
        choices: choices,
        number: 3,
        total: 10,
        remaining: 0.6,
        answered: 2,
        expected: 4,
        correctIndex: correct,
        picks: const {},
        points: const {0: 0, 1: 0, 2: 0, 3: 0},
        players: [for (var i = 0; i < 4; i++) PlayerInfo(i, 'Igrac $i', i, true, 0, character: characterIds[i])],
        totals: const {0: 0, 1: 0, 2: 0, 3: 0},
      );

  testWidgets('the 200 longest real answers are not cut in a tile', (t) async {
    await t.runAsync(loadFonts);
    final answers = longestAnswers(200);
    expect(answers.length, 200, reason: 'bundled packs found');
    final cut = <String>[];
    for (final size in const [Size(1920, 1080), Size(960, 540)]) {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      for (final picture in [false, true]) {
        for (final correct in [null, 1]) {
          for (var i = 0; i < answers.length; i += 4) {
            final four = answers.skip(i).take(4).toList();
            if (four.length < 4) continue;
            await t.pumpWidget(MaterialApp(home: screen(four, picture: picture, correct: correct)));
            await t.pump();
            for (var k = 0; k < 4; k++) {
              for (final e in find.descendant(of: find.byKey(ValueKey('tile-$k')), matching: find.byType(RichText)).evaluate()) {
                if ((e.renderObject! as RenderParagraph).didExceedMaxLines) {
                  cut.add('${size.width.toInt()} ${picture ? 'picture' : 'text'} ${correct == null ? 'asking' : 'reveal'}: ${four[k]}');
                }
              }
            }
          }
        }
      }
    }
    t.view.reset();
    expect(cut.toSet(), isEmpty, reason: 'answers cut with "…":\n${cut.toSet().join('\n')}');
  });
}
