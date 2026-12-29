import 'dart:async';
import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/material.dart';

import '../../session/blef_match.dart' show BlefMatch, BlefStageTv;
import '../../strings.dart';
import '../koliko/koliko_screen.dart' show kolikoNum;
import '../join_corner.dart';
import '../tv_theme.dart';

const _amber = Color(0xFFFFB020), _red = Color(0xFFFF4D6D), _green = Color(0xFF2ECC71);

/// An entry shown at the reveal.
class BlefCard {
  const BlefCard(this.text, this.isTruth, this.writers, this.pickers);
  final String text;
  final bool isTruth;
  final List<PlayerInfo> writers, pickers;
}

/// What the TV needs of one Blef question, as plain data. While writing, [sent] says who has sent
/// (never the texts); the list exists only while picking and, entry by entry, at the reveal.
class BlefBoard {
  const BlefBoard({
    required this.stage,
    required this.number,
    required this.total,
    required this.question,
    required this.players,
    required this.sent,
    required this.picked,
    required this.secondsLeft,
    required this.seconds,
    this.list = const [],
    this.shown = const [],
    this.points,
  });
  final BlefStageTv stage;
  final int number, total;
  final String question;
  final List<PlayerInfo> players;
  final Set<int> sent, picked;
  final int secondsLeft, seconds;
  final List<String> list; // picking: the shuffled texts, nothing marked
  final List<BlefCard> shown; // the reveal so far
  final Map<int, int>? points; // after the last entry
}

/// Blef on the TV: the question, who has written, the shuffled list, then the reveal one entry at a time.
class BlefScreen extends StatelessWidget {
  const BlefScreen(this.b, {super.key});
  final BlefBoard b;

  bool get _timed => b.stage == BlefStageTv.write || b.stage == BlefStageTv.pick;
  bool get _urgent => b.secondsLeft <= 5;

  Widget _face(PlayerInfo p, double size) => PlayerDot(playerColors[p.colorIndex % playerColors.length], size: size, character: p.character);

  @override
  Widget build(BuildContext context) => TvCanvas(child: _canvas(context));

  Widget _canvas(BuildContext context) => Material(
        type: MaterialType.transparency,
        child: Container(
          color: tvBg,
          child: Stack(children: [
            if (_timed) _ticker(),
            Padding(padding: EdgeInsets.fromLTRB(100, 50, 100, b.list.length > 9 ? 24 : 70), child: _body()),
          ]),
        ),
      );

  Widget _ticker() {
    final lit = (b.secondsLeft / b.seconds * 20 - 1e-6).ceil().clamp(0, 20);
    return Positioned(
      left: 0,
      right: 0,
      top: 0,
      height: 20,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(children: [
          for (var i = 0; i < 20; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Container(
                key: ValueKey('tick-$i'),
                decoration: BoxDecoration(
                  color: i < lit ? (_urgent ? _red : _amber) : const Color(0x14FFFFFF),
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(6)),
                ),
              ),
            ),
          ],
        ]),
      ),
    );
  }

  Widget _header() => Row(children: [
        Text(Strings.blefQuestionOf(b.number, b.total), style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700, color: tvMuted)),
        const Expanded(child: Padding(padding: EdgeInsets.only(left: 24, right: 24), child: JoinLine())),
        if (_timed) Text('${b.secondsLeft}', key: const ValueKey('seconds'), style: TextStyle(fontSize: 64, fontWeight: FontWeight.w900, color: _urgent ? _red : tvText)),
      ]);

  /// [beside]: the count sits next to the faces, not under them (17 answers need the height).
  Widget _who(Set<int> lit, String label, {bool names = true, bool beside = false}) => Flex(direction: beside ? Axis.horizontal : Axis.vertical, mainAxisSize: MainAxisSize.min, children: [
        Wrap(alignment: WrapAlignment.center, spacing: beside ? 20 : 30, runSpacing: 12, children: [
          for (final p in b.players)
            Opacity(
              key: ValueKey('who-${p.id}-${lit.contains(p.id) ? 'yes' : 'no'}'),
              opacity: lit.contains(p.id) ? 1 : 0.3,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                _face(p, names ? 80 : beside ? 44 : 64),
                if (names) Text(p.name, maxLines: 1, style: const TextStyle(fontSize: 40, color: tvText)),
              ]),
            ),
        ]),
        SizedBox.square(dimension: beside ? 32 : 10),
        Text(label, key: const ValueKey('count'), style: const TextStyle(fontSize: 40, color: tvMuted)),
      ]);

  Widget _body() => switch (b.stage) {
        BlefStageTv.write => Column(children: [
            _header(),
            Expanded(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1720),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(b.question, key: const ValueKey('question'), textAlign: TextAlign.center, maxLines: 4, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 72, fontWeight: FontWeight.w800, color: tvText, height: 1.15)),
                  const SizedBox(height: 22),
                  const Text(Strings.blefWriteHint, style: TextStyle(fontSize: 40, color: tvAccent)),
                    ]),
                  ),
                ),
              ),
            ),
            _who(b.sent, Strings.blefSent(b.sent.length, b.players.length)),
          ]),
        BlefStageTv.pick => Column(children: [
            _header(),
            Text(b.question, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontSize: 46, color: tvMuted)),
            const SizedBox(height: 14),
            // Every answer (up to 16 fakes and the truth), two or three to a row, never smaller than 40 px.
            Expanded(
              child: Center(
                child: Wrap(alignment: WrapAlignment.center, spacing: 24, runSpacing: b.list.length > 9 ? 8 : 12, children: [
                  for (var i = 0; i < b.list.length; i++)
                    Container(
                      key: ValueKey('option-$i'),
                      width: b.list.length > 9 ? 550 : 840,
                      padding: EdgeInsets.symmetric(horizontal: b.list.length > 9 ? 20 : 28, vertical: b.list.length > 9 ? 4 : 12),
                      decoration: BoxDecoration(color: tvSurface, borderRadius: BorderRadius.circular(24)),
                      child: Text(b.list[i], maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700, color: tvText)),
                    ),
                ]),
              ),
            ),
            _who(b.picked, Strings.blefPicked(b.picked.length, b.players.length), names: false, beside: b.list.length > 9),
          ]),
        BlefStageTv.reveal || BlefStageTv.over => _reveal(),
      };

  Widget _names(List<PlayerInfo> ps) => Text(ps.isEmpty ? Strings.blefNobody : ps.map((p) => p.name).join(', '), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 40, color: tvMuted));

  /// Over 8 players (Task 63): two columns of two-line cards, 9 to a column; the points take their
  /// place halfway through the final hold.
  Widget _manyReveal() {
    final last = b.shown.length - 1;
    final cards = [for (var i = 0; i < b.shown.length; i++) _card(i, b.shown[i], i == last)];
    Widget column(Iterable<Widget> part) => Expanded(child: Column(children: part.toList()));
    final answers = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      column(cards.take(9)),
      const SizedBox(width: 24),
      column(cards.skip(9)),
    ]);
    return Column(children: [
      _header(),
      Text(b.question, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontSize: 42, color: tvMuted)),
      const SizedBox(height: 6),
      Expanded(child: b.points == null ? answers : _Later(first: answers, then: Center(child: _pointsBoard()))),
    ]);
  }

  Widget _pointsBoard() {
    final won = [for (final p in b.players) if ((b.points![p.id] ?? 0) > 0) p]..sort((x, y) => b.points![y.id]!.compareTo(b.points![x.id]!));
    return SizedBox(
      width: 1400,
      child: twoColumns([
        for (final p in won)
          SizedBox(
            height: 72,
            child: Row(children: [
              _face(p, 56),
              const SizedBox(width: 18),
              Expanded(child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 40, color: tvText))),
              Text('+${kolikoNum(b.points![p.id]!.toDouble())}', style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w800, color: _green)),
            ]),
          ),
      ], gap: 80),
    );
  }

  Widget _card(int i, BlefCard c, bool newest) {
    final color = c.isTruth ? _green : _red;
    // Faces side by side while they fit, overlapped past that.
    final step = c.pickers.length > 1 ? min(44.0, (330 - 40) / (c.pickers.length - 1)) : 44.0;
    return Container(
      key: ValueKey('card-$i-${c.isTruth ? 'truth' : 'fake'}'),
      height: 86,
      margin: const EdgeInsets.only(bottom: 3),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: color.withValues(alpha: newest ? 0.3 : 0.14),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color, width: newest ? 3 : 2),
      ),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(c.text, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 40, height: 1, fontWeight: FontWeight.w800, color: tvText)),
        SizedBox(
          height: 40,
          child: Row(children: [
            Expanded(child: Text(c.isTruth ? Strings.blefTruth : Strings.blefAuthor(c.writers.map((p) => p.name).join(', ')), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 40, height: 1, fontWeight: FontWeight.w700, color: color))),
            SizedBox(
              width: c.pickers.isEmpty ? 0 : 40 + step * (c.pickers.length - 1),
              child: Stack(children: [for (var k = 0; k < c.pickers.length; k++) Positioned(left: k * step, child: _face(c.pickers[k], 40))]),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _reveal() {
    if (b.players.length > 8) return _manyReveal();
    final last = b.shown.length - 1;
    return Column(children: [
      _header(),
      Text(b.question, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontSize: 42, color: tvMuted)),
      const SizedBox(height: 10),
      // Every answer stays up, one row each: the answer, whose fake (or the truth), who picked it.
      Expanded(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < b.shown.length; i++) _row(i, b.shown[i], i == last),
        ]),
      ),
      if (b.points != null)
        Wrap(key: const ValueKey('points'), alignment: WrapAlignment.center, spacing: 34, children: [
          for (final p in b.players)
            if ((b.points![p.id] ?? 0) > 0)
              Row(mainAxisSize: MainAxisSize.min, children: [
                _face(p, 48),
                const SizedBox(width: 8),
                Text('${p.name} +${kolikoNum(b.points![p.id]!.toDouble())}', style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w800, color: _green)),
              ]),
        ]),
    ]);
  }

  Widget _row(int i, BlefCard c, bool newest) {
    final color = c.isTruth ? _green : _red;
    return Container(
      key: ValueKey('card-$i-${c.isTruth ? 'truth' : 'fake'}'),
      height: 74,
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: color.withValues(alpha: newest ? 0.3 : 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color, width: newest ? 5 : 2),
      ),
      child: Row(children: [
        Expanded(flex: 9, child: Text(c.text, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w800, color: tvText))),
        Expanded(flex: 6, child: Text(c.isTruth ? Strings.blefTruth : Strings.blefAuthor(c.writers.map((p) => p.name).join(', ')), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 40, fontWeight: FontWeight.w700, color: color))),
        Expanded(
          flex: 8,
          child: Row(children: [
            for (final p in c.pickers.take(4)) Padding(padding: const EdgeInsets.only(right: 4), child: _face(p, 44)),
            Expanded(child: _names(c.pickers)),
          ]),
        ),
      ]),
    );
  }
}

/// [first], then [then] halfway through the final hold.
class _Later extends StatefulWidget {
  const _Later({required this.first, required this.then});
  final Widget first, then;

  @override
  State<_Later> createState() => _LaterState();
}

class _LaterState extends State<_Later> {
  late final Timer _timer = Timer(BlefMatch.finalHold ~/ 2, () => setState(() => _done = true));
  var _done = false;

  @override
  void initState() {
    super.initState();
    _timer; // starts it
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _done ? widget.then : widget.first;
}
