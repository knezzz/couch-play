import 'package:core/core.dart';
import 'package:flutter/material.dart';

import '../connection.dart';
import '../strings.dart';
import 'postotak_screens.dart';

/// What the TV last told this phone during a Postotak game.
class PostotakInbox {
  PostotakAsk? ask;
  PostotakResult? result;

  void on(Message m) {
    switch (m) {
      case PostotakAsk():
        ask = m;
        result = null;
      case PostotakResult():
        result = m;
      default:
    }
  }
}

/// The phone's Postotak screens: the slider for the setter, Više/Manje for the others, the result after the reveal.
class PostotakFlow extends StatelessWidget {
  const PostotakFlow(this.conn, this.lobby, this.myId, this.inbox, {super.key});
  final Connection conn;
  final LobbyState lobby;
  final int myId;
  final PostotakInbox inbox;

  @override
  Widget build(BuildContext context) {
    final a = inbox.ask, r = inbox.result;
    final me = lobby.players.where((p) => p.id == myId).firstOrNull;
    PlayerInfo? info(int id) => lobby.players.where((p) => p.id == id).firstOrNull;
    if (a == null || me == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (r != null) {
      return PostotakResultScreen(
        key: ValueKey('postotak-result-${a.number}'),
        me: me,
        percent: r.percent,
        setterName: info(r.setterId)?.name ?? '',
        isSetter: r.setterId == myId,
        said: r.said,
        mine: r.mine,
        points: r.points,
        total: r.total,
        next: r.next,
        standings: [for (final x in r.standings) if (info(x[0]) case final p?) (p, x[1])],
      );
    }
    final subline = '${a.source.isEmpty ? a.who : a.source}, ${a.year}';
    if (a.setterId == myId) {
      return PostotakSetterScreen(
        key: ValueKey('postotak-set-${a.number}'),
        me: me,
        question: a.q,
        subline: subline,
        seconds: a.seconds,
        sent: a.said != null,
        onSend: (v) => conn.send(PostotakSet(v)),
      );
    }
    if (a.said == null) return const Scaffold(body: Center(child: Text(Strings.waitTv, style: TextStyle(fontSize: 24))));
    return PostotakGuessScreen(
      key: ValueKey('postotak-guess-${a.number}'),
      me: me,
      question: a.q,
      setterName: info(a.setterId)?.name ?? '',
      said: a.said!,
      seconds: a.seconds,
      mine: a.mine,
      onGuess: (h) => conn.send(PostotakGuess(h)),
    );
  }
}
