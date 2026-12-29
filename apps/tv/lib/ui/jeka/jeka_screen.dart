import 'package:core/core.dart';
import 'package:flutter/material.dart';

import '../postotak/postotak_screen.dart' show scoreCards;
import '../join_corner.dart';
import '../tv_theme.dart';

const _green = Color(0xFF2ECC71), _struck = Color(0xFF6A6A80);

/// Croatian texts of the Jeka TV screens (own file: the shared strings file stays untouched).
class JekaText {
  static const title = 'Jeka';
  static String round(int n, int total) => 'Runda $n od $total';
  static const guesses = 'Pogađa:';
  static String guessesWord(String name) => '$name pogađa riječ';
  static String othersWrite(String name) => 'Ostali pišu jedan trag. $name ne gleda mobitel.';
  static const wordHidden = 'Na TV-u se riječ ne pokazuje. Tragovi se pokažu kad svi pošalju.';
  static const written = 'Napisali:';
  static const noOneSees = 'nitko ne vidi tuđi trag';
  static const hostChecks = 'Domaćin provjerava tragove';
  static const hostNote = 'Isti tragovi su već prekriženi. Domaćin može prekrižiti i slične. Tragovi se još ne vide.';
  static String clueCount(int n) => '$n ${n == 1 ? 'trag' : n < 5 ? 'traga' : 'tragova'}';
  static const host = 'Domaćin:';
  static const stepLimit = 'ovaj korak traje najviše 15 s';
  static const clueLeft = 'Tragovi koji su ostali';
  static String types(String name) => '$name upisuje pogodak';
  static const oneWord = 'Jedna riječ, 30 s';
  static const crossedHidden = 'Prekriženi tragovi se ovdje ne pokazuju. Imena autora tek na otkrivanju.';
  static const wordWas = 'Riječ je bila';
  static const crossedNote = 'Prekriženo: isti tragovi i slični, prekriženi na mobitelu domaćina.';
  static const noGuess = 'bez pogotka';
}

enum JekaStageView { write, check, guess, reveal }

/// One clue at the reveal. [crossed] clues are struck out and score nothing.
class JekaEntryView {
  const JekaEntryView(this.author, this.text, this.crossed, this.points);
  final PlayerInfo author;
  final String text;
  final bool crossed;
  final int points;
}

/// The reveal's data: the word only ever lives here. [guess] null: the guesser sent nothing.
class JekaRevealData {
  const JekaRevealData({required this.word, required this.guess, required this.right, required this.guesserPoints, required this.entries});
  final String word;
  final String? guess;
  final bool right;
  final int guesserPoints;
  final List<JekaEntryView> entries;
}

/// What the TV needs of one Jeka round, as plain data. PRIVACY: the word is in [reveal] only; clue texts
/// reach the board only as [clues] (the survivors, no authors) from the guess step, or in [reveal].
class JekaBoard {
  const JekaBoard({
    required this.stage,
    required this.number,
    required this.total,
    required this.guesser,
    required this.players,
    required this.totals,
    required this.seconds,
    required this.secondsLeft,
    this.answered = const {},
    this.clueCount = 0,
    this.host,
    this.clues = const [],
    this.reveal,
  });
  final JekaStageView stage;
  final int number, total, seconds, secondsLeft, clueCount;
  final PlayerInfo guesser;
  final List<PlayerInfo> players;
  final Map<int, int> totals;

  /// Who has written a clue: never what.
  final Set<int> answered;

  /// Who checks the clues (check step).
  final PlayerInfo? host;
  final List<String> clues;
  final JekaRevealData? reveal;
}

/// Jeka on the TV: the guesser leaves, the others write clues, the host crosses out look-alikes, the guesser types a word.
class JekaScreen extends StatelessWidget {
  const JekaScreen(this.b, {super.key});
  final JekaBoard b;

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
              Expanded(child: switch (b.stage) { JekaStageView.write => _write(), JekaStageView.check => _check(), JekaStageView.guess => _guess(), JekaStageView.reveal => _reveal() }),
              switch (b.stage) {
                JekaStageView.write => _strip(JekaText.written, [for (final p in b.players) if (p.id != b.guesser.id) p], b.answered, JekaText.noOneSees),
                JekaStageView.check => _strip(JekaText.host, [if (b.host != null) b.host!], {if (b.host != null) b.host!.id}, JekaText.stepLimit),
                JekaStageView.guess => const Text(JekaText.crossedHidden, style: TextStyle(fontSize: 40, color: tvMuted)),
                JekaStageView.reveal => scoreCards(players: b.players, totals: b.totals, points: {b.guesser.id: b.reveal!.guesserPoints, for (final e in b.reveal!.entries) e.author.id: e.points}),
              },
            ]),
          ),
        ),
      );

  Widget _header() => SizedBox(
        height: 96,
        child: Row(children: [
          const Text(JekaText.title, style: TextStyle(fontSize: 44, fontWeight: FontWeight.w900, color: tvText)),
          const SizedBox(width: 28),
          Text(JekaText.round(b.number, b.total), style: const TextStyle(fontSize: 40, color: tvMuted)),
          const SizedBox(width: 40),
          _face(b.guesser, 64),
          const SizedBox(width: 14),
          const Text('${JekaText.guesses} ', style: TextStyle(fontSize: 40, color: tvMuted)),
          Expanded(child: Align(alignment: Alignment.centerLeft, child: Text(b.guesser.name, key: const ValueKey('guesser-name'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700, color: tvText)))),
          // The address over the clock at 40 px (~620 px wide); the name ellipsizes first.
          SizedBox(
            width: 640,
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const JoinLine(),
              if (b.stage != JekaStageView.reveal)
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

  Widget _guesserCard(String title, String sub) => Container(
        width: 1100,
        padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 36),
        decoration: BoxDecoration(color: tvSurface, borderRadius: BorderRadius.circular(32)),
        child: Row(children: [
          _face(b.guesser, 120),
          const SizedBox(width: 36),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w900, color: tvText)),
              Text(sub, style: const TextStyle(fontSize: 40, color: tvMuted)),
            ]),
          ),
        ]),
      );

  Widget _write() => Padding(
        padding: const EdgeInsets.only(top: 100),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 72, vertical: 56),
            decoration: BoxDecoration(color: tvSurface, borderRadius: BorderRadius.circular(36)),
            child: Row(children: [
              _face(b.guesser, 220),
              const SizedBox(width: 56),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(JekaText.guessesWord(b.guesser.name), key: const ValueKey('title'), style: const TextStyle(fontSize: 96, fontWeight: FontWeight.w900, height: 1, color: tvText))),
                  const SizedBox(height: 14),
                  Text(JekaText.othersWrite(b.guesser.name), style: const TextStyle(fontSize: 48, color: tvMuted)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 36),
          const Text(JekaText.wordHidden, style: TextStyle(fontSize: 40, color: tvMuted)),
        ]),
      );

  Widget _check() => Padding(
        padding: const EdgeInsets.only(top: 140),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text(JekaText.hostChecks, style: TextStyle(fontSize: 72, fontWeight: FontWeight.w900, color: tvText)),
          const SizedBox(height: 16),
          ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1500), child: const Text(JekaText.hostNote, style: TextStyle(fontSize: 48, height: 1.25, color: tvMuted))),
          const SizedBox(height: 70),
          Row(children: [
            // Blank tiles: how many clues, never what they say.
            Row(mainAxisSize: MainAxisSize.min, children: [for (var i = 0; i < b.clueCount.clamp(0, 15); i++) Container(key: ValueKey('tile-$i'), margin: const EdgeInsets.only(right: 6), width: 44, height: 64, decoration: BoxDecoration(color: tvRaised, borderRadius: BorderRadius.circular(10)))]),
            const SizedBox(width: 20),
            Text(JekaText.clueCount(b.clueCount), style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w900, color: tvText)),
          ]),
        ]),
      );

  /// Clue size by how many there are: 72 px up to 6, 56 up to 10, then 40 (the TV minimum) so 15 still fit.
  double _clueSize(int n) => n <= 6 ? 72 : n <= 10 ? 56 : 40;

  Widget _pill(String text, int count, {List<Widget> foot = const [], bool crossed = false}) => Container(
        padding: EdgeInsets.symmetric(horizontal: count <= 6 ? 44 : 28, vertical: count <= 6 ? 28 : count <= 10 ? 16 : 8),
        decoration: BoxDecoration(
          color: crossed ? tvBg : tvSurface,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: tvRaised, width: 3),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(text, style: TextStyle(fontSize: _clueSize(count), fontWeight: FontWeight.w900, color: crossed ? _struck : tvText, decoration: crossed ? TextDecoration.lineThrough : null)),
          for (final f in foot) ...[const SizedBox(width: 20), f],
        ]),
      );

  Widget _guess() => Padding(
        padding: const EdgeInsets.only(top: 50),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text(JekaText.clueLeft, style: TextStyle(fontSize: 40, color: tvMuted)),
          const SizedBox(height: 20),
          Wrap(spacing: 28, runSpacing: 20, children: [for (final c in b.clues) _pill(c, b.clues.length)]),
          const SizedBox(height: 70),
          _guesserCard(JekaText.types(b.guesser.name), JekaText.oneWord),
        ]),
      );

  Widget _chip(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        decoration: BoxDecoration(color: _green, borderRadius: BorderRadius.circular(999)),
        child: Text(t, style: const TextStyle(fontSize: 40, color: tvInk)),
      );

  Widget _reveal() {
    final r = b.reveal!;
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          const Text(JekaText.wordWas, style: TextStyle(fontSize: 40, color: tvMuted)),
          const SizedBox(width: 30),
          Text(r.word, key: const ValueKey('word'), style: const TextStyle(fontSize: 160, fontWeight: FontWeight.w900, height: 1, color: tvText)),
          const SizedBox(width: 30),
          Flexible(
            child: Text(r.guess == null ? '${b.guesser.name}: ${JekaText.noGuess}' : '${r.right ? '✓' : '✗'} ${b.guesser.name}: ${r.guess}', key: const ValueKey('guess'), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 64, fontWeight: FontWeight.w900, color: r.right ? _green : tvMuted)),
          ),
        ]),
        SizedBox(height: r.entries.length <= 10 ? 28 : 16),
        Wrap(spacing: 24, runSpacing: r.entries.length <= 6 ? 24 : 12, children: [
          for (var i = 0; i < r.entries.length; i++)
            _pill(r.entries[i].text, r.entries.length, crossed: r.entries[i].crossed, foot: [_face(r.entries[i].author, r.entries.length <= 10 ? 56 : 48), if (!r.entries[i].crossed && r.entries[i].points > 0) _chip('+${r.entries[i].points}')]),
        ]),
        const SizedBox(height: 16),
        if (r.entries.any((e) => e.crossed)) const Text(JekaText.crossedNote, style: TextStyle(fontSize: 40, color: tvMuted)),
      ]),
    );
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
