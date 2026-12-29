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

      testWidgets('guesser waits: no word anywhere', (t) async {
        await _show(t, JekaGuesserWaitScreen(me: _me), size);
        expect(find.text('Ti pogađaš'), findsOneWidget);
      });

      testWidgets('host: two taps cross two look-alikes, identical ones are already out; Gotovo sends the new ones', (t) async {
        final got = <Set<int>>[];
        const clues = [JekaHostClue('kotač', true), JekaHostClue('Kotač', true), JekaHostClue('kotači', false), JekaHostClue('pedala', false), JekaHostClue('sajla', false), JekaHostClue('vozač', false)];
        await _show(t, JekaHostScreen(me: _me, clues: clues, seconds: 15, onDone: got.add), size);
        expect(find.text('isti, prekriženo'), findsNWidgets(2));
        await t.tap(find.byKey(const ValueKey('clue-0')));
        await t.pump();
        await t.tap(find.byKey(const ValueKey('clue-2')));
        await t.pump();
        expect(find.text('odabrano'), findsOneWidget);
        await t.tap(find.byKey(const ValueKey('clue-3')));
        await t.pump();
        expect(find.text('prekriženo'), findsNWidgets(2));
        await t.tap(find.byKey(const ValueKey('done')));
        await t.pump();
        expect(got, [
          {2, 3}
        ]);
        expect(find.text('Poslano'), findsOneWidget);
      });

      testWidgets('host with 15 clues scrolls and still has Gotovo', (t) async {
        await _show(t, JekaHostScreen(me: _me, clues: [for (var i = 0; i < 15; i++) JekaHostClue('trag $i', false)], seconds: 15, onDone: (_) {}), size);
        expect(find.byKey(const ValueKey('done')), findsOneWidget);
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
