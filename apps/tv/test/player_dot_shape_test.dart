import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv/ui/tv_theme.dart';

Widget host(Widget w) => Directionality(textDirection: TextDirection.ltr, child: Center(child: w));

void main() {
  testWidgets('no character: the slot\'s shape replaces the colour dot', (t) async {
    await t.pumpWidget(host(PlayerDot(playerColors[2])));
    expect(find.byType(PlayerShapeMark), findsOneWidget);
    expect(t.widget<PlayerShapeMark>(find.byType(PlayerShapeMark)).name, playerShape(2));
  });

  testWidgets('a face from 56 px up carries the badge; a smaller one does not', (t) async {
    await t.pumpWidget(host(PlayerDot(playerColors[6], size: 80, character: 'fox')));
    expect(find.byType(ShapeBadge), findsOneWidget);
    expect(t.widget<ShapeBadge>(find.byType(ShapeBadge)).shape, playerShape(6));
    await t.pumpWidget(host(PlayerDot(playerColors[6], size: 44, character: 'fox')));
    expect(find.byType(ShapeBadge), findsNothing);
  });

  testWidgets('a colour that is not a player colour keeps the plain dot', (t) async {
    await t.pumpWidget(host(const PlayerDot(Color(0xFF123456))));
    expect(find.byType(PlayerShapeMark), findsNothing);
  });
}
