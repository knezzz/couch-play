import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/material.dart';

import '../connection.dart';
import '../strings.dart';
import '../theme.dart';
import 'blef_field.dart';
import 'wolf_screens.dart' show RoleHoldScreen;

const _gold = Color(0xFFFFC94D), _green = Color(0xFF7CE38B), _rose = Color(0xFFFF5C7A);
const _chequeColor = {3: _gold, 2: Color(0xFFD6D6E2), 1: Color(0xFFE0A070)};

/// The phone's Ideja za milijun screens, all from the TV's last [IdejaState].
class IdejaFlow extends StatelessWidget {
  const IdejaFlow(this.conn, this.lobby, this.myId, this.s, {super.key});
  final Connection conn;
  final LobbyState lobby;
  final int myId;
  final IdejaState s;

  PlayerInfo? _info(int? id) => lobby.players.where((p) => p.id == id).firstOrNull;
  String _name(int? id) => _info(id)?.name ?? '';
  Widget _face(int id, double size) {
    final p = _info(id);
    return CharacterFace(p?.character ?? '', size, playerColors[(p?.colorIndex ?? 0) % playerColors.length]);
  }

  bool get _investor => s.investor == myId;

  static const _muted = TextStyle(fontSize: 18, color: muted);
  static const _title = TextStyle(fontSize: 28, fontWeight: FontWeight.w900);

  Widget _text(String text, [TextStyle style = _muted]) => Text(text, textAlign: TextAlign.center, style: style);

  /// A scrolling column, centred while it fits.
  Widget _page(List<Widget> children) => Scaffold(
    body: SafeArea(
      child: LayoutBuilder(
        builder: (_, c) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight - 28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ),
    ),
  );

  Widget _chip(String text, Color color, {double size = 20, VoidCallback? onTap, bool ringed = false}) => Material(
    color: color,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: ringed ? const BorderSide(color: accent, width: 4) : BorderSide.none,
    ),
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: size * 0.7),
        child: Text(text, textAlign: TextAlign.center, style: TextStyle(fontSize: size, fontWeight: FontWeight.w900, color: ink)),
      ),
    ),
  );

  Widget _words() => Row(
    children: [
      Expanded(child: _chip(s.words[0].toUpperCase(), _green)),
      const SizedBox(width: 8),
      Expanded(child: _chip(s.words[1].toUpperCase(), _gold)),
    ],
  );

  @override
  Widget build(BuildContext context) => switch (s.stage) {
    IdejaStage.order => _page([_text(Strings.idejaName, _title), const SizedBox(height: 8), _text(Strings.idejaOrder)]),
    IdejaStage.think => _investor ? _thinkInvestor() : _thinkPitcher(),
    IdejaStage.next => _page([
      if (s.who case final id?) ...[
        Center(child: _face(id, 96)),
        const SizedBox(height: 16),
        _text(id == myId ? Strings.idejaYouAreNext : Strings.idejaNext(_name(id)), _title),
      ],
    ]),
    IdejaStage.pitch => s.who == myId ? _myPitch() : _watching(),
    IdejaStage.invest => _investor
        ? _Invest(key: ValueKey('invest-${s.number}'), state: s, name: _name, send: conn.send)
        : _page([
            Center(child: _face(s.investor, 96)),
            const SizedBox(height: 16),
            _text(Strings.idejaInvesting(_name(s.investor)), _title),
            const SizedBox(height: 8),
            _text(s.waiting ? Strings.idejaWaiting : Strings.idejaLobby),
          ]),
    IdejaStage.reveal => _page([
      if (s.got case final got? when got > 0) ..._gotten(got) else _text(Strings.watchTv, _title),
    ]),
    IdejaStage.standings => _standings(),
    IdejaStage.end => _page([
      _text(Strings.idejaEnd, _title),
      const SizedBox(height: 12),
      _text(Strings.idejaTotal(s.money), _title),
    ]),
  };

  Widget _thinkInvestor() => _page([
    _text(Strings.idejaYouInvest, const TextStyle(fontSize: 20, letterSpacing: 2, color: _rose, fontWeight: FontWeight.w700)),
    const SizedBox(height: 16),
    Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [for (final c in s.cheques) _chip('$c M€', _chequeColor[c]!)],
    ),
    const SizedBox(height: 20),
    _text(s.problem, const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
    const SizedBox(height: 12),
    _text(Strings.idejaInvestorWait),
  ]);

  Widget _thinkPitcher() {
    final name = s.name;
    if (name == null) {
      return _Write(key: ValueKey('write-${s.number}'), state: s, send: conn.send);
    }
    return RoleHoldScreen(
      name: Strings.idejaSent,
      night: 0,
      header: '',
      heading: Strings.idejaYourIdea,
      hiddenHint: Strings.idejaPrepare,
      role: name,
      description: [for (final w in s.words) w.toUpperCase()].join(' + '),
    );
  }

  Widget _myPitch() => _page([
    const Text(Strings.idejaYourTurn, style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: accent)),
    Text(Strings.idejaConvince(_name(s.investor)), style: _muted),
    const SizedBox(height: 16),
    Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(16)),
      child: Text('„${s.name}“', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
    ),
    const SizedBox(height: 10),
    if (s.words.length == 2) _words(),
    const SizedBox(height: 16),
    _Clock(s.seconds, 56),
    const SizedBox(height: 16),
    FilledButton(
      style: FilledButton.styleFrom(backgroundColor: textColor),
      onPressed: () => conn.send(const IdejaDone()),
      child: const Text(Strings.idejaDone),
    ),
  ]);

  Widget _watching() => _page([
    if (s.who case final id?) ...[
      Center(child: _face(id, 96)),
      const SizedBox(height: 16),
      _text(Strings.idejaPitching(_name(id)), _title),
    ],
    const SizedBox(height: 8),
    _text(_investor ? Strings.idejaYouInvestAfter : Strings.idejaListen),
    const SizedBox(height: 16),
    _Clock(s.seconds, 40),
  ]);

  List<Widget> _gotten(int got) => [
    _text(Strings.idejaGives(_name(s.investor))),
    const SizedBox(height: 12),
    Center(child: _chip('$got M€', _chequeColor[got] ?? _gold, size: 40)),
    const SizedBox(height: 12),
    _text(Strings.idejaTotal(s.money), const TextStyle(fontSize: 20)),
  ];

  Widget _standings() {
    final next = s.nextInvestor;
    return _page([
      if (s.skipped) _text(Strings.idejaSkipped),
      if (s.got case final got? when got > 0) ..._gotten(got) else _text(Strings.idejaTotal(s.money), _title),
      const SizedBox(height: 24),
      if (next == myId) ...[
        _text(Strings.idejaYouAreNextInvestor, _title),
        const SizedBox(height: 12),
        FilledButton(onPressed: () => conn.send(const IdejaGo()), child: const Text(Strings.idejaGo)),
      ] else if (next != null) ...[
        _text(Strings.idejaNextInvestor(_name(next))),
        if (s.waiting) _text(Strings.idejaWaiting),
      ],
    ]);
  }
}

/// Counts down from what the TV last said.
class _Clock extends StatefulWidget {
  const _Clock(this.seconds, this.size);
  final int seconds;
  final double size;

  @override
  State<_Clock> createState() => _ClockState();
}

class _ClockState extends State<_Clock> {
  late int _left = widget.seconds;
  late final Timer _tick = Timer.periodic(const Duration(seconds: 1), (_) {
    if (_left > 0) setState(() => _left--);
  });

  @override
  void initState() {
    super.initState();
    _tick; // starts it
  }

  @override
  void didUpdateWidget(_Clock old) {
    super.didUpdateWidget(old);
    if (old.seconds != widget.seconds) _left = widget.seconds;
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(
    Strings.minutes(_left),
    textAlign: TextAlign.center,
    style: TextStyle(fontSize: widget.size, fontWeight: FontWeight.w900),
  );
}

/// The pitcher's own screen while thinking: problem, two words, the swap and the name.
class _Write extends StatefulWidget {
  const _Write({super.key, required this.state, required this.send});
  final IdejaState state;
  final void Function(Message m) send;

  @override
  State<_Write> createState() => _WriteState();
}

class _WriteState extends State<_Write> {
  var _swapping = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final swapping = _swapping && s.canSwap;
    Widget word(int i, Color color) => Expanded(
      child: Material(
        color: color,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: swapping ? const BorderSide(color: accent, width: 4) : BorderSide.none,
        ),
        child: InkWell(
          onTap: !swapping
              ? null
              : () {
                  setState(() => _swapping = false);
                  widget.send(IdejaSwap(i));
                },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 18),
            child: Text(
              s.words[i].toUpperCase(),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: ink),
            ),
          ),
        ),
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(child: Text(Strings.idejaProblem, style: TextStyle(fontSize: 18, color: muted))),
                  _Clock(s.seconds, 22),
                ],
              ),
              Text(s.problem, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, height: 1.25)),
              const SizedBox(height: 14),
              Text(swapping ? Strings.idejaSwapPick : Strings.idejaYourWords, style: const TextStyle(fontSize: 18, color: muted)),
              const SizedBox(height: 6),
              if (s.words.length == 2) Row(children: [word(0, _green), const SizedBox(width: 8), word(1, _gold)]),
              if (s.canSwap) ...[
                const SizedBox(height: 8),
                OutlinedButton(
                  key: const ValueKey('ideja-swap'),
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                  onPressed: () => setState(() => _swapping = !_swapping),
                  child: Text(swapping ? Strings.back : Strings.idejaSwap, style: const TextStyle(fontSize: 18)),
                ),
              ],
              const SizedBox(height: 14),
              const Text(Strings.idejaIdeaName, style: TextStyle(fontSize: 18, color: muted)),
              const SizedBox(height: 6),
              BlefField(hint: Strings.idejaIdeaHint, onSend: (t) => widget.send(IdejaName(t))),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Kamo ulažeš?": tap a cheque, then an idea. The TV keeps where they are.
class _Invest extends StatefulWidget {
  const _Invest({super.key, required this.state, required this.name, required this.send});
  final IdejaState state;
  final String Function(int? id) name;
  final void Function(Message m) send;

  @override
  State<_Invest> createState() => _InvestState();
}

class _InvestState extends State<_Invest> {
  int? _picked; // a cheque tapped to be moved; else the largest one still free

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final held = _picked ?? s.cheques.where((c) => !s.placed.containsKey(c)).firstOrNull;
    final done = s.cheques.isNotEmpty && s.placed.length == s.cheques.length;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(Strings.idejaWhere, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
              const Text(Strings.idejaTapCheque, style: TextStyle(fontSize: 16, color: muted)),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final c in s.cheques)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Material(
                          color: s.placed.containsKey(c) && held != c ? raised : _chequeColor[c],
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: held == c ? const BorderSide(color: accent, width: 4) : BorderSide.none,
                          ),
                          child: InkWell(
                            key: ValueKey('cheque-$c'),
                            onTap: () => setState(() => _picked = c),
                            child: SizedBox(
                              height: 56,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    '$c M€',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                      color: s.placed.containsKey(c) && held != c ? muted : ink,
                                    ),
                                  ),
                                  if (s.placed.containsKey(c))
                                    Icon(Icons.check, size: 20, color: held != c ? muted : ink),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final i in s.ideas) _idea(i, s.placed.entries.where((e) => e.value == i.id).firstOrNull?.key, held),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              FilledButton(
                key: const ValueKey('ideja-confirm'),
                onPressed: done ? () => widget.send(const IdejaConfirm()) : null,
                child: const Text(Strings.idejaConfirm),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _idea(IdejaIdea i, int? cheque, int? held) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: cheque == null ? BorderSide.none : BorderSide(color: _chequeColor[cheque]!, width: 3),
      ),
      child: InkWell(
        key: ValueKey('idea-${i.id}'),
        onTap: held == null
            ? null
            : () {
                setState(() => _picked = null);
                widget.send(IdejaPlace(held, i.id));
              },
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(i.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    Text(widget.name(i.id), style: const TextStyle(fontSize: 14, color: muted)),
                  ],
                ),
              ),
              if (cheque != null)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text('$cheque M€', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _chequeColor[cheque])),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
