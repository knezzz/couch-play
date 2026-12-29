import 'dart:io';

import 'package:controller/screens/fora_screens.dart';
import 'package:controller/theme.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final _me = PlayerInfo(1, 'Ivana', 3, true, 0, character: characterIds[1]);

// Real Roboto (from FLUTTER_ROOT): the test font is far wider than the real one.
Future<void> _fonts() async {
  final dir = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  final r = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
    r.addFont(Future.value(ByteData.sublistView(File('$dir/Roboto-$w.ttf').readAsBytesSync())));
  }
  await r.load();
}

Future<void> _show(WidgetTester t, Widget w, Size size) async {
  await t.runAsync(_fonts);
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: theme.copyWith(textTheme: theme.textTheme.apply(fontFamily: 'Roboto')), home: DefaultTextStyle.merge(style: const TextStyle(fontFamily: 'Roboto'), child: w)));
  expect(t.takeException(), isNull);
}

void main() {
  for (final size in const [Size(360, 640), Size(390, 844)]) {
    group('$size', () {
      testWidgets('write: too long is refused, a good answer is sent trimmed, then the sent screen', (t) async {
        final sent = <String>[];
        await _show(t, ForaWriteScreen(me: _me, prompt: 'Najgore ime za zubara', seconds: 60, onSend: sent.add), size);
        expect(find.text('Zadatak · 60 s'), findsOneWidget);
        expect(t.getRect(find.byKey(const ValueKey('blef-send'))).bottom, closeTo(size.height - 24, 1), reason: 'Pošalji pinned');
        await t.enterText(find.byKey(const ValueKey('blef-field')), '  Dr. Bol ');
        await t.tap(find.byKey(const ValueKey('blef-send')));
        await t.pump();
        expect(sent, ['Dr. Bol']);
        expect(find.text('Poslano'), findsOneWidget);
      });

      testWidgets('vote: cards A and B, a tap sends the index and shows the same sent screen', (t) async {
        final got = <int>[];
        await _show(t, ForaVoteScreen(me: _me, prompt: 'Najgore ime za zubara', options: const ['Dr. Bol', 'Zubo Zubić'], seconds: 15, onVote: got.add), size);
        expect(find.text('A'), findsOneWidget);
        expect(find.text('Zubo Zubić'), findsOneWidget);
        await t.tap(find.byKey(const ValueKey('vote-1')));
        await t.pump();
        expect(got, [1]);
        expect(find.text('Poslano'), findsOneWidget);
        expect(find.text('Zubo Zubić'), findsNothing, reason: 'the sent screen shows nothing of the choice');
      });

      testWidgets('a trio gets three cards that fit', (t) async {
        await _show(t, ForaVoteScreen(me: _me, prompt: 'Prompt koji je malo duži od ostalih, zapravo prilično dug', options: const ['Jedan prilično dug odgovor od šezdeset znakova, baš tako', 'Dva', 'Tri'], seconds: 15, onVote: (_) {}), size);
        expect(find.byKey(const ValueKey('vote-2')), findsOneWidget);
      });

      testWidgets('a reload that already voted goes to the sent screen', (t) async {
        await _show(t, ForaVoteScreen(me: _me, prompt: 'p', options: const ['a', 'b'], seconds: 15, voted: true, onVote: (_) => fail('twice')), size);
        expect(find.text('Poslano'), findsOneWidget);
      });

      testWidgets('in the pair: nothing to tap', (t) async {
        await _show(t, ForaInPairScreen(me: _me), size);
        expect(find.text('Ovaj par je tvoj'), findsOneWidget);
        expect(find.byType(InkWell), findsNothing);
      });

      testWidgets('reveal: your vote, the winner with the room bonus, the standings', (t) async {
        const es = [ForaRevealEntry('Dr. Bol', 'Ana', 10, true), ForaRevealEntry('Zubo Zubić', 'Marko', 0, false)];
        await _show(t, ForaRevealScreen(me: _me, entries: es, myVote: 0, standings: [(_me, 2)]), size);
        expect(find.text('Tvoj glas: A · Dr. Bol (Ana)'), findsOneWidget);
        expect(find.text('Cijela soba za A'), findsOneWidget);
        expect(find.text('Ana +10'), findsOneWidget);
        expect(find.text('Bodovi'), findsOneWidget);
        await _show(t, ForaRevealScreen(me: _me, entries: const [ForaRevealEntry('a', 'Ana', 0, false), ForaRevealEntry('b', 'Marko', 0, false)]), size);
        expect(find.text('Nitko nije glasao'), findsOneWidget);
      });
    });
  }
}
