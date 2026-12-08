import 'dart:io';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/ui/home_screen.dart';
import 'package:tv/ui/tv_theme.dart';

/// Task 64: the home card says when the shown game doesn't fit the group.
const _line = ValueKey('fit-line');

List<PlayerInfo> _group(int n, {int bots = 0, int dropped = 0}) => [
      for (var i = 0; i < n + bots + dropped; i++)
        PlayerInfo(i, 'Maksimilijan$i', i % 16, i < n + bots, 0, bot: i >= n && i < n + bots, character: characterIds[i % characterIds.length]),
    ];

Future<void> _pump(WidgetTester t, GameKind game, List<PlayerInfo> players, {HostView view = HostView.home}) async {
  t.view
    ..physicalSize = const Size(1920, 1080)
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    theme: tvTheme(),
    home: HomeScreen(
      joinUrl: 'http://192.168.100.200:8080/',
      players: players,
      settings: const GameSettings(),
      selected: game,
      hostView: view,
      onOpenSettings: () {},
      onSelect: (_) {},
      onPlay: (_) {},
    ),
  ));
  await t.pump(const Duration(seconds: 3)); // join glows done
}

String? _text(WidgetTester t) => find.byKey(_line).evaluate().isEmpty ? null : t.widget<Text>(find.byKey(_line)).data;

void main() {
  testWidgets('the line comes and goes as people join and leave', (t) async {
    await _pump(t, GameKind.uljez, _group(2));
    expect(_text(t), 'Treba barem 3 igrača, vas je 2');
    await _pump(t, GameKind.uljez, _group(3));
    expect(_text(t), isNull);
    await _pump(t, GameKind.uljez, _group(2, dropped: 1));
    expect(_text(t), 'Treba barem 3 igrača, vas je 2');
  });

  testWidgets('a robot in a game without robots', (t) async {
    await _pump(t, GameKind.blef, _group(4, bots: 1));
    expect(_text(t), 'Ova igra je bez robota');
    await _pump(t, GameKind.blef, _group(4));
    expect(_text(t), isNull);
  });

  testWidgets('no line while nobody is connected', (t) async {
    await _pump(t, GameKind.uljez, const []);
    expect(_text(t), isNull);
    await _pump(t, GameKind.uljez, _group(0, dropped: 2));
    expect(_text(t), isNull);
  });

  testWidgets('with the settings open the card stays above the panel', (t) async {
    await t.runAsync(() async {
      final root = Platform.environment['FLUTTER_ROOT'] ?? '/Users/llama/fvm/versions/3.47.7';
      final roboto = FontLoader('Roboto');
      for (final f in ['Regular', 'Bold', 'Black']) {
        roboto.addFont(Future.value(ByteData.view(
            File('$root/bin/cache/artifacts/material_fonts/Roboto-$f.ttf').readAsBytesSync().buffer)));
      }
      await roboto.load();
    });
    final panel = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_SettingsPanel');
    for (final (game, players) in [(GameKind.ideja, _group(16)), (GameKind.curve, _group(1))]) {
      for (final view in [HostView.home, HostView.settings]) {
        await _pump(t, game, players, view: view);
        final line = t.getRect(find.byKey(_line));
        final meta = t.getRect(find.textContaining('igrača · '));
        expect(line.left, greaterThan(280), reason: '$game: clear of the side cards');
        expect(line.bottom, lessThanOrEqualTo(meta.top), reason: '$game');
        final below = view == HostView.settings ? panel : find.byKey(const ValueKey('page-dots'));
        expect(meta.bottom, lessThanOrEqualTo(t.getRect(below).top), reason: '$game $view');
        if (Platform.environment['SHOTS'] == '1') {
          await expectLater(find.byType(HomeScreen), matchesGoldenFile('../../../.claude/t63/png/fit-${game.name}-${view.name}.png'));
        }
      }
    }
  });
}
