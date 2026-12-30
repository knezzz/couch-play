import 'package:core/core.dart';
import 'package:flutter/material.dart';

import 'tv_theme.dart';

/// The bottom strip of a waiting step: a label, one face per player (bright with a tick once they have sent, dim until
/// then) and a note. Label and note stay 40 px whatever the crowd; only the faces shrink to fit what is left.
/// [keyPrefix] names each face's key (`<prefix>-<id>-yes|no`).
class StatusStrip extends StatelessWidget {
  const StatusStrip({super.key, required this.label, required this.players, required this.done, required this.note, required this.keyPrefix});
  final String label, note, keyPrefix;
  final List<PlayerInfo> players;
  final Set<int> done;

  static const _text = TextStyle(fontSize: 40, color: tvMuted);

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 56,
        child: Row(children: [
          Text('$label ', style: _text),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(children: [
                for (final p in players)
                  Padding(
                    padding: const EdgeInsets.only(right: 22),
                    child: Opacity(
                      key: ValueKey('$keyPrefix-${p.id}-${done.contains(p.id) ? 'yes' : 'no'}'),
                      opacity: done.contains(p.id) ? 1 : 0.4,
                      child: Stack(clipBehavior: Clip.none, children: [
                        PlayerDot(playerColors[p.colorIndex % playerColors.length], size: 56, character: p.character),
                        if (done.contains(p.id)) const Positioned(right: -6, bottom: -6, child: Icon(Icons.check_circle, size: 28, color: Color(0xFF2ECC71))),
                      ]),
                    ),
                  ),
              ]),
            ),
          ),
          const SizedBox(width: 24),
          Text(note, style: _text),
        ]),
      );
}
