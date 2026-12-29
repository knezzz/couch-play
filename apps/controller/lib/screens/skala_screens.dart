import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/material.dart';

import '../theme.dart';
import 'blef_field.dart';
import 'postotak_screens.dart' show PostotakBar, PostotakSentScreen, PostotakStrings;

const _cold = Color(0xFF22B8F0), _hot = Color(0xFFFF4D6D);
const _ramp = LinearGradient(colors: [_cold, Color(0xFFF4F4F8), _hot]);

/// Croatian texts of the Skala phone screens (own file: the shared strings file stays untouched).
class SkalaStrings {
  static String giver(int s) => 'Ti daješ trag · $s s · samo ti ovo vidiš';
  static String guess(int s) => 'Pogodi na ljestvici · pogledaj trag na TV-u · $s s';
  static const target = 'cilj';
  static const oneClue = 'Jedan trag, najviše 30 znakova';
  static const noDigits = 'Bez brojeva';
  static const hint = 'Bez brojeva. Riječi s ljestvice (Hladno, Vruće) bolje ne pisati.';
  static const fieldHint = 'Trag';
  static const dragHint = 'Pomakni klizač na mjesto koje trag opisuje.';
  static const clueSent = 'Trag je poslan.';
}

Widget _page(List<Widget> children, {bool scroll = false}) {
  final col = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  return Scaffold(body: SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 24), child: scroll ? SingleChildScrollView(child: col) : col)));
}

Widget _ends(String left, String right, double size) => Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Flexible(child: Text(left, style: TextStyle(fontSize: size, fontWeight: FontWeight.w900, color: _cold))),
      const SizedBox(width: 8),
      Flexible(child: Text(right, textAlign: TextAlign.right, style: TextStyle(fontSize: size, fontWeight: FontWeight.w900, color: _hot))),
    ]);

/// The cold-to-hot bar, 0-100 left to right. [target] draws the giver's marker; [value] with [onChanged] a draggable thumb.
class SkalaBar extends StatelessWidget {
  const SkalaBar({this.target, this.value, this.onChanged, super.key});
  final int? target, value;
  final void Function(int)? onChanged;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, c) {
        final w = c.maxWidth;
        void pick(double dx) => onChanged?.call((dx / w * 100).round().clamp(0, 100));
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => pick(d.localPosition.dx),
          onHorizontalDragUpdate: (d) => pick(d.localPosition.dx),
          child: SizedBox(
            height: target != null ? 56 : 72,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned(left: 0, right: 0, top: target != null ? 12 : 22, height: 28, child: const DecoratedBox(decoration: BoxDecoration(gradient: _ramp, borderRadius: BorderRadius.all(Radius.circular(999))))),
              if (target != null)
                Positioned(
                  key: const ValueKey('target'),
                  left: w * target! / 100 - 20,
                  top: 0,
                  width: 40,
                  child: Column(children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999), border: Border.all(color: textColor, width: 2)),
                      child: const Text(SkalaStrings.target, maxLines: 1, softWrap: false, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900)),
                    ),
                    Container(width: 6, height: 36, decoration: BoxDecoration(color: bg, border: Border.all(color: textColor, width: 2))),
                  ]),
                ),
              if (value != null)
                Positioned(
                  key: const ValueKey('thumb'),
                  left: w * value! / 100 - 32,
                  top: 4,
                  child: Container(width: 64, height: 64, decoration: BoxDecoration(shape: BoxShape.circle, color: bg, border: Border.all(color: textColor, width: 6))),
                ),
            ]),
          ),
        );
      });
}

/// The clue-giver: the scale with the hidden target (only this phone ever gets it), one clue of up to 30 characters.
/// A clue with a digit is refused here ("Bez brojeva"); after sending (or [sent], a reload) it is the sent screen.
class SkalaGiverScreen extends StatefulWidget {
  const SkalaGiverScreen({
    required this.me,
    required this.left,
    required this.right,
    required this.target,
    required this.seconds,
    required this.onSend,
    this.score,
    this.sent = false,
    super.key,
  });
  final PlayerInfo me;
  final String left, right;
  final int target, seconds;
  final int? score;
  final bool sent;
  final void Function(String clue) onSend;

  @override
  State<SkalaGiverScreen> createState() => _GiverState();
}

class _GiverState extends State<SkalaGiverScreen> {
  late int _left = widget.seconds;
  late var _sent = widget.sent;
  String? _error;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_left > 0 && mounted) setState(() => _left--);
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _send(String text) {
    if (RegExp(r'\p{Nd}', unicode: true).hasMatch(text)) return setState(() => _error = SkalaStrings.noDigits);
    setState(() {
      _sent = true;
      _error = null;
    });
    widget.onSend(text);
  }

  @override
  Widget build(BuildContext context) {
    if (_sent) return PostotakSentScreen(me: widget.me, score: widget.score, note: SkalaStrings.clueSent);
    return _page([
      PostotakBar(me: widget.me, score: widget.score),
      const SizedBox(height: 12),
      Text(SkalaStrings.giver(_left), key: const ValueKey('clock'), style: const TextStyle(fontSize: 14, color: muted)),
      const SizedBox(height: 12),
      _ends(widget.left, widget.right, 20),
      const SizedBox(height: 12),
      SkalaBar(target: widget.target),
      const SizedBox(height: 8),
      const Text(SkalaStrings.oneClue, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      const SizedBox(height: 12),
      BlefField(onSend: _send, enabled: _left > 0, maxLength: 30, hint: SkalaStrings.fieldHint, error: _error),
      const SizedBox(height: 12),
      const Text(SkalaStrings.hint, style: TextStyle(fontSize: 14, color: muted, height: 1.4)),
    ], scroll: true); // the keyboard takes half the phone
  }
}

/// A guesser: the scale and a slider (the clue is on the TV), Potvrdi. After it (or [sent], a reload) the sent screen.
class SkalaGuessScreen extends StatefulWidget {
  const SkalaGuessScreen({
    required this.me,
    required this.left,
    required this.right,
    required this.seconds,
    required this.onGuess,
    this.score,
    this.sent,
    super.key,
  });
  final PlayerInfo me;
  final String left, right;
  final int seconds;
  final int? score, sent;
  final void Function(int value) onGuess;

  @override
  State<SkalaGuessScreen> createState() => _GuessState();
}

class _GuessState extends State<SkalaGuessScreen> {
  late int _left = widget.seconds;
  late int _v = widget.sent ?? 50;
  late var _sent = widget.sent != null;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_left > 0 && mounted) setState(() => _left--);
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _send() {
    if (_sent || _left <= 0) return;
    setState(() => _sent = true);
    widget.onGuess(_v);
  }

  @override
  Widget build(BuildContext context) {
    if (_sent) return PostotakSentScreen(me: widget.me, score: widget.score);
    return _page([
      PostotakBar(me: widget.me, score: widget.score),
      const SizedBox(height: 12),
      Text(SkalaStrings.guess(_left), key: const ValueKey('clock'), style: const TextStyle(fontSize: 14, color: muted)),
      const SizedBox(height: 20),
      _ends(widget.left, widget.right, 24),
      const SizedBox(height: 20),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: SkalaBar(value: _v, onChanged: (v) => setState(() => _v = v))),
      const SizedBox(height: 12),
      const Text(SkalaStrings.dragHint, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: muted)),
      const Spacer(),
      SizedBox(
        height: 64,
        child: FilledButton(key: const ValueKey('confirm'), onPressed: _left > 0 ? _send : null, child: const Text(PostotakStrings.confirm)),
      ),
    ]);
  }
}
