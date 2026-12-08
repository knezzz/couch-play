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

Future<void> _pump(WidgetTester t, GameKind game, List<PlayerInfo> players,
    {HostView view = HostView.home, String? notice}) async {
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
      notice: notice,
      // The games main.dart gives a packs row.
      packs: {for (final k in const [GameKind.quiz, GameKind.uljez, GameKind.objasni, GameKind.koliko, GameKind.blef, GameKind.tkobi, GameKind.ideja]) k: (ticked: 3, total: 12)},
      onOpenSettings: () {},
      onSelect: (_) {},
      onPlay: (_) {},
    ),
  ));
  await t.pump(const Duration(seconds: 3)); // join glows done
}

String? _text(WidgetTester t) => find.byKey(_line).evaluate().isEmpty ? null : t.widget<Text>(find.byKey(_line)).data;

Future<void> _fonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ?? '/Users/llama/fvm/versions/3.47.7';
  final roboto = FontLoader('Roboto');
  for (final f in ['Regular', 'Bold', 'Black']) {
    roboto.addFont(Future.value(ByteData.view(
        File('$root/bin/cache/artifacts/material_fonts/Roboto-$f.ttf').readAsBytesSync().buffer)));
  }
  await roboto.load();
}

final _panel = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_SettingsPanel');

void main() {
  // QA on f834083: the title's "j" touched the description once the line showed.
  testWidgets('every card keeps the title clear, and its panel clear of the keys', (t) async {
    await t.runAsync(_fonts);
    for (final game in GameKind.values) {
      // One person: too few for all but Kviz, which gets its line from nowhere else.
      for (final players in [_group(1), _group(16)]) {
        await _pump(t, game, players, view: HostView.settings);
        final title = t.getRect(find.byWidgetPredicate((w) => w.key.toString().contains("'title-")));
        final blurb = t.getRect(find.byKey(const ValueKey('blurb')));
        final meta = t.getRect(find.textContaining('igrača · '));
        expect(blurb.top - title.bottom, greaterThanOrEqualTo(20), reason: '$game');
        expect(meta.bottom, lessThanOrEqualTo(t.getRect(_panel).top), reason: '$game');
        expect(t.getRect(_panel).bottom, lessThanOrEqualTo(t.getRect(find.byKey(const ValueKey('help'))).top), reason: '$game');
      }
    }
  });

  // QA on f834083: OK's refusal was drawn across the open panel.
  testWidgets('the OK refusal covers nothing', (t) async {
    await t.runAsync(_fonts);
    const why = 'Treba barem 2 igrača, vas je 1. Dodaj robota.';
    final played = [for (final p in _group(16)) PlayerInfo(p.id, p.name, p.colorIndex, true, 12, character: p.character)];
    for (final game in GameKind.values) {
      for (final view in [HostView.home, HostView.settings]) {
        await _pump(t, game, played, view: view, notice: why);
        // The remote's ▼ also brings up Curve's power-up legend, the tallest panel.
        if (view == HostView.settings) {
          await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await t.pump();
        }
        final notice = t.getRect(find.text(why));
        expect(notice.bottom, lessThanOrEqualTo(1080), reason: '$game $view');
        for (final other in [
          if (view == HostView.settings) _panel,
          if (view == HostView.home) find.byKey(const ValueKey('tonight')),
          if (view == HostView.home) find.byKey(const ValueKey('page-dots')),
          find.textContaining('igrača · '),
        ]) {
          if (game != GameKind.curve || view != HostView.settings)           expect(notice.overlaps(t.getRect(other)), isFalse, reason: '$game $view $other');
        }
        if (Platform.environment['SHOTS'] == '1' && (game == GameKind.ideja || game == GameKind.curve)) {
          await expectLater(find.byType(HomeScreen), matchesGoldenFile('../../../.claude/t63/png/ok-${game.name}-${view.name}.png'));
        }
      }
    }
  });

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
    await t.runAsync(_fonts);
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
