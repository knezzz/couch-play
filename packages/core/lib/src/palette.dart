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

/// The 8 player shapes (none of the quiz tiles' krug/kvadrat/trokut/romb). A
/// slot's shape is `playerShape(colorIndex)`, so a rejoining player keeps it.
const List<String> playerShapes = [
  'zvijezda', 'šesterokut', 'srce', 'križ', 'peterokut', 'mjesec', 'kap', 'munja', //
];

/// Board UiShapeTable: slots 9-16 start 3 shapes on, so look-alike colours
/// (board slots 2/10, 3/11, 5/13, 1-based) never share a shape.
String playerShape(int colorIndex) =>
    playerShapes[(colorIndex < 8 ? colorIndex : colorIndex + 3) % playerShapes.length];
