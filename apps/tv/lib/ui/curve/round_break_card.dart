import 'dart:async';

import 'package:flutter/material.dart';

import '../../strings.dart';
import '../progress_bar.dart';
import '../tv_theme.dart';

/// One player's line on the card.
class BreakPlayer {
  const BreakPlayer({required this.name, required this.colorIndex, required this.score, this.character = ''});
  final String name;
  final int colorIndex;
  final String character;
  final int score;
}

/// What the TV shows for a few seconds after each Curve or Sumo round, before the next countdown
/// (Task 37: no bar during play; Task 73 UiProgress): the target and every player's face at their score
/// on one bar. [remaining] is the time until the next round, read
/// every quarter second.
class RoundBreakCard extends StatefulWidget {
  const RoundBreakCard({required this.round, required this.target, required this.players, required this.remaining, this.tiedAtTop = false, super.key});
  final int round, target;

  /// Two or more passed the target with the same top score: play goes on, and the room is told why.
  final bool tiedAtTop;
  final List<BreakPlayer> players;
  final Duration Function() remaining;

  @override
  State<RoundBreakCard> createState() => _RoundBreakCardState();
}

class _RoundBreakCardState extends State<RoundBreakCard> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final seconds = (widget.remaining().inMilliseconds / 1000).ceil().clamp(0, 99);
    // UiProgress is this screen: the title, the target, one bar along the bottom with every player at their score
    // (the same score stacks), the countdown under it. Material so the text never falls back to the yellow-underlined
    // default (no Scaffold above in tests).
    return Material(
      type: MaterialType.transparency,
      child: Container(
        color: tvBg,
        child: FittedBox(
          fit: BoxFit.contain,
          child: SizedBox(
            key: const ValueKey('round-break'),
            width: 1920,
            height: 1080,
            child: Stack(children: [
              Positioned(
                left: 96,
                right: 96,
                top: 64,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // The title never truncates: it scales down if it must.
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(Strings.curveBreakTitle(widget.round), key: const ValueKey('break-title'), maxLines: 1, style: const TextStyle(fontSize: 72, fontWeight: FontWeight.w900, color: tvText)),
                    ),
                    Text(Strings.curveBreakTarget(widget.target), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 40, color: tvMuted)),
                    if (widget.tiedAtTop)
                      const Text(Strings.curveTopTie, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 40, fontWeight: FontWeight.w700, color: tvText)),
                  ],
                ),
              ),
              Positioned(
                left: 96,
                right: 96,
                bottom: 300,
                child: ProgressBar(
                  height: 500,
                  target: widget.target,
                  entries: [for (final p in widget.players) ProgressEntry(colorIndex: p.colorIndex, score: p.score, character: p.character)],
                ),
              ),
              Positioned(left: 96, bottom: 64, child: Text(Strings.curveBreakNext(seconds), style: const TextStyle(fontSize: 40, color: tvMuted))),
            ]),
          ),
        ),
      ),
    );
  }
}
