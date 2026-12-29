import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/material.dart';

import '../../session/postotak_match.dart';
import 'postotak_screen.dart';

/// Postotak on the TV: turns the running [PostotakMatch] into the board.
///
/// PRIVACY: reads only the match's public getters. The true percent comes only from `reveal`, which is
/// null until the reveal; this file never touches the pack or the game.
class PostotakView extends StatefulWidget {
  const PostotakView({required this.match, required this.players, super.key});
  final PostotakMatch match;
  final List<PlayerInfo> players;

  @override
  State<PostotakView> createState() => _PostotakViewState();
}

class _PostotakViewState extends State<PostotakView> {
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
    final setter = info(m.setterId);
    if (setter == null) return const SizedBox.shrink();
    final rev = m.reveal;
    return PostotakScreen(PostotakBoard(
      number: m.number,
      total: m.total,
      question: m.q,
      subline: 'Anketa: ${m.source.isEmpty ? m.who : m.source}, ${m.year}',
      setter: setter,
      players: inGame,
      totals: m.totals,
      seconds: m.stage == PostotakStageTv.set ? PostotakGame.setSeconds : PostotakGame.guessSeconds,
      secondsLeft: m.secondsLeft,
      said: m.said,
      answered: m.answered,
      reveal: rev == null
          ? null
          : PostotakRevealData(
              percent: rev.percent,
              setterPoints: rev.setterPoints,
              rows: [for (final e in rev.entries) if (info(e.id) case final p?) PostotakRow(p, e.higher, e.points)],
            ),
    ));
  }
}
