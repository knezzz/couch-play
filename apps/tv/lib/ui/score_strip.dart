import 'package:core/core.dart';
import 'package:flutter/material.dart';

import 'tv_theme.dart';

/// Board UiScoreStrip / UiScoreStrip16: a strip of player tiles along the bottom of a scoring reveal.
/// Each tile has the player's character (with their shape), name and score; a "+N" chip shows for [chipSeconds]
/// for those who scored, then fades. Up to 4 players: everyone, one row of big tiles, the chip above the tile.
/// 5 to 8: everyone, two compact rows of up to 4 (long names stay whole), the chip on the tile's corner.
/// From 9 players only the scorers are shown (names 40 px, no face), rows of up to 6.
class ScoreStrip extends StatefulWidget {
  const ScoreStrip({required this.players, required this.totals, required this.points, this.chipSeconds = 3, super.key});

  final List<PlayerInfo> players;
  final Map<int, int> totals;

  /// What each player scored just now (missing or 0 = nothing).
  final Map<int, int> points;
  final int chipSeconds;

  @override
  State<ScoreStrip> createState() => _ScoreStripState();
}

class _ScoreStripState extends State<ScoreStrip> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Duration(seconds: widget.chipSeconds))..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  bool get _scorersOnly => widget.players.length > 8;
  bool get _compact => !_scorersOnly && widget.players.length > 4;
  int _won(PlayerInfo p) => widget.points[p.id] ?? 0;

  /// Visible for the first 70% of the time, fading out over the rest.
  late final Animation<double> _fade = TweenSequence<double>([
    TweenSequenceItem(tween: ConstantTween(1.0), weight: 70),
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 30),
  ]).animate(_c);

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final p in widget.players)
        if (!_scorersOnly || _won(p) > 0) p,
    ];
    if (shown.isEmpty) return const SizedBox.shrink(key: ValueKey('score-strip'));
    // Scorers only (9+): rows of up to 6, evenly filled; else rows of 4.
    final perRow = _scorersOnly ? 6 : 4;
    final lines = (shown.length + perRow - 1) ~/ perRow;
    final each = (shown.length + lines - 1) ~/ lines;
    final rows = [for (var i = 0; i < shown.length; i += each) shown.sublist(i, i + each > shown.length ? shown.length : i + each)];
    return Column(
      key: const ValueKey('score-strip'),
      mainAxisSize: MainAxisSize.min,
      children: [
        // The corner chips of the compact rows hang over the tiles' top edge.
        if (_compact) const SizedBox(height: 14),
        for (final row in rows)
          Padding(
            padding: EdgeInsets.only(top: rows.length > 1 && row != rows.first ? 8 : 0),
            child: Row(
              children: [
                for (final p in row) ...[
                  if (p != row.first) const SizedBox(width: 12),
                  Expanded(child: _scorersOnly ? _inline(p) : _compact ? _small(p) : _tile(p)),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Color _color(PlayerInfo p) => playerColors[p.colorIndex % playerColors.length];

  Widget _chip(PlayerInfo p, double fontSize) => FadeTransition(
        opacity: _fade,
        child: Container(
          key: ValueKey('strip-chip-${p.id}'),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          decoration: BoxDecoration(color: const Color(0xFF2ECC71), borderRadius: BorderRadius.circular(999)),
          child: Text('+${_won(p)}', style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w900, height: 1.1, color: tvInk)),
        ),
      );

  /// Up to 8 players: the chip above, then the face, the name and the total.
  Widget _tile(PlayerInfo p) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(height: 34, child: _won(p) > 0 ? Align(alignment: Alignment.bottomCenter, child: _chip(p, 30)) : null),
          const SizedBox(height: 4),
          Container(
            key: ValueKey('strip-tile-${p.id}'),
            height: 84,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(color: tvSurface, borderRadius: BorderRadius.circular(24)),
            child: Row(
              children: [
                PlayerDot(_color(p), size: 60, character: p.character),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(p.name, maxLines: 1, style: const TextStyle(fontSize: 30, height: 1.1, color: tvText))),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(grouped(widget.totals[p.id] ?? 0), maxLines: 1, style: const TextStyle(fontSize: 38, height: 1.1, fontWeight: FontWeight.w900, color: tvText)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      );

  /// 5 to 8 players: face, name and total on one line, the chip on the corner.
  Widget _small(PlayerInfo p) => Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            key: ValueKey('strip-tile-${p.id}'),
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(color: tvSurface, borderRadius: BorderRadius.circular(20)),
            child: Row(
              children: [
                PlayerDot(_color(p), size: 48, character: p.character),
                const SizedBox(width: 10),
                Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(p.name, maxLines: 1, style: const TextStyle(fontSize: 28, height: 1.1, color: tvText)))),
                const SizedBox(width: 10),
                Text(grouped(widget.totals[p.id] ?? 0), maxLines: 1, style: const TextStyle(fontSize: 32, height: 1.1, fontWeight: FontWeight.w900, color: tvText)),
              ],
            ),
          ),
          if (_won(p) > 0) Positioned(top: -14, right: 10, child: _chip(p, 24)),
        ],
      );

  /// From 9 players: one tile per scorer, the chip first, the name at 40 px.
  Widget _inline(PlayerInfo p) => Container(
        key: ValueKey('strip-tile-${p.id}'),
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(color: tvSurface, borderRadius: BorderRadius.circular(16)),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _chip(p, 28),
              const SizedBox(width: 10),
              Text(p.name, maxLines: 1, style: const TextStyle(fontSize: 40, height: 1.1, color: tvText)),
              const SizedBox(width: 12),
              Text(grouped(widget.totals[p.id] ?? 0), maxLines: 1, style: const TextStyle(fontSize: 40, height: 1.1, fontWeight: FontWeight.w900, color: tvText)),
            ],
          ),
        ),
      );
}
