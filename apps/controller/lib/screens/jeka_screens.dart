import 'package:core/core.dart';
import 'package:flutter/material.dart';

import '../theme.dart';
import 'blef_field.dart';
import 'postotak_screens.dart' show PostotakBar, PostotakSentScreen, ScreenClock;

const _amber = Color(0xFFFFB020);

/// Croatian texts of the Jeka phone screens (own file: the shared strings file stays untouched).
class JekaStrings {
  static String secret(String guesser, int s) => 'Tajna riječ · samo ti i ostali, ne $guesser · $s s';
  static const oneClue = 'Jedan trag, najviše 20 znakova';
  static const sameCrossed = 'Isti tragovi (velika/mala slova, kvačice) se prekrižuju.';
  static const sendClue = 'Pošalji trag';
  static const clueSent = 'Trag je poslan.';
  static const youGuess = 'Ti pogađaš';
  static const watchTv = 'Gledaj TV';
  static const lookAtTv = 'Pogledaj tragove na TV-u.';
  static const hostChecking = 'Domaćin provjerava tragove.';
  static const youGuessNote = 'Ne gledaj tuđe mobitele. Ostali pišu tragove.';
  static String host(int s) => 'Domaćin · $s s';
  static const hostHelp = 'Dodirni dva slična traga da ih prekrižiš';
  static const hostHint = 'Dodir na drugi trag prekriži oba. Isti tragovi su već prekriženi.';
  static const same = 'isti, prekriženo';
  static const picked = 'odabrano';
  static const crossedNow = 'prekriženo';
  static const done = 'Gotovo';
  static const checked = 'Provjera je gotova.';
  static String guess(int s) => 'Pogađaš · $s s · pogledaj tragove na TV-u';
  static const yourGuess = 'Tvoj pogodak, jedna riječ';
  static const sendGuess = 'Pošalji pogodak';
  static const wordWas = 'Riječ je bila';
  static const noGuess = 'Bez pogotka';
  static const guessSent = 'Pogodak je poslan.';
  static const tooLong = 'Predugo';
}

Widget _page(List<Widget> children, {bool scroll = false}) {
  final col = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  // A scrolling page (the keyboard is up) is at least as tall as its content needs, else the screen.
  final body = scroll ? LayoutBuilder(builder: (_, c) => SingleChildScrollView(child: SizedBox(height: c.maxHeight < 440 ? 440 : c.maxHeight, child: col))) : col;
  return Scaffold(body: SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), child: body)));
}

/// A clue-writer: the secret word (never the guesser) and one clue of up to 20 characters. Look-alikes are crossed out later.
class JekaWriteScreen extends StatefulWidget {
  const JekaWriteScreen({required this.me, required this.word, required this.guesserName, required this.seconds, required this.onSend, this.score, this.sent = false, super.key});
  final PlayerInfo me;
  final String word, guesserName;
  final int seconds;
  final int? score;
  final bool sent;
  final void Function(String clue) onSend;

  @override
  State<JekaWriteScreen> createState() => _WriteState();
}

class _WriteState extends State<JekaWriteScreen> with ScreenClock<JekaWriteScreen> {
  late var _sent = widget.sent;
  String? _error;

  @override
  int get clockStart => widget.seconds;

  void _send(String t) {
    final bad = jekaClueProblem(t, widget.word); // core's check: empty, over 20, or the secret word
    if (bad != null) return setState(() => _error = bad);
    setState(() => _sent = true);
    widget.onSend(t.trim());
  }

  @override
  Widget build(BuildContext context) {
    if (_sent) return PostotakSentScreen(me: widget.me, score: widget.score, note: JekaStrings.clueSent);
    return _page([
      PostotakBar(me: widget.me, score: widget.score),
      const SizedBox(height: 12),
      Text(JekaStrings.secret(widget.guesserName, left), key: const ValueKey('clock'), style: const TextStyle(fontSize: 14, color: muted)),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 12),
        decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(20)),
        child: FittedBox(fit: BoxFit.scaleDown, child: Text(widget.word, key: const ValueKey('word'), style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w900, letterSpacing: -1))),
      ),
      const SizedBox(height: 12),
      const Text(JekaStrings.oneClue, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      const SizedBox(height: 12),
      Expanded(
        child: BlefField(
          onSend: _send,
          error: _error,
          enabled: left > 0,
          maxLength: 20,
          hint: '',
          sendLabel: JekaStrings.sendClue,
          footer: const Text(JekaStrings.sameCrossed, style: TextStyle(fontSize: 14, color: muted, height: 1.4)),
          pinSend: true,
        ),
      ),
    ], scroll: true);
  }
}

/// A waiting screen: the guesser while the others write and the host checks (nothing to do, and no word), or
/// anyone else with something to watch on the TV ([title] "Gledaj TV").
class JekaGuesserWaitScreen extends StatelessWidget {
  const JekaGuesserWaitScreen({required this.me, this.score, this.note = JekaStrings.youGuessNote, this.title = JekaStrings.youGuess, super.key});
  final PlayerInfo me;
  final String note;

  /// "Ti pogađaš" only for the guesser; everybody else waiting gets "Gledaj TV".
  final String title;
  final int? score;

  @override
  Widget build(BuildContext context) => _page([
        PostotakBar(me: me, score: score),
        const SizedBox(height: 12),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(20)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900)),
              const SizedBox(height: 12),
              Text(note, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, color: muted, height: 1.3)),
            ]),
          ),
        ),
      ]);
}

/// The checker (the next player when the host guesses): tap one clue, then a look-alike, and the pair goes to the TV
/// at once. The list stays as sent for the whole step; this phone strikes out the rows it crossed.
class JekaHostScreen extends StatefulWidget {
  const JekaHostScreen({required this.me, required this.clues, required this.seconds, required this.onCross, required this.onDone, this.score, super.key});
  final PlayerInfo me;
  final List<String> clues;
  final int seconds;
  final int? score;
  final void Function(int a, int b) onCross;

  /// Gotovo: the TV ends the cross-out step at once.
  final VoidCallback onDone;

  @override
  State<JekaHostScreen> createState() => _HostState();
}

class _HostState extends State<JekaHostScreen> with ScreenClock<JekaHostScreen> {
  int? _picked;
  var _done = false;

  /// Rows this phone crossed: the list does not change during the step, so a position is always the same clue.
  final _crossed = <int>{};

  @override
  int get clockStart => widget.seconds;

  void _tap(int i) {
    if (left <= 0 || _crossed.contains(i)) return;
    setState(() {
      if (_picked == null) {
        _picked = i;
      } else if (_picked == i) {
        _picked = null;
      } else {
        final a = _picked!;
        _picked = null;
        _crossed.addAll([a, i]);
        widget.onCross(a, i);
      }
    });
  }

  Widget _tile(int i) {
    final picked = _picked == i, out = _crossed.contains(i);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: out ? bg : surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: picked ? _amber : raised, width: 3)),
        child: InkWell(
          key: ValueKey('clue-$i'),
          borderRadius: BorderRadius.circular(16),
          onTap: out ? null : () => _tap(i),
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              Expanded(child: Text(widget.clues[i], maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: out ? const Color(0xFF6A6A80) : textColor, decoration: out ? TextDecoration.lineThrough : null))),
              Text(out ? JekaStrings.crossedNow : picked ? JekaStrings.picked : '', style: const TextStyle(fontSize: 14, color: muted)),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return PostotakSentScreen(me: widget.me, score: widget.score, note: JekaStrings.checked);
    return _page([
      PostotakBar(me: widget.me, score: widget.score),
      const SizedBox(height: 12),
      Text(JekaStrings.host(left), key: const ValueKey('clock'), style: const TextStyle(fontSize: 14, color: muted)),
      const SizedBox(height: 12),
      const Text(JekaStrings.hostHelp, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, height: 1.25)),
      const SizedBox(height: 12),
      Expanded(
        child: ListView(children: [
          for (var i = 0; i < widget.clues.length; i++) _tile(i),
          const Text(JekaStrings.hostHint, style: TextStyle(fontSize: 14, color: muted, height: 1.4)),
        ]),
      ),
      const SizedBox(height: 12),
      SizedBox(
        height: 64,
        child: FilledButton(key: const ValueKey('done'), onPressed: () {
            setState(() => _done = true);
            widget.onDone();
          }, child: const Text(JekaStrings.done)),
      ),
    ]);
  }
}

/// After the reveal: the word, the guess and this phone's points. Plain, no board for it.
class JekaResultScreen extends StatelessWidget {
  const JekaResultScreen({required this.me, required this.word, required this.guess, required this.right, required this.points, required this.total, super.key});
  final PlayerInfo me;
  final String word;
  final String? guess;
  final bool right;
  final int points, total;

  @override
  Widget build(BuildContext context) => _page([
        PostotakBar(me: me, score: total),
        const SizedBox(height: 12),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(20)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Text(JekaStrings.wordWas, style: TextStyle(fontSize: 16, color: muted)),
              FittedBox(fit: BoxFit.scaleDown, child: Text(word, key: const ValueKey('word'), style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w900))),
              const SizedBox(height: 16),
              Text(guess == null ? JekaStrings.noGuess : '${right ? '✓' : '✗'} $guess', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: right ? const Color(0xFF2ECC71) : muted)),
              const SizedBox(height: 16),
              Text(points > 0 ? '+$points' : '', key: const ValueKey('points'), style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w900)),
            ]),
          ),
        ),
      ]);
}

/// The guesser types one word (up to 40 characters) while the clues are on the TV.
class JekaGuessScreen extends StatefulWidget {
  const JekaGuessScreen({required this.me, required this.seconds, required this.onSend, this.score, this.sent = false, super.key});
  final PlayerInfo me;
  final int seconds;
  final int? score;
  final bool sent;
  final void Function(String guess) onSend;

  @override
  State<JekaGuessScreen> createState() => _GuessState();
}

class _GuessState extends State<JekaGuessScreen> with ScreenClock<JekaGuessScreen> {
  late var _sent = widget.sent;

  @override
  int get clockStart => widget.seconds;

  @override
  Widget build(BuildContext context) {
    if (_sent) return PostotakSentScreen(me: widget.me, score: widget.score, note: JekaStrings.guessSent);
    return _page([
      PostotakBar(me: widget.me, score: widget.score),
      const SizedBox(height: 12),
      Text(JekaStrings.guess(left), key: const ValueKey('clock'), style: const TextStyle(fontSize: 14, color: muted)),
      const SizedBox(height: 12),
      const Text(JekaStrings.yourGuess, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      const SizedBox(height: 12),
      Expanded(
        child: BlefField(
          onSend: (t) {
            setState(() => _sent = true);
            widget.onSend(t);
          },
          enabled: left > 0,
          maxLength: 40,
          hint: '',
          sendLabel: JekaStrings.sendGuess,
          pinSend: true,
        ),
      ),
    ], scroll: true);
  }
}
