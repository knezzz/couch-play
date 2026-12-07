# Action games: Sumo and Tenkovi (person request, 2026-11-27)

Two new real-time games for the TV, like Curve: **Sumo** (push the others off a ring) and **Tenkovi** (artillery: everyone
aims at once, all tanks fire together). "Sumo" and "Tenkovi" are working names; the person can rename them.
Original games in a known genre: our own look, characters and names, nothing copied from an existing game.

Both games use what the console already has: player colors and characters, the home card and phone carousel, host
settings on the phone home (Task 48), sounds from the existing set plus a few new ones, Curve's "names always visible"
and "clear round winner" screens, and the session board. Choices marked *(person)* are the person's answers of
2026-11-27; the rest are PM calls the person can change.

## Sumo (2–16 players; 16 since 2026-12-07)

- **Board:** a round ring seen from above, on the console look. Each player is a round wrestler in their color with
  their character's face; names stay along the bottom edge as in Curve.
- **Phone:** a joystick on the left half (drag anywhere to push in that direction; harder drag = more force) and a
  big **Dash** button on the right. Input goes as state changes (direction quantised, e.g. 16 steps, and force in a
  few steps), not per frame, so traffic stays as small as Curve's.
- **Physics:** wrestlers have momentum and mass and bounce off each other; leaving the ring's edge means out for the
  round. Simulation on the TV at a fixed 60 Hz tick, like Curve.
- **Dash *(person)*:** a short, strong push in the joystick direction, then about 2 s to recharge; the button shows the
  recharge as a draining ring.
- **Ring shrinks *(person)*:** after about 20 s the ring starts to shrink, so a round ends in about 60 s.
- **Maps *(person)*:** Klasični (normal grip) and Led (ice: wrestlers slide and are hard to stop). Host setting: Klasični,
  Led or Nasumično (random each round).
- **Power-ups *(person)*:** icons appear on the ring from time to time; the first wrestler to touch one gets it for a few
  seconds: Težak (heavier, hard to push), Velik (bigger), Brz (faster). Shown on the TV like Curve's active effects (a
  ring around the wrestler that drains). Host setting like Curve's modes: with or without power-ups. Icons, timings and
  spawn rate are left to the builder, in the Curve icon style.
- **Scoring:** as Curve: points = number of players you outlived in the round; first to `10 × (players − 1)` wins,
  or the host's "Bodova do pobjede" setting as in Curve (person, 2026-11-27).
  Clear round winner, then every player's round points, as in Curve.
- **Drop-outs:** a player who disconnects is out for that round and comes back from the next one (Curve's rules).
- Left out for now: bots.

## Tenkovi (2–16 players; 16 since 2026-12-07)

- **Board:** a side view of hilly ground across the full TV width; tanks in player colors with the character's face
  and name, spread evenly in a random order each round. Craters stay where shots land; a tank whose ground is blown
  away drops onto what is below (no fall damage).
- **Health *(person)*:** 100 HP, a bar above each tank. Damage falls off with distance from the blast: a direct hit about
  50, near misses less. Your own shots hurt you too. A tank at 0 is out for the round.
- **No moving *(person)*:** tanks stay where they were placed.
- **A turn:** every living player sets **angle** (0–180°), **power** (0–100) and **projectile** on the phone and presses
  **Pucaj**. The phone keeps last turn's angle and power as the start, with big +/− buttons for fine steps, and shows
  "Prošli put: 45°, 70". No timer: the volley fires when every connected living player has pressed Pucaj; a disconnected
  player's tank does not fire.
- **No hints *(person)*:** until the volley fires, the TV shows only who is ready (a tick), never anyone's angle,
  power or projectile; barrels do not turn before firing. After Pucaj the phone hides the aim behind the hold-to-see
  card (main spec, "Hidden answers on phones").
- **The volley:** all shots leave together and fly in real time (a few seconds), with their trails; blasts land,
  damage counts at the same time for everyone, so two tanks can knock each other out. Faint trails of the last
  volley stay until the next one fires.
- **Projectiles:** Granata (normal, unlimited), Teška bomba (big blast, 1 per round), Kasetna (splits into small bombs
  at the top of its arc, 1 per round). The phone shows what is left. Exact blast sizes and damage left to the builder.
- **More projectiles *(person, 2026-11-29)*:**
  - Rovokopač: digs a deep tunnel where it lands; a tank above drops into it. Little damage.
  - Zemljana bomba: piles up a mound of earth (a wall, or buries a tank: no damage, the tank still fires out of it).
  - Odskočna: bounces off the ground twice, then explodes.
  - Kotrljajuća: on landing it rolls downhill and explodes when it stops or touches a tank.
  - Napalm: spreads fire along the ground; tanks in it lose HP now and once more at the next volley, then it goes out.
  - Atomska: one huge blast; only from rewards, and rarer than the rest.
  - Navođena: after the top of its arc it turns toward the nearest other tank; weaker than a Granata.
  - Vatromet: splits into a wide spray of small sparks, each doing a little damage.
- **Weapons for damage *(person, 2026-11-29)*:** every 50 damage you deal to other tanks earns one random special
  weapon (any of the ten above except Granata; Atomska rarer). The TV shows "+ Napalm" by your tank after the volley,
  and your phone adds it. Self damage earns nothing. Every round starts again with Granata, 1 Teška bomba and 1
  Kasetna; leftovers don't carry over.
- **Phone picker:** shows Granata and only the weapons you have, each with its count, sized so 3 to 11 tiles fit at
  360×640 with Pucaj still on screen.
- **Maps *(person)*:** host setting Zemlja, Mjesec, Mars or Nasumično (random each round).
  - Zemlja: normal gravity; wind changes every turn.
  - Mjesec: low gravity, no wind, dark sky with the Earth on it; shots fly long and high.
  - Mars: medium gravity, red ground, strong dust-storm wind that changes every turn.
  - The wind is shown on the TV for the coming turn as an arrow and a number, and on every phone.
- **Rounds:** a round ends when one tank or none is left (all out at once is a draw, no points). Points as Curve
  (players outlived); host setting "Broj rundi", default 3; most points wins. Clear round winner, then every player's
  round points.
- **Drop-outs:** a disconnected player's tank stays on the board and doesn't fire; they can come back and play the
  next turn.
- Left out for now: bots, crates.
- **Moving, more HP, bigger arsenal *(person, 2026-12-04; replaces "No moving", 100 HP and the round-start kit
  above)*:** more like the classic artillery games, but still all at once.
  - **HP:** 200 per tank.
  - **Move round:** every turn starts with 5 s of driving for everyone at the same time, live on the TV. The phone
    shows big ◀ ▶ buttons and a jump button, with the seconds left. Tanks climb gentle slopes, steep ones stop them;
    jump hops over small walls and mounds. Tanks don't block each other. The board edges are walls.
  - **Fall damage:** falling from high up costs HP (a short drop costs nothing; tuned by the builder). This now also
    applies when a tank's ground is blown away (replaces "no fall damage" above).
  - Then the **firing round**, as before: everyone aims in secret, no timer, the volley fires when all are ready. A
    disconnected tank doesn't move or fire.
  - ~~Start kit~~ (replaced the same day, see "Weapon offer").
  - **Weapon offer *(person, 2026-12-04, replaces the start kit, the round-start Teška bomba/Kasetna, the stock and
    the "Weapons for damage" rewards)*:** when the firing round starts, each phone privately shows 3 random, different
    weapons; the player picks one, aims and presses Pucaj. That one shot is all you have this turn; nothing is kept.
    Granata is not always there: it is only offered when it is rolled. Nothing about the offer shows on the TV before
    the volley (aim privacy unchanged).
  - **Rarity, 4 tiers:** common grey, rare blue, epic purple, legendary gold, shown as the tile's border and glow on the
    phone (and on the weapon's name in the volley on the TV). Atomska is legendary. The builder sets each weapon's tier
    and the odds (rough start: 55 / 28 / 14 / 3 %) and reports them.
  - **Granata, weak burst:** a Granata is now a burst of 3 small grenades fired one right after another on the same
    aim, landing in a short row; each is weak (well under the old 50).
  - **Bigger arsenal (person said "add more weapons", 2026-12-04: the list below is in):** Mina (lands and waits; goes off when a tank
    drives near), Zračni napad (a row of bombs falls from the sky above where it lands), Laser (straight line, no
    gravity or wind, small damage), Sačmarica (three small shells in a fan), Bušilica (drills through the ground,
    then explodes), Ljepljiva bomba (sticks where it hits, goes off at the next volley), Teleport (your tank jumps to
    where it lands), Štit (instead of a shot: half damage to you this volley), Popravak (instead of a shot: +50 HP).
  - **Phone picker:** 3 big cards (icon, name, one-line effect, rarity color) above the aim controls, Pucaj on screen
    at 360×640. Replaces the Task 58 picker boards.
  - **Easier aiming *(person, 2026-12-04)*:** the phone shows your tank; you drag its barrel to set the angle (the
    barrel follows your finger). Power stays a separate slider; the +/− fine steps stay. Aim stays secret: barrels on
    the TV don't turn until the volley.
  - **Where you are, on the aim screen *(person, 2026-12-04)*:** a small strip of the whole map's ground line with your
    tank marked, and the close-up around your tank shows the real ground there, 3 tank lengths wide in total (your tank
    in the middle), so you see the slope and walls next to you.
  - **Wind you can see *(person, 2026-12-04)*:** besides the arrow and number, the TV shows the wind on the map: things
    drifting across the sky in its direction, more and faster when it is stronger (Zemlja: clouds and leaves, Mars:
    dust; Mjesec has no wind, so nothing). Look left to the builder; on the boards first.

## Both games

- Performance on the real TV: 8 wrestlers / 8 tanks with blasts and trails at 60 Hz, as Curve's gate measured.
- Phones at 360×640 to 390×844; controls big enough for a sofa.
- Sounds: hits, blasts, dash, falling off the ring, round win, from the existing set plus a few new ones.
