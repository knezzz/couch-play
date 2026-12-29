import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/material.dart';

import '../../session/skala_match.dart';
import 'skala_screen.dart';

/// Skala on the TV: turns the running [SkalaMatch] into the board.
///
/// PRIVACY: reads only the match's public getters. The target and the guesses come only from `reveal`,
/// which is null until the reveal; `guessed` is who has sent, never where.
class SkalaView extends StatefulWidget {
  const SkalaView({required this.match, required this.players, super.key});
  final SkalaMatch match;
  final List<PlayerInfo> players;

  @override
  State<SkalaView> createState() => _SkalaViewState();
}

class _SkalaViewState extends State<SkalaView> {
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
    final inGame = [for (final p in widget.players) if (m.totals.containsKey(p.id)) p];
    final giver = info(m.giverId);
    if (giver == null) return const SizedBox.shrink();
    final rev = m.reveal;
    return SkalaScreen(SkalaBoard(
      number: m.number,
      total: m.total,
      giver: giver,
      left: m.left,
      right: m.right,
      clue: m.clue,
      players: inGame,
      totals: m.totals,
      seconds: m.stage == SkalaStageTv.clue ? skalaClueSeconds : skalaGuessSeconds,
      secondsLeft: m.secondsLeft,
      answered: m.guessed,
      reveal: rev == null
          ? null
          : SkalaRevealData(
              target: rev.target,
              giverPoints: rev.giverPoints,
              rows: [for (final e in rev.entries) if (info(e.id) case final p?) SkalaRow(p, e.guess, e.points)],
            ),
    ));
  }
}
