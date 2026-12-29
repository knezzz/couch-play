import 'package:core/core.dart';
import 'package:flutter/material.dart';

import '../../strings.dart';

/// One player of the match: a name for the strip or the winner banner.
class StripName {
  const StripName({required this.name, required this.colorIndex, required this.alive, this.character = '', this.points, this.place});
  final String name, character;
  final int colorIndex;
  final bool alive;

  /// The winner screen's rows: points made in the round, and the place (equal points share one).
  final int? points, place;
}

/// The names under the Curve field in their line colours (Task 52). Names only, no scores. A
/// crashed player keeps place and colour, dimmed, with a small x before the name. It is built
/// when a round starts and on each crash, never per frame.
class NameStrip extends StatelessWidget {
  const NameStrip({required this.names, this.address, super.key});
  final List<StripName> names;

  /// The join address (board UiJoinCornerCurve: a QR would not scan from the couch), the last item of
  /// the last line, so it scales with the names and never covers the field or a name.
  final String? address;

  @override
  Widget build(BuildContext context) {
    // Material so the text never falls back to the yellow-underlined default.
    return Material(
      type: MaterialType.transparency,
      // 44 px and whole names while they fit; 8 long names scale the whole line down a little
      // instead of cutting names (a cut name is not the player's name any more).
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Center(
        // Over 8, two lines (the band under the field holds both) rather than half-size names.
        child: names.length > 8
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [_line(0, (names.length + 1) ~/ 2), _line((names.length + 1) ~/ 2, names.length)],
              )
            : _line(0, names.length),
        ),
      ),
    );
  }

  Widget _line(int from, int to) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = from; i < to; i++) ...[
              if (i > from) const SizedBox(width: 28),
              Opacity(
                key: ValueKey('strip-${names[i].colorIndex}'),
                opacity: names[i].alive ? 1 : 0.35,
                child: Text(
                  names[i].alive ? names[i].name : '× ${names[i].name}',
                  maxLines: 1,
                  style: TextStyle(fontSize: 44, height: 1.15, fontWeight: FontWeight.w700, color: playerColors[names[i].colorIndex % playerColors.length]),
                ),
              ),
            ],
            if (address != null && to == names.length) ...[
              const SizedBox(width: 48),
              Text('${Strings.joinCornerCurve} $address',
                  maxLines: 1, style: const TextStyle(fontSize: 32, height: 1.15, color: Color(0xFFA9A9BC))),
            ],
          ],
        ),
      );
}
