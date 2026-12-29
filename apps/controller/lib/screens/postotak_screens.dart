import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/material.dart';

import '../theme.dart';

const _green = Color(0xFF2ECC71);

/// Croatian texts of the Postotak phone screens (own file: the shared strings file stays untouched).
class PostotakStrings {
  static String youSet(int s) => 'Ti postavljaš · $s s';
  static String watchTv(int s) => 'Gledaj TV · $s s';
  static const confirm = 'Potvrdi';
  static const dragHint = 'Pomakni klizač. Točan broj ne znaš, procijeni.';
  static String says(String name) => '$name kaže';
  static const truthIs = 'Istina je…';
  static const more = 'Više';
  static const less = 'Manje';
  static const sent = 'Poslano';
  static const watch = 'Gledaj TV.';
  static const numberSent = 'Broj je poslan.';
  static String exact(int percent, String setter, int said) => 'Točno: $percent % · $setter: $said %';
  static String exactNoSetter(int percent) => 'Točno: $percent %';
  static String guessRight(bool higher) => '${higher ? more : less}: točno';
  static String guessWrong(bool higher) => '${higher ? more : less}: netočno';
  static const noAnswer = 'Bez odgovora';
  static const tooClose = 'Broj je preblizu: nema bodova';
  static String yourNumber(int v) => 'Tvoj broj: $v %';
  static const noNumber = 'Nisi poslao broj';
  static const gameScores = 'Bodovi u ovoj igri';
  static String nextIn(int s) => 'Sljedeća runda za $s s';
  static const nextSoon = 'Sljedeća runda uskoro';
}

/// The strip on top of every Postotak screen: your face, name and (when known) your points in this game.
class PostotakBar extends StatelessWidget {
  const PostotakBar({required this.me, this.score, super.key});
  final PlayerInfo me;
  final int? score;

  @override
  Widget build(BuildContext context) => Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          CharacterFace(me.character, 40, playerColors[me.colorIndex % playerColors.length]),
          const SizedBox(width: 12),
          Expanded(child: Text(me.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
          if (score != null) Text('$score', key: const ValueKey('bar-score'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        ]),
      );
}

Widget _page(List<Widget> children) => Scaffold(
      body: SafeArea(
        child: Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
      ),
    );

/// Counts [clockStart] seconds down once a second for a screen that shows the clock (read it as [left]).
mixin ScreenClock<T extends StatefulWidget> on State<T> {
  late int left = clockStart;
  Timer? _tick;
  int get clockStart;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (left > 0 && mounted) setState(() => left--);
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }
}

/// Poslano: the same screen for Više, Manje and the setter's Potvrdi, so nobody can copy an answer off a screen.
class PostotakSentScreen extends StatelessWidget {
  const PostotakSentScreen({required this.me, this.score, this.note = PostotakStrings.watch, super.key});
  final PlayerInfo me;
  final int? score;
  final String note;

  @override
  Widget build(BuildContext context) => _page([
        PostotakBar(me: me, score: score),
        const SizedBox(height: 12),
        Expanded(
          child: Container(
            decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(20)),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Text(PostotakStrings.sent, style: TextStyle(fontSize: 36, fontWeight: FontWeight.w900)),
              const SizedBox(height: 10),
              Text(note, key: const ValueKey('sent-note'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, color: muted)),
            ]),
          ),
        ),
      ]);
}

/// The setter: the survey question, a 0-100 slider and Potvrdi. After Potvrdi (or a reload with [sent]) it is [PostotakSentScreen].
class PostotakSetterScreen extends StatefulWidget {
  const PostotakSetterScreen({
    required this.me,
    required this.question,
    required this.subline,
    required this.seconds,
    required this.onSend,
    this.score,
    this.sent = false,
    super.key,
  });
  final PlayerInfo me;
  final String question, subline;
  final int seconds;
  final int? score;
  final bool sent;
  final void Function(int value) onSend;

  @override
  State<PostotakSetterScreen> createState() => _SetterState();
}

class _SetterState extends State<PostotakSetterScreen> with ScreenClock<PostotakSetterScreen> {
  var _v = 50.0;
  late var _sent = widget.sent;

  @override
  int get clockStart => widget.seconds;

  void _send() {
    if (_sent || left <= 0) return;
    setState(() => _sent = true);
    widget.onSend(_v.round());
  }

  @override
  Widget build(BuildContext context) {
    if (_sent) return PostotakSentScreen(me: widget.me, score: widget.score, note: PostotakStrings.numberSent);
    return _page([
      PostotakBar(me: widget.me, score: widget.score),
      const SizedBox(height: 12),
      Text(PostotakStrings.youSet(left), key: const ValueKey('clock'), style: const TextStyle(fontSize: 14, color: muted)),
      const SizedBox(height: 12),
      Text(widget.question, key: const ValueKey('question'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, height: 1.25)),
      const SizedBox(height: 12),
      Text(widget.subline, style: const TextStyle(fontSize: 14, color: muted)),
      const SizedBox(height: 8),
      Center(
        child: FittedBox(
          child: Text.rich(
            TextSpan(text: '${_v.round()}', style: const TextStyle(fontSize: 96, fontWeight: FontWeight.w900, color: accent, height: 1), children: const [TextSpan(text: ' %', style: TextStyle(fontSize: 48))]),
            key: const ValueKey('value'),
          ),
        ),
      ),
      SliderTheme(
        data: SliderThemeData(
          trackHeight: 16,
          activeTrackColor: accent,
          inactiveTrackColor: raised,
          thumbColor: textColor,
          overlayColor: accent.withValues(alpha: 0.2),
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 32),
          trackShape: const RoundedRectSliderTrackShape(),
        ),
        child: Slider(key: const ValueKey('slider'), value: _v, min: 0, max: 100, divisions: 100, onChanged: (v) => setState(() => _v = v)),
      ),
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 4),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('0', style: TextStyle(fontSize: 16, color: muted)), Text('100', style: TextStyle(fontSize: 16, color: muted))]),
      ),
      const SizedBox(height: 8),
      const Text(PostotakStrings.dragHint, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: muted)),
      const Spacer(),
      SizedBox(
        height: 64,
        child: FilledButton(key: const ValueKey('confirm'), onPressed: left > 0 ? _send : null, child: const Text(PostotakStrings.confirm)),
      ),
    ]);
  }
}

/// A guesser: the setter's number, then Više / Manje. A tap sends and shows [PostotakSentScreen]; [mine] (a reload) goes straight there.
class PostotakGuessScreen extends StatefulWidget {
  const PostotakGuessScreen({
    required this.me,
    required this.question,
    required this.setterName,
    required this.said,
    required this.seconds,
    required this.onGuess,
    this.score,
    this.mine,
    super.key,
  });
  final PlayerInfo me;
  final String question, setterName;
  final int said, seconds;
  final int? score;
  final bool? mine;
  final void Function(bool higher) onGuess;

  @override
  State<PostotakGuessScreen> createState() => _GuessState();
}

class _GuessState extends State<PostotakGuessScreen> with ScreenClock<PostotakGuessScreen> {
  late var _sent = widget.mine != null;

  @override
  int get clockStart => widget.seconds;

  void _tap(bool higher) {
    if (_sent || left <= 0) return;
    setState(() => _sent = true);
    widget.onGuess(higher);
  }

  Widget _button(bool higher) => Expanded(
        child: Padding(
          padding: EdgeInsets.only(top: higher ? 0 : 12),
          child: Material(
            color: raised,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              key: ValueKey(higher ? 'more' : 'less'),
              borderRadius: BorderRadius.circular(20),
              onTap: left > 0 ? () => _tap(higher) : null,
              child: Center(
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(higher ? '↑' : '↓', style: const TextStyle(fontSize: 44)),
                  const SizedBox(width: 16),
                  Text(higher ? PostotakStrings.more : PostotakStrings.less, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900)),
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
      Text(PostotakStrings.watchTv(left), key: const ValueKey('clock'), style: const TextStyle(fontSize: 14, color: muted)),
      const SizedBox(height: 12),
      Text(widget.question, key: const ValueKey('question'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, height: 1.25)),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(16)),
        child: Column(children: [
          Text(PostotakStrings.says(widget.setterName), style: const TextStyle(fontSize: 14, color: muted)),
          Text('${widget.said} %', key: const ValueKey('said'), style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w900, color: accent, height: 1.1)),
        ]),
      ),
      const SizedBox(height: 12),
      const Text(PostotakStrings.truthIs, textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      const SizedBox(height: 12),
      _button(true),
      _button(false),
    ]);
  }
}

/// After the reveal: the true percent, what you got and why, and (when the flow has them) the standings.
class PostotakResultScreen extends StatefulWidget {
  const PostotakResultScreen({
    required this.me,
    required this.percent,
    required this.setterName,
    required this.isSetter,
    required this.said,
    required this.mine,
    required this.points,
    required this.total,
    this.standings = const [],
    this.next = 0,
    super.key,
  });
  final PlayerInfo me;
  final int percent, points, total;
  final String setterName;
  final bool isSetter;
  final int? said;
  final bool? mine;

  /// This game's points per player, best first; empty = not shown.
  final List<(PlayerInfo, int)> standings;

  /// Seconds to the next round; 0 = no countdown.
  final int next;

  @override
  State<PostotakResultScreen> createState() => _ResultState();
}

class _ResultState extends State<PostotakResultScreen> with ScreenClock<PostotakResultScreen> {
  @override
  int get clockStart => widget.next;

  PlayerInfo get me => widget.me;
  int get percent => widget.percent;
  int get points => widget.points;
  int get total => widget.total;
  String get setterName => widget.setterName;
  bool get isSetter => widget.isSetter;
  int? get said => widget.said;
  bool? get mine => widget.mine;
  List<(PlayerInfo, int)> get standings => widget.standings;

  String get _label {
    if (isSetter) return said == null ? PostotakStrings.noNumber : PostotakStrings.yourNumber(said!);
    if (mine == null) return PostotakStrings.noAnswer;
    if (said != null && (percent - said!).abs() <= 2) return PostotakStrings.tooClose;
    return points > 0 ? PostotakStrings.guessRight(mine!) : PostotakStrings.guessWrong(mine!);
  }

  @override
  Widget build(BuildContext context) => _page([
        PostotakBar(me: me, score: total),
        const SizedBox(height: 12),
        Text.rich(
          TextSpan(style: const TextStyle(fontSize: 14, color: muted), children: [
            const TextSpan(text: 'Točno: '),
            TextSpan(text: '$percent %', style: const TextStyle(color: textColor, fontWeight: FontWeight.w700)),
            if (said != null && !isSetter) TextSpan(text: ' · $setterName: $said %'),
          ]),
          key: const ValueKey('exact'),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(20)),
          child: Column(children: [
            Text(_label, key: const ValueKey('label'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, color: muted)),
            // No points: no big number (the board has none either); a grey 0 read as "you sent 0".
            if (points > 0) ...[
              const SizedBox(height: 6),
              Text('+$points', key: const ValueKey('points'), style: const TextStyle(fontSize: 64, fontWeight: FontWeight.w900, height: 1, color: _green)),
            ],
          ]),
        ),
        if (standings.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Text(PostotakStrings.gameScores, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          for (final (p, s) in standings.take(3))
            Container(
              margin: const EdgeInsets.only(top: 8),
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
        const Spacer(),
        Text(widget.next > 0 ? PostotakStrings.nextIn(left) : PostotakStrings.nextSoon, key: const ValueKey('next'), textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: muted)),
      ]);
}
