import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/material.dart';

import '../../session/fora_match.dart';
import 'fora_screen.dart';

/// Fora on the TV: turns the running [ForaMatch] into the board.
///
/// PRIVACY: reads only the match's public getters. Answers have no names in [ForaMatch.ballot]; names and
/// voters come only from `reveal`, null until the votes are in. While writing it knows only who has answered.
class ForaView extends StatefulWidget {
  const ForaView({required this.match, required this.players, super.key});
  final ForaMatch match;
  final List<PlayerInfo> players;

  @override
  State<ForaView> createState() => _ForaViewState();
}

class _ForaViewState extends State<ForaView> {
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
    final inGame = [for (final p in widget.players) if (m.ids.contains(p.id)) p];
    final rev = m.reveal;
    final stage = switch (m.stage) {
      ForaStageTv.write => ForaStageView.write,
      ForaStageTv.vote => ForaStageView.vote,
      ForaStageTv.reveal => ForaStageView.reveal,
      ForaStageTv.over => null,
    };
    if (stage == null) return const SizedBox.shrink();
    return ForaScreen(ForaBoard(
      stage: stage,
      round: m.round,
      rounds: m.rounds,
      pair: m.pair,
      pairs: m.pairs,
      prompt: m.prompt,
      players: inGame,
      totals: m.totals,
      seconds: stage == ForaStageView.write ? ForaGame.writeSeconds : ForaGame.voteSeconds,
      secondsLeft: m.secondsLeft,
      answered: m.answered,
      voters: m.voters,
      voted: m.voted,
      ballot: m.ballot,
      group: [for (final id in m.group) if (info(id) case final p?) p],
      entries: [
        if (rev != null)
          for (final e in rev.entries)
            if (info(e.authorId) case final a?) ForaEntryView(a, e.text, [for (final v in e.voters) if (info(v) case final p?) p], e.points, e.bonus),
      ],
    ));
  }
}
