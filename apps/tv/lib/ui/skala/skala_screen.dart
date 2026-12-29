import 'package:core/core.dart';
import 'package:flutter/material.dart';

import '../postotak/postotak_screen.dart' show scoreCards;
import '../join_corner.dart';
import '../tv_theme.dart';

const _cold = Color(0xFF22B8F0), _hot = Color(0xFFFF4D6D);
const _z5 = Color(0xFF2ECC71), _z10 = Color(0xFFF5E94B), _z15 = Color(0xFFFFB020);
const _barW = 1728.0;

/// Croatian texts of the Skala TV screens (own file: the shared strings file stays untouched).
class SkalaText {
  static const title = 'Skala';
  static String round(int n, int total) => 'Runda $n od $total';
  static const gives = 'Daje trag:';
  static String clueFrom(String name) => 'Trag: $name';
  static String typing(String name) => '$name smišlja trag…';
  static const sentLabel = 'Poslano:';
  static const hidden = 'gdje je tko stavio, ne vidi se';
  static String quoted(String clue) => '„$clue“';
  static const noClue = 'Trag nije stigao';
  static const z5 = '±5 · 3 boda';
  static const z10 = '±10 · 2';
  static const z15 = '±15 · 1';
}

/// One guesser at the reveal. [guess] null: nothing sent.
class SkalaRow {
  const SkalaRow(this.player, this.guess, this.points);
  final PlayerInfo player;
  final int? guess;
  final int points;
}

/// The reveal's data: the target only ever lives here.
class SkalaRevealData {
  const SkalaRevealData({required this.target, required this.giverPoints, required this.rows});
  final int target, giverPoints;
  final List<SkalaRow> rows;
}

/// What the TV needs of one Skala round, as plain data. PRIVACY: the target is in [reveal] only, and the
/// guesses likewise; during the round [answered] says who has sent, never where.
class SkalaBoard {
  const SkalaBoard({
    required this.number,
    required this.total,
    required this.giver,
    required this.left,
    required this.right,
    required this.clue,
    required this.players,
    required this.totals,
    required this.seconds,
    required this.secondsLeft,
    this.answered = const {},
    this.reveal,
  });
  final int number, total, seconds, secondsLeft;
  final PlayerInfo giver;
  final String left, right;

  /// Empty while the giver is still typing.
  final String clue;
  final List<PlayerInfo> players;
  final Map<int, int> totals;
  final Set<int> answered;
  final SkalaRevealData? reveal;
}

/// Skala on the TV: the scale and the clue, who has sent, then every guess and the target zone on the bar.
class SkalaScreen extends StatelessWidget {
  const SkalaScreen(this.b, {super.key});
  final SkalaBoard b;

  Widget _face(PlayerInfo p, double size) => PlayerDot(playerColors[p.colorIndex % playerColors.length], size: size, character: p.character);

  @override
  Widget build(BuildContext context) => TvCanvas(
        child: Material(
          type: MaterialType.transparency,
          child: Container(
            color: tvBg,
            padding: const EdgeInsets.fromLTRB(96, 64, 96, 48),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _header(),
              Expanded(child: b.reveal != null ? _reveal(b.reveal!) : _round()),
              if (b.reveal != null) _cards(b.reveal!) else if (b.clue.isNotEmpty) _sent(),
            ]),
          ),
        ),
      );

  Widget _header() => SizedBox(
        height: 96,
        child: Row(children: [
          const Text(SkalaText.title, style: TextStyle(fontSize: 44, fontWeight: FontWeight.w900, color: tvText)),
          const SizedBox(width: 28),
          Text(SkalaText.round(b.number, b.total), style: const TextStyle(fontSize: 40, color: tvMuted)),
          const SizedBox(width: 40),
          _face(b.giver, 64),
          const SizedBox(width: 14),
          const Text('${SkalaText.gives} ', style: TextStyle(fontSize: 40, color: tvMuted)),
          Expanded(child: Align(alignment: Alignment.centerLeft, child: Text(b.giver.name, key: const ValueKey('giver-name'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700, color: tvText)))),
          // The address over the clock at 40 px (~620 px wide); the name ellipsizes first.
          SizedBox(
            width: 640,
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const JoinLine(),
              if (b.reveal == null)
                Row(children: [
                  Container(
                    width: 360,
                    height: 12,
                    decoration: BoxDecoration(color: tvRaised, borderRadius: BorderRadius.circular(999)),
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(widthFactor: (b.secondsLeft / b.seconds).clamp(0.0, 1.0), child: Container(decoration: BoxDecoration(color: tvAccent, borderRadius: BorderRadius.circular(999)))),
                  ),
                  const SizedBox(width: 20),
                  SizedBox(width: 110, child: Text('${b.secondsLeft} s', key: const ValueKey('seconds'), style: const TextStyle(fontSize: 40, height: 1, fontWeight: FontWeight.w700, color: tvText))),
                ]),
            ]),
          ),
        ]),
      );

  Widget _ends() => Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Flexible(child: Text(b.left, key: const ValueKey('left'), style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w900, color: _cold))),
        const SizedBox(width: 24),
        Flexible(child: Text(b.right, key: const ValueKey('right'), textAlign: TextAlign.right, style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w900, color: _hot))),
      ]);

  static const _ramp = DecoratedBox(
    decoration: BoxDecoration(gradient: LinearGradient(colors: [_cold, Color(0xFFF4F4F8), _hot]), borderRadius: BorderRadius.all(Radius.circular(999))),
  );

  Widget _round() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SizedBox(height: 90),
        _ends(),
        const SizedBox(height: 4),
        const SizedBox(width: _barW, height: 140, child: Stack(children: [Positioned(left: 0, right: 0, top: 60, height: 40, child: _ramp)])),
        const SizedBox(height: 36),
        Expanded(
          child: SizedBox(
            width: _barW,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (b.clue.isEmpty)
                  Text(SkalaText.typing(b.giver.name), key: const ValueKey('typing'), style: const TextStyle(fontSize: 72, fontWeight: FontWeight.w900, color: tvMuted))
                else ...[
                  Text(SkalaText.clueFrom(b.giver.name), style: const TextStyle(fontSize: 40, color: tvMuted)),
                  Text(SkalaText.quoted(b.clue), key: const ValueKey('clue'), style: const TextStyle(fontSize: 120, fontWeight: FontWeight.w900, letterSpacing: -2, color: tvText)),
                ],
              ]),
            ),
          ),
        ),
      ]);

  Widget _sent() => SizedBox(
        height: 56,
        child: Row(children: [
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(children: [
                const Text('${SkalaText.sentLabel} ', style: TextStyle(fontSize: 40, color: tvMuted)),
                for (final p in b.players)
                  if (p.id != b.giver.id)
                    Padding(
                      padding: const EdgeInsets.only(right: 28),
                      child: Opacity(
                        key: ValueKey('sent-${p.id}-${b.answered.contains(p.id) ? 'yes' : 'no'}'),
                        opacity: b.answered.contains(p.id) ? 1 : 0.4,
                        child: Row(mainAxisSize: MainAxisSize.min, children: [_face(p, 56), const SizedBox(width: 8), Text(b.answered.contains(p.id) ? '✓' : '…', style: const TextStyle(fontSize: 40, color: tvText))]),
                      ),
                    ),
              ]),
            ),
          ),
          const SizedBox(width: 24),
          const Text(SkalaText.hidden, style: TextStyle(fontSize: 40, color: tvMuted)),
        ]),
      );

  Widget _zone(int target, int half, Color c, double opacity) {
    final lo = (target - half).clamp(0, 100), hi = (target + half).clamp(0, 100);
    return Positioned(left: lo / 100 * _barW, width: (hi - lo) / 100 * _barW, top: 48, height: 64, child: Opacity(opacity: opacity, child: DecoratedBox(decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(16)))));
  }

  /// Faces at their guesses; two within 80 px of each other go to the next lane up, so none hides another.
  List<Widget> _faces(List<SkalaRow> rows, double slide) {
    final guessed = [for (final r in rows) if (r.guess != null) r]..sort((x, y) => x.guess!.compareTo(y.guess!));
    final laneEnd = <double>[];
    final out = <Widget>[];
    for (final r in guessed) {
      final x = r.guess! / 100 * _barW;
      var lane = laneEnd.indexWhere((e) => x - e >= 80);
      if (lane < 0) {
        lane = laneEnd.length;
        laneEnd.add(x);
      } else {
        laneEnd[lane] = x;
      }
      out.add(Positioned(key: ValueKey('guess-${r.player.id}'), left: x * slide - 36, top: -30.0 - lane * 80, child: Opacity(opacity: slide, child: _face(r.player, 72))));
    }
    return out;
  }

  Widget _reveal(SkalaRevealData r) => _RevealAnim(builder: (t) => _revealBody(r, t));

  /// [t] 0..1: the faces slide onto the bar first (0-0.5), then the target zone and line fade in (0.6-0.9).
  Widget _revealBody(SkalaRevealData r, double t) {
    final lanes = r.rows.length > 12 ? 4 : 3;
    final zoneIn = ((t - 0.6) / 0.3).clamp(0.0, 1.0);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(height: 40.0 + lanes * 70),
      SizedBox(
        width: _barW,
        height: 140,
        child: Stack(clipBehavior: Clip.none, children: [
          const Positioned(left: 0, right: 0, top: 60, height: 40, child: _ramp),
          _zone(r.target, 15, _z15, 0.55 * zoneIn),
          _zone(r.target, 10, _z10, 0.65 * zoneIn),
          _zone(r.target, 5, _z5, 0.85 * zoneIn),
          Positioned(key: const ValueKey('target'), left: r.target / 100 * _barW - 3, top: 30, width: 6, height: 110, child: Opacity(opacity: zoneIn, child: const ColoredBox(color: tvBg))),
          ..._faces(r.rows, Curves.easeOutCubic.transform((t / 0.5).clamp(0.0, 1.0))),
        ]),
      ),
      _ends(),
      const SizedBox(height: 26),
      Row(children: [
        _legend(_z5, SkalaText.z5),
        const SizedBox(width: 30),
        _legend(_z10, SkalaText.z10),
        const SizedBox(width: 30),
        _legend(_z15, SkalaText.z15),
        const Spacer(),
        Flexible(child: Text(b.clue.isEmpty ? SkalaText.noClue : SkalaText.clueFrom(SkalaText.quoted(b.clue)), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 40, color: tvMuted))),
      ]),
    ]);
  }

  Widget _legend(Color c, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
        Text('■ ', style: TextStyle(fontSize: 40, fontWeight: FontWeight.w700, color: c)),
        Text(t, style: const TextStyle(fontSize: 40, color: tvMuted)),
      ]);

  Widget _cards(SkalaRevealData r) => scoreCards(players: b.players, totals: b.totals, points: {b.giver.id: r.giverPoints, for (final x in r.rows) x.player.id: x.points});
}

/// Runs 0 -> 1 once over 2.4 s (then stops); with animations off it starts at 1.
class _RevealAnim extends StatefulWidget {
  const _RevealAnim({required this.builder});
  final Widget Function(double t) builder;

  @override
  State<_RevealAnim> createState() => _RevealAnimState();
}

class _RevealAnimState extends State<_RevealAnim> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: _c, builder: (_, _) => widget.builder(_c.value));
}
