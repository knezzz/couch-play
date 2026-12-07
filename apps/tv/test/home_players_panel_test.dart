// Task 63 step 3: the home's players panel (board "CouchPlay – 16 igrača").
// SHOTS=1 with --update-goldens writes the PNGs to .claude/t63/png.
import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/ui/home_screen.dart';
import 'package:tv/ui/tv_theme.dart';

const _names = ['Ana', 'Marko', 'Iva', 'Luka', 'Petra', 'Josip', 'Magdalena', 'Maksimilijan', 'Aleksandra Marić', 'Krešimir', 'Dorotea', 'Zvonimir', 'Ante', 'Šime', 'Franjo Mlinarić', 'Dino'];

List<PlayerInfo> _players(int n, {int? away, bool scores = false}) => [
  for (var i = 0; i < n; i++)
    PlayerInfo(i, _names[i], i, i != away, scores ? 40 - i : 0, character: characterIds[i]),
];

Future<void> _fonts() async {
  final dir = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  Future<ByteData> f(String n) async => ByteData.sublistView(File('$dir/$n').readAsBytesSync());
  final r = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
    r.addFont(f('Roboto-$w.ttf'));
  }
  await r.load();
  await (FontLoader('MaterialIcons')..addFont(f('MaterialIcons-Regular.otf'))).load();
}

Future<void> _pump(WidgetTester t, List<PlayerInfo> players, {int? host = 0, GameKind game = GameKind.vukodlak, HostView view = HostView.home, bool reduced = false}) async {
  t.view
    ..physicalSize = const Size(1920, 1080)
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: tvTheme(),
      home: MediaQuery(
        data: MediaQueryData(size: const Size(1920, 1080), disableAnimations: reduced),
        child: HomeScreen(
          joinUrl: 'http://192.168.100.100:8080/',
          players: players,
          hostId: host,
          settings: const GameSettings(),
          selected: game,
          hostView: view,
          packGrid: view == HostView.packs ? [for (var i = 0; i < 12; i++) (id: 'p$i', title: 'Paket broj $i', count: 40, pictures: 0, on: true)] : null,
          onSelect: (_) {},
          onPlay: (_) {},
        ),
      ),
    ),
  );
  await t.pump();
}

Finder _cell(int id) => find.byKey(ValueKey('player-$id'));
Finder _glow(int id) => find.byKey(ValueKey('glow-$id'));
const _crown = ValueKey('crown');

void main() {
  testWidgets('sixteen: two rows of eight, every name whole, clear of the join panel and the title', (t) async {
    await t.runAsync(_fonts);
    await _pump(t, _players(16, away: 13, scores: true));
    final rects = [for (var i = 0; i < 16; i++) t.getRect(_cell(i))];
    expect({for (final r in rects.take(8)) r.top}.length, 1);
    expect({for (final r in rects.skip(8)) r.top}.length, 1);
    expect(rects[8].top, greaterThanOrEqualTo(rects[0].bottom));
    expect(rects[8].left, rects[0].left);
    final join = t.getRect(find.byKey(const ValueKey('join-panel')));
    final title = t.getRect(find.byKey(const ValueKey('title-Vukodlak')));
    for (final r in rects) {
      expect(r.overlaps(join), isFalse);
      expect(r.right, lessThanOrEqualTo(1920));
      expect(r.bottom, lessThanOrEqualTo(title.top));
    }
    for (var i = 0; i < 16; i++) {
      final name = find.descendant(of: _cell(i), matching: find.byType(RichText)).last;
      expect(t.renderObject<RenderParagraph>(name).didExceedMaxLines, isFalse, reason: _names[i]);
      expect(t.getRect(name).width, lessThanOrEqualTo(rects[i].width + 0.5), reason: _names[i]);
    }
    expect(find.text('16 / 16'), findsOneWidget);
    expect(find.text('CouchPlay'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('a name of three words keeps every word, so a doubled name stays told apart', (t) async {
    await t.runAsync(_fonts);
    const long = ['Ana Marija', 'Ana Marija 2', 'Mama i tata'];
    await _pump(t, [for (var i = 0; i < 3; i++) PlayerInfo(i, long[i], i, true, 0, character: characterIds[i])]);
    String shown(int id) {
      final name = find.descendant(of: _cell(id), matching: find.byType(RichText)).last;
      final p = t.renderObject<RenderParagraph>(name);
      expect(p.didExceedMaxLines, isFalse, reason: long[id]);
      return p.text.toPlainText().replaceAll('\n', ' ');
    }

    for (var i = 0; i < 3; i++) {
      expect(shown(i), long[i]);
    }
  });

  testWidgets('the host has the crown and a dropped phone is faded', (t) async {
    await _pump(t, _players(3, away: 2), host: 1);
    expect(find.byKey(_crown), findsOneWidget);
    expect(find.descendant(of: _cell(1), matching: find.byKey(_crown)), findsOneWidget);
    double opacity(int id) => t.widget<Opacity>(find.descendant(of: _cell(id), matching: find.byType(Opacity)).first).opacity;
    expect(opacity(0), 1);
    expect(opacity(2), 0.4);
    expect(find.text('3 / 16'), findsOneWidget);
  });

  testWidgets('a join pops in and glows for 2 s; those already there do not', (t) async {
    await _pump(t, _players(2));
    expect(_glow(0), findsNothing);
    await _pump(t, _players(3));
    expect(_glow(2), findsOneWidget);
    expect(_glow(0), findsNothing);
    expect(find.text(' · Iva je tu!'), findsOneWidget);
    final small = t.getRect(_glow(2)).width;
    await t.pump(const Duration(milliseconds: 600));
    expect(t.getRect(_glow(2)).width, greaterThan(small));
    await t.pump(const Duration(milliseconds: 1500));
    expect(_glow(2), findsNothing);
    expect(find.text(' · Iva je tu!'), findsNothing);
  });

  testWidgets('reduced motion: a join glows without popping', (t) async {
    await _pump(t, _players(2), reduced: true);
    await _pump(t, _players(3), reduced: true);
    final size = t.getRect(_glow(2)).width;
    await t.pump(const Duration(milliseconds: 600));
    expect(t.getRect(_glow(2)).width, size);
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('the glow survives the pack screen opening over the home', (t) async {
    await _pump(t, _players(2), game: GameKind.quiz);
    await _pump(t, _players(3), game: GameKind.quiz);
    await _pump(t, _players(3), game: GameKind.quiz, view: HostView.packs);
    await _pump(t, _players(3), game: GameKind.quiz);
    expect(_glow(2), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('over the pack screen and the power-up legend only the count shows', (t) async {
    await _pump(t, _players(16), game: GameKind.quiz, view: HostView.packs);
    expect(_cell(0), findsNothing);
    expect(find.text('16 / 16'), findsOneWidget);

    await _pump(t, _players(16), game: GameKind.curve);
    expect(_cell(0), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowDown); // the remote's panel, with the legend
    await t.pump();
    expect(_cell(0), findsNothing);
    expect(find.text('16 / 16'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await t.pump();
    expect(_cell(0), findsOneWidget);
  });

  testWidgets('shots', (t) async {
    await t.runAsync(_fonts);
    Future<void> shot(String name) async {
      await t.pump(const Duration(milliseconds: 700));
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('../../../.claude/t63/png/tv-home-$name.png'));
    }

    await _pump(t, _players(0), host: null);
    await shot('0');
    await _pump(t, _players(5));
    await shot('5');
    await _pump(t, _players(15, away: 13, scores: true));
    await t.pump(const Duration(seconds: 3)); // only the sixteenth glows in the picture
    await _pump(t, _players(16, away: 13, scores: true));
    await shot('16-join');
    await _pump(t, _players(16, scores: true), game: GameKind.curve);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await shot('16-legend');
    await _pump(t, _players(16), game: GameKind.quiz, view: HostView.packs);
    await shot('16-packs');
    await t.pump(const Duration(seconds: 3));
  }, skip: Platform.environment['SHOTS'] == null);
}
