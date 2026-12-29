import 'package:core/core.dart';
import 'package:flutter/material.dart';

import '../postotak/postotak_screen.dart' show scoreCards;
import '../join_corner.dart';
import '../tv_theme.dart';

const _green = Color(0xFF2ECC71);

/// Ballot letters and their colours (A, B, and C for a trio).
const _letters = ['A', 'B', 'C'];
const _letterColors = [Color(0xFF4DD9FF), Color(0xFFFFB020), Color(0xFFFF4D6D)];

/// Croatian texts of the Fora TV screens (own file: the shared strings file stays untouched).
class ForaText {
  static const title = 'Fora';
  static String round(int r, int rounds, int pair, int pairs) => 'Runda $r od $rounds · par $pair od $pairs';
  static const write = 'Pišu:';
  static const everyone = 'svi';
  static const vote = 'Glasaju:';
  static const everyoneButPair = 'svi osim para';
  static const pair = 'Par:';
  static const finishOnPhone = 'Dovrši odgovorom na mobitelu';
  static const writeHint = 'Najviše 60 znakova. Nitko ne zna tko ima isti zadatak.';
  static const written = 'Napisali:';
  static const namesHidden = 'odgovori su bez imena do glasanja';
  static const voted = 'Glasali:';
  static const votesHidden = 'tko je napisao što, vidi se nakon glasanja';
  static String votes(int n) => n == 1 ? '1 glas' : '$n glasova';
  static const roomForOne = 'Cijela soba za jedan odgovor: +2';
  static String quoted(String t) => '„$t“';
  static const eachPair = 'Svaki par ima svoj zadatak';
}

enum ForaStageView { write, vote, reveal }

/// One answer at the vote reveal.
class ForaEntryView {
  const ForaEntryView(this.author, this.text, this.voters, this.points, this.bonus);
  final PlayerInfo author;
  final String text;
  final List<PlayerInfo> voters;
  final int points;
  final bool bonus;
}

/// What the TV needs of one Fora step, as plain data. PRIVACY: [ballot] is answers without names; authors
/// appear only in [entries], which exist at the vote reveal.
class ForaBoard {
  const ForaBoard({
    required this.stage,
    required this.round,
    required this.rounds,
    required this.pair,
    required this.pairs,
    required this.prompt,
    required this.players,
    required this.totals,
    required this.seconds,
    required this.secondsLeft,
    this.answered = const {},
    this.voters = const {},
    this.voted = const {},
    this.ballot = const [],
    this.group = const [],
    this.entries = const [],
  });
  final ForaStageView stage;
  final int round, rounds, pair, pairs, seconds, secondsLeft;
  /// Null while writing: every group has its own prompt, so the TV shows none.
  final String? prompt;
  final List<PlayerInfo> players;
  final Map<int, int> totals;

  /// Who has written (write) / who may vote and who has (vote): never what.
  final Set<int> answered, voters, voted;
  final List<String> ballot;

  /// The pair (or trio) being voted on; named only at the reveal.
  final List<PlayerInfo> group;
  final List<ForaEntryView> entries;
}

/// Fora on the TV: the prompt while everyone writes, the nameless answers while the rest vote, then the names and votes.
class ForaScreen extends StatelessWidget {
  const ForaScreen(this.b, {super.key});
  final ForaBoard b;

  Widget _face(PlayerInfo p, double size) => PlayerDot(playerColors[p.colorIndex % playerColors.length], size: size, character: p.character);

  @override
  Widget build(BuildContext context) => TvCanvas(
        child: Material(
          type: MaterialType.transparency,
          child: Container(
            color: tvBg,
            padding: const EdgeInsets.fromLTRB(96, 64, 96, 48),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _header(),
              Expanded(child: switch (b.stage) { ForaStageView.write => _write(), ForaStageView.vote => _ballot(), ForaStageView.reveal => _reveal() }),
              switch (b.stage) {
                ForaStageView.write => _strip(ForaText.written, b.players, b.answered, ForaText.namesHidden),
                ForaStageView.vote => _strip(ForaText.voted, [for (final p in b.players) if (b.voters.contains(p.id)) p], b.voted, ForaText.votesHidden),
                ForaStageView.reveal => scoreCards(players: b.players, totals: b.totals, points: {for (final e in b.entries) e.author.id: e.points}),
              },
            ]),
          ),
        ),
      );

  Widget _header() {
    final who = switch (b.stage) {
      ForaStageView.write => [const Text('${ForaText.write} ', style: TextStyle(fontSize: 40, color: tvMuted)), const Text(ForaText.everyone, style: TextStyle(fontSize: 40, fontWeight: FontWeight.w700, color: tvText))],
      ForaStageView.vote => [const Text('${ForaText.vote} ', style: TextStyle(fontSize: 40, color: tvMuted)), const Text(ForaText.everyoneButPair, style: TextStyle(fontSize: 40, fontWeight: FontWeight.w700, color: tvText))],
      ForaStageView.reveal => [const Text('${ForaText.pair} ', style: TextStyle(fontSize: 40, color: tvMuted)), Flexible(child: Text(b.group.map((p) => p.name).join(', '), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700, color: tvText)))],
    };
    return SizedBox(
      height: 96,
      child: Row(children: [
        const Text(ForaText.title, style: TextStyle(fontSize: 44, fontWeight: FontWeight.w900, color: tvText)),
        const SizedBox(width: 28),
        Text(ForaText.round(b.round, b.rounds, b.pair, b.pairs), style: const TextStyle(fontSize: 40, color: tvMuted)),
        const SizedBox(width: 40),
        Expanded(child: Align(alignment: Alignment.centerLeft, child: Row(mainAxisSize: MainAxisSize.min, // Only the last part gives way (the label keeps its size, the names take what is left).
          children: [for (final (i, w) in who.indexed) i == who.length - 1 && w is! Flexible ? Flexible(child: w) : w]))),
        // The address over the clock at 40 px (~620 px wide); the names ellipsize first.
        SizedBox(
          width: 640,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const JoinLine(),
            if (b.stage != ForaStageView.reveal)
              Row(children: [
                Container(
                  width: 360,
                  height: 12,
                  decoration: BoxDecoration(color: tvRaised, borderRadius: BorderRadius.circular(999)),
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(widthFactor: (b.secondsLeft / b.seconds).clamp(0.0, 1.0), child: Container(decoration: BoxDecoration(color: tvAccent, borderRadius: BorderRadius.circular(999)))),
                ),
                const SizedBox(width: 20),
                SizedBox(width: 110, child: Text('${b.secondsLeft} s', key: const ValueKey('seconds'), style: const TextStyle(fontSize: 40, height: 1, fontWeight: FontWeight.w700, color: tvText))),
              ]),
          ]),
        ),
      ]),
    );
  }

  Widget _write() => Padding(
        padding: const EdgeInsets.only(top: 90),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text(ForaText.finishOnPhone, style: TextStyle(fontSize: 40, color: tvMuted)),
          const SizedBox(height: 16),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.topLeft,
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1600), child: Text(b.prompt ?? ForaText.eachPair, key: const ValueKey('prompt'), style: const TextStyle(fontSize: 150, fontWeight: FontWeight.w900, letterSpacing: -2, color: tvText))),
            ),
          ),
          const SizedBox(height: 36),
          const Text(ForaText.writeHint, style: TextStyle(fontSize: 40, color: tvMuted)),
        ]),
      );

  /// Letter, accent colour and room for an answer: the cards of both the vote and its reveal.
  Widget _card(int i, String head, String text, {List<Widget> foot = const []}) => Expanded(
        child: Container(
          key: ValueKey('card-$i'),
          padding: const EdgeInsets.all(48),
          decoration: BoxDecoration(color: tvSurface, border: Border(top: BorderSide(color: _letterColors[i], width: 14))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(head, style: TextStyle(fontSize: 44, fontWeight: FontWeight.w900, color: _letterColors[i])),
            const SizedBox(height: 24),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 700), child: Text(ForaText.quoted(text), style: const TextStyle(fontSize: 80, fontWeight: FontWeight.w900, height: 1.1, color: tvText)))),
              ),
            ),
            ...foot,
          ]),
        ),
      );

  Widget _cards(List<Widget> cards) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 30),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 460),
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (var i = 0; i < cards.length; i++) ...[if (i > 0) const SizedBox(width: 56), cards[i]]]),
        ),
      );

  Widget _promptLine() => Padding(
        padding: const EdgeInsets.only(top: 30),
        child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(b.prompt ?? '', key: const ValueKey('prompt'), style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w700, color: tvText))),
      );

  Widget _ballot() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _promptLine(),
        Flexible(child: _cards([for (var i = 0; i < b.ballot.length; i++) _card(i, _letters[i], b.ballot[i])])),
      ]);

  Widget _reveal() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _promptLine(),
        Flexible(
          child: _cards([
            for (var i = 0; i < b.entries.length; i++) _card(i, '${_letters[i]} · ${b.entries[i].author.name}', b.entries[i].text, foot: [_votes(b.entries[i])]),
          ]),
        ),
      ]);

  /// Voter faces (six at most, then "+N"), the count and the points; the room bonus gets its own line.
  Widget _votes(ForaEntryView e) {
    final n = e.voters.length;
    if (n == 0) return Text(ForaText.votes(0), style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w900, color: tvMuted));
    final shown = e.voters.take(6).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Padding(
          padding: const EdgeInsets.only(left: 14),
          child: Row(mainAxisSize: MainAxisSize.min, children: [for (final p in shown) Transform.translate(offset: const Offset(-14, 0), child: _face(p, 56))]),
        ),
        if (n > 6) Text('+${n - 6}', style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w900, color: tvText)),
        const SizedBox(width: 24),
        Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(ForaText.votes(n), style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w900, color: tvText)))),
        const SizedBox(width: 20),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          decoration: const BoxDecoration(color: _green),
          child: Text(e.bonus ? '+$n +2' : '+$n', style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w900, color: tvInk)),
        ),
      ]),
      if (e.bonus) const Text(ForaText.roomForOne, style: TextStyle(fontSize: 40, color: tvMuted)),
    ]);
  }

  Widget _strip(String label, List<PlayerInfo> who, Set<int> done, String note) => SizedBox(
        height: 56,
        child: Row(children: [
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(children: [
                Text('$label ', style: const TextStyle(fontSize: 40, color: tvMuted)),
                for (final p in who)
                  Padding(
                    padding: const EdgeInsets.only(right: 22),
                    child: Opacity(
                      key: ValueKey('done-${p.id}-${done.contains(p.id) ? 'yes' : 'no'}'),
                      opacity: done.contains(p.id) ? 1 : 0.4,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [_face(p, 56), const SizedBox(width: 8), Text(done.contains(p.id) ? '✓' : '…', style: const TextStyle(fontSize: 40, color: tvText))]),
                    ),
                  ),
              ]),
            ),
          ),
          const SizedBox(width: 24),
          Text(note, style: const TextStyle(fontSize: 40, color: tvMuted)),
        ]),
      );
}
