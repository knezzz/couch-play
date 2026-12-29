import 'dart:io';

import 'package:controller/screens/jeka_screens.dart';
import 'package:controller/theme.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final _me = PlayerInfo(1, 'Luka', 0, true, 0, character: characterIds[1]);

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
      testWidgets('writer: the word, a clue of at most 20 characters, Pošalji trag pinned', (t) async {
        final sent = <String>[];
        await _show(t, JekaWriteScreen(me: _me, word: 'bicikl', guesserName: 'Marko', seconds: 45, onSend: sent.add), size);
        expect(find.text('bicikl'), findsOneWidget);
        expect(find.text('Tajna riječ · samo ti i ostali, ne Marko · 45 s'), findsOneWidget);
        expect(t.getRect(find.byKey(const ValueKey('blef-send'))).bottom, closeTo(size.height - 24, 1));
        await t.enterText(find.byKey(const ValueKey('blef-field')), 'kotač s dvadeset i više znakova unutra');
        await t.tap(find.byKey(const ValueKey('blef-send')));
        await t.pump();
        expect(sent.single.runes.length, 20, reason: 'the field stops at 20');
        expect(find.text('Poslano'), findsOneWidget);
        expect(find.text('bicikl'), findsNothing, reason: 'the sent screen has no word');
      });

      testWidgets('writer: the secret word itself is refused, as are look-alikes of it', (t) async {
        final sent = <String>[];
        await _show(t, JekaWriteScreen(me: _me, word: 'bicikl', guesserName: 'Marko', seconds: 45, onSend: sent.add), size);
        await t.enterText(find.byKey(const ValueKey('blef-field')), ' BICIKL ');
        await t.tap(find.byKey(const ValueKey('blef-send')));
        await t.pump();
        expect(find.text('To je tajna riječ'), findsOneWidget);
        expect(sent, isEmpty);
        await t.enterText(find.byKey(const ValueKey('blef-field')), 'pedala');
        await t.tap(find.byKey(const ValueKey('blef-send')));
        await t.pump();
        expect(sent, ['pedala']);
      });

      testWidgets('guesser waits: no word anywhere', (t) async {
        await _show(t, JekaGuesserWaitScreen(me: _me), size);
        expect(find.text('Ti pogađaš'), findsOneWidget);
      });

      testWidgets('host: two taps send the pair at once; Gotovo ends the screen', (t) async {
        final got = <(int, int)>[];
        var done = 0;
        await _show(t, JekaHostScreen(me: _me, clues: const ['kotači', 'pedala', 'sajla', 'vozač'], seconds: 15, onCross: (a, b) => got.add((a, b)), onDone: () => done++), size);
        await t.tap(find.byKey(const ValueKey('clue-0')));
        await t.pump();
        expect(find.text('odabrano'), findsOneWidget);
        await t.tap(find.byKey(const ValueKey('clue-3')));
        await t.pump();
        expect(got, [(0, 3)]);
        expect(find.text('odabrano'), findsNothing);
        expect(done, 0);
        await t.tap(find.byKey(const ValueKey('done')));
        await t.pump();
        expect(done, 1, reason: 'Gotovo tells the TV');
        expect(find.text('Poslano'), findsOneWidget);
      });

      testWidgets('host with 15 clues scrolls and still has Gotovo', (t) async {
        await _show(t, JekaHostScreen(me: _me, clues: [for (var i = 0; i < 15; i++) 'trag $i'], seconds: 15, onCross: (_, __) {}, onDone: () {}), size);
        expect(find.byKey(const ValueKey('done')), findsOneWidget);
      });

      testWidgets('result: word, guess, points', (t) async {
        await _show(t, JekaResultScreen(me: _me, word: 'bicikl', guess: 'bicikl', right: true, points: 2, total: 7), size);
        expect(find.text('+2'), findsOneWidget);
        expect(find.text('✓ bicikl'), findsOneWidget);
      });

      testWidgets('guesser types a word of up to 30 characters; Pošalji pogodak pinned', (t) async {
        final sent = <String>[];
        await _show(t, JekaGuessScreen(me: _me, seconds: 30, onSend: sent.add), size);
        expect(find.text('Pošalji pogodak'), findsOneWidget);
        expect(t.getRect(find.byKey(const ValueKey('blef-send'))).bottom, closeTo(size.height - 24, 1));
        await t.enterText(find.byKey(const ValueKey('blef-field')), 'bicikl');
        await t.tap(find.byKey(const ValueKey('blef-send')));
        await t.pump();
        expect(sent, ['bicikl']);
        expect(find.text('Poslano'), findsOneWidget);
      });
    });
  }
}
