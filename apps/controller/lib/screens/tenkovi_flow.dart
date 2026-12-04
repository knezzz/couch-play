import 'dart:math';
import 'dart:ui' show PointMode;

import 'package:core/core.dart';
import 'package:flutter/material.dart';

import '../connection.dart';
import '../theme.dart';
import 'tenkovi_text.dart';
import 'wolf_screens.dart' show RoleHoldScreen;

const _amber = Color(0xFFFFB020);
const _green = Color(0xFF3DDC84);

/// What the TV last told this phone during Tenkovi: the latest [TenkoviTurn].
class TenkoviInbox {
  TenkoviTurn? turn;

  /// The aim this phone pressed, kept only here so the held card can show it
  /// while the volley flies (the TV forgets it when it fires).
  TenkoviFire? pressed;

  void on(Message m) {
    if (m is! TenkoviTurn) return;
    // A new turn clears what was pressed in the last one.
    if (m.stage == 'aim' && m.sent == null) pressed = null;
    turn = m;
  }

  void reset() {
    turn = null;
    pressed = null;
  }
}

/// The phone's Tenkovi screens (boards TenkoviPhoneAim, AimSmall, Wait): aim
/// and press Pucaj, then a hold-to-see card (the aim is on screen only while a
/// finger is down), then the round result.
///
/// PRIVACY: this phone gets only its own aim back; the hidden card looks the
/// same on every phone, and the aim shows only while it is held. The names
/// under the card are only who has NOT pressed Pucaj yet (the TV shows that).
class TenkoviFlow extends StatelessWidget {
  const TenkoviFlow(this.conn, this.lobby, this.myId, this.inbox, {super.key});
  final Connection conn;
  final LobbyState lobby;
  final int myId;
  final TenkoviInbox inbox;

  PlayerInfo? _player(int id) => lobby.players.where((p) => p.id == id).firstOrNull;

  @override
  Widget build(BuildContext context) {
    final t = inbox.turn;
    if (t == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final me = _player(myId);
    if (t.stage == 'end') return _RoundOver(t, myId);
    if (!t.alive) return _Quiet(t, text: TenkoviStrings.out);
    if (t.stage == 'move') {
      return TenkoviMoveScreen(
        key: ValueKey('move-${t.round}-${t.turn}'),
        turn: t,
        me: me,
        send: conn.send,
      );
    }
    final sent = t.sent != null || t.stage == 'fly';
    if (sent) {
      final TenkoviFire? p = t.sent != null
          ? TenkoviFire(t.sent![0], t.sent![1], TenkoviShell.values[t.sent![2]])
          : inbox.pressed;
      // After a reload in the air only the last angle and power are known.
      final a = p?.angle ?? t.last?[0], pw = p?.power ?? t.last?[1];
      return RoleHoldScreen(
        key: ValueKey('tenkovi-sent-${t.round}-${t.stage}'),
        name: me?.name ?? '',
        night: 0,
        header: TenkoviStrings.turn(t.turn),
        heading: TenkoviStrings.sentCaps,
        hiddenHint: TenkoviStrings.holdHint,
        role: p == null ? '–' : TenkoviStrings.shellName(p.shell),
        description: a == null ? '' : TenkoviStrings.angleAndPower(a, pw!),
        extra: '',
        bottom: _WaitBlock(
          flying: t.stage == 'fly',
          waiting: [for (final id in t.waiting) ?_player(id)],
        ),
      );
    }
    return TenkoviAimScreen(
      // A new turn starts from last turn's values.
      key: ValueKey('aim-${t.round}-${t.turn}-${t.last}-${t.hp}-${t.offer}'),
      turn: t,
      me: me,
      onFire: (angle, power, shell) {
        final m = TenkoviFire(angle, power, shell);
        inbox.pressed = m;
        conn.send(m);
      },
    );
  }
}

/// "Pucaj je poslan, čekamo ostale" and who is still aiming.
class _WaitBlock extends StatelessWidget {
  const _WaitBlock({required this.flying, required this.waiting});
  final bool flying;
  final List<PlayerInfo> waiting;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFF18181E),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(color: _green, shape: BoxShape.circle),
                child: const Icon(Icons.check, size: 22, color: ink),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      flying ? TenkoviStrings.volleyTitle : TenkoviStrings.sentTitle,
                      key: const ValueKey('tenkovi-wait-title'),
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      flying ? TenkoviStrings.watchTv : TenkoviStrings.waitOthers,
                      style: const TextStyle(fontSize: 16, color: Color(0xFF8A8A96)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (waiting.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            TenkoviStrings.stillAiming(waiting.length),
            style: const TextStyle(
              fontSize: 15,
              color: Color(0xFF8A8A96),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 18,
            runSpacing: 2,
            children: [
              for (final p in waiting)
                Text(
                  p.name,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: playerColors[p.colorIndex % playerColors.length],
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        const SizedBox(
          width: double.infinity,
          child: Text(
            TenkoviStrings.sameForAll,
            key: ValueKey('tenkovi-same-for-all'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: Color(0xFF6E6E7A), height: 1.4),
          ),
        ),
      ],
    ),
  );
}

class _Quiet extends StatelessWidget {
  const _Quiet(this.t, {required this.text});
  final TenkoviTurn t;
  final String text;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              TenkoviStrings.roundTurn(t.round, t.rounds, t.turn),
              style: const TextStyle(fontSize: 18, color: muted),
            ),
            const SizedBox(height: 16),
            Text(
              text,
              key: const ValueKey('tenkovi-quiet'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 16),
            Text(
              '${TenkoviStrings.wind}: ${TenkoviStrings.windValue(t.wind)}',
              style: const TextStyle(fontSize: 20, color: muted),
            ),
          ],
        ),
      ),
    ),
  );
}

class _RoundOver extends StatelessWidget {
  const _RoundOver(this.t, this.myId);
  final TenkoviTurn t;
  final int myId;
  @override
  Widget build(BuildContext context) {
    final line = t.winner == null
        ? TenkoviStrings.draw
        : t.winner == myId
        ? TenkoviStrings.youWon
        : TenkoviStrings.roundOver;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                TenkoviStrings.round(t.round, t.rounds),
                style: const TextStyle(fontSize: 18, color: muted),
              ),
              const SizedBox(height: 16),
              Text(
                line,
                key: const ValueKey('tenkovi-over'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 16),
              Text(
                TenkoviStrings.roundPoints(t.points, t.score),
                style: const TextStyle(fontSize: 22, color: muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Color _colorOf(PlayerInfo? me) => me == null ? _amber : playerColors[me.colorIndex % playerColors.length];

/// Name, face and "Runda 2 od 3 · okret 4" (both Tenkovi screens).
Widget _header(PlayerInfo? me, TenkoviTurn t, bool compact) => SizedBox(
  height: compact ? 36 : 40,
  child: Row(
    children: [
      if (me != null && me.character.isNotEmpty) ...[
        CharacterFace(me.character, compact ? 32 : 36, _colorOf(me)),
        const SizedBox(width: 10),
      ],
      Expanded(
        child: Text(
          me?.name ?? '',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
      ),
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            TenkoviStrings.roundTurn(t.round, t.rounds, t.turn),
            style: TextStyle(fontSize: compact ? 14 : 16, color: muted),
          ),
        ),
      ),
    ],
  ),
);

/// The move phase (boards TenkoviPhoneMove, TenkoviPhoneMoveSmall): your tank, the seconds
/// with a draining bar, ◀ ▶ held down to drive, Skok.
class TenkoviMoveScreen extends StatefulWidget {
  const TenkoviMoveScreen({super.key, required this.turn, required this.send, this.me});
  final TenkoviTurn turn;
  final PlayerInfo? me;
  final void Function(Message) send;

  @override
  State<TenkoviMoveScreen> createState() => _MoveState();
}

class _MoveState extends State<TenkoviMoveScreen> {
  /// Fingers on each arrow (two fingers may overlap); the tank drives the way that is held.
  int _left = 0, _right = 0, _sent = 0;
  bool _jumping = false;

  void _update() {
    final dir = _right > 0 ? 1 : _left > 0 ? -1 : 0;
    if (dir != _sent) {
      _sent = dir;
      widget.send(TenkoviDrive(dir));
    }
    setState(() {});
  }

  Widget _arrow(Key key, String label, int dir, double h, Color color) {
    final held = dir < 0 ? _left > 0 : _right > 0;
    void add(int k) {
      if (dir < 0) {
        _left = max(0, _left + k);
      } else {
        _right = max(0, _right + k);
      }
      _update();
    }

    return Expanded(
      child: Semantics(
        button: true,
        label: label,
        child: Listener(
          key: key,
          onPointerDown: (_) => add(1),
          onPointerUp: (_) => add(-1),
          onPointerCancel: (_) => add(-1),
          child: Container(
            height: h,
            decoration: BoxDecoration(
              color: held ? color : raised,
              borderRadius: BorderRadius.circular(24),
              border: held ? Border.all(color: Colors.white, width: 4) : null,
            ),
            child: Center(
              child: CustomPaint(
                size: Size.square(h > 260 ? 96 : 72),
                painter: _TriangleIcon(dir, held ? ink : textColor),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.turn;
    final me = widget.me;
    final color = _colorOf(me);
    return LayoutBuilder(
      builder: (context, box) {
        final compact = box.maxHeight < 740;
        final gap = compact ? 10.0 : 16.0;
        return Scaffold(
          body: SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(12, compact ? 8 : 12, 12, compact ? 12 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(me, t, compact),
                  SizedBox(height: gap),
                  // Which tank is yours: its colour and your name over it on the TV.
                  Container(
                    height: compact ? 84 : 96,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(18)),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 104,
                          height: 64,
                          child: Stack(
                            children: [
                              Positioned.fill(child: CustomPaint(painter: _TankIcon(color))),
                              if (me != null && me.character.isNotEmpty)
                                Positioned(left: 34, top: -2, child: CharacterFace(me.character, 36, color)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(TenkoviStrings.yourTank,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 15, color: muted, fontWeight: FontWeight.w700, height: 1.2)),
                              Text(
                                me?.name ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: compact ? 22 : 24, fontWeight: FontWeight.w900, color: color, height: 1.2),
                              ),
                              const Text(TenkoviStrings.findName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 14, color: Color(0xFFC9C9D8), height: 1.2)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: gap),
                  Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(TenkoviStrings.drive, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, height: 1.15)),
                            Text(TenkoviStrings.thenAim, style: TextStyle(fontSize: 15, color: muted, height: 1.15)),
                          ],
                        ),
                      ),
                      Text.rich(
                        TextSpan(children: [
                          TextSpan(text: '${t.seconds}'),
                          const TextSpan(
                            text: TenkoviStrings.seconds,
                            style: TextStyle(fontSize: 24, color: muted, fontWeight: FontWeight.w700),
                          ),
                        ]),
                        key: const ValueKey('tenkovi-seconds'),
                        style: TextStyle(fontSize: compact ? 56 : 72, fontWeight: FontWeight.w900, height: 1),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  // Drains through the second the TV last told: 5 s in all.
                  TweenAnimationBuilder<double>(
                    key: ValueKey('drain-${t.seconds}'),
                    tween: Tween(begin: t.seconds / 5, end: max(0, t.seconds - 1) / 5),
                    duration: const Duration(seconds: 1),
                    builder: (_, v, _) => ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(value: v, minHeight: 10, color: _amber, backgroundColor: raised),
                    ),
                  ),
                  SizedBox(height: gap),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _arrow(const ValueKey('tenkovi-left'), TenkoviStrings.left, -1, box.maxHeight * 0.36, color),
                        const SizedBox(width: 10),
                        _arrow(const ValueKey('tenkovi-right'), TenkoviStrings.right, 1, box.maxHeight * 0.36, color),
                      ],
                    ),
                  ),
                  SizedBox(height: gap),
                  Semantics(
                    button: true,
                    label: TenkoviStrings.jump,
                    child: Listener(
                      key: const ValueKey('tenkovi-jump'),
                      onPointerDown: (_) {
                        widget.send(const TenkoviJump());
                        setState(() => _jumping = true);
                      },
                      onPointerUp: (_) => setState(() => _jumping = false),
                      onPointerCancel: (_) => setState(() => _jumping = false),
                      child: Container(
                        height: compact ? 100 : 130,
                        decoration: BoxDecoration(
                          color: _jumping ? color : raised,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CustomPaint(size: const Size(56, 44), painter: _JumpIcon(_jumping ? ink : textColor)),
                            const SizedBox(width: 14),
                            Text(
                              TenkoviStrings.jump,
                              style: TextStyle(
                                fontSize: compact ? 34 : 40,
                                fontWeight: FontWeight.w900,
                                color: _jumping ? ink : textColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    TenkoviStrings.driveHint,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15, color: muted),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The firing round (boards TenkoviOffer, TenkoviOfferSmall, TenkoviOfferSmallPicked): pick
/// one of 3 cards, drag the barrel for the angle, set the power, Pucaj. Starts from last
/// turn's angle and power; nothing is picked until the player taps a card.
class TenkoviAimScreen extends StatefulWidget {
  const TenkoviAimScreen({super.key, required this.turn, required this.onFire, this.me});
  final TenkoviTurn turn;
  final PlayerInfo? me;
  final void Function(int angle, int power, TenkoviShell shell) onFire;

  @override
  State<TenkoviAimScreen> createState() => _AimState();
}

class _AimState extends State<TenkoviAimScreen> {
  late int _angle = widget.turn.last?[0] ?? 45;
  late int _power = widget.turn.last?[1] ?? 50;
  TenkoviShell? _pick;
  bool _pressed = false, _dragging = false;

  /// Štit and Popravak are not shot: angle and power grey out (PM, Q3).
  bool get _noAim => _pick == TenkoviShell.shield || _pick == TenkoviShell.repair;

  Widget _step(Key key, String text, double size, VoidCallback? on) => SizedBox(
    width: size,
    height: size,
    child: FilledButton(
      key: key,
      onPressed: on,
      style: FilledButton.styleFrom(
        minimumSize: Size(size, size),
        padding: EdgeInsets.zero,
        backgroundColor: raised,
        foregroundColor: textColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: Text(text, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700)),
    ),
  );

  /// Off (greyed, no touches) for Štit and Popravak.
  Widget _aimPart(Widget child) => IgnorePointer(
    ignoring: _noAim,
    child: Opacity(opacity: _noAim ? 0.35 : 1, child: child),
  );

  Widget _card(TenkoviShell s, TenkoviRarity r, double h) {
    final col = tenkoviRarityColors[r]!;
    final picked = _pick == s;
    final dim = _pick != null && !picked;
    return Opacity(
      opacity: dim ? 0.55 : 1,
      child: Semantics(
        button: true,
        selected: picked,
        label: '${TenkoviStrings.shellName(s)}, ${TenkoviStrings.rarity(r)}: ${TenkoviStrings.effect(s)}',
        child: GestureDetector(
          key: ValueKey('shell-${s.name}'),
          behavior: HitTestBehavior.opaque,
          onTap: _pressed ? null : () => setState(() => _pick = s),
          child: Container(
            height: h,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              // Opaque, so the picked card's glow stays outside it.
              color: Color.alphaBlend(col.withValues(alpha: picked ? 0.26 : 0.09), bg),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: col, width: picked ? 3 : 2),
              boxShadow: [
                if (picked) BoxShadow(color: col.withValues(alpha: 0.75), blurRadius: 22),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
                  alignment: Alignment.center,
                  child: TenkoviIcon(s, size: 30, ink: picked ? textColor : col, cut: bg),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        TenkoviStrings.shellName(s),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, height: 1.05),
                      ),
                      Text(
                        TenkoviStrings.effect(s),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14, color: Color(0xFFC9C9D8), height: 1.0),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                for (var k = 0; k < 4; k++)
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Transform.rotate(
                      angle: pi / 4,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: k <= r.index ? col : raised,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                if (picked) ...[
                  const SizedBox(width: 8),
                  Container(
                    key: const ValueKey('tenkovi-picked'),
                    width: 28,
                    height: 28,
                    decoration: const BoxDecoration(color: textColor, shape: BoxShape.circle),
                    child: const Icon(Icons.check, size: 20, color: ink),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The close-up: the ground around your tank, 3 tank lengths wide; drag the barrel.
  Widget _closeUp(double h, Color color) => LayoutBuilder(
    builder: (context, box) {
      final size = Size(box.maxWidth, h);
      void at(Offset p) {
        final o = _CloseUp.pivot(size, widget.turn);
        var a = atan2(o.dy - p.dy, p.dx - o.dx) * 180 / pi;
        if (a < 0) a = p.dx >= o.dx ? 0 : 180; // below the barrel: flat to that side
        setState(() => _angle = a.round().clamp(0, 180));
      }

      return GestureDetector(
        key: const ValueKey('angle-drag'),
        onPanDown: (d) {
          setState(() => _dragging = true);
          at(d.localPosition);
        },
        onPanUpdate: (d) => at(d.localPosition),
        onPanEnd: (_) => setState(() => _dragging = false),
        onPanCancel: () => setState(() => _dragging = false),
        child: Semantics(
          slider: true,
          label: '${TenkoviStrings.angle}: ${TenkoviStrings.dragBarrel}',
          value: TenkoviStrings.degrees(_angle),
          child: CustomPaint(
            size: size,
            painter: _CloseUp(widget.turn, _angle, color, _dragging),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 0, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(TenkoviStrings.angle,
                      style: TextStyle(fontSize: 14, color: Color(0xFFC9C9D8), fontWeight: FontWeight.w700, height: 1.05)),
                  Text(
                    TenkoviStrings.degrees(_angle),
                    key: const ValueKey('angle-value'),
                    style: TextStyle(fontSize: h < 170 ? 28 : 34, fontWeight: FontWeight.w900, height: 1.05),
                  ),
                  const Text(TenkoviStrings.dragBarrel, style: TextStyle(fontSize: 13, color: Color(0xFFC9C9D8))),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _powerRow(bool compact) {
    final h = compact ? 48.0 : 60.0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(20)),
      child: Row(
        children: [
          _step(const ValueKey('power-minus'), '−', h, _power > 0 ? () => setState(() => _power--) : null),
          const SizedBox(width: 8),
          Expanded(
            child: SizedBox(
              height: h,
              child: Stack(
                children: [
                  SliderTheme(
                    data: SliderThemeData(
                      trackHeight: h,
                      activeTrackColor: _amber.withValues(alpha: 0.3),
                      inactiveTrackColor: bg,
                      thumbColor: _amber,
                      overlayShape: SliderComponentShape.noOverlay,
                      trackShape: const _PillTrack(),
                      thumbShape: RoundSliderThumbShape(enabledThumbRadius: h / 2 - 6, elevation: 3),
                    ),
                    child: Slider(
                      key: const ValueKey('power'),
                      value: _power.toDouble(),
                      max: 100,
                      onChanged: (d) => setState(() => _power = d.round()),
                    ),
                  ),
                  IgnorePointer(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 14),
                      child: Row(
                        children: [
                          const Text(TenkoviStrings.power,
                              style: TextStyle(fontSize: 14, color: Color(0xFFC9C9D8), fontWeight: FontWeight.w700)),
                          const SizedBox(width: 6),
                          Text(
                            '$_power',
                            key: const ValueKey('power-value'),
                            style: TextStyle(fontSize: compact ? 24 : 28, fontWeight: FontWeight.w900),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          _step(const ValueKey('power-plus'), '+', h, _power < 100 ? () => setState(() => _power++) : null),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.turn;
    final me = widget.me;
    return LayoutBuilder(
      builder: (context, box) {
        final compact = box.maxHeight < 740;
        final gap = compact ? 8.0 : 10.0;
        final btn = compact ? 50.0 : 64.0;
        final panel = compact ? 150.0 : 200.0;
        final ready = _pick != null && !_pressed;
        return Scaffold(
          body: SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(12, compact ? 8 : 12, 12, compact ? 12 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(me, t, compact),
                  SizedBox(height: gap),
                  Row(
                    children: [
                      Expanded(child: _windTile(t.wind)),
                      // The first turn has no last shot: the wind takes the row.
                      if (t.last != null) ...[
                        const SizedBox(width: 8),
                        Expanded(child: _lastTile(t.last)),
                      ],
                    ],
                  ),
                  SizedBox(height: gap),
                  SizedBox(
                    height: compact ? 28 : 34,
                    child: Row(
                      children: [
                        const Text(TenkoviStrings.map, style: TextStyle(fontSize: 14, color: muted, fontWeight: FontWeight.w700)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: CustomPaint(
                            key: const ValueKey('tenkovi-map'),
                            painter: _MapStrip(t, _colorOf(me)),
                            size: Size.infinite,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: gap),
                  for (final (i, (s, r)) in t.offer.indexed) ...[
                    if (i > 0) const SizedBox(height: 6),
                    _card(s, r, compact ? 54 : 72),
                  ],
                  SizedBox(height: gap),
                  // The close-up takes the height left over (the board's 390x844 is taller).
                  Expanded(
                    child: _aimPart(
                      Container(
                        constraints: BoxConstraints(minHeight: panel),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(20)),
                        child: LayoutBuilder(
                          builder: (context, inner) => Row(
                            children: [
                              _step(const ValueKey('angle-minus'), '−', btn, _angle > 0 ? () => setState(() => _angle--) : null),
                              const SizedBox(width: 6),
                              Expanded(child: _closeUp(inner.maxHeight, _colorOf(me))),
                              const SizedBox(width: 6),
                              _step(const ValueKey('angle-plus'), '+', btn, _angle < 180 ? () => setState(() => _angle++) : null),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: gap),
                  _aimPart(_powerRow(compact)),
                  SizedBox(height: gap),
                  SizedBox(
                    height: compact ? 68 : 88,
                    child: FilledButton(
                      key: const ValueKey('tenkovi-fire'),
                      style: FilledButton.styleFrom(
                        backgroundColor: _amber,
                        foregroundColor: ink,
                        disabledBackgroundColor: raised,
                        disabledForegroundColor: muted,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                      ),
                      onPressed: ready
                          ? () {
                              setState(() => _pressed = true);
                              widget.onFire(_angle, _power, _pick!);
                            }
                          : null,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _pick == null ? TenkoviStrings.pickFirst : TenkoviStrings.fire,
                          style: TextStyle(fontSize: _pick == null ? 24 : 34, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _windTile(int wind) => Container(
    height: 44,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(14)),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        key: const ValueKey('tenkovi-wind'),
        children: [
          const Text(TenkoviStrings.wind, style: TextStyle(fontSize: 14, color: muted, fontWeight: FontWeight.w700)),
          const SizedBox(width: 8),
          if (wind == 0)
            const Text(TenkoviStrings.noWind, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900))
          else ...[
            Transform.scale(
              scaleX: wind < 0 ? -1 : 1,
              child: const SizedBox(width: 70 * 0.62 + 6, height: 25, child: CustomPaint(painter: _ArrowIcon())),
            ),
            const SizedBox(width: 6),
            Text('${wind.abs()}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
          ],
        ],
      ),
    ),
  );

  Widget _lastTile(List<int>? last) => InkWell(
    key: const ValueKey('tenkovi-last-button'),
    borderRadius: BorderRadius.circular(14),
    onTap: last == null
        ? null
        : () => setState(() {
              _angle = last[0];
              _power = last[1];
            }),
    child: Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(14)),
      child: last == null
          ? const SizedBox.shrink()
          : FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(TenkoviStrings.lastTimeButton,
                      style: TextStyle(fontSize: 14, color: muted, fontWeight: FontWeight.w700, height: 1.1)),
                  Text(
                    TenkoviStrings.lastValues(last[0], last[1]),
                    key: const ValueKey('tenkovi-last'),
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, height: 1.1),
                  ),
                ],
              ),
            ),
    ),
  );
}

/// The ground height at board x [x] from the turn's line (every [TenkoviTurn.groundStep] px),
/// or flat when the TV sent none.
double _groundAt(TenkoviTurn t, double x) {
  final g = t.ground;
  if (g.isEmpty) return 300;
  final f = (x / TenkoviTurn.groundStep).clamp(0.0, g.length - 1.0);
  final i = f.floor(), j = min(i + 1, g.length - 1);
  return g[i] + (g[j] - g[i]) * (f - i);
}

/// The close-up is 3 tank lengths of the board (a tank is 80 px wide on the TV).
const _span = 3 * 80.0;

/// One tank as the TV draws it, 80 wide with its base at the origin.
void _paintTank(Canvas c, Color color) {
  c.drawRRect(
    RRect.fromRectAndRadius(const Rect.fromLTWH(-40, -15, 80, 15), const Radius.circular(7.5)),
    Paint()..color = const Color(0xFF262636),
  );
  final wheel = Paint()..color = const Color(0xFF3A3A4C);
  for (final wx in const [-25.0, -8.3, 8.3, 25.0]) {
    c.drawCircle(Offset(wx, -7.5), 5.8, wheel);
  }
  final turret = Path()
    ..moveTo(-35, -15)
    ..lineTo(-25, -35)
    ..lineTo(25, -35)
    ..lineTo(35, -15)
    ..close();
  c.drawPath(turret, Paint()..color = color);
  c.drawPath(
    turret,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = const Color(0x4D14141E),
  );
}

class _CloseUp extends CustomPainter {
  _CloseUp(this.t, this.angle, this.color, this.dragging);
  final TenkoviTurn t;
  final int angle;
  final Color color;
  final bool dragging;

  /// Where the tank stands in the close-up, and the barrel's pivot (the turret).
  static double _base(Size s) => s.height - 30;
  static Offset pivot(Size s, TenkoviTurn t) {
    final k = s.width / _span;
    final (tilt, _) = _tilt(t);
    return Offset(s.width / 2 + 32 * k * sin(tilt), _base(s) - 32 * k * cos(tilt));
  }

  /// The hull's tilt (radians, clockwise) on the slope under it, and the tank's x.
  static (double, double) _tilt(TenkoviTurn t) {
    final x = (t.x ?? Tenkovi.w ~/ 2).toDouble();
    return (-atan2(_groundAt(t, x + 24) - _groundAt(t, x - 24), 48), x);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / _span;
    final rr = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12));
    canvas.save();
    canvas.clipRRect(rr);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [Color(0xFF131A33), Color(0xFF2E3F78)],
        ).createShader(Offset.zero & size),
    );
    // The real ground, 3 tank lengths around the tank, at the tank's own scale.
    final (tilt, x) = _tilt(t);
    final base = _base(size), h0 = _groundAt(t, x);
    final top = Path(), fill = Path()..moveTo(0, size.height);
    for (var i = 0; i <= 48; i++) {
      final sx = size.width * i / 48;
      final y = base - (_groundAt(t, x - _span / 2 + _span * i / 48) - h0) * k;
      i == 0 ? top.moveTo(sx, y) : top.lineTo(sx, y);
      fill.lineTo(sx, y);
    }
    fill
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(fill, Paint()..color = const Color(0xFF4B3A32));
    canvas.drawPath(
      top,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFF6D8F4E),
    );
    final o = pivot(size, t);
    final len = min(o.dy - 16, size.width / 2 - 24);
    // The half circle the barrel's tip can reach, dotted.
    canvas.drawPoints(
      PointMode.points,
      [for (var a = 0.0; a <= pi + 0.01; a += pi / 18) o + Offset(cos(a), -sin(a)) * len],
      Paint()
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..color = const Color(0x40F4F4F8),
    );
    canvas.save();
    canvas.translate(size.width / 2, base);
    canvas.rotate(tilt);
    canvas.scale(k);
    _paintTank(canvas, color);
    canvas.restore();
    final a = angle * pi / 180;
    final end = o + Offset(cos(a), -sin(a)) * len;
    canvas.drawLine(o, end, Paint()
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.round
      ..color = bg);
    canvas.drawLine(o, end, Paint()
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..color = _amber);
    if (dragging) canvas.drawCircle(end, 34, Paint()..color = _amber.withValues(alpha: 0.22));
    canvas.drawCircle(end, 20, Paint()..color = _amber);
    canvas.drawCircle(end, 20, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = textColor);
    final across = Offset(sin(a), cos(a)) * 7;
    canvas.drawLine(end - across, end + across, Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = bg);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CloseUp old) =>
      old.angle != angle || old.dragging != dragging || old.color != color || !identical(old.t, t);
}

/// The whole map's ground line, small: your tank a dot, a light box where the close-up is.
class _MapStrip extends CustomPainter {
  _MapStrip(this.t, this.color);
  final TenkoviTurn t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8)), Paint()..color = surface);
    final sx = size.width / Tenkovi.w;
    // The ground fills a band of the board's height; flatten it into the strip.
    double hi = 0, lo = Tenkovi.h.toDouble();
    for (final g in t.ground) {
      hi = max(hi, g.toDouble());
      lo = min(lo, g.toDouble());
    }
    if (t.ground.isEmpty) (hi, lo) = (301, 299);
    double y(double h) => 4 + (hi - h) / max(1, hi - lo) * (size.height - 8);
    final line = Path();
    for (var x = 0; x <= Tenkovi.w; x += 20) {
      final p = Offset(x * sx, y(_groundAt(t, x.toDouble())));
      x == 0 ? line.moveTo(p.dx, p.dy) : line.lineTo(p.dx, p.dy);
    }
    final x = (t.x ?? Tenkovi.w ~/ 2).toDouble();
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x * sx, size.height / 2), width: _span * sx, height: size.height - 2),
          const Radius.circular(4)),
      Paint()..color = const Color(0x1FF4F4F8),
    );
    canvas.drawPath(line, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFF6D8F4E));
    final dot = Offset(x * sx, y(_groundAt(t, x)));
    canvas.drawCircle(dot, 5, Paint()..color = color);
    canvas.drawCircle(dot, 5, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = bg);
  }

  @override
  bool shouldRepaint(_MapStrip old) => !identical(old.t, t) || old.color != color;
}

/// Your tank in the move screen's card, in your colour.
class _TankIcon extends CustomPainter {
  const _TankIcon(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height);
    canvas.scale(size.width / 96 * 1.2);
    _paintTank(canvas, color);
  }

  @override
  bool shouldRepaint(_TankIcon old) => old.color != color;
}

/// ◀ or ▶.
class _TriangleIcon extends CustomPainter {
  const _TriangleIcon(this.dir, this.color);
  final int dir;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 40);
    final p = dir < 0
        ? (Path()
            ..moveTo(28, 6)
            ..lineTo(8, 20)
            ..lineTo(28, 34))
        : (Path()
            ..moveTo(12, 6)
            ..lineTo(32, 20)
            ..lineTo(12, 34));
    canvas.drawPath(p..close(), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_TriangleIcon old) => old.dir != dir || old.color != color;
}

/// The jump's dotted arc and arrow head.
class _JumpIcon extends CustomPainter {
  const _JumpIcon(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final arc = Path()
      ..moveTo(4, 40)
      ..cubicTo(10, 6, 40, 6, 48, 30);
    final dots = <Offset>[];
    for (final m in arc.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 10) {
        dots.add(m.getTangentForOffset(d)!.position);
      }
    }
    canvas.drawPoints(PointMode.points, dots, Paint()
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..color = color);
    canvas.drawPath(
      Path()
        ..moveTo(52, 18)
        ..lineTo(49, 34)
        ..lineTo(38, 24)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_JumpIcon old) => old.color != color;
}

/// A slider track that is a pill, as on the boards.
class _PillTrack extends SliderTrackShape with BaseSliderTrackShape {
  const _PillTrack();
  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isEnabled = false,
    bool isDiscrete = false,
    required TextDirection textDirection,
  }) {
    final r = getPreferredRect(
      parentBox: parentBox,
      offset: offset,
      sliderTheme: sliderTheme,
      isEnabled: isEnabled,
      isDiscrete: isDiscrete,
    );
    final rr = RRect.fromRectAndRadius(r, Radius.circular(r.height / 2));
    final c = context.canvas;
    c.drawRRect(rr, Paint()..color = sliderTheme.inactiveTrackColor!);
    c.save();
    c.clipRRect(rr);
    c.drawRect(
      Rect.fromLTRB(r.left, r.top, thumbCenter.dx, r.bottom),
      Paint()..color = sliderTheme.activeTrackColor!,
    );
    c.restore();
  }
}

class _ArrowIcon extends CustomPainter {
  const _ArrowIcon();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 120 * 1.0, size.width / 120);
    canvas.drawLine(
      const Offset(4, 20),
      const Offset(84, 20),
      Paint()
        ..color = textColor
        ..strokeWidth = 11
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      Path()
        ..moveTo(80, 2)
        ..lineTo(114, 20)
        ..lineTo(80, 38)
        ..close(),
      Paint()..color = textColor,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ArrowIcon old) => false;
}
