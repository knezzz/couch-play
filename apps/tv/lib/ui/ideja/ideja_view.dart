import 'package:core/core.dart';
import 'package:flutter/material.dart';

import '../../session/ideja_match.dart';
import '../../strings.dart';
import '../tv_theme.dart';

const _gold = Color(0xFFFFC94D), _green = Color(0xFF7CE38B), _amber = Color(0xFFFFB020), _red = Color(0xFFFF4D6D);

/// The cheque colours (the boards): 3 gold, 2 silver, 1 bronze.
const _chequeColor = {3: _gold, 2: Color(0xFFD6D6E2), 1: Color(0xFFE0A070)};

/// Ideja za milijun on the TV (the boards "Ideja za milijun", phases 1-5).
///
/// PRIVACY: reads only the match's public getters. Words and idea names come from `ideas`, which
/// holds a player's card only from their pitch on. It never touches `IdejaMatch.game`.
class IdejaView extends StatelessWidget {
  const IdejaView({required this.match, required this.players, super.key});
  final IdejaMatch match;
  final List<PlayerInfo> players;

  PlayerInfo? _info(int? id) => players.where((p) => p.id == id).firstOrNull;
  String _name(int? id) => _info(id)?.name ?? '';
  Color _color(int id) => playerColors[(_info(id)?.colorIndex ?? 0) % playerColors.length];
  Widget _face(int id, double size) => PlayerDot(_color(id), size: size, character: _info(id)?.character ?? '');

  @override
  Widget build(BuildContext context) {
    final timed = match.stage == IdejaStage.think || match.stage == IdejaStage.pitch;
    return TvCanvas(
      child: Material(
        color: tvBg,
        child: Stack(children: [
          if (timed) _ticker(),
          Positioned.fill(child: Padding(padding: const EdgeInsets.fromLTRB(80, 56, 80, 50), child: _body())),
        ]),
      ),
    );
  }

  Widget _body() => switch (match.stage) {
        IdejaStage.order => _order(),
        IdejaStage.think => _think(),
        IdejaStage.pitch => _pitch(),
        IdejaStage.next => _next(),
        IdejaStage.invest => _invest(),
        IdejaStage.reveal => _reveal(),
        IdejaStage.standings => _standings(),
        IdejaStage.end => _end(),
      };

  /// The quiz's 20-segment clock.
  Widget _ticker() {
    final full = match.stage == IdejaStage.think ? match.settings.idejaThink : match.settings.idejaPitch;
    final lit = (match.secondsLeft / full * 20 - 1e-6).ceil().clamp(0, 20);
    return Positioned(
      left: 6,
      right: 6,
      top: 0,
      height: 20,
      child: Row(children: [
        for (var i = 0; i < 20; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: Container(
              key: ValueKey('tick-$i'),
              color: i < lit ? (match.secondsLeft <= 5 ? _red : _amber) : const Color(0x14FFFFFF),
            ),
          ),
        ],
      ]),
    );
  }

  static const _muted = TextStyle(fontSize: 40, color: tvMuted);
  static TextStyle _big(double size, [Color color = tvText]) => TextStyle(fontSize: size, fontWeight: FontWeight.w900, color: color, height: 1.15);

  Widget _line(String text, TextStyle style, {int lines = 1}) =>
      Text(text, textAlign: TextAlign.center, maxLines: lines, overflow: TextOverflow.ellipsis, style: style);

  Widget _top(String left) => Row(children: [
        Expanded(child: Text(left, maxLines: 1, overflow: TextOverflow.ellipsis, style: _muted)),
        const SizedBox(width: 40),
        const Text(Strings.idejaInvestor, style: _muted),
        const SizedBox(width: 18),
        _face(match.investor, 64),
        const SizedBox(width: 14),
        Text(_name(match.investor), style: _big(40)),
      ]);

  Widget _chip(String text, Color color, {double size = 56}) => Container(
        padding: EdgeInsets.symmetric(horizontal: size * 0.7, vertical: size * 0.35),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(24)),
        child: Text(text, style: _big(size, tvBg)),
      );

  /// Over 8 players (Task 63) the lists go in two columns and the rows of faces wrap.
  bool get _many => players.length > 8;

  Widget _order() {
    final rows = [
      for (final (i, id) in match.investorOrder.indexed)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(mainAxisSize: _many ? MainAxisSize.max : MainAxisSize.min, children: [
            _face(id, 70),
            const SizedBox(width: 20),
            Text('${i + 1}. ${_name(id)}', style: _big(48)),
          ]),
        ),
    ];
    return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      const Text(Strings.idejaOrderTitle, style: _muted),
      const SizedBox(height: 28),
      if (_many) SizedBox(width: 1300, child: twoColumns(rows, gap: 100)) else ...rows,
      const SizedBox(height: 28),
      Text(Strings.idejaOrderHint(match.settings.idejaRounds), style: _muted),
    ]);
  }

  /// A name in a face's slot. Over 8 the slots are narrow: two words take two lines, one long word
  /// shrinks a little rather than break.
  Widget _slotName(String name) {
    const style = TextStyle(fontSize: 40, height: 1.1, color: tvText);
    if (!_many) return _line(name, style);
    if (name.contains(' ')) return _line(name, style, lines: 2);
    return FittedBox(fit: BoxFit.scaleDown, child: Text(name, maxLines: 1, style: style));
  }

  Widget _think() => Column(children: [
        _top(Strings.idejaRound(match.number, match.total)),
        const Spacer(),
        Text(Strings.idejaProblem, style: _big(40, _gold).copyWith(letterSpacing: 6)),
        const SizedBox(height: 30),
        Transform.rotate(
          angle: -0.018,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 1600),
            padding: EdgeInsets.symmetric(horizontal: 80, vertical: _many ? 28 : 56),
            decoration: BoxDecoration(color: tvText, borderRadius: BorderRadius.circular(40)),
            child: _line(match.problem, _big(84, tvBg), lines: 3),
          ),
        ),
        const SizedBox(height: 34),
        const Text(Strings.idejaThinkHint, style: _muted),
        const Spacer(),
        Wrap(alignment: WrapAlignment.center, children: [
          for (final id in match.pitchers)
            SizedBox(
              key: ValueKey('sent-$id-${match.sent.contains(id) ? 'yes' : 'no'}'),
              width: _many ? 216 : 240,
              child: Opacity(
                opacity: match.sent.contains(id) ? 1 : 0.35,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  _face(id, _many ? 64 : 96),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    if (match.sent.contains(id)) const Icon(Icons.check, size: 40, color: tvText),
                    Flexible(child: _slotName(_name(id))),
                  ]),
                ]),
              ),
            ),
        ]),
      ]);

  Widget _pitch() {
    final id = match.pitcher!;
    final idea = match.ideas.last;
    final order = match.pitchOrder;
    return Column(children: [
      _top('${Strings.idejaPitchOf(order.indexOf(id) + 1, order.length)} · ${match.problem}'),
      const Spacer(),
      _face(id, 220),
      const SizedBox(height: 24),
      _line(Strings.idejaPitching(_name(id)), _big(60)),
      const SizedBox(height: 24),
      FittedBox(fit: BoxFit.scaleDown, child: Text('„${idea.name}“', style: _big(92))),
      const SizedBox(height: 36),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          _chip(idea.words[0].toUpperCase(), _green),
          const SizedBox(width: 30),
          _chip(idea.words[1].toUpperCase(), _gold),
        ]),
      ),
      const Spacer(),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: ConstrainedBox(
          // Over 8 the order wraps onto more lines instead of shrinking.
          constraints: BoxConstraints(maxWidth: _many ? 1760 : double.infinity),
          child: Text.rich(
          textAlign: TextAlign.center,
          TextSpan(children: [
            for (final (i, p) in order.indexed) ...[
              if (i > 0) const TextSpan(text: ' · '),
              TextSpan(text: _name(p)),
              if (p != id && match.ideas.any((x) => x.id == p))
                const WidgetSpan(alignment: PlaceholderAlignment.middle, child: Icon(Icons.check, size: 40, color: tvMuted)),
            ],
          ]),
          style: _muted,
        ),
        ),
      ),
    ]);
  }

  Widget _next() => Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        if (match.upNext case final id?) ...[
          _face(id, 220),
          const SizedBox(height: 30),
          _line(Strings.idejaNext(_name(id)), _big(84)),
        ],
      ]);

  Widget _idea(IdejaIdea i) => Container(
        width: 860,
        padding: EdgeInsets.symmetric(horizontal: 30, vertical: _many ? 3 : 18),
        decoration: BoxDecoration(color: tvSurface, borderRadius: BorderRadius.circular(28)),
        child: Row(children: [
          _face(i.id, 72),
          const SizedBox(width: 24),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(i.name, style: _big(44))),
              Text('${_name(i.id)} · ${i.words.map((w) => w.toUpperCase()).join(' + ')}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 30, color: tvMuted)),
            ]),
          ),
        ]),
      );

  Widget _invest() => Column(children: [
        // Up to 15 ideas need the height: the investor's face moves beside the line.
        if (_many)
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _face(match.investor, 72),
            const SizedBox(width: 24),
            _line(Strings.idejaInvesting(_name(match.investor)), _big(68)),
          ])
        else ...[
          _face(match.investor, 120),
          _line(Strings.idejaInvesting(_name(match.investor)), _big(68)),
        ],
        _line(match.problem, _muted),
        if (match.waiting) _line(Strings.idejaWaiting, _big(40, _gold)),
        Expanded(
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: 1760,
                child: Wrap(alignment: WrapAlignment.center, spacing: 28, runSpacing: _many ? 8 : 22, children: [
                  for (final i in match.ideas) _idea(i),
                ]),
              ),
            ),
          ),
        ),
      ]);

  Widget _reveal() {
    final shown = match.revealed;
    final (money, id) = shown.last;
    final idea = match.ideas.firstWhere((i) => i.id == id);
    return Column(children: [
      _line(Strings.idejaInvests(_name(match.investor)), _muted),
      const Spacer(),
      Transform.rotate(angle: -0.05, child: _chip('$money M€', _chequeColor[money]!, size: 130)),
      const SizedBox(height: 44),
      FittedBox(fit: BoxFit.scaleDown, child: Text('„${idea.name}“', style: _big(76))),
      const SizedBox(height: 24),
      Row(mainAxisSize: MainAxisSize.min, children: [
        _face(id, 80),
        const SizedBox(width: 20),
        Text(_name(id), style: _big(52)),
      ]),
      const Spacer(),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text([for (final (m, p) in shown.take(shown.length - 1)) '${_name(p)} +$m'].join('    '), style: _muted),
      ),
    ]);
  }

  List<int> get _ranked => match.totals.keys.toList()..sort((a, b) => match.totals[b]!.compareTo(match.totals[a]!));

  Widget _bars() {
    final totals = match.totals;
    final top = totals.values.fold(1, (a, b) => a > b ? a : b);
    final rows = [
      for (final id in _ranked)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            _face(id, 60),
            const SizedBox(width: 20),
            SizedBox(width: _many ? 370 : 420, child: Text(_name(id), maxLines: 1, overflow: TextOverflow.ellipsis, style: _big(44))),
            Container(
              width: (_many ? 230 : 900) * totals[id]! / top,
              height: 44,
              decoration: BoxDecoration(color: _color(id), borderRadius: BorderRadius.circular(10)),
            ),
            const SizedBox(width: 20),
            Text('${totals[id]} M€', style: _big(44)),
          ]),
        ),
    ];
    return _many ? twoColumns(rows, gap: 40) : Column(mainAxisSize: MainAxisSize.min, children: rows);
  }

  Widget _standings() => Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        _line(Strings.idejaStandings, _big(64)),
        if (match.skipped) _line(Strings.idejaSkipped, _muted),
        const SizedBox(height: 30),
        _bars(),
        const SizedBox(height: 34),
        if (match.nextInvestor case final id?) ...[
          _line(Strings.idejaNextInvestor(_name(id)), _big(48, _gold)),
          _line(match.waiting ? Strings.idejaWaiting : Strings.idejaTapGo, _muted),
        ],
      ]);

  Widget _end() {
    final totals = match.totals, ranked = _ranked;
    final best = totals[ranked.first]!;
    final winners = [for (final id in ranked) if (totals[id] == best) _name(id)];
    return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      const Text(Strings.idejaBest, style: _muted),
      FittedBox(fit: BoxFit.scaleDown, child: Text('${winners.join(' i ')} · $best M€', style: _big(96))),
      const SizedBox(height: 40),
      _bars(),
    ]);
  }
}
