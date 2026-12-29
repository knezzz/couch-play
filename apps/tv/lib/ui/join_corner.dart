import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../session/session.dart' show Phase;
import '../strings.dart';
import 'tv_theme.dart';

/// "192.168.1.5:8080" from the join URL (the lobby shows it the same way).
String joinAddress(String url) => url.replaceFirst('http://', '').replaceFirst(RegExp(r'/$'), '');

/// Whether the corner has room on [phase] with [players] joined. test/join_room_*_test.dart renders every
/// screen under the corner and proves the `true` ones leave play alone. The others have a full-width
/// bottom row, a ring of houses or a long list down there: no room without squeezing play, so the
/// corner stays away; the Quiz is hidden too: at full answer width every state but one covers a tile or a score (a newcomer still sees the address in the lobby and between games).
/// shortcut: whole phases are hidden, not single stages; make room screen by screen and widen this.
bool joinCornerFits(Phase phase, int players) => switch (phase) {
      Phase.uljez || Phase.koliko || Phase.tkobi || Phase.results => players <= 4,
      _ => false,
    };

/// Three award cards (wrapped at 40 px) can reach the corner's place on the results screen: then the corner
/// steps aside and the results footer carries the address line. Awards for players not in the game don't count.
bool joinCornerYieldsToAwards(Phase phase, List<Award> awards, List<PlayerInfo> players) =>
    phase == Phase.results && awards.where((a) => players.any((p) => p.id == a.playerId)).length >= 3;

/// The join address for the header/footer line of a screen that has no room for the corner's QR
/// (PM, 2026-12-29, option 1). main.dart provides it where the corner is not shown; null = no line.
class JoinAddress extends InheritedWidget {
  const JoinAddress({required this.address, required super.child, super.key});
  final String? address;

  static String? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<JoinAddress>()?.address;

  @override
  bool updateShouldNotify(JoinAddress old) => old.address != address;
}

/// "Pridruži se: 192.168.1.5:8080", one muted line to go inside a screen's existing header or footer.
/// Nothing (and no room taken) when there is no address. Scales down rather than wrapping or cutting.
class JoinLine extends StatelessWidget {
  const JoinLine({this.fontSize = 40, this.alignment = Alignment.centerRight, this.width, super.key});
  final double fontSize;

  /// A fixed width for use in a Row that gives no bound; it is only taken when there is an address.
  final double? width;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final a = JoinAddress.of(context);
    if (a == null) return const SizedBox.shrink();
    final line = Align(
      alignment: alignment,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          '${Strings.joinCornerCurve} $a',
          key: const ValueKey('join-line'),
          maxLines: 1,
          style: TextStyle(fontSize: fontSize, height: 1.15, color: const Color(0xFFA9A9BC)),
        ),
      ),
    );
    return width == null ? line : SizedBox(width: width, child: line);
  }
}

/// Board UiJoinCornerQuiz: a small dimmed QR and the address, bottom right, on the game and
/// results screens, so a newcomer can join now and play from the next game. Drawn on the 1920x1080
/// design and scaled with the window; it ignores touches and keys.
class JoinCorner extends StatelessWidget {
  const JoinCorner(this.url, {super.key});
  final String url;

  @override
  Widget build(BuildContext context) {
    final k = MediaQuery.sizeOf(context).width / 1920;
    return Positioned(
      right: 48 * k,
      bottom: 40 * k,
      child: IgnorePointer(
        child: Opacity(
          opacity: 0.9,
          child: Transform.scale(
            scale: k,
            alignment: Alignment.bottomRight,
            child: Container(
              key: const ValueKey('join-corner'),
              padding: const EdgeInsets.fromLTRB(14, 14, 28, 14),
              decoration: BoxDecoration(color: const Color(0xD114141E), borderRadius: BorderRadius.circular(24)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 160,
                    height: 160,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                    child: QrImageView(data: url, padding: EdgeInsets.zero, backgroundColor: Colors.white),
                  ),
                  const SizedBox(width: 20),
                  Material(
                    type: MaterialType.transparency,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(Strings.joinCornerTitle, style: TextStyle(fontSize: 40, fontWeight: FontWeight.w700, color: tvText)),
                        const SizedBox(height: 4),
                        Text(joinAddress(url), maxLines: 1, style: const TextStyle(fontSize: 40, color: tvMuted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
