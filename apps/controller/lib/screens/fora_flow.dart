import 'package:core/core.dart';
import 'package:flutter/material.dart';

import '../connection.dart';
import 'fora_screens.dart';

/// What the TV last told this phone during a Fora game.
class ForaInbox {
  ForaWrite? write;
  ForaBallot? ballot;
  ForaResult? result;

  void on(Message m) {
    switch (m) {
      case ForaWrite():
        write = m;
        ballot = null;
        result = null;
      case ForaBallot():
        ballot = m;
        result = null;
      case ForaResult():
        result = m;
      default:
    }
  }
}

/// The phone's Fora screens: write an answer, vote (or wait when it is your pair), the result after the names.
class ForaFlow extends StatelessWidget {
  const ForaFlow(this.conn, this.lobby, this.myId, this.inbox, {super.key});
  final Connection conn;
  final LobbyState lobby;
  final int myId;
  final ForaInbox inbox;

  @override
  Widget build(BuildContext context) {
    final w = inbox.write, b = inbox.ballot, r = inbox.result;
    final me = lobby.players.where((p) => p.id == myId).firstOrNull;
    PlayerInfo? info(int id) => lobby.players.where((p) => p.id == id).firstOrNull;
    if (me == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (r != null && b != null) {
      return ForaRevealScreen(
        key: ValueKey('fora-result-${b.prompt}-${b.answers.join('|')}'),
        me: me,
        score: r.total,
        entries: [
          for (var i = 0; i < b.answers.length; i++)
            ForaRevealEntry(b.answers[i], i < r.authors.length ? info(r.authors[i])?.name ?? '' : '', i < r.scores.length ? r.scores[i] : 0, i == r.bonus),
        ],
        myVote: b.picked,
        standings: [for (final x in r.standings) if (info(x[0]) case final p?) (p, x[1])],
      );
    }
    if (b != null) {
      if (!b.canVote) return ForaInPairScreen(key: ValueKey('fora-pair-${b.prompt}'), me: me);
      return ForaVoteScreen(
        key: ValueKey('fora-vote-${b.prompt}-${b.answers.join('|')}'),
        me: me,
        prompt: b.prompt,
        options: b.answers,
        seconds: b.seconds,
        voted: b.picked != null,
        onVote: (i) => conn.send(ForaVote(i)),
      );
    }
    if (w == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return ForaWriteScreen(
      key: ValueKey('fora-write-${w.round}-${w.prompt}'),
      me: me,
      prompt: w.prompt,
      seconds: w.seconds,
      sent: w.sent != null,
      onSend: (t) => conn.send(ForaAnswer(t)),
    );
  }
}
