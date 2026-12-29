import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/session/postotak_match.dart';

/// Task 69: one Postotak game on the TV. Test pack: every survey is 73 %.
PostotakPack pack() =>
    PostotakPack('t', 'Test', [for (var i = 0; i < 12; i++) PostotakSurvey('q$i', 73, '100 ljudi', 2025, 'test')]);

void main() {
  late PostotakMatch m;
  late List<(int, Message)> sent;
  Map<int, int>? over;
  var at = Duration.zero;

  void setUpMatch() {
    sent = [];
    over = null;
    at = Duration.zero;
    m = PostotakMatch(
      ids: [1, 2, 3],
      pack: pack(),
      send: (id, msg) => sent.add((id, msg)),
      clock: () => at,
      random: Random(1),
      onOver: (s) => over = s,
    )..start();
  }

  List<int> others() => [1, 2, 3].where((i) => i != m.setterId).toList();

  testWidgets('nothing before the result carries the true percent', (t) async {
    setUpMatch();
    m.onSet(m.setterId, const PostotakSet(60));
    m.onGuess(others()[0], const PostotakGuess(true));
    expect(m.reveal, isNull);
    for (final (_, msg) in sent) {
      expect(msg, isNot(isA<PostotakResult>()));
      expect(msg.encode(), isNot(contains('73')), reason: msg.encode());
    }
    m.onGuess(others()[1], const PostotakGuess(false));
    expect(m.reveal!.percent, 73);
    final results = sent.map((e) => e.$2).whereType<PostotakResult>().toList();
    expect(results.length, 3);
    expect(results.every((r) => r.percent == 73 && r.said == 60), isTrue);
    expect(results.every((r) => r.next == 8 && r.standings.length == 3), isTrue, reason: 'the list and the countdown ride on the result only');
    expect(sent.map((e) => e.$2).whereType<PostotakAsk>().every((a) => a.source == '100 ljudi'), isTrue);
    expect(m.source, '100 ljudi', reason: 'a source without a colon falls back to who');
    m.dispose();
  });

  testWidgets('a full round: points go to the phones and the totals', (t) async {
    setUpMatch();
    final s = m.setterId, o = others();
    m.onSet(s, const PostotakSet(70)); // within 5: 3 points
    m.onGuess(o[0], const PostotakGuess(true)); // right
    m.onGuess(o[1], const PostotakGuess(false)); // wrong
    final r = {for (final e in sent) if (e.$2 is PostotakResult) e.$1: e.$2 as PostotakResult};
    expect(r[s]!.points, 3);
    expect(r[o[0]]!.points, 1);
    expect(r[o[0]]!.mine, isTrue);
    expect(r[o[1]]!.points, 0);
    expect(m.totals[s], 3);
    m.dispose();
  });

  testWidgets('the setter has 30 s; sending nothing skips the round', (t) async {
    setUpMatch();
    await t.pump(const Duration(seconds: 29));
    expect(m.stage, PostotakStageTv.set);
    await t.pump(const Duration(seconds: 1));
    expect(m.stage, PostotakStageTv.reveal);
    expect(m.reveal!.setterValue, isNull);
    expect(m.totals.values.every((v) => v == 0), isTrue);
    m.dispose();
  });

  testWidgets('the guessers have 15 s', (t) async {
    setUpMatch();
    m.onSet(m.setterId, const PostotakSet(10));
    expect(m.secondsLeft, 15);
    await t.pump(const Duration(seconds: 15));
    expect(m.stage, PostotakStageTv.reveal);
    m.dispose();
  });

  testWidgets('a setter who drops keeps the turn and can still set after coming back', (t) async {
    setUpMatch();
    final s = m.setterId;
    m.setAway(s, true);
    expect(m.stage, PostotakStageTv.set);
    await t.pump(const Duration(seconds: 20));
    m.setAway(s, false);
    m.rejoin(s);
    expect(sent.last.$2, isA<PostotakAsk>());
    m.onSet(s, const PostotakSet(70));
    expect(m.stage, PostotakStageTv.guess);
    m.dispose();
  });

  testWidgets('a kicked setter ends the round at once', (t) async {
    setUpMatch();
    m.setAway(m.setterId, true, kicked: true);
    expect(m.stage, PostotakStageTv.reveal);
    expect(m.totals.values.every((v) => v == 0), isTrue);
    m.dispose();
  });

  testWidgets('the buzz goes to the setter first, then to the guessers only', (t) async {
    setUpMatch();
    final s = m.setterId;
    expect([for (final e in sent) if (e.$2 is YourMove) e.$1], [s]);
    sent.clear();
    m.onSet(s, const PostotakSet(10));
    expect({for (final e in sent) if (e.$2 is YourMove) e.$1}, others().toSet());
    m.dispose();
  });

  testWidgets('a reload gets the open round with its own answer, or its result', (t) async {
    setUpMatch();
    final o = others()[0];
    m.onSet(m.setterId, const PostotakSet(10));
    m.onGuess(o, const PostotakGuess(true));
    sent.clear();
    m.rejoin(o);
    final a = sent.single.$2 as PostotakAsk;
    expect([a.said, a.mine], [10, true]);
    m.onGuess(others()[1], const PostotakGuess(true));
    sent.clear();
    m.rejoin(o);
    expect(sent.single.$2, isA<PostotakResult>());
    m.dispose();
  });

  testWidgets('every player sets once, then the scores go out', (t) async {
    setUpMatch();
    final setters = <int>[];
    for (var i = 0; i < 3; i++) {
      setters.add(m.setterId);
      m.onSet(m.setterId, const PostotakSet(73));
      await t.pump(const Duration(seconds: 15)); // guessing ends, reveal
      await t.pump(PostotakMatch.revealTime);
    }
    expect(setters.toSet().length, 3);
    expect(m.stage, PostotakStageTv.over);
    expect(over, {1: 3, 2: 3, 3: 3});
  });

  testWidgets('the real pack: the Ask source is an organisation only, never a URL, digit or the answer', (t) async {
    final real = PostotakPack.fromJson(jsonDecode(File('assets/postotak/postotak-osnovno.json').readAsStringSync()) as Map<String, dynamic>);
    for (final sv in real.surveys) {
      final sent = <Message>[];
      final one = PostotakMatch(
        ids: [1, 2, 3],
        pack: PostotakPack('r', 'R', [for (var i = 0; i < 12; i++) sv]),
        send: (_, msg) => sent.add(msg),
        clock: () => Duration.zero,
        random: Random(1),
      )..start();
      final src = sent.whereType<PostotakAsk>().first.source;
      expect(src, isNotEmpty, reason: sv.q);
      expect(src, isNot(contains('http')), reason: sv.q);
      expect(src, isNot(matches(RegExp(r'\d'))), reason: '${sv.q}: $src');
      expect(src, isNot(contains('${sv.percent}')), reason: sv.q);
      expect(one.source, src);
      one.dispose();
    }
  });
}
