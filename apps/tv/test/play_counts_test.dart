import 'dart:io';
import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/main.dart';
import 'package:tv/session/session.dart';
import 'package:tv/strings.dart';

import 'session_test.dart' show FakePeer, join;

/// Task 61: how many times each game was started, kept and shown on the TV only.
void main() {
  late Directory dir;
  File file() => File('${dir.path}/play_counts.json');

  setUp(() => dir = Directory.systemTemp.createTempSync('counts'));
  tearDown(() => dir.deleteSync(recursive: true));

  (Session, FakePeer) room() {
    final s = Session(random: Random(1))..loadPlayCounts(file());
    final a = join(s, 'Ana', token: 'ta');
    join(s, 'Ben', token: 'tb');
    return (s, a);
  }

  testWidgets('each start counts once, from the phone and from the remote; a refused one does not', (t) async {
    final (s, a) = room();
    a.say(const StartGame(GameKind.curve, null));
    expect(s.playCounts, {GameKind.curve: 1});
    a.say(const StartGame(GameKind.curve, null)); // already running
    expect(s.startFromTv(GameKind.curve), isNotNull);
    s.endGame();
    expect(s.startFromTv(GameKind.curve), isNull);
    s.endGame();
    expect(s.startFromTv(GameKind.vukodlak), isNotNull); // needs five players
    expect(s.playCounts, {GameKind.curve: 2});
    s.dispose();
  });

  testWidgets('counts survive a restart; a broken file or an unknown game is skipped', (t) async {
    final (s, a) = room();
    a.say(const StartGame(GameKind.curve, null));
    s.dispose();
    final next = Session()..loadPlayCounts(file());
    expect(next.playCounts, {GameKind.curve: 1});
    next.dispose();

    file().writeAsStringSync('{"gone": 4, "sumo": 3, "blef": "x"}');
    final other = Session()..loadPlayCounts(file());
    expect(other.playCounts, {GameKind.sumo: 3});
    file().writeAsStringSync('not json');
    other.loadPlayCounts(file());
    expect(other.playCounts, isEmpty);
    other.dispose();
  });

  testWidgets('counts and settings are written to a .tmp and renamed over the file', (t) async {
    final settings = File('${dir.path}/settings.json');
    // Left by a write that was cut off.
    File('${file().path}.tmp').writeAsStringSync('half');
    File('${settings.path}.tmp').writeAsStringSync('half');
    final (s, a) = room();
    s.loadSettings(settings);
    a.say(const SetSettings(GameSettings(quizSeconds: 40)));
    a.say(const StartGame(GameKind.curve, null));
    expect([for (final f in dir.listSync()) f.uri.pathSegments.last]..sort(), ['play_counts.json', 'settings.json']);
    final next = Session()
      ..loadPlayCounts(file())
      ..loadSettings(settings);
    expect(next.playCounts, {GameKind.curve: 1});
    expect(next.settings.quizSeconds, 40);
    s.dispose();
    next.dispose();
  });

  testWidgets('▲ lists every game, most played first; OK and Back close it; phones hear nothing', (t) async {
    t.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    file().writeAsStringSync('{"sumo": 3, "blef": 7}');
    final s = Session(random: Random(1))..loadPlayCounts(file());
    await t.pumpWidget(TvApp(session: s, serve: false));
    final a = join(s, 'Ana', token: 'ta');
    join(s, 'Ben', token: 'tb');
    await t.pump();
    final heard = a.sent.length;

    Future<void> key(LogicalKeyboardKey k) async {
      await t.sendKeyEvent(k);
      await t.pump();
    }

    await key(LogicalKeyboardKey.arrowUp);
    expect(find.text(Strings.playCountsTitle), findsOneWidget);
    double y(GameKind g) => t.getTopLeft(find.byKey(ValueKey('count-${g.name}'))).dy;
    final order = [...GameKind.values.where((k) => k != GameKind.postotak && k != GameKind.skala && k != GameKind.fora && k != GameKind.jeka)]..sort((x, z) => y(x).compareTo(y(z)));
    expect(order.take(2), [GameKind.blef, GameKind.sumo]);
    expect(order, hasLength(GameKind.values.length - 4));
    String count(GameKind g) =>
        t.widgetList<Text>(find.descendant(of: find.byKey(ValueKey('count-${g.name}')), matching: find.byType(Text))).last.data!;
    expect([count(GameKind.blef), count(GameKind.sumo), count(GameKind.quiz)], ['7', '3', '0']);
    // The TV cuts about 54 px off each edge (overscan).
    expect(t.getRect(find.text(Strings.playCountsTitle)).top, greaterThanOrEqualTo(54));
    expect(t.getRect(find.byKey(ValueKey('count-${order.last.name}'))).bottom, lessThanOrEqualTo(1080 - 54));

    await key(LogicalKeyboardKey.arrowRight); // the list has the remote: the home stays put
    await key(LogicalKeyboardKey.select);
    expect(find.text(Strings.playCountsTitle), findsNothing);
    expect(s.phase, Phase.lobby, reason: 'OK closed the list, it did not start a game');
    expect(a.sent.length, heard);

    await key(LogicalKeyboardKey.arrowUp);
    await t.binding.handlePopRoute(); // the remote's Back
    await t.pump();
    expect(find.text(Strings.playCountsTitle), findsNothing);
    expect(a.sent.length, heard);
    s.dispose();
  });
}
