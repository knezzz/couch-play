import 'package:core/core.dart';

/// Croatian texts on the Tenkovi TV screens.
class TenkoviText {
  static String map(TenkoviMap m) => switch (m) {
        TenkoviMap.earth => 'Zemlja',
        TenkoviMap.moon => 'Mjesec',
        TenkoviMap.mars => 'Mars',
      };
  static String round(int n, int of) => 'Runda $n od $of';
  static const aimKicker = 'Nišanite';
  static String ready(int n, int of) => 'Spremno $n / $of';
  static String turn(int n) => 'okret $n';
  static const volley = 'Paljba!';
  static const wind = 'Vjetar';
  static const noWind = 'Bez vjetra';
  static const draw = 'Neriješeno';
  static const drive = 'Vožnja';
  static const thenAim = 'zatim nišanite';
  static const heal = '+${Tenkovi.repairHp}';

  /// The weapon's name over the shooter's tank in the volley (board TenkoviTvVolleyNames).
  static String shellName(TenkoviShell s) => switch (s) {
        TenkoviShell.grenade => 'Granata',
        TenkoviShell.heavy => 'Teška bomba',
        TenkoviShell.cluster || TenkoviShell.bomblet => 'Kasetna',
        TenkoviShell.digger => 'Rovokopač',
        TenkoviShell.dirt => 'Zemljana bomba',
        TenkoviShell.bouncer => 'Odskočna',
        TenkoviShell.roller => 'Kotrljajuća',
        TenkoviShell.napalm => 'Napalm',
        TenkoviShell.nuke => 'Atomska',
        TenkoviShell.homing => 'Navođena',
        TenkoviShell.firework || TenkoviShell.spark => 'Vatromet',
        TenkoviShell.mine => 'Mina',
        TenkoviShell.airstrike || TenkoviShell.airbomb => 'Zračni napad',
        TenkoviShell.laser => 'Laser',
        TenkoviShell.shotgun => 'Sačmarica',
        TenkoviShell.drill => 'Bušilica',
        TenkoviShell.sticky => 'Ljepljiva bomba',
        TenkoviShell.teleport => 'Teleport',
        TenkoviShell.shield => 'Štit',
        TenkoviShell.repair => 'Popravak',
      };
}
