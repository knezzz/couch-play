import 'package:core/core.dart';
import 'package:flutter/material.dart';

import '../connection.dart';
import '../strings.dart';
import 'skala_screens.dart';

/// What the TV last told this phone during a Skala game.
class SkalaInbox {
  SkalaAsk? ask;
  SkalaResult? result;

  void on(Message m) {
    switch (m) {
      case SkalaAsk():
        ask = m;
        result = null;
      case SkalaResult():
        result = m;
      default:
    }
  }
}

/// The phone's Skala screens: the clue field for the giver, the slider for the others, the result after the reveal.
class SkalaFlow extends StatelessWidget {
  const SkalaFlow(this.conn, this.lobby, this.myId, this.inbox, {super.key});
  final Connection conn;
  final LobbyState lobby;
  final int myId;
  final SkalaInbox inbox;

  @override
  Widget build(BuildContext context) {
    final a = inbox.ask, r = inbox.result;
    final me = lobby.players.where((p) => p.id == myId).firstOrNull;
    if (a == null || me == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (r != null) {
      return SkalaResultScreen(
        key: ValueKey('skala-result-${a.number}'),
        me: me,
        target: r.target,
        clue: r.clue,
        guess: r.guess,
        isGiver: r.giverId == myId,
        points: r.points,
        total: r.total,
      );
    }
    // The giver writes while the clue is empty; everyone else waits for it.
    if (a.giverId == myId && a.target != null) {
      return SkalaGiverScreen(
        key: ValueKey('skala-clue-${a.number}-${a.clue.isEmpty}'),
        me: me,
        left: a.left,
        right: a.right,
        target: a.target!,
        seconds: a.seconds,
        sent: a.clue.isNotEmpty,
        onSend: (c) => conn.send(SkalaClue(c)),
      );
    }
    if (a.clue.isEmpty) return const Scaffold(body: Center(child: Text(Strings.waitTv, style: TextStyle(fontSize: 24))));
    return SkalaGuessScreen(
      key: ValueKey('skala-guess-${a.number}'),
      me: me,
      left: a.left,
      right: a.right,
      seconds: a.seconds,
      sent: a.sent,
      onGuess: (v) => conn.send(SkalaGuess(v)),
    );
  }
}
