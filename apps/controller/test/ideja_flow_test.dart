import 'package:controller/app.dart';
import 'package:controller/screens/home_rows.dart';
import 'package:controller/screens/settings_copy.dart';
import 'package:controller/strings.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_connection.dart';
import 'hold.dart';

const _problem = 'Susjedi svaku nedjelju kose travu točno u vrijeme popodnevnog odmora.';
const _long = 'Samohodni usisavač za mrvice ispod kauča'; // 40 characters
final _ideas = [
  for (var i = 1; i <= 7; i++) IdejaIdea(i, _long, const ['električna četkica', 'balon']),
];

LobbyState _lobby() => LobbyState(
  hostId: 0,
  packs: const [],
  players: [
    for (var i = 0; i < 8; i++)
      PlayerInfo(i, 'Maksimilijan$i', i, true, 0, character: characterIds[i]),
  ],
);

/// This phone is player 1; player 0 invests unless said otherwise.
IdejaState _state(
  IdejaStage stage, {
  int investor = 0,
  int seconds = 0,
  List<String> words = const [],
  String? name,
  bool canSwap = false,
  int? who,
  List<IdejaIdea> ideas = const [],
  List<int> cheques = const [],
  Map<int, int> placed = const {},
  int? got,
  int money = 0,
  int? nextInvestor,
  bool waiting = false,
}) => IdejaState(
  stage: stage,
  number: 1,
  total: 8,
  investor: investor,
  seconds: seconds,
  problem: _problem,
  words: words,
  name: name,
  canSwap: canSwap,
  who: who,
  ideas: ideas,
  cheques: cheques,
  placed: placed,
  got: got,
  money: money,
  nextInvestor: nextInvestor,
  waiting: waiting,
);

const _words = ['električna četkica', 'balon'];

void main() {
  for (final size in const [Size(360, 640), Size(390, 844)]) {
    group('${size.width.toInt()}x${size.height.toInt()}', () {
      late FakeConnection conn;

      Future<void> open(WidgetTester t) async {
        t.view
          ..physicalSize = size
          ..devicePixelRatio = 1;
        addTearDown(t.view.reset);
        conn = FakeConnection();
        await t.pumpWidget(App(conn));
        conn.inbox.add(const Welcome(1, 1, 'tok'));
        conn.inbox.add(_lobby());
        await t.pump();
      }

      Future<void> show(WidgetTester t, IdejaState s) async {
        conn.inbox.add(s);
        await t.pump();
        await t.pump();
      }

      Future<void> tap(WidgetTester t, Finder f) async {
        await t.ensureVisible(f);
        await t.pump();
        await t.tap(f);
        await t.pump();
      }

      testWidgets('a pitcher swaps one word, names the idea, and it goes behind the hold card', (t) async {
        await open(t);
        await show(t, _state(IdejaStage.think, seconds: 90, words: _words, canSwap: true));
        expect(find.text(_problem), findsOneWidget);
        expect(find.text('BALON'), findsOneWidget);
        expect(find.text('1:30'), findsOneWidget);
        await tap(t, find.byKey(const ValueKey('ideja-swap')));
        await tap(t, find.text('BALON'));
        expect((conn.sent.last as IdejaSwap).index, 1);
        await t.enterText(find.byType(TextField), _long);
        // A resend (someone dropped) must not wipe what is typed.
        await show(t, _state(IdejaStage.think, seconds: 80, words: _words));
        expect(find.byKey(const ValueKey('ideja-swap')), findsNothing);
        await tap(t, find.byKey(const ValueKey('blef-send')));
        expect((conn.sent.last as IdejaName).text, _long);

        await show(t, _state(IdejaStage.think, seconds: 70, words: _words, name: _long));
        expect(find.text('Poslano!'), findsOneWidget);
        expect(find.textContaining('BALON'), findsNothing);
        await expectHiddenUntilHeld(t, _long);
      });

      testWidgets('the investor waits with the cheques and sees nobody\'s words', (t) async {
        await open(t);
        await show(t, _state(IdejaStage.think, investor: 1, seconds: 90, cheques: [3, 2, 1]));
        expect(find.text('TI SI INVESTITOR'), findsOneWidget);
        for (final c in ['3 M€', '2 M€', '1 M€']) {
          expect(find.text(c), findsOneWidget);
        }
        expect(find.byType(TextField), findsNothing);
      });

      testWidgets('my pitch has Gotovo; the others only watch', (t) async {
        await open(t);
        await show(t, _state(IdejaStage.pitch, seconds: 28, who: 1, words: _words, name: _long));
        expect(find.text('Tvoj red!'), findsOneWidget);
        expect(find.text('0:28'), findsOneWidget);
        await tap(t, find.text('Gotovo'));
        expect(conn.sent.last, isA<IdejaDone>());

        await show(t, _state(IdejaStage.pitch, seconds: 28, who: 2, words: _words, name: _long));
        expect(find.text('Maksimilijan2 predstavlja'), findsOneWidget);
        expect(find.text('Gotovo'), findsNothing);
        expect(find.text(_long), findsNothing);
        await show(t, _state(IdejaStage.next, who: 1, words: _words, name: _long));
        expect(find.text('Ti si sljedeći!'), findsOneWidget);
      });

      testWidgets('the investor places each cheque on an idea, then Potvrdi', (t) async {
        await open(t);
        IdejaState invest(Map<int, int> placed) =>
            _state(IdejaStage.invest, investor: 1, ideas: _ideas, cheques: [3, 2, 1], placed: placed);
        await show(t, invest({}));
        bool canConfirm() => t.widget<FilledButton>(find.byKey(const ValueKey('ideja-confirm'))).onPressed != null;
        expect(canConfirm(), isFalse);
        await tap(t, find.byKey(const ValueKey('idea-1'))); // the 3 M€ is picked at first
        expect([(conn.sent.last as IdejaPlace).cheque, (conn.sent.last as IdejaPlace).idea], [3, 1]);
        await show(t, invest({3: 1}));
        expect(find.descendant(of: find.byKey(const ValueKey('cheque-3')), matching: find.byIcon(Icons.check)), findsOneWidget);
        await tap(t, find.byKey(const ValueKey('idea-2'))); // then the next free one
        expect((conn.sent.last as IdejaPlace).cheque, 2);
        await show(t, invest({3: 1, 2: 2}));
        await tap(t, find.byKey(const ValueKey('cheque-3'))); // tap again to move one
        await tap(t, find.byKey(const ValueKey('idea-7')));
        expect([(conn.sent.last as IdejaPlace).cheque, (conn.sent.last as IdejaPlace).idea], [3, 7]);
        await show(t, invest({3: 7, 2: 2, 1: 3}));
        expect(canConfirm(), isTrue);
        await tap(t, find.byKey(const ValueKey('ideja-confirm')));
        expect(conn.sent.last, isA<IdejaConfirm>());
      });

      testWidgets('reveal, standings and Kreni', (t) async {
        await open(t);
        await show(t, _state(IdejaStage.invest));
        expect(find.text('Maksimilijan0 ulaže…'), findsOneWidget);
        await show(t, _state(IdejaStage.reveal, got: 3, money: 7));
        expect(find.text('Maksimilijan0 ti daje'), findsOneWidget);
        expect(find.text('3 M€'), findsOneWidget);
        expect(find.text('Ukupno: 7 M€'), findsOneWidget);
        await show(t, _state(IdejaStage.standings, got: 3, money: 7, nextInvestor: 2));
        expect(find.text('Sljedeći investitor: Maksimilijan2'), findsOneWidget);
        expect(find.text('Kreni'), findsNothing);
        await show(t, _state(IdejaStage.standings, got: 0, money: 7, nextInvestor: 1));
        await tap(t, find.text('Kreni'));
        expect(conn.sent.last, isA<IdejaGo>());
        await show(t, _state(IdejaStage.end, money: 7));
        expect(find.text('Ukupno: 7 M€'), findsOneWidget);
        await t.pump(const Duration(seconds: 5)); // the confetti is over
      });
    });
  }

  testWidgets('the idea name is counted in code points, as the TV counts it', (t) async {
    final conn = FakeConnection();
    await t.pumpWidget(App(conn));
    conn.inbox.add(const Welcome(1, 1, 'tok'));
    conn.inbox.add(_lobby());
    await t.pump();
    conn.inbox.add(_state(IdejaStage.think, seconds: 90, words: _words));
    await t.pump();
    await t.pump();
    const family = '👨‍👩‍👧‍👦'; // one character on screen, seven code points
    await t.enterText(find.byType(TextField), family * 8);
    await t.pump();
    expect(find.text('35/40'), findsOneWidget);
    await t.ensureVisible(find.byKey(const ValueKey('blef-send')));
    await t.tap(find.byKey(const ValueKey('blef-send')));
    expect((conn.sent.last as IdejaName).text, family * 5); // whole characters only
    await t.pumpWidget(const SizedBox());
  });

  for (final size in const [Size(360, 640), Size(390, 844)]) {
    testWidgets('the packs screen at ${size.width.toInt()}: two named groups, each keeps one', (t) async {
      t.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final conn = FakeConnection();
      await t.pumpWidget(App(conn));
      conn.inbox.add(const Welcome(0, 0, 'tok'));
      conn.inbox.add(LobbyState(
        hostId: 0,
        packs: const [],
        players: [PlayerInfo(0, 'Ana', 0, true, 0, character: characterIds[0])],
        selected: GameKind.ideja,
        settings: const GameSettings(idejaOffPacks: {'p2'}),
        idejaPacks: const [
          PackInfo('p1', 'Svakodnevica', 64, group: 'problems'),
          PackInfo('p2', 'Svijet', 61, group: 'problems'),
          PackInfo('w1', 'Kuća', 164, group: 'words'),
          PackInfo('w2', 'Priroda i stvari', 178, group: 'words'),
        ],
      ));
      await t.pumpAndSettle();
      await t.ensureVisible(find.byKey(const ValueKey('open-idejaOffPacks')));
      await t.tap(find.byKey(const ValueKey('open-idejaOffPacks')));
      await t.pumpAndSettle();
      for (final text in ['Paketi', 'Problemi', 'Riječi', '61 problem', '164 riječi', '178 riječi']) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.textContaining('pitanj'), findsNothing);
      expect(t.getSize(find.text('Svakodnevica')).height, lessThan(30), reason: 'one line, not broken mid-word');
      expect(t.getTopLeft(find.text('Problemi')).dy, lessThan(t.getTopLeft(find.text('Svakodnevica')).dy));
      expect(t.getTopLeft(find.text('Svijet')).dy, lessThan(t.getTopLeft(find.text('Riječi')).dy));

      conn.sent.clear();
      await t.tap(find.byKey(const ValueKey('pack-p1'))); // the last problem pack
      await t.pump();
      expect(find.byKey(const ValueKey('pack-refused')), findsOneWidget);
      expect(conn.sent.whereType<SetSettings>(), isEmpty);
      await t.tap(find.byKey(const ValueKey('pack-w1')));
      expect(conn.sent.whereType<SetSettings>().single.settings.idejaOffPacks, {'p2', 'w1'});
    });
  }

  test('problem and word counts agree with the number', () {
    String meta(int n, String group) => Strings.packMeta(PackInfo('a', 'A', n, group: group));
    expect([1, 2, 11, 21].map((n) => meta(n, 'problems')), ['1 problem', '2 problema', '11 problema', '21 problem']);
    expect([1, 2, 5, 11, 22, 31].map((n) => meta(n, 'words')), ['1 riječ', '2 riječi', '5 riječi', '11 riječi', '22 riječi', '31 riječ']);
  });

  test('the host rows: both pack kinds in one, krugovi and the two times', () {
    final lobby = LobbyState(
      hostId: 0,
      packs: const [],
      players: const [],
      idejaPacks: const [PackInfo('a', 'Svijet', 60), PackInfo('b', 'Kuća', 150)],
    );
    final rows = homeRows(GameKind.ideja, lobby);
    expect([for (final r in rows) r.key], ['idejaOffPacks', 'idejaRounds', 'idejaThink', 'idejaPitch']);
    expect(copySettings(const GameSettings(), offFor: GameKind.ideja, off: {'a'}).idejaOffPacks, {'a'});
    final kept = copySettings(const GameSettings(idejaRounds: 2, idejaThink: 60, idejaPitch: 30, idejaOffPacks: {'b'}), quizSeconds: 30);
    expect([kept.idejaRounds, kept.idejaThink, kept.idejaPitch, kept.idejaOffPacks], [2, 60, 30, {'b'}]);
  });
}
