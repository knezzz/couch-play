import 'dart:math';
import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'join_corner.dart';
import 'score_strip.dart';
import 'tv_theme.dart';
import '../strings.dart';

// Fixed by the spec: tile colours are player colours 0, 3, 1, 2.
const _tileColors = [
  Color(0xFFFF4D6D),
  Color(0xFF22B8F0),
  Color(0xFFFFB020),
  Color(0xFF2ECC71),
];
const _amber = Color(0xFFFFB020);
const _red = Color(0xFFFF4D6D);

/// The reveal's answers: the right one in its big tile, the others in the small ones.
const quizRightStyle = TextStyle(fontSize: 56, fontWeight: FontWeight.w900, height: 1.1, color: tvInk);
const quizWrongStyle = TextStyle(fontSize: 40, fontWeight: FontWeight.w500, height: 1.1, color: tvText);

/// Whether [text] reads whole in [lines] lines of [width], with no word broken.
bool quizTextFits(String text, TextStyle style, double width, int lines, [TextScaler scaler = TextScaler.noScaling]) {
  final painter = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr, textScaler: scaler, maxLines: lines)
    ..layout(maxWidth: width);
  final fits = !painter.didExceedMaxLines && painter.minIntrinsicWidth <= width;
  painter.dispose();
  return fits;
}

/// The right answer's size: 56 px, smaller only if three lines can't hold it, never under 44.
double quizRightSize(String text, double width, TextStyle style, [TextScaler scaler = TextScaler.noScaling]) {
  var size = 56.0;
  while (size > 44 && !quizTextFits(text, style.copyWith(fontSize: size), width, 3, scaler)) {
    size -= 2;
  }
  return size;
}

/// One quiz question (TvQuiz) or its reveal (TvReveal) on a 1920x1080 canvas,
/// scaled to fit. Pure: [Session] rebuilds it on each tick. [correctIndex] is
/// null while asking.
class QuizScreen extends StatelessWidget {
  const QuizScreen({
    required this.question,
    required this.choices,
    required this.number,
    required this.total,
    required this.remaining,
    this.limitSeconds = 20,
    this.answeredIds = const {},
    required this.answered,
    required this.expected,
    required this.players,
    this.packTitle = '',
    this.picture,
    this.pictureName = '',
    this.correctIndex,
    this.picks = const {},
    this.totals = const {},
    this.points = const {},
    super.key,
  });

  final String question, packTitle;

  /// The question's picture: an SVG or a photo (jpg, png, webp), told apart by
  /// the extension of [pictureName].
  final Uint8List? picture;
  final String pictureName;
  final List<String> choices;
  final int number, total, answered, expected;

  /// Who has answered this question (not what): their faces sit beside the count.
  final Set<int> answeredIds;

  /// Countdown, 1 down to 0.
  final double remaining;

  /// The host's time per question: the 20 segments and the ring follow it.
  final int limitSeconds;
  final int? correctIndex;

  /// Player id -> shown choice index. Only used at the reveal.
  final Map<int, int> picks;
  final List<PlayerInfo> players;

  /// Player id -> quiz total, and -> points won on this question.
  final Map<int, int> totals, points;

  Color _color(PlayerInfo p) =>
      playerColors[p.colorIndex % playerColors.length];

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: tvBg,
    body: FittedBox(
      child: SizedBox(
        width: 1920,
        height: 1080,
        // The question screen has its own gradient (V2Quiz); the reveal stays flat.
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: correctIndex == null
                ? const LinearGradient(
                    begin: Alignment(-0.34, -1),
                    end: Alignment(0.34, 1),
                    colors: [
                      Color(0xFF0B0B18),
                      Color(0xFF161232),
                      Color(0xFF0B0B18),
                    ],
                    stops: [0, 0.6, 1],
                  )
                : null,
          ),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(96, 56, 96, 72),
                // A photo that will not decode falls back to the text layout.
                child: picture == null
                    ? _layout(false, () {})
                    : _PictureGuard(
                        picture!,
                        (broken, report) => _layout(!broken, report),
                      ),
              ),
              if (correctIndex == null) _ticker(),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _layout(bool withPicture, VoidCallback onBroken) {
    final asking = correctIndex == null;
    if (!withPicture) return asking ? _asking() : _reveal();
    return asking ? _askingPicture(onBroken) : _revealPicture(onBroken);
  }

  // --- the ticker: 20 segments along the top edge, the one countdown ---

  /// Whole seconds left. The small tolerance keeps 14.000000000000002 from
  /// counting as 15.
  int get _secondsLeft => (remaining.clamp(0.0, 1.0) * limitSeconds - 1e-6)
      .ceil()
      .clamp(0, limitSeconds);

  bool get _urgent => _secondsLeft <= 5;
  Color get _tickColor => _urgent ? _red : _amber;

  Widget _ticker() {
    final lit = (remaining.clamp(0.0, 1.0) * 20 - 1e-6).ceil().clamp(0, 20);
    return Positioned(
      left: 0,
      right: 0,
      top: 0,
      height: 20,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          children: [
            for (var i = 0; i < 20; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: Container(
                  key: ValueKey('tick-$i'),
                  decoration: BoxDecoration(
                    color: i < lit ? _tickColor : const Color(0x14FFFFFF),
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(6),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // --- the question ---

  /// Header row and timer bar, with [gap] around the bar.
  List<Widget> _header(double gap) => [
    Row(
      children: [
        Text(
          Strings.questionOf(number, total),
          style: const TextStyle(
            fontSize: 40,
            fontWeight: FontWeight.w700,
            color: tvText,
          ),
        ),
        const SizedBox(width: 32),
        // The pack's name, and the join address after it when the corner has no room (PM, 2026-12-29).
        Expanded(child: _TitleAndLine(packTitle)),
        const SizedBox(width: 32),
        _AnsweredFaces([
          for (final p in players)
            if (answeredIds.contains(p.id))
              // Above 8 the faces overlap, so the pack's name keeps its room.
              if (players.length > 8)
                Align(
                  widthFactor: 0.7,
                  alignment: Alignment.centerLeft,
                  child: PlayerDot(_color(p), size: 44, character: p.character),
                )
              else
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: PlayerDot(_color(p), size: 52, character: p.character),
                ),
        ]),
        if (answeredIds.isNotEmpty) SizedBox(width: players.length > 8 ? 24 : 8),
        Text(
          Strings.answered(answered, expected),
          style: const TextStyle(fontSize: 40, color: tvMuted),
        ),
      ],
    ),
    SizedBox(height: gap),
  ];

  Widget _asking() => Column(
    children: [
      ..._header(36),
      Expanded(
        child: Row(
          children: [
            Expanded(
              child: Text(
                question,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 80,
                  fontWeight: FontWeight.w900,
                  height: 1.1,
                  letterSpacing: -1,
                  color: tvText,
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 36),
      for (var r = 0; r < 2; r++) ...[
        if (r == 1) const SizedBox(height: 24),
        Row(
          children: [
            for (var c = 0; c < 2; c++) ...[
              if (c == 1) const SizedBox(width: 24),
              Expanded(child: _tile(r * 2 + c)),
            ],
          ],
        ),
      ],
    ],
  );

  // --- a picture question: the picture gets what the other parts leave ---

  static const _sideW = 720.0;

  bool get _isSvg => pictureName.toLowerCase().endsWith('.svg');

  /// The picture, whole (never cropped), on a frame that fills its room.
  Widget _picture(VoidCallback onBroken) => Container(
    key: const ValueKey('picture'),
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: _isSvg ? Colors.white : tvSurface,
      borderRadius: BorderRadius.circular(16),
    ),
    child: _isSvg
        ? SvgPicture.memory(
            picture!,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) {
              WidgetsBinding.instance.addPostFrameCallback((_) => onBroken());
              return const SizedBox.shrink();
            },
          )
        : Image(
            // Same bytes -> same cache key: decoded once per question, not per
            // tick. Decoded no bigger than the screen.
            image: ResizeImage(
              MemoryImage(picture!),
              width: 1920,
              height: 1080,
              policy: ResizeImagePolicy.fit,
            ),
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) {
              WidgetsBinding.instance.addPostFrameCallback((_) => onBroken());
              return const SizedBox.shrink();
            },
          ),
  );

  Widget _askingPicture(VoidCallback onBroken) => Column(
    children: [
      ..._header(28),
      Expanded(
        child: Row(
          // Stretch: the frame fills the room, whatever the photo's shape.
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _picture(onBroken)),
            const SizedBox(width: 48),
            SizedBox(
              width: _sideW,
              child: Column(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: Text(
                        question,
                        maxLines: 5,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: question.length > 70 ? 44 : 56,
                          fontWeight: FontWeight.w900,
                          height: 1.1,
                          letterSpacing: -1,
                          color: tvText,
                        ),
                      ),
                    ),
                  ),
                  for (var i = 0; i < 4; i++) ...[
                    const SizedBox(height: 16),
                    _tile(i, compact: true),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    ],
  );

  /// [compact]: the 112 px tile beside a picture, 44/36 px text.
  Widget _tile(int i, {bool compact = false}) {
    final long = choices[i].length > (compact ? 20 : 24);
    return Container(
      key: ValueKey('tile-$i'),
      height: compact ? 112 : 200,
      padding: EdgeInsets.symmetric(horizontal: compact ? 28 : 44),
      decoration: BoxDecoration(
        color: _tileColors[i],
        borderRadius: BorderRadius.circular(compact ? 24 : 32),
      ),
      child: Row(
        children: [
          ShapeMark(i, compact ? 40 : 60, tvInk),
          SizedBox(width: compact ? 20 : 32),
          Expanded(
            child: Text(
              choices[i],
              // Long answers wrap to 3 lines at 40 px (2 lines at 36 px beside a picture).
              maxLines: compact ? 2 : 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? (long ? 36 : 44) : (long ? 44 : 64),
                fontWeight: compact ? FontWeight.w700 : FontWeight.w900,
                height: 1.1,
                color: tvInk,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- the reveal ---

  List<PlayerInfo> _voters(int i) => [
    for (final p in players)
      if (picks[p.id] == i) p,
  ];

  Widget _dots(int i, double size) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final p in _voters(i))
        Padding(
          padding: const EdgeInsets.only(left: 12),
          child: PlayerDot(
            _color(p),
            size: size,
            ring: true,
            character: p.character,
          ),
        ),
    ],
  );

  /// Over 8 players the voters on a tile are a compact stack.
  bool get _many => totals.length > 8;

  Widget _reveal() {
    final right = correctIndex!;
    return Column(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _revealLabel(),
              const SizedBox(height: 32),
              Text(
                question,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 72,
                  fontWeight: FontWeight.w900,
                  height: 1.1,
                  letterSpacing: -1,
                  color: tvText,
                ),
              ),
              const Spacer(),
              _correctTile(right, 168),
              const SizedBox(height: 20),
              _wrongRow(right, 120),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _strip(),
      ],
    );
  }

  /// Board UiScoreStrip: who scored what, along the bottom of the reveal.
  Widget _strip() => ScoreStrip(players: [for (final p in players) if (totals.containsKey(p.id)) p], totals: totals, points: points);

  Widget _correctTile(int right, double height) => Container(
    key: ValueKey('tile-$right'),
    constraints: BoxConstraints(minHeight: height),
    padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 12),
    decoration: BoxDecoration(
      color: _tileColors[right],
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: tvText, width: 6),
    ),
    child: Row(
      children: [
        ShapeMark(right, 48, tvInk),
        const SizedBox(width: 32),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final size = quizRightSize(choices[right], box.maxWidth, DefaultTextStyle.of(context).style.merge(quizRightStyle), MediaQuery.textScalerOf(context));
              // A fourth line (a wider font at 44 px is no taller than three at 56); the cut is only for custom text.
              return Text(choices[right], maxLines: 4, overflow: TextOverflow.ellipsis, style: quizRightStyle.copyWith(fontSize: size));
            },
          ),
        ),
        if (_many)
          _Voters(
            [for (final p in _voters(right)) _color(p)],
            [for (final p in _voters(right)) p.character],
          )
        else
          _dots(right, 48),
        SizedBox(width: _many ? 20 : 32),
        const Icon(Icons.check, size: 56, color: tvInk),
      ],
    ),
  );

  Widget _wrongRow(int right, double height) {
    final wrong = [for (var i = 0; i < 4; i++) if (i != right) i];
    Widget stacked() => Column(
      children: [
        for (final i in wrong) ...[
          if (i != wrong.first) const SizedBox(height: 12),
          _wrongTile(i, 88),
        ],
      ],
    );
    return LayoutBuilder(
      builder: (context, box) {
        // Side by side only if all three read whole at full size; else one under another, full width.
        final tile = (box.maxWidth - 40) / 3;
        if (!wrong.every((i) => _fitsTile(context, i, tile))) return stacked();
        return Row(
          children: [
            for (final i in wrong) ...[
              if (i != wrong.first) const SizedBox(width: 20),
              Expanded(child: _wrongTile(i, height)),
            ],
          ],
        );
      },
    );
  }

  bool _fitsTile(BuildContext context, int i, double tile) {
    // Padding, the shape and its gap, then the faces of those who picked it.
    final width = tile - 40 - 30 - 16 - _Voters.width(_voters(i).length);
    return quizTextFits(choices[i], DefaultTextStyle.of(context).style.merge(quizWrongStyle), width, 2, MediaQuery.textScalerOf(context));
  }

  Widget _revealPicture(VoidCallback onBroken) {
    final right = correctIndex!;
    return Column(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _revealLabel(),
              const SizedBox(height: 12),
              Text(
                question,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 56,
                  fontWeight: FontWeight.w900,
                  height: 1.1,
                  letterSpacing: -1,
                  color: tvText,
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: SizedBox(
                  width: double.infinity,
                  child: _picture(onBroken),
                ),
              ),
              const SizedBox(height: 16),
              _correctTile(right, 140),
              const SizedBox(height: 16),
              _wrongRow(right, 96),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _strip(),
      ],
    );
  }

  Widget _revealLabel() => Row(
    children: [
      Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: Strings.questionOf(number, total),
              style: const TextStyle(fontWeight: FontWeight.w700, color: tvText),
            ),
            const TextSpan(text: Strings.answerIs),
          ],
        ),
        style: const TextStyle(fontSize: 40, color: tvMuted),
      ),
      const SizedBox(width: 32),
      const Expanded(child: JoinLine()),
    ],
  );

  Widget _wrongTile(int i, double height) => Container(
    key: ValueKey('tile-$i'),
    height: height,
    padding: const EdgeInsets.symmetric(horizontal: 20),
    decoration: BoxDecoration(
      color: _tileColors[i].withValues(alpha: 0.25),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      children: [
        ShapeMark(i, 30, _tileColors[i]),
        const SizedBox(width: 16),
        Expanded(child: _wrongAnswer(choices[i])),
        _Voters(
          [for (final p in _voters(i)) _color(p)],
          [for (final p in _voters(i)) p.character],
        ),
      ],
    ),
  );

  /// A one-word answer shrinks before it would break mid-word beside the voters.
  Widget _wrongAnswer(String text) {
    const style = quizWrongStyle;
    if (text.contains(' ')) {
      return Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: style);
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(text, maxLines: 1, style: style),
    );
  }
}

/// Remembers that this picture failed to decode, so the screen can drop it.
/// A new picture (other bytes) starts clean.
class _PictureGuard extends StatefulWidget {
  const _PictureGuard(this.bytes, this.builder);
  final Uint8List bytes;
  final Widget Function(bool broken, VoidCallback report) builder;

  @override
  State<_PictureGuard> createState() => _PictureGuardState();
}

class _PictureGuardState extends State<_PictureGuard> {
  bool _broken = false;

  @override
  void didUpdateWidget(_PictureGuard old) {
    super.didUpdateWidget(old);
    if (!identical(old.bytes, widget.bytes)) _broken = false;
  }

  void _report() {
    if (mounted && !_broken) setState(() => _broken = true);
  }

  @override
  Widget build(BuildContext context) => widget.builder(_broken, _report);
}

/// Voter dots on a wrong tile (about 280 px of room): overlapped, and past 3
/// the last one becomes "+N", so the answer keeps its room.
class _Voters extends StatelessWidget {
  const _Voters(this.colors, this.characters);
  final List<Color> colors;
  final List<String> characters;

  static const _dot = 44.0, _step = 24.0, _max = 3;

  /// The "+N" marker is a pill, 40 px text ("+13" at 16 players).
  static const _more = 84.0;

  /// How much of a tile the faces of [n] voters take, with the gap before them.
  static double width(int n) => n == 0 ? 0 : n > _max ? 12 + _step * (_max - 1) + _more : 12 + _dot + _step * (n - 1);

  @override
  Widget build(BuildContext context) {
    if (colors.isEmpty) return const SizedBox.shrink();
    final more = colors.length > _max;
    final shown = more ? _max - 1 : colors.length;
    final count = shown + (more ? 1 : 0);
    return Padding(
      padding: const EdgeInsets.only(left: 12),
      child: SizedBox(
        width: more ? _step * shown + _more : _dot + _step * (count - 1),
        height: _dot,
        child: Stack(
          children: [
            for (var i = 0; i < shown; i++)
              Positioned(
                left: i * _step,
                child: PlayerDot(
                  colors[i],
                  size: _dot,
                  ring: true,
                  character: characters[i],
                ),
              ),
            if (more)
              Positioned(
                left: shown * _step,
                child: Container(
                  width: _more,
                  height: _dot,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: tvRaised,
                    borderRadius: BorderRadius.circular(_dot / 2),
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: Text(
                    '+${colors.length - shown}',
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    style: const TextStyle(
                      fontSize: 40,
                      height: 1.0,
                      fontWeight: FontWeight.w700,
                      color: tvText,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The header's pack name; with a join address it shares the room with it (the name ellipsizes first).
class _TitleAndLine extends StatelessWidget {
  const _TitleAndLine(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    final name = Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 40, color: tvMuted));
    if (JoinAddress.of(context) == null) return name;
    // The line is drawn at 40 px, never scaled: it takes its ~600 px and the pack's name gets the rest.
    return LayoutBuilder(
      builder: (context, box) => box.maxWidth < _lineRoom + 120
          ? name
          : Row(children: [Expanded(child: name), const SizedBox(width: 24), const JoinLine()]),
    );
  }

  static const _lineRoom = 620.0;
}

/// The faces of those who have answered. With the join address in the header they are held to 220 px (and
/// scale down inside it), so the address keeps its room; they are pictures, the address is text.
class _AnsweredFaces extends StatelessWidget {
  const _AnsweredFaces(this.faces);
  final List<Widget> faces;

  @override
  Widget build(BuildContext context) {
    final row = Row(mainAxisSize: MainAxisSize.min, children: faces);
    if (JoinAddress.of(context) == null || faces.isEmpty) return row;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 220),
      child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: row),
    );
  }
}
