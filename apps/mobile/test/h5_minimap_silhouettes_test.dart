import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';
import 'package:seasons_mobile/src/widgets/game_icons.dart';
import 'package:seasons_mobile/src/widgets/mini_map.dart';

void main() {
  testWidgets(
      'H.5 MiniMapBuildingSilhouettes renders distinct silhouettes instead of S/I letters or plain squares',
      (tester) async {
    // 1. Soil + Irrigation -> two distinct vector UpgradeTierIcons, no 'S' or 'I' text
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: MiniMapBuildingSilhouettes(
            tileState: TileState(
              index: 1,
              upgrades: {UpgradeType.soil, UpgradeType.irrigation},
            ),
            hasConservatory: false,
            houses: 0,
          ),
        ),
      ),
    );
    expect(find.text('S'), findsNothing);
    expect(find.text('I'), findsNothing);
    expect(find.text('SI'), findsNothing);
    expect(find.byType(UpgradeTierIcon), findsNWidgets(2));
    expect(find.bySemanticsLabel('Tilled Soil Patch'), findsOneWidget);
    expect(find.bySemanticsLabel('Irrigation Pump'), findsOneWidget);

    // 2. 4 Greenhouses -> 4 greenhouse silhouettes
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: MiniMapBuildingSilhouettes(
            tileState: TileState(
              index: 1,
              upgrades: {
                UpgradeType.soil,
                UpgradeType.irrigation,
                UpgradeType.greenhouse,
              },
              greenhouseCount: 4,
            ),
            hasConservatory: false,
            houses: 4,
          ),
        ),
      ),
    );
    expect(find.byType(UpgradeTierIcon), findsNWidgets(4));
    expect(find.bySemanticsLabel('4 Greenhouses'), findsOneWidget);

    // 3. Conservatory -> single larger conservatory silhouette (size 12), no '★' text
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: MiniMapBuildingSilhouettes(
            tileState: TileState(
              index: 1,
              upgrades: {
                UpgradeType.soil,
                UpgradeType.irrigation,
                UpgradeType.conservatory,
              },
            ),
            hasConservatory: true,
            houses: 0,
          ),
        ),
      ),
    );
    expect(find.text('★'), findsNothing);
    expect(find.byType(UpgradeTierIcon), findsOneWidget);
    expect(find.bySemanticsLabel('Export Conservatory'), findsOneWidget);
  });
}
