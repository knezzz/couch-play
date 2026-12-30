import 'package:core/core.dart';
import 'package:flutter/material.dart';

import '../connection.dart';
import 'jeka_screens.dart';

/// What the TV last told this phone during a Jeka game.
class JekaInbox {
  JekaWrite? write;
  JekaCheck? check;
  JekaGuessAsk? guess;
  JekaResult? result;

  void on(Message m) {
    switch (m) {
      case JekaWrite():
        write = m;
        check = guess = result = null;
      case JekaCheck():
        check = m;
        guess = result = null;
      case JekaGuessAsk():
        guess = m;
        result = null;
      case JekaResult():
        result = m;
      default:
    }
  }
}

/// The phone's Jeka screens: the guesser waits then guesses, the others write a clue (the checker also crosses look-alikes).
class JekaFlow extends StatelessWidget {
  const JekaFlow(this.conn, this.lobby, this.myId, this.inbox, {super.key});
  final Connection conn;
  final LobbyState lobby;
  final int myId;
  final JekaInbox inbox;

  @override
  Widget build(BuildContext context) {
    final w = inbox.write, c = inbox.check, g = inbox.guess, r = inbox.result;
    final me = lobby.players.where((p) => p.id == myId).firstOrNull;
    if (me == null || w == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final tag = '${w.number}';
    if (r != null) {
      return JekaResultScreen(key: ValueKey('jeka-result-$tag'), me: me, word: r.word, guess: r.guess, right: r.right, points: r.points, total: r.total);
    }
    if (g != null) {
      if (g.canGuess) {
        return JekaGuessScreen(key: ValueKey('jeka-guess-$tag'), me: me, seconds: g.seconds, sent: g.sent != null, onSend: (t) => conn.send(JekaGuess(t)));
      }
      return JekaGuesserWaitScreen(key: ValueKey('jeka-look-$tag'), me: me, title: JekaStrings.watchTv, note: JekaStrings.lookAtTv);
    }
    if (c != null) {
      if (c.canCheck) {
        return JekaHostScreen(key: ValueKey('jeka-check-$tag'), me: me, clues: c.clues, seconds: c.seconds, onCross: (a, b) => conn.send(JekaCross(a, b)), onDone: () => conn.send(const JekaDone()));
      }
      // The guesser keeps "Ti pogađaš"; writers who are done watch the TV.
      return JekaGuesserWaitScreen(key: ValueKey('jeka-wait-$tag'), me: me, title: w.guesserId == myId ? JekaStrings.youGuess : JekaStrings.watchTv, note: JekaStrings.hostChecking);
    }
    if (w.guesserId == myId) return JekaGuesserWaitScreen(key: ValueKey('jeka-guesser-$tag'), me: me);
    final guesserName = lobby.players.where((p) => p.id == w.guesserId).firstOrNull?.name ?? '';
    return JekaWriteScreen(
      key: ValueKey('jeka-write-$tag'),
      me: me,
      word: w.word ?? '',
      guesserName: guesserName,
      seconds: w.seconds,
      sent: w.sent != null,
      onSend: (t) => conn.send(JekaClue(t)),
    );
  }
}
