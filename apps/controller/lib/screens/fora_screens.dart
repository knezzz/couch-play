import 'package:core/core.dart';
import 'package:flutter/material.dart';

import '../theme.dart';
import 'blef_field.dart';
import 'postotak_screens.dart' show PostotakBar, PostotakSentScreen, ScreenClock;

/// Ballot letters and their colours, the same as on the TV.
const foraLetters = ['A', 'B', 'C'];
const foraLetterColors = [Color(0xFF4DD9FF), Color(0xFFFFB020), Color(0xFFFF4D6D)];
const _green = Color(0xFF2ECC71);

/// Croatian texts of the Fora phone screens (own file: the shared strings file stays untouched).
class ForaStrings {
  static String task(int s) => 'Zadatak · $s s';
  static const hint = 'Najviše 60 znakova. Nitko ne vidi tvoje ime uz odgovor do glasanja.';
  static const tooLong = 'Najviše 60 znakova';
  static String vote(int s) => 'Glasaj · $s s · pogledaj TV';
  static const tapHint = 'Dodir šalje glas.';
  static const answerSent = 'Odgovor je poslan.';
  static const inPair = 'Ovaj par je tvoj';
  static const inPairNote = 'Ne glasaš za svoj odgovor. Gledaj TV.';
  static String yourVote(String letter, String text, String author) => 'Tvoj glas: $letter · $text ($author)';
  static String roomFor(String letter) => 'Cijela soba za $letter';
  static String mostFor(String letter) => 'Najviše glasova: $letter';
  static const noVotes = 'Nitko nije glasao';
  static const scores = 'Bodovi';
}

Widget _page(List<Widget> children, {bool scroll = false}) {
  final col = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  // A scrolling page (the keyboard is up) is at least as tall as its content needs, else the screen.
  final body = scroll ? LayoutBuilder(builder: (_, c) => SingleChildScrollView(child: SizedBox(height: c.maxHeight < 520 ? 520 : c.maxHeight, child: col))) : col;
  return Scaffold(body: SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), child: body)));
}

/// The prompt, one answer of up to 60 characters (Blef's field, core's own check), Pošalji pinned to the bottom.
/// After sending (or [sent], a reload) it is the sent screen.
class ForaWriteScreen extends StatefulWidget {
  const ForaWriteScreen({required this.me, required this.prompt, required this.seconds, required this.onSend, this.score, this.sent = false, super.key});
  final PlayerInfo me;
  final String prompt;
  final int seconds;
  final int? score;
  final bool sent;
  final void Function(String answer) onSend;

  @override
  State<ForaWriteScreen> createState() => _WriteState();
}

class _WriteState extends State<ForaWriteScreen> with ScreenClock<ForaWriteScreen> {
  late var _sent = widget.sent;
  String? _error;

  @override
  int get clockStart => widget.seconds;

  void _send(String text) {
    if (foraAnswerProblem(text) != null) return setState(() => _error = ForaStrings.tooLong);
    setState(() {
      _sent = true;
      _error = null;
    });
    widget.onSend(text.trim());
  }

  @override
  Widget build(BuildContext context) {
    if (_sent) return PostotakSentScreen(me: widget.me, score: widget.score, note: ForaStrings.answerSent);
    return _page([
      PostotakBar(me: widget.me, score: widget.score),
      const SizedBox(height: 12),
      Text(ForaStrings.task(left), key: const ValueKey('clock'), style: const TextStyle(fontSize: 14, color: muted)),
      const SizedBox(height: 12),
      Text(widget.prompt, key: const ValueKey('prompt'), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, height: 1.15)),
      const SizedBox(height: 12),
      Expanded(
        child: BlefField(
          onSend: _send,
          enabled: left > 0,
          maxLength: ForaGame.maxChars,
          hint: '',
          error: _error,
          footer: const Text(ForaStrings.hint, style: TextStyle(fontSize: 14, color: muted, height: 1.4)),
          pinSend: true,
        ),
      ),
    ], scroll: true);
  }
}

/// The nameless answers as big tappable cards (A, B, and C for a trio). A tap votes and shows the sent screen
/// ([voted] is a reload that already voted).
class ForaVoteScreen extends StatefulWidget {
  const ForaVoteScreen({required this.me, required this.prompt, required this.options, required this.seconds, required this.onVote, this.score, this.voted = false, super.key});
  final PlayerInfo me;
  final String prompt;
  final List<String> options;
  final int seconds;
  final int? score;
  final bool voted;
  final void Function(int index) onVote;

  @override
  State<ForaVoteScreen> createState() => _VoteState();
}

class _VoteState extends State<ForaVoteScreen> with ScreenClock<ForaVoteScreen> {
  late var _sent = widget.voted;

  @override
  int get clockStart => widget.seconds;

  void _tap(int i) {
    if (_sent || left <= 0) return;
    setState(() => _sent = true);
    widget.onVote(i);
  }

  Widget _card(int i) => Expanded(
        child: Padding(
          padding: EdgeInsets.only(bottom: i == widget.options.length - 1 ? 0 : 12),
          child: Material(
            color: surface,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: ValueKey('vote-$i'),
              onTap: left > 0 ? () => _tap(i) : null,
              child: Container(
                decoration: BoxDecoration(border: Border(left: BorderSide(color: foraLetterColors[i], width: 12))),
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(children: [
                  Text(foraLetters[i], style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: foraLetterColors[i])),
                  const SizedBox(width: 14),
                  Expanded(child: Text(widget.options[i], maxLines: 4, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, height: 1.15))),
                ]),
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (_sent) return PostotakSentScreen(me: widget.me, score: widget.score);
    return _page([
      PostotakBar(me: widget.me, score: widget.score),
      const SizedBox(height: 12),
      Text(ForaStrings.vote(left), key: const ValueKey('clock'), style: const TextStyle(fontSize: 14, color: muted)),
      const SizedBox(height: 12),
      Text(widget.prompt, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
      const SizedBox(height: 12),
      for (var i = 0; i < widget.options.length; i++) _card(i),
      const SizedBox(height: 12),
      const Text(ForaStrings.tapHint, style: TextStyle(fontSize: 14, color: muted)),
    ]);
  }
}

/// A player in the pair being voted on: nothing to tap.
class ForaInPairScreen extends StatelessWidget {
  const ForaInPairScreen({required this.me, this.score, super.key});
  final PlayerInfo me;
  final int? score;

  @override
  Widget build(BuildContext context) => _page([
        PostotakBar(me: me, score: score),
        const SizedBox(height: 12),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(20)),
            child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(ForaStrings.inPair, textAlign: TextAlign.center, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900)),
              SizedBox(height: 12),
              Text(ForaStrings.inPairNote, textAlign: TextAlign.center, style: TextStyle(fontSize: 18, color: muted, height: 1.3)),
            ]),
          ),
        ),
      ]);
}

/// One answer at the reveal, as the phone sees it.
class ForaRevealEntry {
  const ForaRevealEntry(this.text, this.authorName, this.points, this.bonus);
  final String text, authorName;
  final int points;
  final bool bonus;
}

/// After the votes: who you voted for, the winning answer's author with their points, and the standings.
class ForaRevealScreen extends StatelessWidget {
  const ForaRevealScreen({required this.me, required this.entries, this.myVote, this.score, this.standings = const [], super.key});
  final PlayerInfo me;
  final List<ForaRevealEntry> entries;

  /// Index into [entries] of the answer this phone voted for; null if it did not vote.
  final int? myVote;
  final int? score;
  final List<(PlayerInfo, int)> standings;

  @override
  Widget build(BuildContext context) {
    final es = entries;
    var top = 0;
    for (var i = 1; i < es.length; i++) {
      if (es[i].points > es[top].points) top = i;
    }
    final any = es.isNotEmpty && es[top].points > 0;
    final mine = myVote;
    return _page([
      PostotakBar(me: me, score: score),
      const SizedBox(height: 12),
      if (mine != null && mine < es.length)
        Text(ForaStrings.yourVote(foraLetters[mine], es[mine].text, es[mine].authorName), key: const ValueKey('my-vote'), style: const TextStyle(fontSize: 14, color: muted)),
      Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(20)),
        child: Column(children: [
          Text(!any ? ForaStrings.noVotes : es[top].bonus ? ForaStrings.roomFor(foraLetters[top]) : ForaStrings.mostFor(foraLetters[top]), key: const ValueKey('label'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, color: muted)),
          const SizedBox(height: 6),
          if (any) FittedBox(fit: BoxFit.scaleDown, child: Text('${es[top].authorName} +${es[top].points}', key: const ValueKey('winner'), style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w900, height: 1, color: _green))),
        ]),
      ),
      if (standings.isNotEmpty) ...[
        const Text(ForaStrings.scores, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        for (final (p, s) in standings.take(3))
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              CharacterFace(p.character, 28, playerColors[p.colorIndex % playerColors.length]),
              const SizedBox(width: 12),
              Expanded(child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18))),
              Text('$s', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ]),
          ),
      ],
    ]);
  }
}
