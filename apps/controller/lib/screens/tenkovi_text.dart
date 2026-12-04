import 'package:core/core.dart';

/// Croatian texts on the Tenkovi phone screens.
class TenkoviStrings {
  static String round(int n, int of) => 'Runda $n od $of';
  static const wind = 'Vjetar';
  static const noWind = 'Bez vjetra';
  static String windValue(int w) => w == 0 ? noWind : '${w < 0 ? '←' : '→'} ${w.abs()}';
  static String life(int hp) => 'Život $hp';

  static const angle = 'Kut';
  static const power = 'Snaga';
  static const shell = 'Projektil';
  static String degrees(int a) => '$a°';
  static String shellName(TenkoviShell s) => switch (s) {
        TenkoviShell.grenade => 'Granata',
        TenkoviShell.heavy => 'Teška bomba',
        TenkoviShell.cluster => 'Kasetna',
        TenkoviShell.bomblet => 'Kasetna',
        TenkoviShell.digger => 'Rovokopač',
        TenkoviShell.dirt => 'Zemljana bomba',
        TenkoviShell.bouncer => 'Odskočna',
        TenkoviShell.roller => 'Kotrljajuća',
        TenkoviShell.napalm => 'Napalm',
        TenkoviShell.nuke => 'Atomska',
        TenkoviShell.homing => 'Navođena',
        TenkoviShell.firework => 'Vatromet',
        TenkoviShell.spark => 'Vatromet',
        TenkoviShell.mine => 'Mina',
        TenkoviShell.airstrike => 'Zračni napad',
        TenkoviShell.airbomb => 'Zračni napad',
        TenkoviShell.laser => 'Laser',
        TenkoviShell.shotgun => 'Sačmarica',
        TenkoviShell.drill => 'Bušilica',
        TenkoviShell.sticky => 'Ljepljiva bomba',
        TenkoviShell.teleport => 'Teleport',
        TenkoviShell.shield => 'Štit',
        TenkoviShell.repair => 'Popravak',
      };
  /// One line of what the weapon does, on its offer card (HJP-checked, board TenkoviWeaponIcons2).
  static String effect(TenkoviShell s) => switch (s) {
        TenkoviShell.grenade => '3 male granate u nizu',
        TenkoviShell.heavy => 'jak i širok prasak',
        TenkoviShell.cluster || TenkoviShell.bomblet => 'u zraku se raspadne na 5 manjih',
        TenkoviShell.digger => 'iskopa dubok tunel, malo štete',
        TenkoviShell.dirt => 'napravi zemljani nasip',
        TenkoviShell.bouncer => 'dvaput odskoči pa prasne',
        TenkoviShell.roller => 'kotrlja se nizbrdo pa prasne',
        TenkoviShell.napalm => 'vatra po tlu, gori i dalje',
        TenkoviShell.nuke => 'golem prasak',
        TenkoviShell.homing => 'skrene prema najbližem tenku',
        TenkoviShell.firework || TenkoviShell.spark => 'rasprsne se u iskre',
        TenkoviShell.mine => 'čeka, prasne kad tenk priđe',
        TenkoviShell.airstrike || TenkoviShell.airbomb => 'niz bombi pada odozgo',
        TenkoviShell.laser => 'ravno, bez vjetra, slabiji',
        TenkoviShell.shotgun => 'tri male granate u lepezi',
        TenkoviShell.drill => 'probuši tlo pa prasne',
        TenkoviShell.sticky => 'zalijepi se, prasne u idućoj paljbi',
        TenkoviShell.teleport => 'tenk skoči gdje hitac padne',
        TenkoviShell.shield => 'umjesto hica: pola štete',
        TenkoviShell.repair => 'umjesto hica: +50 HP',
      };
  static String rarity(TenkoviRarity r) => switch (r) {
        TenkoviRarity.common => 'obično',
        TenkoviRarity.rare => 'rijetko',
        TenkoviRarity.epic => 'epsko',
        TenkoviRarity.legendary => 'legendarno',
      };
  static const map = 'Karta';
  static const dragBarrel = 'povuci cijev';
  static const pickFirst = 'Pucaj · prvo odaberi oružje';

  // The move phase (boards TenkoviPhoneMove, TenkoviPhoneMoveSmall).
  static const yourTank = 'Tvoj tenk na TV-u';
  static const findName = 'traži svoje ime iznad tenka';
  static const drive = 'Vožnja';
  static const thenAim = 'zatim nišaniš';
  static const seconds = ' s';
  static const jump = 'Skok';
  static const driveHint = 'Drži strelicu za vožnju · skok preskače mali zid';
  static const left = 'Vozi lijevo';
  static const right = 'Vozi desno';

  static String lastValues(int a, int p) => '$a°, $p';
  static const lastTimeButton = 'Prošli put';
  static const fire = 'Pucaj';

  static const sentCaps = 'TVOJ HITAC';
  static String angleAndPower(int a, int p) => 'Kut $a° · Snaga $p';
  static const holdHint = 'Tvoj hitac se vidi samo dok držiš.\nPusti i nestaje.';
  static String turn(int n) => 'Okret $n';
  static String roundTurn(int n, int of, int turn) => 'Runda $n od $of · okret $turn';
  static const sentTitle = 'Pucaj je poslan';
  static const waitOthers = 'Čekamo ostale';
  static const volleyTitle = 'Pucaju svi';
  static const watchTv = 'Gledaj TV';
  static String stillAiming(int n) => 'Još ciljaju · $n';
  static const sameForAll = 'Ovaj ekran je siv i isti za sve, da nitko ne vidi tuđe ciljanje.';
  static const privacyNote = 'Tvoj hitac se ne vidi na TV-u dok svi ne pucaju.';
  static String ready(int n, int of) => 'Spremno $n od $of';
  static const volley = 'Pucaju svi. Gledaj TV.';
  static const out = 'Tvoj tenk je izvan igre u ovoj rundi. Gledaj TV.';

  static const roundOver = 'Runda je gotova';
  static const youWon = 'Runda je tvoja!';
  static const draw = 'Neriješeno';
  static String roundPoints(int p, int total) => 'Bodovi u rundi: +$p · Ukupno: $total';
  static const nextRound = 'Sljedeća runda uskoro.';

  // Phone home (host settings and the game card).
  static const mapLabel = 'Mapa';
  static const roundsLabel = 'Broj rundi';
  static String mapName(TenkoviMapPick m) => switch (m) {
        TenkoviMapPick.earth => 'Zemlja',
        TenkoviMapPick.moon => 'Mjesec',
        TenkoviMapPick.mars => 'Mars',
        TenkoviMapPick.random => 'Nasumično',
      };
  static const name = 'Tenkovi';
  static const blurb = 'Svi ciljaju, svi pucaju odjednom.';
}
