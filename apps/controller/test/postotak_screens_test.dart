import 'dart:io';

import 'package:controller/screens/postotak_screens.dart';
import 'package:controller/theme.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final _me = PlayerInfo(1, 'Luka', 0, true, 0, character: characterIds[1]);
const _q = 'Koliko od 100 Amerikanaca jede pizzu nožem i vilicom?';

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

const _sizes = [Size(360, 640), Size(390, 844)];

void main() {
  for (final size in _sizes) {
    group('$size', () {
      testWidgets('setter: slider, Potvrdi sends the number once, then the sent screen', (t) async {
        final sent = <int>[];
        await _show(t, PostotakSetterScreen(me: _me, question: _q, subline: 'YouGov, SAD, 2025', seconds: 30, onSend: sent.add), size);
        expect(find.text('Ti postavljaš · 30 s'), findsOneWidget);
        t.widget<Slider>(find.byKey(const ValueKey('slider'))).onChanged!(58);
        await t.pump();
        expect(find.byKey(const ValueKey('value')), findsOneWidget);
        await t.tap(find.byKey(const ValueKey('confirm')));
        await t.pump();
        expect(sent, [58]);
        expect(find.text('Poslano'), findsOneWidget);
        expect(find.text('Broj je poslan.'), findsOneWidget);
        expect(find.byKey(const ValueKey('confirm')), findsNothing);
      });

      testWidgets('guesser: a tap sends, the sent screen is the same for Više and Manje', (t) async {
        final got = <bool>[];
        await _show(t, PostotakGuessScreen(me: _me, question: _q, setterName: 'Ana', said: 58, seconds: 15, onGuess: got.add), size);
        expect(find.text('58 %'), findsOneWidget);
        await t.tap(find.byKey(const ValueKey('less')));
        await t.pump();
        expect(got, [false]);
        expect(find.text('Poslano'), findsOneWidget);
        expect(find.text('Gledaj TV.'), findsOneWidget);
        expect(find.text('Manje'), findsNothing, reason: 'no trace of which button was pressed');
        expect(find.text('Više'), findsNothing);
      });

      testWidgets('a reload with an answer already in goes straight to the sent screen', (t) async {
        await _show(t, PostotakGuessScreen(me: _me, question: _q, setterName: 'Ana', said: 58, seconds: 15, mine: true, onGuess: (_) => fail('sent twice')), size);
        expect(find.text('Poslano'), findsOneWidget);
      });

      testWidgets('result: right direction, wrong direction, too close, no answer, setter', (t) async {
        Future<void> res({bool setter = false, int? said = 58, bool? mine, int points = 0}) => _show(
            t,
            PostotakResultScreen(me: _me, percent: 62, setterName: 'Ana', isSetter: setter, said: said, mine: mine, points: points, total: 8, standings: [(_me, 8)]),
            size);
        await res(mine: true, points: 1);
        expect(find.text('Više: točno'), findsOneWidget);
        expect(find.text('+1'), findsOneWidget);
        await res(mine: false);
        expect(find.text('Manje: netočno'), findsOneWidget);
        await res(mine: true, said: 61);
        expect(find.text('Broj je preblizu: nema bodova'), findsOneWidget);
        await res();
        expect(find.text('Bez odgovora'), findsOneWidget);
        expect(find.byKey(const ValueKey('points')), findsNothing, reason: 'no points: no big number that reads as "you sent 0"');
        expect(find.text('0'), findsNothing);
        await res(setter: true, points: 3);
        expect(find.text('Tvoj broj: 58 %'), findsOneWidget);
        expect(find.text('+3'), findsOneWidget);
        await res(setter: true, said: null);
        expect(find.text('Nisi poslao broj'), findsOneWidget);
        expect(find.byKey(const ValueKey('points')), findsNothing);
        expect(find.text('0'), findsNothing);
        await res(mine: false);
        expect(find.byKey(const ValueKey('points')), findsNothing, reason: 'a wrong guess says netočno and shows no 0 either');
      });

      testWidgets('result: the standings list and a countdown to the next round', (t) async {
        await _show(t, PostotakResultScreen(me: _me, percent: 62, setterName: 'Ana', isSetter: false, said: 58, mine: true, points: 1, total: 8, next: 5, standings: [(_me, 8)]), size);
        expect(find.text('Bodovi u ovoj igri'), findsOneWidget);
        expect(find.text('Sljedeća runda za 5 s'), findsOneWidget);
        await t.pump(const Duration(seconds: 2));
        expect(find.text('Sljedeća runda za 3 s'), findsOneWidget);
      });
    });
  }
}
