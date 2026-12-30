import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/material.dart';

import 'tv_theme.dart';

/// One player on the progress bar.
class ProgressEntry {
  const ProgressEntry({required this.colorIndex, required this.score, this.character = ''});
  final int colorIndex, score;
  final String character;
}

/// UiProgress: a bar along the bottom between rounds, each player's face (with its shape badge) at their score,
/// the target (white disc, its number) at the right end. Players on the same score stack upward so none is hidden
/// completely (the step shrinks to fit [height]); the leader is drawn last, on top. The target pulses when the
/// leader is within [nearTarget] points of it. [target] 0 draws the track only.
class ProgressBar extends StatefulWidget {
  const ProgressBar({required this.entries, required this.target, this.height = 300, super.key});
  final List<ProgressEntry> entries;
  final int target;
  final double height;

  static const nearTarget = 3;
  static const _face = 64.0, _track = 56.0, _stepMax = 72.0;

  @override
  State<ProgressBar> createState() => _ProgressBarState();
}

class _ProgressBarState extends State<ProgressBar> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  bool get _near => widget.target > 0 && widget.entries.any((e) => widget.target - e.score <= ProgressBar.nearTarget);

  @override
  void initState() {
    super.initState();
    if (_near) _pulse.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(ProgressBar old) {
    super.didUpdateWidget(old);
    if (_near && !_pulse.isAnimating) _pulse.repeat(reverse: true);
    if (!_near && _pulse.isAnimating) _pulse.reset();
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.target;
    final best = widget.entries.fold(0, (a, e) => max(a, e.score));
    // Lowest first so the leader is on top; ties keep their order (stable sort).
    final sorted = [...widget.entries]..sort((a, b) => a.score.compareTo(b.score));
    final seen = <int, int>{};
    return SizedBox(
      height: widget.height,
      child: LayoutBuilder(builder: (_, c) {
        final w = c.maxWidth;
        double x(int score) => t <= 0 ? 0 : (score / t).clamp(0.0, 1.0) * (w - ProgressBar._face);
        // Most players on one score: the step between them fits the room above the track.
        final stack = widget.entries.isEmpty ? 1 : widget.entries.fold<Map<int, int>>({}, (m, e) => m..update(e.score, (v) => v + 1, ifAbsent: () => 1)).values.reduce(max);
        final room = widget.height - ProgressBar._track - 14 - ProgressBar._face;
        final step = stack <= 1 ? 0.0 : min(ProgressBar._stepMax, room / (stack - 1));
        return Stack(clipBehavior: Clip.none, children: [
          Positioned(left: 0, right: 0, bottom: 0, height: ProgressBar._track, child: DecoratedBox(decoration: BoxDecoration(color: tvRaised, borderRadius: BorderRadius.circular(999)))),
          if (t > 0 && best > 0)
            Positioned(
              left: 0,
              bottom: 0,
              height: ProgressBar._track,
              width: (best / t).clamp(0.0, 1.0) * w,
              child: Opacity(
                opacity: 0.5,
                child: DecoratedBox(decoration: BoxDecoration(gradient: const LinearGradient(colors: [tvRaised, tvAccent]), borderRadius: BorderRadius.circular(999))),
              ),
            ),
          for (final e in sorted)
            Positioned(
              key: ValueKey('progress-${e.colorIndex}'),
              left: x(e.score),
              bottom: ProgressBar._track + 14 + step * (seen[e.score] = (seen[e.score] ?? -1) + 1),
              child: PlayerDot(playerColors[e.colorIndex % playerColors.length], size: ProgressBar._face, character: e.character),
            ),
          if (t > 0)
            Positioned(
              right: -8,
              bottom: -4,
              child: AnimatedBuilder(
                animation: _pulse,
                builder: (_, child) => Transform.scale(scale: 1 + 0.15 * _pulse.value, child: child),
                child: Container(
                  key: const ValueKey('progress-target'),
                  // A disc for 1-2 digits; 100 and 150 (the largest real targets) widen it to a pill, the number stays 40 px.
                  constraints: const BoxConstraints(minWidth: 64, minHeight: 64),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: tvText, borderRadius: BorderRadius.circular(32)),
                  child: Text('$t', style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w900, color: tvInk)),
                ),
              ),
            ),
        ]);
      }),
    );
  }
}
