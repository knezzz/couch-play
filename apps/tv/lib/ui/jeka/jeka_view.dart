import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/material.dart';

import '../../session/jeka_match.dart';
import 'jeka_screen.dart';

/// Jeka on the TV: turns the running [JekaMatch] into the board.
///
/// PRIVACY: reads only the match's public getters. The word comes from `reveal` only (null until the guess
/// step is over); clue texts from `clues` (survivors, no authors, from the guess step) or `reveal`. Before that
/// the board knows only who has written and how many.
class JekaView extends StatefulWidget {
  const JekaView({required this.match, required this.players, super.key});
  final JekaMatch match;
  final List<PlayerInfo> players;

  @override
  State<JekaView> createState() => _JekaViewState();
}

class _JekaViewState extends State<JekaView> {
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.match;
    PlayerInfo? info(int id) => widget.players.where((p) => p.id == id).firstOrNull;
    final guesser = info(m.guesserId);
    final rev = m.reveal;
    final stage = switch (m.stage) {
      JekaStageTv.clue => JekaStageView.write,
      JekaStageTv.cross => JekaStageView.check,
      JekaStageTv.guess => JekaStageView.guess,
      JekaStageTv.reveal => JekaStageView.reveal,
      JekaStageTv.over => null,
    };
    if (stage == null || guesser == null || (stage == JekaStageView.reveal && rev == null)) return const SizedBox.shrink();
    return JekaScreen(JekaBoard(
      stage: stage,
      number: m.number,
      total: m.total,
      guesser: guesser,
      players: [for (final p in widget.players) if (m.ids.contains(p.id)) p],
      totals: m.totals,
      seconds: switch (stage) {
        JekaStageView.write => JekaGame.clueSeconds,
        JekaStageView.check => JekaGame.crossSeconds,
        _ => JekaGame.guessSeconds,
      },
      secondsLeft: m.secondsLeft,
      answered: m.written,
      clueCount: m.survivorCount,
      host: info(m.checkerId),
      clues: m.clues,
      reveal: rev == null
          ? null
          : JekaRevealData(
              word: rev.word,
              guess: rev.guess,
              right: rev.right,
              guesserPoints: rev.right ? 2 : 0,
              entries: [
                for (final c in rev.clues)
                  if (info(c.$1) case final a?) JekaEntryView(a, c.$2, !rev.survivors.contains(c.$1), rev.right && rev.survivors.contains(c.$1) ? 1 : 0),
              ],
            ),
    ));
  }
}
