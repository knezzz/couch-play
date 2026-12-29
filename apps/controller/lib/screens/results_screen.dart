import 'package:core/core.dart';
import 'package:flutter/material.dart';

import '../strings.dart';

/// Plain results for this phone. Task 7 polishes it.
class ResultsScreen extends StatelessWidget {
  const ResultsScreen(this.placements, this.myId, {this.awards = const [], this.names = const {}, super.key});
  final List<Placement> placements;
  final int myId;

  /// The game's awards (up to 3) and the names to draw them with; an award for an unknown player is skipped.
  final List<Award> awards;
  final Map<int, String> names;

  @override
  Widget build(BuildContext context) {
    final mine = placements.where((p) => p.playerId == myId).firstOrNull;
    final shown = [for (final a in awards.take(3)) if (names.containsKey(a.playerId)) a];
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: mine == null
              ? const Text(Strings.gameOver, style: TextStyle(fontSize: 32))
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      Strings.placed(mine.place),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      Strings.sessionPoints(mine.sessionPoints),
                      style: const TextStyle(fontSize: 28),
                    ),
                    if (shown.isNotEmpty) ...[
                      const SizedBox(height: 28),
                      const Text(Strings.awards, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                      for (final a in shown)
                        Padding(
                          key: ValueKey('award-${a.id}'),
                          padding: const EdgeInsets.only(top: 12),
                          child: Column(children: [
                            Text('${a.name} · ${names[a.playerId]}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                            Text(a.reason, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, color: Color(0xFFA9A9BC))),
                          ]),
                        ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}
