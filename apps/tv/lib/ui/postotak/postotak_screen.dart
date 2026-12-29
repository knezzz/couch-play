import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/material.dart';

import '../join_corner.dart';
import '../tv_theme.dart';

const _green = Color(0xFF2ECC71);

/// Croatian texts of the Postotak screens (kept here so the shared strings file stays untouched).
class PostotakText {
  static const title = 'Postotak';
  static String round(int n, int total) => 'Runda $n od $total';
  static const sets = 'Postavlja:';
  static String picks(String name) => '$name bira broj';
  static const othersWait = 'Ostali čekaju. Zatim: više ili manje?';
  static String says(String name) => '$name kaže:';
  static const higherOrLower = 'Je li istina više ili manje?';
  static const voted = 'Glasali:';
  static const voteHidden = 'tko je što, ne vidi se do kraja';
  static const points = 'Bodovi';
  static String valueOf(int v) => '$v %';
  static const noNumber = 'nije poslao broj';
  /// Up to this many guessers the reveal lists who voted Više / Manje; more, and it shows the counts.
  static const namesMax = 4;
  static const more = 'Više';
  static const less = 'Manje';
  static String forWord(bool higher) => higher ? 'za „više“' : 'za „manje“';
}

/// One guesser at the reveal. [higher] null: no answer.
class PostotakRow {
  const PostotakRow(this.player, this.higher, this.points);
  final PlayerInfo player;
  final bool? higher;
  final int points;
}

/// The reveal's data: the true percent only ever lives here.
class PostotakRevealData {
  const PostotakRevealData({required this.percent, required this.setterPoints, required this.rows});
  final int percent, setterPoints;
  final List<PostotakRow> rows;
}

/// What the TV needs of one Postotak round, as plain data. PRIVACY: before the reveal there is no percent
/// anywhere in here; [reveal] is null until then. [said] is the setter's own number (public from the guess on).
class PostotakBoard {
  const PostotakBoard({
    required this.number,
    required this.total,
    required this.question,
    required this.subline,
    required this.setter,
    required this.players,
    required this.totals,
    required this.seconds,
    required this.secondsLeft,
    this.said,
    this.answered = const {},
    this.reveal,
  });
  final int number, total, seconds, secondsLeft;
  final String question, subline;
  final PlayerInfo setter;
  final List<PlayerInfo> players;
  final Map<int, int> totals;
  final int? said;
  final Set<int> answered;
  final PostotakRevealData? reveal;
}

/// Postotak on the TV: the setter picks, the others vote Više/Manje on a needle, then 100 figures fill to the truth.
class PostotakScreen extends StatelessWidget {
  const PostotakScreen(this.b, {super.key});
  final PostotakBoard b;

  @override
  Widget build(BuildContext context) => TvCanvas(
        child: Material(
          type: MaterialType.transparency,
          child: Container(
            color: tvBg,
            padding: const EdgeInsets.fromLTRB(96, 64, 96, 48),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _header(),
              Expanded(child: b.reveal != null ? _reveal(b.reveal!) : b.said != null ? _guess() : _setter()),
              if (b.reveal != null) _resultCards(b.reveal!) else if (b.said != null) _voted() else _scores(),
            ]),
          ),
        ),
      );

  Widget _header() => SizedBox(
        height: 96,
        child: Row(children: [
          const Text(PostotakText.title, style: TextStyle(fontSize: 44, fontWeight: FontWeight.w900, color: tvText)),
          const SizedBox(width: 28),
          Text(PostotakText.round(b.number, b.total), style: const TextStyle(fontSize: 40, color: tvMuted)),
          const SizedBox(width: 40),
          _face(b.setter, 64),
          const SizedBox(width: 14),
          const Text('${PostotakText.sets} ', style: TextStyle(fontSize: 40, color: tvMuted)),
          Expanded(child: Align(alignment: Alignment.centerLeft, child: Text(b.setter.name, key: const ValueKey('setter-name'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700, color: tvText)))),
          // The address over the clock (the header's own row is full with a long name).
          SizedBox(
            width: 490,
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const SizedBox(height: 30, child: JoinLine(fontSize: 24)),
              if (b.reveal == null) _clock(),
            ]),
          ),
        ]),
      );

  Widget _clock() => Row(children: [
        Container(
          width: 360,
          height: 12,
          decoration: BoxDecoration(color: tvRaised, borderRadius: BorderRadius.circular(999)),
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: (b.secondsLeft / b.seconds).clamp(0.0, 1.0),
            child: Container(key: const ValueKey('clock-bar'), decoration: BoxDecoration(color: tvAccent, borderRadius: BorderRadius.circular(999))),
          ),
        ),
        const SizedBox(width: 20),
        SizedBox(width: 110, child: Text('${b.secondsLeft} s', key: const ValueKey('seconds'), style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700, color: tvText))),
      ]);

  Widget _setter() => Padding(
        padding: const EdgeInsets.only(top: 28),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1500),
            child: Text(b.question, key: const ValueKey('question'), style: const TextStyle(fontSize: 72, fontWeight: FontWeight.w900, height: 1.1, color: tvText)),
          ),
          const SizedBox(height: 16),
          Text(b.subline, style: const TextStyle(fontSize: 40, color: tvMuted)),
          const SizedBox(height: 80),
          Container(
            width: 1100,
            padding: const EdgeInsets.symmetric(horizontal: 44, vertical: 36),
            decoration: BoxDecoration(color: tvSurface, borderRadius: BorderRadius.circular(32)),
            child: Row(children: [
              _face(b.setter, 120),
              const SizedBox(width: 36),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(PostotakText.picks(b.setter.name), style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w900, color: tvText)),
                  const SizedBox(height: 8),
                  const Text(PostotakText.othersWait, style: TextStyle(fontSize: 40, color: tvMuted)),
                ]),
              ),
            ]),
          ),
        ]),
      );

  Widget _guess() => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 30),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(b.question, key: const ValueKey('question'), style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w900, height: 1.15, color: tvText)),
                const SizedBox(height: 28),
                Text(PostotakText.says(b.setter.name), style: const TextStyle(fontSize: 40, color: tvMuted)),
                const SizedBox(height: 28),
                Text(PostotakText.valueOf(b.said!), key: const ValueKey('said'), style: const TextStyle(fontSize: 200, fontWeight: FontWeight.w900, height: 0.9, color: tvAccent)),
                const SizedBox(height: 28),
                const Text(PostotakText.higherOrLower, style: TextStyle(fontSize: 40, color: tvMuted)),
              ]),
            ),
          ),
          const SizedBox(width: 40),
          Padding(padding: const EdgeInsets.only(top: 20), child: SizedBox(width: 1200, height: 620, child: CustomPaint(painter: PostotakGauge(b.said!)))),
        ]),
      );

  Widget _voted() => SizedBox(
        height: 56,
        child: Row(children: [
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(children: [
                const Text('${PostotakText.voted} ', style: TextStyle(fontSize: 40, color: tvMuted)),
                for (final p in b.players)
                  if (p.id != b.setter.id)
                    Padding(
                      padding: const EdgeInsets.only(right: 18),
                      child: Opacity(
                        key: ValueKey('voted-${p.id}-${b.answered.contains(p.id) ? 'yes' : 'no'}'),
                        opacity: b.answered.contains(p.id) ? 1 : 0.4,
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          _face(p, 56),
                          const SizedBox(width: 8),
                          Text(b.answered.contains(p.id) ? '✓' : '…', style: const TextStyle(fontSize: 40, color: tvText)),
                        ]),
                      ),
                    ),
              ]),
            ),
          ),
          const SizedBox(width: 24),
          const Text(PostotakText.voteHidden, style: TextStyle(fontSize: 40, color: tvMuted)),
        ]),
      );

  Widget _scores() {
    final names = b.players.length <= 8;
    return SizedBox(
      height: 56,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(children: [
          const Text('${PostotakText.points}  ', style: TextStyle(fontSize: 40, color: tvMuted)),
          for (final p in b.players)
            Padding(
              padding: const EdgeInsets.only(right: 28),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                _face(p, 48),
                const SizedBox(width: 8),
                Text(names ? '${p.name} ' : '', style: const TextStyle(fontSize: 40, color: tvText)),
                Text('${b.totals[p.id] ?? 0}', style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700, color: tvText)),
              ]),
            ),
        ]),
      ),
    );
  }

  Widget _reveal(PostotakRevealData r) {
    final said = b.said;
    final diff = said == null ? null : (r.percent - said).abs();
    String names(bool h) => [for (final x in r.rows) if (x.higher == h) x.player.name].join(', ');
    int count(bool h) => r.rows.where((x) => x.higher == h).length;
    // Direction only counts when the setter was off by more than 2.
    final rightWord = (diff == null || diff <= 2) ? null : r.percent > said!;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(b.question, style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w900, height: 1.15, color: tvText)),
              const SizedBox(height: 12),
              Text(PostotakText.valueOf(r.percent), key: const ValueKey('percent'), style: const TextStyle(fontSize: 200, fontWeight: FontWeight.w900, height: 0.9, color: tvText)),
              const SizedBox(height: 12),
              Text(b.subline, style: const TextStyle(fontSize: 40, color: tvMuted)),
              const SizedBox(height: 12),
              if (said == null)
                Text('${b.setter.name} ${PostotakText.noNumber}', key: const ValueKey('setter-line'), style: const TextStyle(fontSize: 40, color: tvMuted))
              else
                Wrap(spacing: 14, crossAxisAlignment: WrapCrossAlignment.center, key: const ValueKey('setter-line'), children: [
                  Text('${b.setter.name}: ', style: const TextStyle(fontSize: 40, color: tvText)),
                  Text(PostotakText.valueOf(said), style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700, color: tvText)),
                  Text('· razlika $diff', style: const TextStyle(fontSize: 40, color: tvText)),
                  if (r.setterPoints > 0) _chip('+${r.setterPoints}'),
                ]),
              const SizedBox(height: 12),
              if (said != null)
                Wrap(spacing: 14, crossAxisAlignment: WrapCrossAlignment.center, key: const ValueKey('votes-line'), children: [
                  // Names up to PostotakText.namesMax guessers; past that, counts (15 long names do not fit at 40 px).
                  if (r.rows.length <= PostotakText.namesMax) ...[
                    Text('${PostotakText.more}: ${names(true)}', style: const TextStyle(fontSize: 40, color: tvText)),
                    Text('· ${PostotakText.less}: ${names(false)}', style: const TextStyle(fontSize: 40, color: tvText)),
                  ] else
                    Text('${PostotakText.more}: ${count(true)} · ${PostotakText.less}: ${count(false)}', style: const TextStyle(fontSize: 40, color: tvText)),
                  if (rightWord != null) ...[_chip('+1'), Text(PostotakText.forWord(rightWord), style: const TextStyle(fontSize: 40, color: tvMuted))],
                ]),
            ]),
          ),
        ),
        const SizedBox(width: 48),
        SizedBox(width: 740, child: _figures(r.percent)),
      ]),
    );
  }

  Widget _figures(int percent) => PostotakFigures(percent);

  Widget _resultCards(PostotakRevealData r) => scoreCards(players: b.players, totals: b.totals, points: {b.setter.id: r.setterPoints, for (final x in r.rows) x.player.id: x.points});
}

Widget _face(PlayerInfo p, double size) => PlayerDot(playerColors[p.colorIndex % playerColors.length], size: size, character: p.character);

Widget _chip(String t) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
      decoration: BoxDecoration(color: _green, borderRadius: BorderRadius.circular(999)),
      child: Text(t, style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w900, color: tvInk)),
    );

/// The row of player cards at a reveal: face, name, total, and a green +points chip on top (shared by Postotak and Skala).
Widget scoreCards({required List<PlayerInfo> players, required Map<int, int> totals, required Map<int, int> points}) {
  final n = players.length;
  final wide = n <= 8; // a crowd gets faces and numbers only
  final w = wide ? 200.0 : (1728 - 12.0 * n) / n;
  return SizedBox(
    height: 220,
    child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      for (final p in players)
        Padding(
          padding: EdgeInsets.only(right: wide ? 20 : 12),
          child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
            Container(
              width: w,
              padding: const EdgeInsets.fromLTRB(4, 30, 4, 12),
              decoration: BoxDecoration(color: tvSurface, borderRadius: BorderRadius.circular(20)),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                _face(p, wide ? 56 : 48),
                if (wide) Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700, color: tvText)),
                FittedBox(fit: BoxFit.scaleDown, child: Text('${totals[p.id] ?? 0}', style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w900, color: tvText))),
              ]),
            ),
            if ((points[p.id] ?? 0) > 0) Positioned(top: -22, child: _chip('+${points[p.id]}')),
          ]),
        ),
    ]),
  );
}

class _FigurePainter extends CustomPainter {
  const _FigurePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final k = s.width / 20, p = Paint()..color = color;
    canvas.drawCircle(Offset(10 * k, 7 * k), 6 * k, p);
    canvas.drawPath(
        Path()
          ..moveTo(2 * k, 32 * k)
          ..lineTo(2 * k, 20 * k)
          ..quadraticBezierTo(2 * k, 14 * k, 10 * k, 14 * k)
          ..quadraticBezierTo(18 * k, 14 * k, 18 * k, 20 * k)
          ..lineTo(18 * k, 32 * k)
          ..close(),
        p);
  }

  @override
  bool shouldRepaint(_FigurePainter o) => o.color != color;
}

/// The half-circle 0-100 gauge with the setter's needle (board PostotakTvGuess, 1200 x 620).
class PostotakGauge extends CustomPainter {
  const PostotakGauge(this.value);
  final int value;

  static const _c = Offset(600, 560);

  Offset _at(double p, double r) {
    final a = pi * (1 - p / 100);
    return _c + Offset(cos(a) * r, -sin(a) * r);
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawArc(Rect.fromCircle(center: _c, radius: 480), pi, pi, false, Paint()
      ..color = tvRaised
      ..style = PaintingStyle.stroke
      ..strokeWidth = 56
      ..strokeCap = StrokeCap.round);
    final tick = Paint()
      ..color = tvMuted
      ..strokeWidth = 6;
    for (final v in [0, 25, 50, 75, 100]) {
      canvas.drawLine(_at(v.toDouble(), 452), _at(v.toDouble(), 487), tick);
      final tp = TextPainter(text: TextSpan(text: '$v', style: const TextStyle(fontSize: 40, color: tvMuted)), textDirection: TextDirection.ltr)..layout();
      final o = v == 0 ? const Offset(70, 560) : v == 100 ? const Offset(1130, 560) : _at(v.toDouble(), 535);
      tp.paint(canvas, o - Offset(tp.width / 2, tp.height / 2));
    }
    canvas.drawLine(_c, _at(value.toDouble(), 440), Paint()
      ..color = tvAccent
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.round);
    canvas.drawCircle(_c, 30, Paint()..color = tvAccent);
  }

  @override
  bool shouldRepaint(PostotakGauge o) => o.value != value;
}

/// 100 small figures that light up one by one to [percent] (1.6 s, then it stops). With animations
/// off (the system setting) they show the end state at once.
class PostotakFigures extends StatefulWidget {
  const PostotakFigures(this.percent, {super.key});
  final int percent;
  static const duration = Duration(milliseconds: 1600);

  @override
  State<PostotakFigures> createState() => _FiguresState();
}

class _FiguresState extends State<PostotakFigures> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: PostotakFigures.duration);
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
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, _) {
          final lit = (widget.percent * Curves.easeOut.transform(_c.value)).round();
          return GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 10,
            mainAxisSpacing: 4,
            crossAxisSpacing: 6,
            childAspectRatio: 38 / 56,
            children: [for (var i = 0; i < 100; i++) CustomPaint(key: ValueKey('fig-$i-${i < lit ? 'on' : 'off'}'), painter: _FigurePainter(i < lit ? tvAccent : tvRaised))],
          );
        },
      );
}
