import 'package:core/core.dart';
import 'package:flutter/material.dart';

import 'tv_theme.dart';

/// Board UiScoreStrip / UiScoreStrip16: a strip of player tiles along the bottom of a scoring reveal.
/// Each tile has the player's character (with their shape), name and score; a "+N" chip shows for [chipSeconds]
/// for those who scored, then fades. Every name, total and chip is 40 px (the TV floor), never scaled: a long
/// name is cut with "…". Up to 4 players: everyone, one row of tiles with face, name, and total + chip below it.
/// 5 to 8: the same without the face, two rows of 4. From 9 players only the scorers, chip and name (no
/// total: it does not fit at 40 px), rows of 4.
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

  static const _text = TextStyle(fontSize: 40, height: 1.1, color: tvText);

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
    // Rows of 4, evenly filled.
    const perRow = 4;
    final lines = (shown.length + perRow - 1) ~/ perRow;
    final each = (shown.length + lines - 1) ~/ lines;
    final rows = [for (var i = 0; i < shown.length; i += each) shown.sublist(i, i + each > shown.length ? shown.length : i + each)];
    return Column(
      key: const ValueKey('score-strip'),
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final row in rows)
          Padding(
            padding: EdgeInsets.only(top: row != rows.first ? 8 : 0),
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

  Widget _chip(PlayerInfo p) => FadeTransition(
        opacity: _fade,
        child: Container(
          key: ValueKey('strip-chip-${p.id}'),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: const Color(0xFF2ECC71), borderRadius: BorderRadius.circular(999)),
          child: Text('+${_won(p)}', maxLines: 1, style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w900, height: 1.0, color: tvInk)),
        ),
      );

  /// The name over the total (and the chip beside it), 40 px each.
  Widget _lines(PlayerInfo p, {Color? nameColor}) => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: _text.copyWith(color: nameColor ?? tvText)),
          Row(children: [
            Text(grouped(widget.totals[p.id] ?? 0), maxLines: 1, style: _text.copyWith(fontWeight: FontWeight.w900)),
            if (_won(p) > 0) ...[const SizedBox(width: 12), _chip(p)],
          ]),
        ],
      );

  /// Up to 4 players: the face, then name over total + chip.
  Widget _tile(PlayerInfo p) => Container(
        key: ValueKey('strip-tile-${p.id}'),
        height: 100,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: tvSurface, borderRadius: BorderRadius.circular(24)),
        child: Row(children: [PlayerDot(_color(p), size: 60, character: p.character), const SizedBox(width: 12), Expanded(child: _lines(p))]),
      );

  /// 5 to 8 players: no face (it would take the name's room); the name in the player's colour.
  Widget _small(PlayerInfo p) => Container(
        key: ValueKey('strip-tile-${p.id}'),
        height: 100,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: tvSurface, borderRadius: BorderRadius.circular(20)),
        child: _lines(p, nameColor: _color(p)),
      );

  /// From 9 players: one tile per scorer, the chip then the name.
  Widget _inline(PlayerInfo p) => Container(
        key: ValueKey('strip-tile-${p.id}'),
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(color: tvSurface, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          _chip(p),
          const SizedBox(width: 10),
          Expanded(child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: _text.copyWith(color: _color(p)))),
        ]),
      );
}
