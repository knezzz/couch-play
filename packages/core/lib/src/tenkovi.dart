import 'dart:math';
import 'dart:typed_data';

// Tenkovi rules: a side view, y goes UP (0 is the bottom edge). Pure and
// deterministic: the same seed and the same inputs give the same volley, tick
// by tick. No Flutter, no clock: the TV calls [TenkoviRound.tick] at 60 Hz.

enum TenkoviMap { earth, moon, mars }

/// The first four keep their index (the phone sends it); new ones go last.
/// [bomblet], [spark] and [airbomb] are only ever born from a Kasetna, a
/// Vatromet and a Zračni napad. [shield] and [repair] are never shot.
enum TenkoviShell {
  grenade,
  heavy,
  cluster,
  bomblet,
  digger,
  dirt,
  bouncer,
  roller,
  napalm,
  nuke,
  homing,
  firework,
  spark,
  mine,
  airstrike,
  laser,
  shotgun,
  drill,
  sticky,
  teleport,
  shield,
  repair,
  airbomb,
}

/// How often a weapon turns up in the offer (the phone's tile color).
enum TenkoviRarity { common, rare, epic, legendary }

/// The host's choice of map: one of the three, or a new one every round.
enum TenkoviMapPick { earth, moon, mars, random }

extension TenkoviMapRules on TenkoviMap {
  /// px/s^2 downwards.
  double get gravity => switch (this) {
        TenkoviMap.earth => 600,
        TenkoviMap.moon => 240,
        TenkoviMap.mars => 380,
      };

  /// Wind strength in steps of -10..10 (sign = direction), drawn every turn:
  /// Zemlja 0-5, Mjesec none, Mars 5-10.
  (int, int) get windSteps => switch (this) {
        TenkoviMap.earth => (0, 5),
        TenkoviMap.moon => (0, 0),
        TenkoviMap.mars => (5, 10),
      };
}

/// What one player sends with Pucaj.
class TenkoviAim {
  const TenkoviAim(this.angle, this.power, this.shell);

  /// 0 right, 90 up, 180 left.
  final int angle;

  /// 0-100.
  final int power;
  final TenkoviShell shell;

  @override
  bool operator ==(Object other) =>
      other is TenkoviAim && other.angle == angle && other.power == power && other.shell == shell;
  @override
  int get hashCode => Object.hash(angle, power, shell);
}

class TenkoviTank {
  TenkoviTank(this.id, this.fx);
  final int id;

  /// Where the tank is across the board; [x] is the ground column under it.
  double fx;
  int get x => fx.round().clamp(0, Tenkovi.w - 1);
  int hp = Tenkovi.maxHp;

  /// Štit: half damage until this volley is over.
  bool shield = false;

  /// Height of the tank's tracks: the ground under it, or higher while in the air.
  double y = 0;
  bool get alive => hp > 0;

  /// Move phase input: -1 left, 0 stop, 1 right. [facing] is the way it last
  /// drove; a jump goes that way.
  int drive = 0, facing = 1;
  bool jumpAsked = false;

  /// In the air (a jump, off a cliff, or its ground blown away): its speed, the
  /// highest point of this fall, and whose doing the fall is (TkHurt.by).
  bool airborne = false;
  double vx = 0, vy = 0, airTop = 0;
  int fallBy = 0;

  /// In the air on a pit jump: its landing costs no HP (the player can't see
  /// past the rim). Cleared when it lands.
  bool pitJump = false;

  /// This turn's 3 weapons, dealt when the firing round starts; gone with the
  /// volley. Private: the TV sends it only to this tank's phone.
  List<TenkoviShell> offer = const [];
}

class TenkoviShot {
  TenkoviShot(this.owner, this.shell, this.x, this.y, this.vx, this.vy);
  final int owner;
  final TenkoviShell shell;
  double x, y, vx, vy;
  int age = 0;

  /// Ticks it still waits in the barrel (the 2nd and 3rd shell of a Granata burst).
  int wait = 0;

  /// Odskočna: ground touches so far. Kotrljajuća: rolling along the ground at
  /// [roll] px/s for [rollAge] ticks. Navođena: past the top, now steering.
  int bounces = 0, rollAge = 0;
  bool rolling = false, steering = false;
  double roll = 0;

  /// Navođena: the tank it is steering at (null before the top of its arc).
  int? target;

  /// Bušilica: px drilled through the ground so far (-1: not in it yet).
  double drilled = -1;

  /// Ljepljiva bomba: the volley it stuck in, the tank it rides on (null: the
  /// ground) at this offset from the tracks, and [boom] once it goes off.
  int volley = 0;
  int? stuckTo;
  double stickDx = 0, stickDy = 0;
  bool boom = false;
}

/// Napalm on the ground: burns tanks within [half] px of [x] once more at the
/// end of the volley after the one it landed in, then goes out.
class TenkoviFireZone {
  TenkoviFireZone(this.owner, this.x, this.y, this.half, this.volley);
  final int owner;
  final double x, y, half;
  final int volley;
}

sealed class TenkoviEvent {}

class TkFired extends TenkoviEvent {
  TkFired(this.id, this.shell);
  final int id;
  final TenkoviShell shell;
}

class TkSplit extends TenkoviEvent {
  TkSplit(this.x, this.y);
  final double x, y;
}

class TkBounce extends TenkoviEvent {
  TkBounce(this.x, this.y);
  final double x, y;
}

/// Napalm landed: fire along the ground, [half] px each side of [x].
class TkFlame extends TenkoviEvent {
  TkFlame(this.x, this.y, this.half);
  final double x, y, half;
}

class TkBlast extends TenkoviEvent {
  TkBlast(this.x, this.y, this.radius, this.shell);
  final double x, y, radius;
  final TenkoviShell shell;
}

class TkHurt extends TenkoviEvent {
  TkHurt(this.id, this.damage, this.by);
  final int id, damage;

  /// The shooter; equal to [id] for your own shot.
  final int by;
}

class TkKnockout extends TenkoviEvent {
  TkKnockout(this.id);
  final int id;
}

/// The move phase is over (every tank has landed); aiming starts.
class TkMoveDone extends TenkoviEvent {
  TkMoveDone(this.over);

  /// One tank or none is left (a fall can knock a tank out).
  final bool over;
}

/// A Teleport landed: tank [id] now stands at [x], [y].
class TkTeleport extends TenkoviEvent {
  TkTeleport(this.id, this.x, this.y);
  final int id;
  final double x, y;
}

class TkVolleyDone extends TenkoviEvent {
  TkVolleyDone(this.over);

  /// One tank or none is left.
  final bool over;
}

class Tenkovi {
  static const w = 1600, h = 900, tickHz = 60;
  static const maxHp = 200;

  /// The move phase: 5 s of driving for everyone at once.
  static const moveTicks = 5 * tickHz;
  static const driveSpeed = 60.0; // px/s
  /// The steepest slope a tank drives up (rise per px, 45 degrees), measured
  /// [climbLook] px ahead.
  static const maxClimb = 1.0;
  static const climbLook = 6;
  /// A jump: this high on every map (it floats longer on the Moon), at
  /// [jumpSpeed] px/s the way the tank faces; no steering in the air.
  static const jumpHeight = 80.0;
  static const jumpSpeed = 150.0;
  /// A tank in the air still gets onto ground this far above its tracks.
  static const ledge = 12.0;
  /// In a pit (the ground within this many px on both sides is more than
  /// [jumpHeight] above the tank), a jump clears the rim it faces (+[ledge]).
  static const pitLook = 100;
  /// Falls up to this high cost nothing; above it 1 HP per 2 px.
  static const safeFall = 100.0;
  static int fallDamage(double h) => h <= safeFall ? 0 : (h - safeFall) ~/ 2;
  static const tankR = 22.0;
  /// Where a shell leaves: the turret (32 above the ground) plus a barrel of 55.
  static const turretUp = 32.0;
  static const barrel = 55.0;
  static const powerToSpeed = 10.0;
  static const windAccel = 8.0;

  /// (blast radius, damage at a direct hit, falloff distance) per shell.
  static (double, int, double) blast(TenkoviShell s) => switch (s) {
        TenkoviShell.grenade => (26, 20, 45), // one of a burst of 3
        TenkoviShell.heavy => (70, 75, 100),
        TenkoviShell.cluster => (40, 50, 70), // never explodes itself
        TenkoviShell.bomblet => (22, 20, 40),
        TenkoviShell.digger => (30, 12, 30), // little damage; the tunnel is the point
        TenkoviShell.dirt => (60, 0, 1), // radius = the mound's half width; no damage
        TenkoviShell.bouncer => (36, 45, 60),
        TenkoviShell.roller => (40, 50, 70),
        TenkoviShell.napalm => (24, 0, 1), // the fire does the damage
        TenkoviShell.nuke => (160, 150, 240),
        TenkoviShell.homing => (30, 35, 55), // weaker than a Granata
        TenkoviShell.firework => (40, 50, 70), // never explodes itself
        TenkoviShell.spark => (14, 12, 30),
        TenkoviShell.mine => (40, 60, 70),
        TenkoviShell.airstrike => (0, 0, 1), // never explodes itself
        TenkoviShell.laser => (10, 25, 15),
        TenkoviShell.shotgun => (20, 18, 35), // one of 3
        TenkoviShell.drill => (45, 55, 70),
        TenkoviShell.sticky => (45, 60, 80),
        TenkoviShell.teleport => (0, 0, 1), // never explodes
        TenkoviShell.shield => (0, 0, 1), // never shot
        TenkoviShell.repair => (0, 0, 1), // never shot
        TenkoviShell.airbomb => (30, 30, 50), // one of a Zračni napad's row
      };

  /// Popravak: HP back.
  static const repairHp = 50;

  /// Mina: goes off when a tank's middle is this close sideways (and its
  /// tracks within [mineReach] up or down).
  static const mineReach = 30.0;

  /// Zračni napad: this many bombs, this far apart, dropped from the top.
  static const airstrikeBombs = 5;
  static const airstrikeGap = 60.0;

  /// Laser: px/s whatever the power; moved 1 px at a time so it can't skip a tank.
  static const laserSpeed = 1500.0;

  /// Sačmarica: the outer shells this many degrees off the aim.
  static const shotgunSpread = 8;

  /// Bušilica: drills this far at [drillSpeed] px/s, straight on, then explodes.
  static const drillDepth = 70.0;
  static const drillSpeed = 300.0;

  /// HP of one burn of Napalm, and its half width.
  static const burn = 20;
  static const fireHalf = 60.0;

  /// How far above or below the fire a tank's ground may be and still burn:
  /// about the height of the flames.
  static const fireReach = 40.0;

  /// A Granata is a burst: 3 shells this many ticks apart, at these speeds
  /// (a short row on the ground).
  static const burstGap = 6;
  static const burstSpeed = [0.975, 1.0, 1.025];

  /// Every weapon a tank can be offered (never bomblets or sparks).
  static const offerable = [
    TenkoviShell.grenade,
    TenkoviShell.heavy,
    TenkoviShell.cluster,
    TenkoviShell.digger,
    TenkoviShell.dirt,
    TenkoviShell.bouncer,
    TenkoviShell.roller,
    TenkoviShell.napalm,
    TenkoviShell.nuke,
    TenkoviShell.homing,
    TenkoviShell.firework,
    TenkoviShell.mine,
    TenkoviShell.airstrike,
    TenkoviShell.laser,
    TenkoviShell.shotgun,
    TenkoviShell.drill,
    TenkoviShell.sticky,
    TenkoviShell.teleport,
    TenkoviShell.shield,
    TenkoviShell.repair,
  ];

  static TenkoviRarity rarity(TenkoviShell s) => switch (s) {
        TenkoviShell.grenade ||
        TenkoviShell.digger ||
        TenkoviShell.dirt ||
        TenkoviShell.bouncer ||
        TenkoviShell.homing ||
        TenkoviShell.bomblet ||
        TenkoviShell.spark ||
        TenkoviShell.airbomb ||
        TenkoviShell.laser ||
        TenkoviShell.shotgun ||
        TenkoviShell.shield =>
          TenkoviRarity.common,
        TenkoviShell.heavy ||
        TenkoviShell.cluster ||
        TenkoviShell.roller ||
        TenkoviShell.firework ||
        TenkoviShell.mine ||
        TenkoviShell.drill ||
        TenkoviShell.teleport ||
        TenkoviShell.repair =>
          TenkoviRarity.rare,
        TenkoviShell.napalm || TenkoviShell.airstrike || TenkoviShell.sticky => TenkoviRarity.epic,
        TenkoviShell.nuke => TenkoviRarity.legendary,
      };

  /// Percent chance of each tier for one card of the offer.
  static const rarityOdds = {
    TenkoviRarity.common: 55,
    TenkoviRarity.rare: 28,
    TenkoviRarity.epic: 14,
    TenkoviRarity.legendary: 3,
  };

  /// 3 different weapons: each card rolls a tier, then a weapon of it that is
  /// not in the offer yet (a tier with none left rolls again).
  static List<TenkoviShell> offer(Random rng) {
    final out = <TenkoviShell>[];
    while (out.length < 3) {
      var n = rng.nextInt(100);
      final tier = TenkoviRarity.values.firstWhere((t) => (n -= rarityOdds[t]!) < 0);
      final pool = [for (final s in offerable) if (rarity(s) == tier && !out.contains(s)) s];
      if (pool.isNotEmpty) out.add(pool[rng.nextInt(pool.length)]);
    }
    return out;
  }
}

/// One round: terrain, tanks, the pending aims and a volley in flight.
class TenkoviRound {
  TenkoviRound(List<int> ids, this.map, Random rng) : _rng = rng {
    final order = [...ids]..shuffle(rng);
    final p1 = rng.nextDouble() * 2 * pi, p2 = rng.nextDouble() * 2 * pi;
    final p3 = rng.nextDouble() * 2 * pi;
    final base = 260 + rng.nextDouble() * 120;
    for (var x = 0; x < Tenkovi.w; x++) {
      ground[x] = base +
          70 * sin(x / 230 + p1) +
          45 * sin(x / 97 + p2) +
          20 * sin(x / 41 + p3);
    }
    for (var i = 0; i < order.length; i++) {
      final cx = (Tenkovi.w * (i + 0.5) / order.length).round();
      tanks.add(TenkoviTank(order[i], cx.toDouble())
        ..y = ground[cx]
        ..facing = cx < Tenkovi.w / 2 ? 1 : -1);
    }
    _offerRng = Random(rng.nextInt(1 << 30));
    newTurn();
  }

  final TenkoviMap map;
  final Random _rng;

  /// The offers' own Random, so the wind does not shift with how many are dealt.
  late final Random _offerRng;

  /// Ground height per column.
  final Float64List ground = Float64List(Tenkovi.w);
  final tanks = <TenkoviTank>[];
  final projectiles = <TenkoviShot>[];

  /// Napalm still burning.
  final fires = <TenkoviFireZone>[];

  /// Mines lying on the ground, and Ljepljive bombe waiting for the next volley.
  final mines = <TenkoviShot>[];
  final stuck = <TenkoviShot>[];

  /// Per mine, the tanks that were already in its reach when the move phase
  /// started and have not left it since: they may drive away.
  final _calm = <TenkoviShot, Set<int>>{};

  /// From [fire] until [TkVolleyDone], even when nothing flies (Štit, Popravak).
  bool _volley = false;

  /// The aims waiting for the volley; never leave the TV before it fires.
  final aims = <int, TenkoviAim>{};

  /// -10..10, negative blows left. The coming turn's wind.
  int wind = 0;
  int volleys = 0;

  /// Tanks knocked out, numbered in the order they went out (a volley, or a
  /// fall in a move phase); the same number is a tie.
  final outAt = <int, int>{};

  /// Bumped for every crater: the TV redraws the ground only when this changes.
  int terrainVersion = 0;

  /// True from [fire] until [TkVolleyDone] (also when nothing flies: Štit,
  /// Popravak), and while shells or tanks are in the air.
  bool get flying => _volley || _inAir;
  bool get _inAir => projectiles.isNotEmpty || tanks.any((t) => t.airborne);

  /// The move phase runs from [startMove] until [TkMoveDone]; [moveLeft] is
  /// the ticks of driving left (0: only landing is left).
  bool get moving => _moving;
  bool _moving = false;
  int moveLeft = 0;
  List<TenkoviTank> get living => [for (final t in tanks) if (t.alive) t];
  bool get over => living.length <= 1;

  TenkoviTank tank(int id) => tanks.firstWhere((t) => t.id == id);
  TenkoviTank? _find(int id) => tanks.where((t) => t.id == id).firstOrNull;
  int _col(double x) => x.round().clamp(0, Tenkovi.w - 1);

  /// Starts a turn's 5 s of driving (the session calls it before aiming).
  void startMove() {
    if (flying || _moving) return;
    _moving = true;
    moveLeft = Tenkovi.moveTicks;
    _calm
      ..clear()
      ..addAll({for (final m in mines) m: {for (final t in living) if (_inReach(t, m)) t.id}});
    for (final t in tanks) {
      t
        ..drive = 0
        ..jumpAsked = false;
    }
  }

  /// ◀ (-1), nothing (0) or ▶ (1), held until changed.
  void drive(int id, int dir) {
    final t = _find(id);
    if (_moving && t != null) t.drive = dir.sign;
  }

  /// Jumps on the next tick, if the tank is on the ground.
  void jump(int id) {
    final t = _find(id);
    if (_moving && t != null && !t.airborne) t.jumpAsked = true;
  }

  void newTurn() {
    final (lo, hi) = map.windSteps;
    final mag = lo + (hi > lo ? _rng.nextInt(hi - lo + 1) : 0);
    wind = _rng.nextBool() ? mag : -mag;
  }

  /// Pucaj. False (and nothing stored) for a tank that is out, a second Pucaj
  /// in the same turn, a bad value, or a special shell that is used up.
  bool submit(int id, TenkoviAim a) {
    final t = tanks.where((t) => t.id == id).firstOrNull;
    if (t == null || !t.alive || flying || _moving || aims.containsKey(id)) return false;
    if (a.angle < 0 || a.angle > 180 || a.power < 0 || a.power > 100) {
      return false;
    }
    if (!Tenkovi.offerable.contains(a.shell)) return false;
    if (!t.offer.contains(a.shell)) return false; // no offer (outside the firing round): nothing fires
    aims[id] = a;
    return true;
  }

  /// Who has pressed Pucaj (the TV's ticks).
  Set<int> get ready => aims.keys.toSet();

  /// Every connected living tank has pressed Pucaj. A disconnected tank is not
  /// waited for.
  bool shouldFire(Set<int> connected) {
    final waiting = living.where((t) => connected.contains(t.id));
    return !flying && !_moving && waiting.isNotEmpty && waiting.every((t) => aims.containsKey(t.id));
  }

  /// Everything leaves together. Only connected, living tanks fire.
  List<TenkoviEvent> fire(Set<int> connected) {
    final ev = <TenkoviEvent>[];
    for (final e in aims.entries) {
      final t = tank(e.key);
      if (!t.alive || !connected.contains(t.id)) continue;
      final a = e.value;
      ev.add(TkFired(t.id, a.shell));
      if (a.shell == TenkoviShell.shield) {
        t.shield = true;
        continue;
      }
      if (a.shell == TenkoviShell.repair) {
        t.hp = min(Tenkovi.maxHp, t.hp + Tenkovi.repairHp);
        continue;
      }
      final v = a.shell == TenkoviShell.laser ? Tenkovi.laserSpeed : a.power * Tenkovi.powerToSpeed;
      // (degrees off the aim, speed factor, ticks of waiting) per shell.
      final shells = switch (a.shell) {
        TenkoviShell.grenade => [for (var i = 0; i < 3; i++) (0, Tenkovi.burstSpeed[i], i * Tenkovi.burstGap)],
        TenkoviShell.shotgun => [for (final d in [-1, 0, 1]) (d * Tenkovi.shotgunSpread, 1.0, 0)],
        _ => [(0, 1.0, 0)],
      };
      for (final (d, k, wait) in shells) {
        final r = (a.angle + d) * pi / 180;
        projectiles.add(TenkoviShot(
          t.id,
          a.shell,
          t.fx + cos(r) * Tenkovi.barrel,
          t.y + Tenkovi.turretUp + sin(r) * Tenkovi.barrel,
          cos(r) * v * k,
          sin(r) * v * k,
        )..wait = wait);
      }
    }
    _volley = true;
    aims.clear();
    for (final t in tanks) {
      t.offer = const [];
    }
    volleys++;
    return ev;
  }

  /// One step of 1/60 s of the move phase or the volley. Returns what happened;
  /// [TkMoveDone] or [TkVolleyDone] is last. In the move phase only tanks in
  /// [connected] (all if null) drive.
  List<TenkoviEvent> tick([Set<int>? connected]) {
    if (_moving) return _moveTick(connected);
    final ev = <TenkoviEvent>[];
    if (!flying) return ev;
    const dt = 1 / Tenkovi.tickHz;
    final g = map.gravity, ax = wind * Tenkovi.windAccel;
    final blasts = <(TenkoviShot, double, double)>[];
    final born = <TenkoviShot>[];
    for (final p in projectiles) {
      if (p.wait > 0) {
        p.wait--;
        continue;
      }
      p.age++;
      if (p.age > 1500) {
        p.age = -1; // a shot that never lands (25 s): gone, no blast
        continue;
      }
      var hit = false;
      if (p.boom) {
        hit = true;
      } else if (p.shell == TenkoviShell.laser) {
        // Straight on, 1 px at a time: no gravity, no wind.
        final ux = p.vx / Tenkovi.laserSpeed, uy = p.vy / Tenkovi.laserSpeed;
        for (var k = 0; k < Tenkovi.laserSpeed / Tenkovi.tickHz && !hit; k++) {
          p
            ..x += ux
            ..y += uy;
          if (p.x < 0 || p.x >= Tenkovi.w || p.y > Tenkovi.h) break;
          hit = p.y <= ground[p.x.floor()] || _touching(p) != null;
        }
        if (!hit && (p.x < 0 || p.x >= Tenkovi.w || p.y > Tenkovi.h)) {
          p.age = -1; // gone, no blast
          continue;
        }
      } else if (p.drilled >= 0) {
        // Bušilica in the ground: straight on, the way it went in.
        final v = sqrt(p.vx * p.vx + p.vy * p.vy), step = Tenkovi.drillSpeed * dt;
        p
          ..x += p.vx / v * step
          ..y += p.vy / v * step
          ..drilled += step;
        if (p.x < 0 || p.x >= Tenkovi.w) {
          p.age = -1;
          continue;
        }
        hit = p.drilled >= Tenkovi.drillDepth || p.y <= 0;
      } else if (p.rolling) {
        final gx = p.x.floor();
        final lo = max(0, gx - 2), hi = min(Tenkovi.w - 1, gx + 2);
        final slope = (ground[hi] - ground[lo]) / (hi - lo);
        p.roll += (-slope * 700 - p.roll * 0.8) * dt;
        p.x += p.roll * dt;
        p.rollAge++;
        if (p.x < 0 || p.x >= Tenkovi.w) {
          p.age = -1;
          continue;
        }
        p.y = ground[p.x.floor()];
        // Stopped (or rolled for 8 s): it goes off.
        hit = (p.rollAge >= 30 && p.roll.abs() < 12) || p.rollAge > 480;
      } else {
        p.vx += ax * dt;
        p.vy -= g * dt;
        if (p.shell == TenkoviShell.homing && (p.steering || p.vy <= 0)) {
          p.steering = true;
          _steer(p, dt);
        }
        p.x += p.vx * dt;
        p.y += p.vy * dt;
        if (p.x < 0 || p.x >= Tenkovi.w) {
          p.age = -1; // gone, no blast
          continue;
        }
        if ((p.shell == TenkoviShell.cluster || p.shell == TenkoviShell.firework) && p.vy <= 0) {
          ev.add(TkSplit(p.x, p.y));
          if (p.shell == TenkoviShell.cluster) {
            for (var i = -2; i <= 2; i++) {
              born.add(TenkoviShot(p.owner, TenkoviShell.bomblet, p.x, p.y, p.vx + i * 70, p.vy));
            }
          } else {
            // A wide fan of small sparks, a little higher in the middle.
            for (var i = -5; i <= 5; i++) {
              born.add(TenkoviShot(
                  p.owner, TenkoviShell.spark, p.x, p.y, p.vx * 0.3 + i * 85, p.vy + 90 - i.abs() * 12));
            }
          }
          p.age = -1;
          continue;
        }
        final gy = ground[p.x.floor()];
        if (p.y <= gy) {
          if (p.shell == TenkoviShell.bouncer && p.bounces < 2) {
            p.bounces++;
            p.y = gy;
            _bounce(p);
            ev.add(TkBounce(p.x, p.y));
          } else if (p.shell == TenkoviShell.roller) {
            p.rolling = true;
            p.y = gy;
            p.roll = p.vx * 0.6;
          } else if (p.shell == TenkoviShell.drill) {
            p.drilled = 0;
          } else {
            hit = true;
          }
        }
      }
      final on = hit ? null : _touching(p);
      if (on != null) hit = true;
      if (hit) {
        p.age = -1;
        switch (p.shell) {
          case TenkoviShell.airstrike:
            ev.add(TkSplit(p.x, p.y));
            for (var i = 0; i < Tenkovi.airstrikeBombs; i++) {
              final x = p.x + (i - (Tenkovi.airstrikeBombs - 1) / 2) * Tenkovi.airstrikeGap;
              born.add(TenkoviShot(p.owner, TenkoviShell.airbomb, x, Tenkovi.h.toDouble(), 0, -200));
            }
          case TenkoviShell.teleport:
            _teleport(p, ev);
          case TenkoviShell.sticky when !p.boom:
            p
              ..volley = volleys
              ..stuckTo = on?.id;
            if (on != null) {
              p
                ..stickDx = p.x - on.fx
                ..stickDy = p.y - on.y;
            } else {
              p.y = ground[_col(p.x)];
            }
            stuck.add(p);
          case TenkoviShell.mine when on == null:
            mines.add(p..y = ground[_col(p.x)]);
          default:
            blasts.add((p, p.x, p.y));
        }
      }
    }
    projectiles
      ..removeWhere((p) => p.age < 0)
      ..addAll(born);

    // All damage of this tick is worked out before any ground goes.
    final dmg = <(int, int), int>{}; // (tank, shooter) -> damage
    for (final (p, bx, by) in blasts) {
      ev.add(TkBlast(bx, by, Tenkovi.blast(p.shell).$1, p.shell));
      _blastDamage(p, bx, by, dmg);
      if (p.shell == TenkoviShell.napalm) {
        fires.add(TenkoviFireZone(p.owner, bx, by, Tenkovi.fireHalf, volleys));
        ev.add(TkFlame(bx, by, Tenkovi.fireHalf));
        for (final t in tanks) {
          if (t.alive && _inFire(t, bx, by, Tenkovi.fireHalf)) {
            dmg[(t.id, p.owner)] = (dmg[(t.id, p.owner)] ?? 0) + Tenkovi.burn;
          }
        }
      }
    }
    _hurt(dmg, ev);
    for (final (p, bx, by) in blasts) {
      _shape(p, bx, by);
    }
    final falls = <(int, int), int>{};
    for (final t in tanks.where((t) => t.airborne)) {
      _air(t, falls);
    }
    _hurt(falls, ev);

    if (!_inAir) {
      // Ljepljive bombe from an earlier volley go off now; the volley ends
      // after them.
      final due = [for (final s in stuck) if (s.volley < volleys) s];
      if (due.isNotEmpty) {
        stuck.removeWhere(due.contains);
        for (final s in due) {
          final t = s.stuckTo == null ? null : tank(s.stuckTo!);
          if (t != null) {
            s
              ..x = t.fx + s.stickDx
              ..y = t.y + s.stickDy;
          } else {
            s.y = min(s.y, ground[_col(s.x)]);
          }
          projectiles.add(s
            ..boom = true
            ..age = 0);
        }
        return ev;
      }
      // Napalm from an earlier volley burns once more, then goes out.
      final burn = <(int, int), int>{};
      for (final z in fires.where((z) => volleys > z.volley)) {
        for (final t in tanks) {
          if (t.alive && _inFire(t, z.x, z.y, z.half)) {
            burn[(t.id, z.owner)] = (burn[(t.id, z.owner)] ?? 0) + Tenkovi.burn;
          }
        }
      }
      fires.removeWhere((z) => volleys > z.volley);
      _hurt(burn, ev);
      _bookOuts(ev);
      for (final t in tanks) {
        t.shield = false;
      }
      _volley = false;
      newTurn();
      ev.add(TkVolleyDone(over));
    }
    return ev;
  }

  List<TenkoviEvent> _moveTick(Set<int>? connected) {
    final ev = <TenkoviEvent>[];
    final falls = <(int, int), int>{};
    final driving = moveLeft > 0;
    if (driving) moveLeft--;
    for (final t in tanks) {
      if (!t.airborne && driving && t.alive && (connected?.contains(t.id) ?? true)) {
        if (t.drive != 0) t.facing = t.drive;
        if (t.jumpAsked) {
          final h = _jumpHeight(t);
          t
            ..jumpAsked = false
            ..airborne = true
            ..pitJump = h > Tenkovi.jumpHeight
            ..vx = t.facing * Tenkovi.jumpSpeed
            ..vy = sqrt(2 * map.gravity * h)
            ..airTop = t.y
            ..fallBy = t.id;
        } else if (t.drive != 0) {
          _drive(t);
        }
      }
      if (t.airborne) _air(t, falls);
    }
    _hurt(falls, ev);
    _mines(ev, lastTick: driving && moveLeft == 0);
    _bookOuts(ev);
    if (!driving || moveLeft == 0) {
      if (!tanks.any((t) => t.airborne)) {
        _moving = false;
        for (final t in living) {
          t.offer = Tenkovi.offer(_offerRng); // the firing round starts
        }
        ev.add(TkMoveDone(over));
      }
    }
    return ev;
  }

  /// [Tenkovi.jumpHeight], or in a pit with straight walls (QA B) enough to
  /// clear the rim on the side the tank faces.
  double _jumpHeight(TenkoviTank t) {
    double rim(int d) =>
        [for (var k = 1; k <= Tenkovi.pitLook; k++) ground[_col(t.fx + d * k)]].reduce(max) - t.y;
    final left = rim(-1), right = rim(1);
    if (left <= Tenkovi.jumpHeight || right <= Tenkovi.jumpHeight) return Tenkovi.jumpHeight;
    return (t.facing < 0 ? left : right) + Tenkovi.ledge;
  }

  /// One tick of driving on the ground: up to [Tenkovi.maxClimb], down any
  /// gentle slope; off a steeper drop it is in the air.
  void _drive(TenkoviTank t) {
    final d = t.drive, here = ground[t.x];
    // Every column ahead, so a thin wall is seen too.
    for (var k = 1; k <= Tenkovi.climbLook; k++) {
      if (ground[_col(t.fx + d * k)] - here > k * Tenkovi.maxClimb) return; // too steep: stuck
    }
    t.fx = (t.fx + d * Tenkovi.driveSpeed / Tenkovi.tickHz).clamp(Tenkovi.tankR, Tenkovi.w - Tenkovi.tankR);
    final g = ground[t.x];
    if (g >= t.y - 4) {
      t.y = g;
    } else {
      t
        ..airborne = true
        ..vx = d * Tenkovi.driveSpeed
        ..vy = 0
        ..airTop = t.y
        ..fallBy = t.id;
    }
  }

  /// After [by]'s shell changed the ground: a mound lifts the tank (no damage),
  /// a hole under it makes it fall. The fall is the doing of whoever [lowered]
  /// the ground under it last, also while it is already falling.
  void _groundMoved(TenkoviTank t, int by, bool lowered) {
    final g = ground[t.x];
    if (g >= t.y) {
      t
        ..y = g
        ..airborne = false
        ..pitJump = false
        ..vx = 0
        ..vy = 0;
    } else if (t.airborne) {
      if (lowered) t.fallBy = by;
    } else if (g < t.y - 0.5) {
      t
        ..airborne = true
        ..vx = 0
        ..vy = 0
        ..airTop = t.y
        ..fallBy = by;
    }
  }

  /// One tick in the air under the map's gravity. A wall more than
  /// [Tenkovi.ledge] above the tracks stops this tick's sideways move only, so
  /// a jump keeps pushing and gets on top once it is high enough; landing from higher
  /// than [Tenkovi.safeFall] costs HP, booked to whoever made it fall.
  void _air(TenkoviTank t, Map<(int, int), int> falls) {
    const dt = 1 / Tenkovi.tickHz;
    t.vy -= map.gravity * dt;
    final nx = t.fx + t.vx * dt;
    final to = _col(nx), dir = to > t.x ? 1 : -1;
    // Every column it crosses, so a thin wall is not jumped through.
    var free = nx == nx.clamp(Tenkovi.tankR, Tenkovi.w - Tenkovi.tankR);
    for (var c = t.x + dir; free && c != to + dir; c += dir) {
      if (ground[c] > t.y + Tenkovi.ledge) free = false;
    }
    if (free) t.fx = nx;
    t.y = max(t.y + t.vy * dt, ground[t.x]); // a ledge lifts it on the way up
    t.airTop = max(t.airTop, t.y);
    if (t.vy <= 0 && t.y <= ground[t.x]) {
      final n = Tenkovi.fallDamage(t.airTop - t.y);
      if (n > 0 && t.alive && !t.pitJump) falls[(t.id, t.fallBy)] = (falls[(t.id, t.fallBy)] ?? 0) + n;
      t
        ..airborne = false
        ..pitJump = false
        ..vx = 0
        ..vy = 0;
    }
  }

  /// Books every tank newly at 0 HP as out, all with the same next number.
  void _bookOuts(List<TenkoviEvent> ev) {
    final newly = [for (final t in tanks) if (!t.alive && !outAt.containsKey(t.id)) t];
    if (newly.isEmpty) return;
    final n = outAt.values.fold(0, max) + 1;
    for (final t in newly) {
      outAt[t.id] = n;
      ev.add(TkKnockout(t.id));
    }
  }

  /// Takes the HP: (tank, shooter) -> damage, never below 0; halved behind a Štit.
  void _hurt(Map<(int, int), int> dmg, List<TenkoviEvent> ev) {
    for (final e in dmg.entries) {
      final t = tank(e.key.$1);
      final n = t.shield ? e.value ~/ 2 : e.value;
      if (n == 0) continue;
      t.hp = max(0, t.hp - n);
      ev.add(TkHurt(e.key.$1, n, e.key.$2));
    }
  }

  /// Adds [p]'s blast at [bx], [by] to [dmg]: full at a direct hit, less with distance.
  void _blastDamage(TenkoviShot p, double bx, double by, Map<(int, int), int> dmg) {
    final (_, maxD, fall) = Tenkovi.blast(p.shell);
    for (final t in tanks) {
      final d = sqrt(pow(bx - t.fx, 2) + pow(by - (t.y + 12), 2));
      final f = ((d - Tenkovi.tankR) / fall).clamp(0.0, 1.0);
      final n = (maxD * (1 - f)).round();
      if (n > 0) dmg[(t.id, p.owner)] = (dmg[(t.id, p.owner)] ?? 0) + n;
    }
  }

  /// What [p]'s blast does to the ground, and the tanks on it.
  void _shape(TenkoviShot p, double bx, double by) {
    final under = [for (final t in tanks) ground[t.x]];
    switch (p.shell) {
      case TenkoviShell.digger:
        _tunnel(bx, 28, 110);
      case TenkoviShell.dirt:
        _mound(bx, Tenkovi.blast(p.shell).$1, 55);
      default:
        _crater(bx, by, Tenkovi.blast(p.shell).$1);
    }
    for (var i = 0; i < tanks.length; i++) {
      _groundMoved(tanks[i], p.owner, ground[tanks[i].x] < under[i]);
    }
  }

  /// The tank [p] is touching, if any. The shooter's own tank is safe for the
  /// first instant (the barrel).
  TenkoviTank? _touching(TenkoviShot p) {
    for (final t in tanks) {
      if (t.id == p.owner && p.age < 12) continue;
      final dx = p.x - t.fx, dy = p.y - (t.y + 12);
      if (dx * dx + dy * dy <= Tenkovi.tankR * Tenkovi.tankR) return t;
    }
    return null;
  }

  /// Teleport: the shooter's tank is put down where the shot landed.
  void _teleport(TenkoviShot p, List<TenkoviEvent> ev) {
    final t = _find(p.owner);
    if (t == null || !t.alive) return;
    t
      ..fx = p.x.clamp(Tenkovi.tankR, Tenkovi.w - Tenkovi.tankR)
      ..airborne = false
      ..vx = 0
      ..vy = 0;
    t.y = ground[t.x];
    ev.add(TkTeleport(t.id, t.fx, t.y));
  }

  bool _inReach(TenkoviTank t, TenkoviShot m) =>
      (t.fx - m.x).abs() <= Tenkovi.mineReach && (t.y - m.y).abs() <= Tenkovi.mineReach;

  /// Move phase: a mine goes off when a living tank comes into its reach. A
  /// tank that was in reach from the start may drive away; if it is still
  /// there on the [lastTick] of driving, the mine goes off then.
  void _mines(List<TenkoviEvent> ev, {bool lastTick = false}) {
    for (final m in mines) {
      m.y = min(m.y, ground[_col(m.x)]); // sinks with a crater under it
      _calm[m]?.removeWhere((id) => !_inReach(tank(id), m));
    }
    bool near(TenkoviShot m) =>
        living.any((t) => _inReach(t, m) && (lastTick || !(_calm[m]?.contains(t.id) ?? false)));
    final boom = mines.where(near).toList();
    if (boom.isEmpty) return;
    mines.removeWhere(boom.contains);
    final dmg = <(int, int), int>{};
    for (final m in boom) {
      ev.add(TkBlast(m.x, m.y, Tenkovi.blast(m.shell).$1, m.shell));
      _blastDamage(m, m.x, m.y, dmg);
    }
    _hurt(dmg, ev);
    for (final m in boom) {
      _shape(m, m.x, m.y);
    }
  }

  /// Napalm burns a tank within [half] px sideways whose ground is at most
  /// [Tenkovi.fireReach] above or below the fire.
  bool _inFire(TenkoviTank t, double x, double y, double half) =>
      (t.x - x).abs() <= half && (t.y - y).abs() <= Tenkovi.fireReach;

  /// Odskočna: off the slope under it, losing some speed (on flat ground: up at
  /// 0.65 of the speed it came down, forward at 0.85). Reflecting off the
  /// surface, not just flipping vy, keeps an uphill slope from catching it again
  /// on the next tick.
  void _bounce(TenkoviShot p) {
    final gx = p.x.floor();
    final lo = max(0, gx - 2), hi = min(Tenkovi.w - 1, gx + 2);
    final slope = (ground[hi] - ground[lo]) / (hi - lo);
    final l = sqrt(1 + slope * slope);
    final nx = -slope / l, ny = 1 / l; // the surface normal, pointing up
    final vn = p.vx * nx + p.vy * ny, tx = p.vx - vn * nx, ty = p.vy - vn * ny;
    p.vx = tx * 0.85 + vn.abs() * 0.65 * nx;
    p.vy = ty * 0.85 + vn.abs() * 0.65 * ny;
  }

  /// Navođena: turns towards the nearest other living tank.
  void _steer(TenkoviShot p, double dt) {
    TenkoviTank? best;
    var bd = double.infinity;
    for (final t in living) {
      if (t.id == p.owner) continue;
      final d = pow(t.x - p.x, 2) + pow(t.y + 12 - p.y, 2);
      if (d < bd) {
        bd = d.toDouble();
        best = t;
      }
    }
    if (best == null) return;
    p.target = best.id;
    final d = sqrt(bd);
    p.vx += (best.x - p.x) / d * 900 * dt;
    p.vy += (best.y + 12 - p.y) / d * 900 * dt;
    final v = sqrt(p.vx * p.vx + p.vy * p.vy);
    if (v > 700) {
      p.vx *= 700 / v;
      p.vy *= 700 / v;
    }
  }

  /// Rovokopač: a narrow, deep shaft.
  void _tunnel(double cx, double half, double depth) {
    terrainVersion++;
    for (var x = max(0, (cx - half).floor()); x <= min(Tenkovi.w - 1, (cx + half).ceil()); x++) {
      final k = (x - cx) / half;
      if (k * k > 1) continue;
      ground[x] = max(0, ground[x] - depth * sqrt(1 - k * k));
    }
  }

  /// Zemljana bomba: a mound of earth, never above the top of the screen.
  void _mound(double cx, double half, double height) {
    terrainVersion++;
    for (var x = max(0, (cx - half).floor()); x <= min(Tenkovi.w - 1, (cx + half).ceil()); x++) {
      final k = (x - cx) / half;
      if (k * k > 1) continue;
      ground[x] = min(Tenkovi.h.toDouble(), ground[x] + height * sqrt(1 - k * k));
    }
  }

  /// Takes a bowl out of the ground: the surface only ever goes down.
  void _crater(double cx, double cy, double r) {
    terrainVersion++;
    for (var x = max(0, (cx - r).floor()); x <= min(Tenkovi.w - 1, (cx + r).ceil()); x++) {
      final dx = x - cx;
      if (dx * dx > r * r) continue;
      final low = cy - sqrt(r * r - dx * dx);
      if (ground[x] > low) ground[x] = max(0, low);
    }
  }

  /// Points for the round, as in Curve: the players you outlived. A tank that
  /// went out in a later volley outlived the ones out earlier; the survivor
  /// outlived everyone. If the round is ended with several tanks still alive
  /// (only absent players are left), they tie at the top: each outlived all the
  /// tanks that are out. Everyone out in the last volley: a draw, no points.
  Map<int, int> points() {
    final live = living;
    if (live.isEmpty) return {for (final t in tanks) t.id: 0};
    return {
      for (final t in tanks)
        t.id: t.alive
            ? tanks.length - live.length
            : outAt.values.where((v) => v < outAt[t.id]!).length,
    };
  }

  /// The one tank left, or null (a draw).
  int? get winner => living.length == 1 ? living.first.id : null;
}

/// A match: [rounds] rounds, most points wins. [map] null picks one for every
/// round ("Nasumično").
class TenkoviMatch {
  TenkoviMatch(this.ids, {this.rounds = 3, this.map, int seed = 0})
      : _rng = Random(seed);
  final List<int> ids;
  final int rounds;
  final TenkoviMap? map;
  final Random _rng;
  final scores = <int, int>{};
  int played = 0;
  TenkoviRound? round;

  bool get over => played >= rounds;

  TenkoviRound start() {
    for (final id in ids) {
      scores.putIfAbsent(id, () => 0);
    }
    return round = TenkoviRound(
      ids,
      map ?? TenkoviMap.values[_rng.nextInt(TenkoviMap.values.length)],
      Random(_rng.nextInt(1 << 30)),
    );
  }

  /// Book the finished round; its points are returned.
  Map<int, int> finish() {
    final p = round!.points();
    for (final e in p.entries) {
      scores[e.key] = (scores[e.key] ?? 0) + e.value;
    }
    played++;
    return p;
  }

  /// Highest score; several ids on a tie.
  List<int> get leaders {
    final best = scores.values.fold(0, max);
    return [for (final e in scores.entries) if (e.value == best) e.key];
  }
}
