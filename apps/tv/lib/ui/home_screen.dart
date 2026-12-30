import 'dart:async';
import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../strings.dart';
import 'tv_theme.dart';

/// The games on the home, in the order of the design.
const homeGames = [
  GameKind.curve,
  GameKind.quiz,
  GameKind.vukodlak,
  GameKind.uljez,
  GameKind.objasni,
  GameKind.koliko,
  GameKind.blef,
  GameKind.tkobi,
  GameKind.sumo,
  GameKind.tenkovi,
  GameKind.ideja,
  GameKind.postotak,
  GameKind.skala,
  GameKind.fora,
  GameKind.jeka,
];

/// The console home (docs/design/couchplay-screens/V2Home.dc.html), on a 1920x1080
/// canvas scaled to fit: one game fills the screen with its own background, its
/// name big in the middle with a line about it and its settings; the games
/// before and after peek in from the edges. Left/right change the game, OK
/// plays it, down shows its settings, Back closes them or leaves the app.
///
/// [selected] is the game the session says is chosen (the host's phone moves
/// it too); the screen shows that one, and tells [onSelect] when the remote
/// moves. [onPlay] is OK.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    required this.joinUrl,
    required this.players,
    required this.settings,
    required this.onSelect,
    required this.onPlay,
    this.selected,
    this.hostId,
    this.packs = const {},
    this.hostView = HostView.home,
    this.changed,
    this.packGrid,
    this.onOpenSettings,
    this.onCloseSettings,
    this.quizPacks = 0,
    this.quizQuestions = 0,
    this.notice,
    this.games = homeGames,
    this.playCounts = const {},
    super.key,
  });

  /// `http://<ip>:<port>/`, or null when the TV has no LAN address.
  final String? joinUrl;
  final List<PlayerInfo> players;
  final GameSettings settings;
  final GameKind? selected;

  /// Whose face wears the crown.
  final int? hostId;

  /// Per game with packs: how many are ticked of how many there are (Task 46).
  final Map<GameKind, PackCount> packs;

  String? _packsLine(GameKind k) {
    final c = packs[k];
    return c == null ? null : Strings.packsLine(c.ticked, c.total);
  }

  /// Where the host is (the session says it): the settings panel opens by itself in
  /// [HostView.settings], and the pack screen shows [packGrid] in [HostView.packs] (Task 48).
  final HostView hostView;

  /// The setting change to outline in the panel (cleared by a game change).
  final LobbyChange? changed;

  /// The shown game's packs, on and off, for the pack screen.
  final List<PackTile>? packGrid;

  /// ▼ and Natrag, told to the session, which owns the panel. Without them the home
  /// opens and closes its own panel (no session: tests, previews).
  final VoidCallback? onOpenSettings, onCloseSettings;

  /// How many packs and questions the Kviz has, for its line (0: not known).
  final int quizPacks, quizQuestions;

  /// A line above the help, e.g. why OK did nothing.
  final String? notice;
  final List<GameKind> games;

  /// Starts per game, for the ▲ list.
  final Map<GameKind, int> playCounts;
  final ValueChanged<GameKind> onSelect;
  final ValueChanged<GameKind> onPlay;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late int _i = max(
    0,
    widget.games.indexOf(widget.selected ?? widget.games.first),
  );
  var _localOpen = false;
  var _counts = false; // the ▲ list is up; local, so no phone is told

  // Curve's power-up legend shows when the remote's ▼ opened the panel, not when the host's change did (it would cover the title).
  var _legend = false;

  bool get _settingsOpen =>
      widget.onOpenSettings != null ? widget.hostView == HostView.settings : _localOpen;

  void _openSettings() {
    if (widget.onOpenSettings != null) {
      widget.onOpenSettings!();
    } else {
      setState(() => _localOpen = true);
    }
  }

  void _closeSettings() {
    _legend = false;
    if (widget.onCloseSettings != null) {
      widget.onCloseSettings!();
    } else {
      setState(() => _localOpen = false);
    }
  }
  // The background is still: drawn once, so an idle home asks for no frames at all (the
  // BRAVIA logged 60 frames a second there). Only the change of game fades.
  bool? _reduced;

  GameKind get _game => widget.games[_i];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void didUpdateWidget(HomeScreen old) {
    super.didUpdateWidget(old);
    if (old.hostView == HostView.settings && widget.hostView != HostView.settings) _legend = false;
    final s = widget.selected;
    final k = s == null ? -1 : widget.games.indexOf(s);
    if (k >= 0 && s != old.selected) _i = k;
    if (_i >= widget.games.length) _i = 0;
  }

  void _move(int by) {
    final n = widget.games.length;
    setState(() => _i = (_i + by + n) % n);
    widget.onSelect(_game);
  }

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    final ok = k == LogicalKeyboardKey.select ||
        k == LogicalKeyboardKey.enter ||
        k == LogicalKeyboardKey.numpadEnter ||
        k == LogicalKeyboardKey.gameButtonA;
    if (_counts) {
      if (e is KeyDownEvent && (ok || k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.escape)) {
        setState(() => _counts = false);
      }
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.arrowUp && !_settingsOpen) {
      if (e is KeyDownEvent) setState(() => _counts = true);
    } else if (k == LogicalKeyboardKey.arrowLeft) {
      _move(-1);
    } else if (k == LogicalKeyboardKey.arrowRight) {
      _move(1);
    } else if (k == LogicalKeyboardKey.arrowDown) {
      setState(() => _legend = true);
      _openSettings();
    } else if (k == LogicalKeyboardKey.arrowUp ||
        k == LogicalKeyboardKey.escape) {
      if (k == LogicalKeyboardKey.escape && !_settingsOpen) {
        return KeyEventResult.ignored;
      }
      _closeSettings();
    } else if (e is KeyDownEvent && ok) {
      widget.onPlay(_game);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  /// The host, when they are in the room.
  PlayerInfo? get _host {
    for (final p in widget.players) {
      if (p.id == widget.hostId && p.connected) return p;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final g = _game, n = widget.games.length;
    final prev = widget.games[(_i + n - 1) % n],
        next = widget.games[(_i + 1) % n];
    // With nobody connected the players panel already says we are waiting.
    final fit = widget.players.any((p) => p.connected && !p.bot) ? gameFit(g, widget.players)?.line : null;
    return PopScope(
      // Back closes the settings first; with them closed the system takes it (exit).
      canPop: !_settingsOpen && !_counts,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_counts) {
          setState(() => _counts = false);
        } else {
          _closeSettings();
        }
      },
      child: Focus(
        autofocus: true,
        onKeyEvent: _key,
        child: Scaffold(
          backgroundColor: tvBg,
          body: FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(
              width: 1920,
              height: 1080,
              child: ClipRect(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: AnimatedSwitcher(
                        duration: _reduced == true
                            ? Duration.zero
                            : const Duration(milliseconds: 300),
                        child: _Backdrop(g, key: ValueKey('backdrop-$g')),
                      ),
                    ),
                    _Edge(const ValueKey('prev'), prev, left: true),
                    _Edge(const ValueKey('next'), next, left: false),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 360,
                      child: Column(
                        children: [
                          // Scales a long name ("Ideja za milijun") to stay clear of the side cards.
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 280),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                            Strings.gameName(g),
                            key: ValueKey('title-${Strings.gameName(g)}'),
                            style: const TextStyle(
                              fontSize: 200,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -4,
                              height: 1,
                              color: tvText,
                              shadows: [
                                Shadow(
                                  blurRadius: 40,
                                  offset: Offset(0, 8),
                                  color: Color(0x99000000),
                                ),
                              ],
                            ),
                          ),
                            ),
                          ),
                          // With the line the description is set tighter (1.2): 24 keeps the title's descenders as clear.
                          SizedBox(height: fit == null ? 20 : 24),
                          Text(
                            key: const ValueKey('blurb'),
                            Strings.gameBlurb(g, packs: widget.quizPacks, questions: widget.quizQuestions),
                            style: TextStyle(
                              fontSize: 44,
                              height: fit == null ? null : 1.2,
                              color: const Color(0xFFE6E6F0),
                              shadows: const [
                                Shadow(
                                  blurRadius: 12,
                                  offset: Offset(0, 2),
                                  color: Color(0xB3000000),
                                ),
                              ],
                            ),
                          ),
                          if (fit != null)
                            Text(
                              fit,
                              key: const ValueKey('fit-line'),
                              style: const TextStyle(
                                fontSize: 36,
                                height: 1.2,
                                fontWeight: FontWeight.w700,
                                color: tvAccent,
                                shadows: [Shadow(blurRadius: 12, offset: Offset(0, 2), color: Color(0xB3000000))],
                              ),
                            ),
                          SizedBox(height: fit == null ? 20 : 8),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 200,
                            ),
                            // Scales down instead of cutting the packs off (the longest line, Objasni, does not fit at 34).
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                Strings.homeMeta(
                                  g,
                                  widget.settings,
                                  widget._packsLine(g),
                                ),
                                maxLines: 1,
                                style: const TextStyle(
                                  fontSize: 34,
                                  color: Color(0xFFC9C9D8),
                                ),
                              ),
                            ),
                          ),
                          if (_host != null) ...[
                            const SizedBox(height: 14),
                            // Board UiHomeCard: who picks the game (their character, no gender in the words).
                            Row(
                              key: const ValueKey('host-line'),
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                PlayerFace(_host!.character, 44, playerColors[_host!.colorIndex % playerColors.length]),
                                const SizedBox(width: 14),
                                Text(Strings.homeHost(_host!.name), style: const TextStyle(fontSize: 30, color: Color(0xFFC9C9D8))),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (_settingsOpen)
                      Positioned(
                        left: 0,
                        right: 0,
                        // Curve's panel also holds the power-up legend, so it starts higher.
                        // Lower with the fit line, which makes the card that much taller.
                        top: g == GameKind.curve && _legend ? 278 : fit == null ? 716 : 744,
                        child: Center(
                          child: _SettingsPanel(
                            g,
                            widget.settings,
                            widget._packsLine(g),
                            changed: widget.changed?.game == g ? widget.changed?.key : null,
                            legend: _legend,
                            bots: widget.players.where((p) => p.bot).length,
                            // As the game counts them: a dropped phone does not play.
                            players: widget.players.where((p) => p.connected && !p.bot).length,
                          ),
                        ),
                      )
                    else
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 820,
                        child: Row(
                          key: const ValueKey('page-dots'),
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var k = 0; k < n; k++)
                              Container(
                                width: k == _i ? 40 : 14,
                                height: 14,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: k == _i
                                      ? tvText
                                      : const Color(0x59FFFFFF),
                                  borderRadius: BorderRadius.circular(7),
                                ),
                              ),
                          ],
                        ),
                      ),
                    if (!_settingsOpen && widget.players.any((p) => p.sessionScore > 0))
                      Positioned(left: 0, right: 0, bottom: 108, child: Center(child: _Tonight(widget.players))),
                    Positioned(
                      left: 48,
                      top: 40,
                      child: _JoinPanel(widget.joinUrl),
                    ),
                    if (widget.hostView == HostView.packs && widget.packGrid != null)
                      Positioned.fill(child: _PackGrid(g, widget.packGrid!)),
                    // The players panel takes its place once somebody is here.
                    if (widget.players.isEmpty) const Positioned(
                      left: 0,
                      right: 0,
                      top: 52,
                      child: Center(
                        child: Text(
                          'CouchPlay',
                          style: TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.w900,
                            color: Color(0xBFF4F4F8),
                          ),
                        ),
                      ),
                    ),
                    // Keyed, so the join glow survives the pack screen and the counts opening.
                    Positioned(
                      key: const ValueKey('players-panel'),
                      right: 48,
                      top: 24,
                      child: _Players(
                        widget.players,
                        widget.hostId,
                        // The pack screen and Curve's legend need the room under the top edge.
                        countOnly: (widget.hostView == HostView.packs && widget.packGrid != null) ||
                            (_settingsOpen && _legend && g == GameKind.curve),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 44,
                      child: _Help(widget.notice),
                    ),
                    if (_counts) Positioned.fill(child: _PlayCounts(widget.games, widget.playCounts)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A neighbouring game, half off the screen.
class _Edge extends StatelessWidget {
  const _Edge(Key key, this.kind, {required this.left}) : super(key: key);
  final GameKind kind;
  final bool left;

  @override
  Widget build(BuildContext context) => Positioned(
    left: left ? -80 : null,
    right: left ? null : -80,
    top: 440,
    width: 300,
    height: 200,
    child: Container(
      alignment: left ? Alignment.centerRight : Alignment.centerLeft,
      padding: EdgeInsets.only(left: left ? 0 : 112, right: left ? 112 : 0),
      decoration: BoxDecoration(
        color: const Color(0x12FFFFFF),
        borderRadius: BorderRadius.circular(32),
      ),
      child: Opacity(
        opacity: 0.5,
        child: Text(
          Strings.gameName(kind),
          maxLines: 1,
          style: const TextStyle(
            fontSize: 48,
            fontWeight: FontWeight.w900,
            color: tvText,
          ),
        ),
      ),
    ),
  );
}

/// QR and the address, top left.
class _JoinPanel extends StatelessWidget {
  const _JoinPanel(this.url);
  final String? url;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('join-panel'),
    padding: const EdgeInsets.fromLTRB(14, 14, 28, 14),
    decoration: BoxDecoration(
      color: const Color(0x80000000),
      borderRadius: BorderRadius.circular(24),
    ),
    child: url == null
        ? const SizedBox(
            width: 520,
            child: Text(
              Strings.noWifi,
              style: TextStyle(fontSize: 34, color: tvText),
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 4 modules of quiet zone around a version-3 code, a bit bigger than the sketch:
              // it is read from the couch.
              Container(
                width: 208,
                height: 208,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: QrImageView(
                  data: url!,
                  padding: EdgeInsets.zero,
                  backgroundColor: Colors.white,
                ),
              ),
              const SizedBox(width: 20),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    Strings.homeJoin,
                    style: TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                      color: tvText,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    Strings.homeJoinOr,
                    style: TextStyle(fontSize: 28, color: Color(0xFFC9C9D8)),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    url!
                        .replaceFirst('http://', '')
                        .replaceFirst(RegExp(r'/$'), ''),
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w700,
                      color: tvText,
                    ),
                  ),
                ],
              ),
            ],
          ),
  );
}

/// Who has joined, top right: character and name, two rows of up to eight (board "CouchPlay – 16
/// igrača"). The host has a crown, a dropped phone is faded, and a new face pops in and glows.
class _Players extends StatefulWidget {
  const _Players(this.players, this.hostId, {required this.countOnly});
  final List<PlayerInfo> players;
  final int? hostId;
  final bool countOnly;

  @override
  State<_Players> createState() => _PlayersState();
}

class _PlayersState extends State<_Players> {
  static const _cell = 140.0, _gap = 8.0;

  /// The people who joined in the last 2 s, newest last.
  final _new = <int, Timer>{};

  @override
  void didUpdateWidget(_Players old) {
    super.didUpdateWidget(old);
    final had = {for (final p in old.players) p.id};
    for (final p in widget.players) {
      if (p.bot || had.contains(p.id)) continue;
      _new.remove(p.id)?.cancel();
      _new[p.id] = Timer(const Duration(seconds: 2), () => setState(() => _new.remove(p.id)));
    }
  }

  @override
  void dispose() {
    for (final t in _new.values) {
      t.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final players = widget.players;
    const line = TextStyle(fontSize: 30, color: Color(0xFFC9C9D8));
    if (players.isEmpty) return const Text(Strings.homeNoPlayers, style: line);
    final count = Text(Strings.homeCount(players.length), style: line.copyWith(fontWeight: FontWeight.w900, color: tvText));
    if (widget.countOnly) return count;
    final columns = min(players.length, 8);
    final joined = players.where((p) => _new.containsKey(p.id)).lastOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        SizedBox(
          width: columns * _cell + (columns - 1) * _gap,
          child: Wrap(
            spacing: _gap,
            runSpacing: 4,
            children: [for (final p in players) _face(p)],
          ),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            count,
            if (joined != null) Text(Strings.homeJoined(joined.name), style: line),
          ],
        ),
      ],
    );
  }

  Widget _face(PlayerInfo p) {
    final glowing = _new.containsKey(p.id);
    Widget face = Container(
      key: glowing ? ValueKey('glow-${p.id}') : null,
      width: 80,
      height: 80,
      decoration: !glowing
          ? null
          : const BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(color: _joinColor, spreadRadius: 6),
                BoxShadow(color: Color(0xB34DD9FF), spreadRadius: 8, blurRadius: 36),
              ],
            ),
      child: PlayerDot(playerColors[p.colorIndex % playerColors.length], size: 80, character: p.character),
    );
    if (glowing && !MediaQuery.disableAnimationsOf(context)) {
      face = TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.4, end: 1),
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutBack,
        builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
        child: face,
      );
    }
    return SizedBox(
      key: ValueKey('player-${p.id}'),
      width: _cell,
      child: Opacity(
        opacity: p.connected ? 1 : 0.4,
        child: Column(
          children: [
            const SizedBox(height: 16), // the crown's room, on every face so the row stays level
            Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topCenter,
              children: [
                face,
                if (p.id == widget.hostId)
                  const Positioned(top: -18, child: CustomPaint(key: ValueKey('crown'), size: Size(36, 24), painter: _Crown())),
              ],
            ),
            // The first space breaks the line; a line too wide for the cell shrinks rather than being cut.
            SizedBox(
              height: 60,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.topCenter,
                child: Text(
                  p.name.replaceFirst(' ', '\n'),
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 28,
                    height: 1.05,
                    fontWeight: FontWeight.w700,
                    color: glowing ? _joinColor : tvText,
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

const _joinColor = Color(0xFF4DD9FF);

class _Crown extends CustomPainter {
  const _Crown();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addPolygon(const [Offset(2, 22), Offset(4, 6), Offset(12, 14), Offset(18, 2), Offset(24, 14), Offset(32, 6), Offset(34, 22)], true);
    canvas.drawPath(path, Paint()..color = const Color(0xFFFFC94D));
    canvas.drawPath(path, Paint()..style = PaintingStyle.stroke..strokeWidth = 2..color = const Color(0xFF14141E));
  }

  @override
  bool shouldRepaint(_Crown old) => false;
}

class _Help extends StatelessWidget {
  const _Help(this.notice);
  final String? notice;

  @override
  Widget build(BuildContext context) {
    const muted = TextStyle(fontSize: 30, color: Color(0xFFC9C9D8));
    const key = TextStyle(
      fontSize: 30,
      fontWeight: FontWeight.w700,
      color: tvText,
    );
    Widget icon(IconData d) => Icon(d, size: 40, color: tvText);
    // The notice takes the keys' place for its few seconds: above them it ran into the settings panel.
    if (notice != null) {
      return Text(
        notice!,
        key: const ValueKey('help'),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 36, height: 1.2, fontWeight: FontWeight.w700, color: tvAccent),
      );
    }
    return Row(
        key: const ValueKey('help'),
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          icon(Icons.arrow_left),
          icon(Icons.arrow_right),
          const SizedBox(width: 8),
          const Text(Strings.homeHelpMove, style: muted),
          const SizedBox(width: 48),
          const Text(Strings.homeKeyOk, style: key),
          const SizedBox(width: 10),
          const Text(Strings.homeHelpPlay, style: muted),
          const SizedBox(width: 48),
          icon(Icons.arrow_drop_down),
          const Text(Strings.homeHelpSettings, style: muted),
          const SizedBox(width: 48),
          icon(Icons.arrow_drop_up),
          const Text(Strings.homeHelpCounts, style: muted),
          const SizedBox(width: 48),
          const Text(Strings.homeKeyBack, style: key),
          const SizedBox(width: 10),
          const Text(Strings.homeHelpBack, style: muted),
        ],
      );
  }
}

/// Every game with how many times it was started, most played first (Task 61).
class _PlayCounts extends StatelessWidget {
  const _PlayCounts(this.games, this.counts);
  final List<GameKind> games;
  final Map<GameKind, int> counts;

  @override
  Widget build(BuildContext context) {
    // Equal counts keep the home's order.
    final sorted = [...games]
      ..sort((a, b) {
        final by = (counts[b] ?? 0).compareTo(counts[a] ?? 0);
        return by != 0 ? by : games.indexOf(a).compareTo(games.indexOf(b));
      });
    // A tight line height: eleven rows must clear the TV's overscan.
    // Thirteen games: a size down so they still clear it.
    final tight = games.length > 11;
    final style = TextStyle(fontSize: tight ? 34 : 40, color: tvText, height: 1.15);
    return ColoredBox(
      color: tvBg,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(Strings.playCountsTitle, style: TextStyle(fontSize: tight ? 60 : 72, fontWeight: FontWeight.w900, color: tvText)),
            SizedBox(height: tight ? 20 : 32),
            for (final g in sorted)
              Container(
                key: ValueKey('count-${g.name}'),
                width: 900,
                margin: EdgeInsets.only(bottom: tight ? 6 : 8),
                padding: EdgeInsets.symmetric(horizontal: 40, vertical: tight ? 5 : 8),
                decoration: BoxDecoration(color: tvSurface, borderRadius: BorderRadius.circular(16)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(Strings.gameName(g), style: style),
                    Text('${counts[g] ?? 0}', style: style.copyWith(fontWeight: FontWeight.w900)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// One pack on the pack screen: how many questions (words, prompts), how many with a
/// picture, and whether the host has it on.
typedef PackTile = ({String id, String title, int count, int pictures, bool on});

/// The pack screen on the TV while the host is in it on the phone: every pack of the
/// shown game, the ones that are off dimmed, with the count line (Task 48).
class _PackGrid extends StatelessWidget {
  const _PackGrid(this.kind, this.tiles);
  final GameKind kind;
  final List<PackTile> tiles;

  @override
  Widget build(BuildContext context) {
    final on = tiles.where((t) => t.on).toList();
    final questions = on.fold<int>(0, (a, t) => a + t.count);
    final pictures = on.fold<int>(0, (a, t) => a + t.pictures);
    return Container(
      key: const ValueKey('pack-grid'),
      color: tvBg, // opaque: the QR and the game edges behind it ghosted through
      padding: const EdgeInsets.fromLTRB(96, 150, 96, 120),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(Strings.packGridTitle(kind), style: const TextStyle(fontSize: 64, fontWeight: FontWeight.w900, color: tvText)),
          const SizedBox(height: 8),
          Text(Strings.packGridSummary(on.length, tiles.length, kind == GameKind.ideja ? null : questions, pictures), style: const TextStyle(fontSize: 40, color: Color(0xFFC9C9D8))),
          const SizedBox(height: 28),
          Expanded(
            child: LayoutBuilder(
              builder: (_, box) {
                // As many columns as the packs need to fit the height: 4, or 5 when there are many.
                final cols = tiles.length > 16 ? 5 : 4;
                final rows = (tiles.length / cols).ceil().clamp(1, 99);
                const gap = 16.0;
                final w = (box.maxWidth - gap * (cols - 1)) / cols;
                final h = ((box.maxHeight - gap * (rows - 1)) / rows).clamp(0.0, 130.0);
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [for (final t in tiles) _tile(t, w, h)],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(PackTile t, double w, double h) => Opacity(
        key: ValueKey(t.on ? 'pack-tile-${t.id}' : 'pack-off-${t.id}'),
        opacity: t.on ? 1 : 0.4,
        child: Container(
          width: w,
          height: h,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: t.on ? const Color(0xFF2A2A3A) : const Color(0xFF1F1F2C),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: t.on ? tvAccent : const Color(0xFF55556A), width: 3),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(t.title, maxLines: 1, style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w900, color: tvText)),
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(Strings.packTileLine(t.count, t.pictures), maxLines: 1, style: const TextStyle(fontSize: 30, color: Color(0xFFC9C9D8))),
              ),
            ],
          ),
        ),
      );
}

/// How many of a game's packs are ticked, of how many there are.
typedef PackCount = ({int ticked, int total});

/// The game's current settings (the host sets them on the phone).
class _SettingsPanel extends StatelessWidget {
  const _SettingsPanel(this.kind, this.settings, this.packsLine, {this.changed, this.legend = false, this.bots = 0, this.players = 0});
  final GameKind kind;
  final GameSettings settings;
  final String? packsLine;

  /// The GameSettings key of the row the host just changed (outlined).
  final String? changed;

  /// Curve: the power-up legend under the rows (only after ▼).
  final bool legend;

  /// How many robots are in (Kviz and Curve have a robots setting).
  final int bots;

  /// How many are in: it decides how many impostors really play.
  final int players;

  @override
  Widget build(BuildContext context) {
    final wide = kind == GameKind.curve && legend;
    // Rows of one or two items; the pack name is long, so it gets a row of its own.
    final rows = <List<(String, String, String)>>[
      if (packsLine != null && kind != GameKind.quiz) [(Strings.settingPack, packsLine!, '${kind.name}OffPacks')],
      ...switch (kind) {
      GameKind.quiz => [
        [(Strings.settingPack, packsLine ?? '–', 'quizOffPacks')],
        [
          (Strings.settingQuestions, '${settings.quizQuestions}', 'quizQuestions'),
          (Strings.settingAnswerTime, '${settings.quizSeconds} s', 'quizSeconds'),
        ],
        [(Strings.settingReveal, '${settings.revealSeconds} s', 'revealSeconds'), (Strings.settingBots, '$bots', 'bots')],
      ],
      GameKind.curve => [
        // With the legend the card is wide: all four on one row, to keep it short.
        if (wide)
          [
            (Strings.settingMode, Strings.curveModeName(settings.curveMode), 'curveMode'),
            (Strings.settingCountdown, '${settings.curveCountdown} s', 'curveCountdown'),
            (Strings.settingBots, '$bots', 'bots'),
            (Strings.settingTarget, Strings.winPointsName(settings.curveTarget), 'curveTarget'),
          ]
        else ...[
          [
            (Strings.settingMode, Strings.curveModeName(settings.curveMode), 'curveMode'),
            (Strings.settingCountdown, '${settings.curveCountdown} s', 'curveCountdown'),
          ],
          [(Strings.settingBots, '$bots', 'bots'), (Strings.settingTarget, Strings.winPointsName(settings.curveTarget), 'curveTarget')],
        ],
      ],
      GameKind.vukodlak => [
          [
            (Strings.settingRoles, Strings.rolesCount(settings.wolfRoles.length), 'wolfRoles'),
            (Strings.settingHideRoles, settings.wolfHideRoles ? Strings.yes : Strings.no, 'wolfHideRoles'),
          ],
        ],
      GameKind.uljez => [
          [
            (Strings.settingImpostors, '${uljezImpostorCount(players, settings.uljezImpostors)}', 'uljezImpostors'),
          ],
        ],
      GameKind.objasni => [
          [
            (Strings.settingTurn, '${settings.objasniSeconds} s', 'objasniSeconds'),
            (Strings.settingTarget, '${settings.objasniTarget}', 'objasniTarget'),
          ],
        ],
      GameKind.koliko => [
          [
            (Strings.settingAnswerTime, '${settings.kolikoSeconds} s', 'kolikoSeconds'),
            (Strings.settingQuestions, '${settings.kolikoQuestions}', 'kolikoQuestions'),
          ],
        ],
      GameKind.blef => [
          [(Strings.settingQuestions, '${settings.blefQuestions}', 'blefQuestions')],
        ],
      GameKind.tkobi => [
          [(Strings.settingQuestions, '${settings.tkobiPrompts}', 'tkobiPrompts')],
        ],
      GameKind.sumo => [
          [
            (Strings.settingMap, Strings.sumoMapName(settings.sumoMap), 'sumoMap'),
            (Strings.settingPowerUps, settings.sumoPowerUps ? Strings.yes : Strings.no, 'sumoPowerUps'),
          ],
          [(Strings.settingTarget, Strings.winPointsName(settings.sumoTarget), 'sumoTarget')],
        ],
      GameKind.tenkovi => [
          [
            (Strings.settingMap, Strings.tenkoviMapName(settings.tenkoviMap), 'tenkoviMap'),
            (Strings.settingRounds, '${settings.tenkoviRounds}', 'tenkoviRounds'),
          ],
        ],
      GameKind.postotak || GameKind.skala || GameKind.fora || GameKind.jeka => const [],
      GameKind.ideja => [
          [
            (Strings.settingIdejaRounds, '${settings.idejaRounds}', 'idejaRounds'),
            (Strings.settingIdejaThink, '${settings.idejaThink} s', 'idejaThink'),
          ],
          [(Strings.settingIdejaPitch, '${settings.idejaPitch} s', 'idejaPitch')],
        ],
      },
    ];
    Widget item((String, String, String) it) {
      final text = Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '${it.$1}: ',
              style: const TextStyle(color: tvMuted),
            ),
            TextSpan(
              text: it.$2,
              style: TextStyle(color: it.$3 == changed ? tvAccent : tvText, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 34),
      );
      if (it.$3 != changed) return text;
      // The row the host just changed: outlined in the accent (still, no animation).
      return Container(
        key: const ValueKey('row-changed'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        decoration: BoxDecoration(border: Border.all(color: tvAccent, width: 3), borderRadius: BorderRadius.circular(14)),
        child: text,
      );
    }
    return Container(
      key: const ValueKey('game-card'),
      width: wide ? 1640 : 1360,
      padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 28),
      decoration: BoxDecoration(
        color: wide ? const Color(0xFA1F1F2C) : const Color(0xE61F1F2C),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: tvAccent, width: 3),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              // The wide card's four settings each take their own width: equal quarters cut the long ones.
              child: wide && row.length > 2
                  ? SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 24,
                        children: [for (final it in row) item(it)],
                      ),
                    )
                  : Row(
                      children: [
                        for (var j = 0; j < row.length; j++) ...[
                          if (j > 0) const SizedBox(width: 32),
                          Expanded(child: item(row[j])),
                        ],
                      ],
                    ),
            ),
          if (wide) ...[
            const SizedBox(height: 10),
            const Text(Strings.legendTitle, style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700, color: tvText)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 36,
              runSpacing: 6,
              children: [for (final k in PowerUpKind.values) _LegendEntry(k)],
            ),
          ],
        ],
      ),
    );
  }
}

/// One power-up in the legend: its icon, its name and time, and what it does in one line.
class _LegendEntry extends StatelessWidget {
  const _LegendEntry(this.kind);
  final PowerUpKind kind;

  @override
  Widget build(BuildContext context) {
    final info = powerUpTexts[kind]!;
    return SizedBox(
      key: ValueKey('legend-${kind.name}'),
      width: 480,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PowerUpIcon(kind, 64),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: info.name, style: TextStyle(fontWeight: FontWeight.w700, color: PowerUpIcon.colorOf(kind))),
                    TextSpan(text: ' · ${info.time}', style: const TextStyle(color: tvMuted)),
                  ]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 30),
                ),
                Text(info.what, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 28, color: tvMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One ribbon of the Curve card's art (docs/design/couchplay-screens/V2Home.dc.html).
class HomeRibbon {
  HomeRibbon(this.path, this.color, this.alpha, {this.dashed = false});
  final Path path;
  final Color color;
  final double alpha;
  final bool dashed;
  final double width = 44;
}

/// Curve's art follows Curve's rule: lines never cross or touch (crossing is death), so the
/// four ribbons run side by side with gaps. Same shapes as the canvas (031034e).
final homeCurveRibbons = <HomeRibbon>[
  HomeRibbon(
    Path()
      ..moveTo(-40, 180)
      ..cubicTo(300, 120, 520, 300, 820, 220)
      ..cubicTo(1120, 140, 1320, 80, 1560, 200)
      ..lineTo(1640, 240),
    const Color(0xFF2ECC71),
    0.45,
  ),
  HomeRibbon(
    Path()
      ..moveTo(-40, 760)
      ..cubicTo(260, 640, 520, 860, 820, 740)
      ..cubicTo(1120, 620, 1300, 600, 1560, 720),
    const Color(0xFFFF4D6D),
    0.55,
  ),
  HomeRibbon(
    Path()
      ..moveTo(1700, 1120)
      ..cubicTo(1760, 900, 1660, 760, 1820, 560)
      ..cubicTo(1980, 360, 1960, 360, 1880, 300),
    const Color(0xFF22B8F0),
    0.4,
  ),
  HomeRibbon(
    Path()
      ..moveTo(-40, 1000)
      ..cubicTo(200, 940, 420, 1040, 640, 960),
    const Color(0xFFFFB020),
    0.4,
    dashed: true,
  ),
];

/// Each game's own background, drawn in code, once (it does not move).
/// shapes a little; it stands still with reduced motion.
class _Backdrop extends StatelessWidget {
  const _Backdrop(this.kind, {super.key});
  final GameKind kind;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: const Alignment(-0.3, -1),
        end: const Alignment(0.3, 1),
        colors: switch (kind) {
          GameKind.curve => const [Color(0xFF0B0B18), Color(0xFF1A1236)],
          GameKind.quiz => const [Color(0xFF0E1A2E), Color(0xFF132744)],
          GameKind.vukodlak => const [Color(0xFF05060F), Color(0xFF101A3A)],
              GameKind.uljez => const [Color(0xFF1A0E2E), Color(0xFF2A1646)],
          GameKind.objasni => const [Color(0xFF2A1410), Color(0xFF14283A)],
          GameKind.koliko => const [Color(0xFF0B1F1A), Color(0xFF12304A)],
          GameKind.blef => const [Color(0xFF3A2008), Color(0xFF2A0E0E)],
          GameKind.tkobi => const [Color(0xFF2A1030), Color(0xFF3A1430)],
          GameKind.sumo => const [Color(0xFF2A1020), Color(0xFF15101E)],
          GameKind.tenkovi => const [Color(0xFF0E1A2E), Color(0xFF2A1A12)],
          GameKind.postotak => const [Color(0xFF1A0F2B), Color(0xFF0F2A3A)],
          GameKind.skala => const [Color(0xFF2B160F), Color(0xFF0F1F3A)],
          GameKind.fora || GameKind.jeka => const [Color(0xFF0B1F1A), Color(0xFF12304A)],
          GameKind.ideja => const [Color(0xFF3A2E10), Color(0xFF14141E)],
        },
      ),
    ),
    // Two layers: the moving shapes (redrawn with the drift) and the vignette, which never
    // changes, so the engine keeps it as a picture instead of drawing a full-screen
    // gradient 8 times a second.
    child: Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(child: CustomPaint(painter: _ArtPainter(kind), isComplex: true, size: Size.infinite)),
        const RepaintBoundary(child: CustomPaint(painter: _Vignette(), isComplex: true, size: Size.infinite)),
      ],
    ),
  );
}

/// Where the Skala card's scale and needle are drawn (1920x1080 space, stroke widths included).
@visibleForTesting
const skalaArtRects = [Rect.fromLTRB(156, 881, 1764, 929), Rect.fromLTRB(1210, 840, 1270, 937)];

/// Fora's and Jeka's art, the same way (never under the title, tagline, facts line or dots).
@visibleForTesting
const foraArtRects = [Rect.fromLTRB(230, 470, 530, 850), Rect.fromLTRB(1410, 550, 1690, 770)];
@visibleForTesting
const jekaArtRects = [Rect.fromLTRB(240, 455, 525, 865), Rect.fromLTRB(1405, 595, 1690, 665)];

class _ArtPainter extends CustomPainter {
  const _ArtPainter(this.kind);
  final GameKind kind;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 1920, size.height / 1080);
    const a = 0.0, b = 1.0; // where the shapes rest
    switch (kind) {
      case GameKind.curve:
        for (final r in homeCurveRibbons) {
          final paint = Paint()
            ..color = r.color.withValues(alpha: r.alpha)
            ..style = PaintingStyle.stroke
            ..strokeWidth = r.width
            ..strokeCap = StrokeCap.round;
          if (!r.dashed) {
            canvas.drawPath(r.path, paint);
          } else {
            // 260 on, 70 off, along the line (the canvas's stroke-dasharray).
            for (final m in r.path.computeMetrics()) {
              for (var d = 0.0; d < m.length; d += 330) {
                canvas.drawPath(m.extractPath(d, min(d + 260, m.length)), paint);
              }
            }
          }
        }
      case GameKind.quiz:
        void tile(
          double x,
          double y,
          double deg,
          Color c,
          double o,
          double wobble,
        ) {
          canvas.save();
          canvas.translate(x + 210, y + 210);
          canvas.rotate((deg + wobble) * pi / 180);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTWH(-210, -210, 420, 420),
              const Radius.circular(60),
            ),
            Paint()..color = c.withValues(alpha: o),
          );
          canvas.restore();
        }
        tile(120, 120, -12, const Color(0xFFFF4D6D), 0.45, 2 * a);
        tile(1380, 80, 10, const Color(0xFF22B8F0), 0.45, -2 * b);
        tile(1360, 620, -8, const Color(0xFF2ECC71), 0.4, 2 * b);
        tile(140, 620, 14, const Color(0xFFFFB020), 0.4, -2 * a);
      case GameKind.vukodlak:
        // A big moon over a dark ridge; the stars twinkle.
        canvas.drawCircle(const Offset(1460, 300), 220, Paint()..color = const Color(0xD9F2E9C9));
        for (var i = 0; i < 18; i++) {
          final tw = 0.25 + 0.75 * (0.5 + 0.5 * sin(i * 1.7));
          canvas.drawCircle(Offset(80.0 + (i * 211) % 1300, 60.0 + (i * 97) % 380), 1.5 + i % 3, Paint()..color = Color.fromRGBO(255, 255, 255, tw));
        }
        const xs = <double>[160, 260, 380, 520, 680, 820, 980, 1140, 1300, 1460, 1620, 1780, 1920];
        const ys = <double>[720, 780, 680, 770, 700, 790, 690, 780, 700, 790, 720, 780, 720];
        final ridge = Path()..moveTo(0, 820);
        for (var i = 0; i < xs.length; i++) {
          ridge.lineTo(xs[i], ys[i]);
        }
        canvas.drawPath(ridge..lineTo(1920, 1080)..lineTo(0, 1080)..close(), Paint()..color = const Color(0xFF05060F));
      case GameKind.uljez:
        // A purple table with the players' seats round it, swaying a little.
        canvas.drawOval(Rect.fromCenter(center: const Offset(960, 650), width: 1100, height: 520), Paint()..color = const Color(0x8C3A2A55));
        canvas.drawOval(Rect.fromCenter(center: const Offset(960, 640), width: 1040, height: 490), Paint()..color = const Color(0x8C4A3670));
        for (var i = 0; i < 6; i++) {
          final a = -pi / 2 + i * 2 * pi / 6;
          canvas.drawCircle(Offset(960 + 700 * cos(a), 640 + 360 * sin(a)), 64, Paint()..color = playerColors[i].withValues(alpha: 0.45));
        }
      case GameKind.objasni:
        // Two teams, one on each side, and a speech bubble between them.
        canvas.drawCircle(const Offset(300, 640), 330, Paint()..color = const Color(0x40FF4D6D));
        canvas.drawCircle(const Offset(1620, 640), 330, Paint()..color = const Color(0x4022B8F0));
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(700, 760, 520, 190), const Radius.circular(70)), Paint()..color = const Color(0x24FFFFFF));
      case GameKind.koliko:
        // A number line with its ticks and a marker on it.
        final line = Paint()..color = const Color(0x55FFFFFF)..strokeWidth = 8..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(160, 800), const Offset(1760, 800), line);
        for (var i = 0; i <= 10; i++) {
          canvas.drawLine(Offset(160 + i * 160.0, 770), Offset(160 + i * 160.0, 830), line);
        }
        canvas.drawCircle(const Offset(1020, 800), 38, Paint()..color = const Color(0xAA2ECC71));
      case GameKind.blef:
        // Three cards, one of them is not what it says.
        for (var i = 0; i < 3; i++) {
          canvas.save();
          canvas.translate(560.0 + i * 400, 720);
          canvas.rotate((i - 1) * 0.18);
          canvas.drawRRect(
              RRect.fromRectAndRadius(const Rect.fromLTWH(-150, -190, 300, 380), const Radius.circular(36)),
              Paint()..color = [const Color(0x38FF4D6D), const Color(0x38F5E94B), const Color(0x389B5CFF)][i]);
          canvas.restore();
        }
      case GameKind.tkobi:
        // Everybody in the room, round a ring.
        for (var i = 0; i < 8; i++) {
          final a = -pi / 2 + i * 2 * pi / 8;
          canvas.drawCircle(Offset(960 + 760 * cos(a), 640 + 380 * sin(a)), 56, Paint()..color = playerColors[i].withValues(alpha: 0.4));
        }
      case GameKind.sumo:
        // The ring on the right with four wrestlers in it (SumoTvHome board), a second ring bottom left.
        final ring = Paint()..color = const Color(0x47FFFFFF)..style = PaintingStyle.stroke..strokeWidth = 12;
        canvas.drawCircle(const Offset(1520, 560), 260, Paint()..color = const Color(0x0DFFFFFF));
        canvas.drawCircle(const Offset(1520, 560), 260, ring);
        canvas.drawCircle(const Offset(1520, 560), 330, Paint()..color = const Color(0x1FFFFFFF)..style = PaintingStyle.stroke..strokeWidth = 12);
        canvas.drawCircle(const Offset(1440, 580), 66, Paint()..color = playerColors[0].withValues(alpha: 0.7));
        canvas.drawCircle(const Offset(1610, 500), 52, Paint()..color = playerColors[3].withValues(alpha: 0.7));
        canvas.drawCircle(const Offset(1560, 680), 44, Paint()..color = playerColors[1].withValues(alpha: 0.65));
        canvas.drawCircle(const Offset(1400, 440), 38, Paint()..color = playerColors[2].withValues(alpha: 0.6));
        canvas.drawCircle(const Offset(260, 880), 220, Paint()..color = const Color(0x1AFFFFFF)..style = PaintingStyle.stroke..strokeWidth = 14);
        canvas.drawCircle(const Offset(240, 860), 54, Paint()..color = playerColors[4].withValues(alpha: 0.55));
      case GameKind.tenkovi:
        // Hills with three tanks, and the faint arcs of shells crossing.
        double hillY(double x) => 780 + 70 * sin(x / 210) + 30 * sin(x / 83);
        final hill = Path()..moveTo(0, 1080)..lineTo(0, hillY(0));
        for (var x = 40.0; x <= 1920; x += 40) {
          hill.lineTo(x, hillY(x));
        }
        hill..lineTo(1920, 1080)..close();
        canvas.drawPath(hill, Paint()..color = const Color(0x4D7FD8A8));
        final arc = Paint()
          ..color = const Color(0x55FFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6;
        canvas.drawPath(Path()..moveTo(300, hillY(300) - 30)..quadraticBezierTo(630, 80, 960, hillY(960) - 30), arc);
        canvas.drawPath(Path()..moveTo(1560, hillY(1560) - 30)..quadraticBezierTo(1260, 140, 960, hillY(960) - 30), arc);
        for (var i = 0; i < 3; i++) {
          final x = 300.0 + i * 630;
          canvas.drawCircle(Offset(x, hillY(x) - 22), 34, Paint()..color = playerColors[i * 3].withValues(alpha: 0.7));
        }
      case GameKind.postotak:
        // A pie with a slice cut out, and a faint ring round it.
        final pie = Rect.fromCircle(center: const Offset(1500, 600), radius: 280);
        canvas.drawArc(pie, -pi / 2, 2 * pi * 0.62, true, Paint()..color = const Color(0x3822B8F0));
        canvas.drawArc(pie.translate(26, -26), -pi / 2 + 2 * pi * 0.62, 2 * pi * 0.38, true, Paint()..color = const Color(0x40FF4D6D));
        canvas.drawCircle(const Offset(1500, 600), 340, Paint()..color = const Color(0x1AFFFFFF)..style = PaintingStyle.stroke..strokeWidth = 10);
      case GameKind.skala:
        // A scale with its ticks and a needle on it, cold to hot. It sits in the free band between the pager
        // dots (y 820-834) and the key hints (y 990+), clear of the card's text and the dots (PM, Task 70).
        final scale = Paint()..color = const Color(0x55FFFFFF)..strokeWidth = 8..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(160, 905), const Offset(1760, 905), scale);
        for (var i = 0; i <= 10; i++) {
          canvas.drawLine(Offset(160 + i * 160.0, 885), Offset(160 + i * 160.0, 925), scale);
        }
        canvas.drawLine(const Offset(1240, 880), const Offset(1240, 930), Paint()..color = const Color(0xAAFF4D6D)..strokeWidth = 14..strokeCap = StrokeCap.round);
        canvas.drawCircle(const Offset(1240, 870), 30, Paint()..color = const Color(0xAAFF4D6D));
      case GameKind.fora:
        // Two answer cards on the left (the funnier one tinted), vote marks on the right.
        void answer(double x, double y, double angle, Color c) {
          canvas.save();
          canvas.translate(x, y);
          canvas.rotate(angle);
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 280, height: 150), const Radius.circular(28)), Paint()..color = c);
          final line = Paint()..color = const Color(0x66FFFFFF)..strokeWidth = 14..strokeCap = StrokeCap.round;
          canvas.drawLine(const Offset(-80, -20), const Offset(80, -20), line);
          canvas.drawLine(const Offset(-80, 24), const Offset(10, 24), line);
          canvas.restore();
        }
        answer(375, 560, -0.08, const Color(0x667CE38B));
        answer(385, 760, 0.06, const Color(0x4DE0A070));
        for (var i = 0; i < 5; i++) {
          canvas.drawCircle(Offset(1440 + i * 54.0, 580), 22, Paint()..color = playerColors[i * 3 % playerColors.length].withValues(alpha: 0.85));
        }
        for (var i = 0; i < 3; i++) {
          canvas.drawCircle(Offset(1440 + i * 54.0, 740), 22, Paint()..color = playerColors[(i * 3 + 1) % playerColors.length].withValues(alpha: 0.6));
        }
      case GameKind.jeka:
        // Clue notes on the left, the hidden word as empty letter boxes on the right.
        void note(double x, double y, double angle, Color c) {
          canvas.save();
          canvas.translate(x, y);
          canvas.rotate(angle);
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 160, height: 140), const Radius.circular(24)), Paint()..color = c);
          canvas.drawLine(const Offset(-40, 0), const Offset(40, 0), Paint()..color = const Color(0x66FFFFFF)..strokeWidth = 14..strokeCap = StrokeCap.round);
          canvas.restore();
        }
        note(335, 540, -0.15, const Color(0x66FFC94D));
        note(430, 650, 0.1, const Color(0x5922B8F0));
        note(345, 780, 0.05, const Color(0x59FF4D6D));
        for (var i = 0; i < 4; i++) {
          final box = RRect.fromRectAndRadius(Rect.fromLTWH(1410 + i * 72.0, 600, 60, 60), const Radius.circular(14));
          canvas.drawRRect(box, Paint()..color = i == 2 ? const Color(0x4D7CE38B) : const Color(0x1AFFFFFF));
          canvas.drawRRect(box, Paint()..color = const Color(0x55FFFFFF)..style = PaintingStyle.stroke..strokeWidth = 5);
        }
      case GameKind.ideja:
        // Cheques on the left, word cards on the right.
        void card(double x, double y, double angle, double w, double h, Color c) {
          canvas.save();
          canvas.translate(x, y);
          canvas.rotate(angle);
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: w, height: h), const Radius.circular(28)), Paint()..color = c);
          canvas.drawLine(Offset(-w / 3, 0), Offset(w / 4, 0), Paint()..color = const Color(0x66FFFFFF)..strokeWidth = 14..strokeCap = StrokeCap.round);
          canvas.restore();
        }
        card(250, 520, -0.2, 380, 180, const Color(0x4DFFC94D));
        card(300, 760, 0.12, 380, 180, const Color(0x33E0A070));
        card(1650, 500, 0.18, 300, 200, const Color(0x477CE38B));
        card(1600, 760, -0.1, 300, 200, const Color(0x40FFC94D));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ArtPainter old) => old.kind != kind;
}

/// A shade that pulls the eye to the middle. Never changes.
class _Vignette extends CustomPainter {
  const _Vignette();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const RadialGradient(
          radius: 0.7,
          colors: [Color(0x26000000), Color(0xBF000000)],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_Vignette old) => false;
}

/// Tonight's totals along the bottom, once a game has been played: a small strip, leader first.
class _Tonight extends StatelessWidget {
  const _Tonight(this.players);
  final List<PlayerInfo> players;

  @override
  Widget build(BuildContext context) {
    final sorted = [...players]..sort((a, b) => b.sessionScore.compareTo(a.sessionScore)); // stable: ties keep join order
    // Over 8, two lines rather than names too small to read.
    final half = sorted.length > 8 ? (sorted.length + 1) ~/ 2 : sorted.length;
    Widget line(List<PlayerInfo> part, {bool label = false}) => FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (label) const Text(Strings.tonight, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: tvMuted)),
              for (final p in part) ...[
                const SizedBox(width: 36),
                PlayerDot(playerColors[p.colorIndex % playerColors.length], size: 40, character: p.character),
                const SizedBox(width: 10),
                Text(p.name, maxLines: 1, style: const TextStyle(fontSize: 30, color: tvText)),
                const SizedBox(width: 10),
                Text('${p.sessionScore}', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: tvText)),
              ],
            ],
          ),
        );
    return Container(
      key: const ValueKey('tonight'),
      constraints: const BoxConstraints(maxWidth: 1800),
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 10),
      decoration: BoxDecoration(color: const Color(0x80000000), borderRadius: BorderRadius.circular(sorted.length > 8 ? 40 : 999)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          line(sorted.sublist(0, half), label: true),
          if (half < sorted.length) line(sorted.sublist(half)),
        ],
      ),
    );
  }
}
