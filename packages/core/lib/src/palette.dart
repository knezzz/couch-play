import 'dart:ui';

/// The 16 player colors, in the order they are handed out.
const List<Color> playerColors = [
  Color(0xFFFF4D6D),
  Color(0xFFFFB020),
  Color(0xFF2ECC71),
  Color(0xFF22B8F0),
  Color(0xFF9B5CFF),
  Color(0xFFFF7AD9),
  Color(0xFFF5E94B),
  Color(0xFFFF7A2F),
  // players 9-16
  Color(0xFFF4F4F8),
  Color(0xFFA8E03A),
  Color(0xFF12C9B0),
  Color(0xFFC8935A),
  Color(0xFFC3B1FF),
  Color(0xFF8A96B4),
  Color(0xFFD7263D),
  Color(0xFF3D6BFF),
];

/// The 8 player shapes. A slot's shape is `playerShape(colorIndex)`: slots 9-16
/// repeat the shapes with new colours, so colour + shape is unique for 16 and a
/// rejoining player keeps both with their colorIndex.
const List<String> playerShapes = [
  'krug', 'kvadrat', 'trokut', 'romb', 'zvijezda', 'šesterokut', 'srce', 'križ', //
];

String playerShape(int colorIndex) => playerShapes[colorIndex % playerShapes.length];
