import 'dart:io';

import 'package:controller/screens/skala_screens.dart';
import 'package:controller/theme.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final _me = PlayerInfo(1, 'Marko', 2, true, 0, character: characterIds[1]);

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
      testWidgets('giver: the target shows; a digit is refused, a clue without one is sent', (t) async {
        final sent = <String>[];
        await _show(t, SkalaGiverScreen(me: _me, left: 'Hladno', right: 'Vruće', target: 71, seconds: 45, onSend: sent.add), size);
        expect(find.byKey(const ValueKey('target')), findsOneWidget);
        expect(find.text('Hladno'), findsOneWidget);
        expect(find.text('Pošalji trag'), findsOneWidget);
        expect(t.getRect(find.byKey(const ValueKey('blef-send'))).bottom, closeTo(size.height - 24, 1), reason: 'pinned to the bottom');
        await t.enterText(find.byKey(const ValueKey('blef-field')), 'top 10');
        await t.tap(find.byKey(const ValueKey('blef-send')));
        await t.pump();
        expect(find.text('Bez brojeva'), findsOneWidget);
        expect(sent, isEmpty);
        await t.enterText(find.byKey(const ValueKey('blef-field')), 'juha od rajčice');
        await t.tap(find.byKey(const ValueKey('blef-send')));
        await t.pump();
        expect(sent, ['juha od rajčice']);
        expect(find.text('Trag je poslan.'), findsOneWidget);
      });

      testWidgets('guesser: tap the bar, Potvrdi sends that spot; no target on this screen', (t) async {
        final got = <int>[];
        await _show(t, SkalaGuessScreen(me: _me, left: 'Hladno', right: 'Vruće', seconds: 30, onGuess: got.add), size);
        expect(find.byKey(const ValueKey('target')), findsNothing);
        final bar = t.getRect(find.byKey(const ValueKey('thumb')).first);
        expect(bar.width, 64);
        final box = t.getRect(find.byType(SkalaBar));
        await t.tapAt(Offset(box.left + box.width * 0.25, box.center.dy));
        await t.pump();
        await t.tap(find.byKey(const ValueKey('confirm')));
        await t.pump();
        expect(got, [25]);
        expect(find.text('Poslano'), findsOneWidget);
      });

      testWidgets('a reload with a guess already in goes to the sent screen', (t) async {
        await _show(t, SkalaGuessScreen(me: _me, left: 'a', right: 'b', seconds: 30, sent: 40, onGuess: (_) => fail('twice')), size);
        expect(find.text('Poslano'), findsOneWidget);
      });
    });
  }
}
