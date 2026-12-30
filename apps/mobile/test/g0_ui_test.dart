import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';
import 'package:seasons_mobile/src/widgets/animated_dice.dart';
import 'package:seasons_mobile/src/widgets/game_icons.dart';

void main() {
  group('FarmBuildingBadges', () {
    testWidgets('renders nothing when farm has no upgrades', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: FarmBuildingBadges(
              tileState: TileState(index: 1),
            ),
          ),
        ),
      );
      expect(find.byType(UpgradeTierIcon), findsNothing);
      expect(find.text('EC'), findsNothing);
    });

    testWidgets('renders soil, irrigation, greenhouse count, and conservatory badges',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                FarmBuildingBadges(
                  tileState: TileState(
                    index: 1,
                    upgrades: {
                      UpgradeType.soil,
                      UpgradeType.irrigation,
                      UpgradeType.greenhouse,
                    },
                    greenhouseCount: 3,
                  ),
                ),
                FarmBuildingBadges(
                  tileState: TileState(
                    index: 3,
                    upgrades: {
                      UpgradeType.soil,
                      UpgradeType.irrigation,
                      UpgradeType.conservatory,
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('EC'), findsOneWidget);
      expect(find.byType(UpgradeTierIcon), findsNWidgets(8));
    });
  });

  group('FarmStageBanner', () {
    testWidgets('displays correct stage title for each farm upgrade level',
        (tester) async {
      final cases = <(TileState, String)>[
        (const TileState(index: 1), 'Open Pasture'),
        (
          const TileState(index: 1, upgrades: {UpgradeType.soil}),
          'Tilled Soil',
        ),
        (
          const TileState(
            index: 1,
            upgrades: {UpgradeType.soil, UpgradeType.irrigation},
          ),
          'Irrigated Plot',
        ),
        (
          const TileState(
            index: 1,
            upgrades: {
              UpgradeType.soil,
              UpgradeType.irrigation,
              UpgradeType.greenhouse,
            },
            greenhouseCount: 2,
          ),
          '2 Greenhouses',
        ),
        (
          const TileState(
            index: 1,
            upgrades: {
              UpgradeType.soil,
              UpgradeType.irrigation,
              UpgradeType.conservatory,
            },
          ),
          'Export Conservatory',
        ),
      ];

      for (final (tileState, expectedTitle) in cases) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: FarmStageBanner(tileState: tileState),
            ),
          ),
        );
        expect(find.text(expectedTitle), findsOneWidget);
      }
    });
  });

  group('AnimatedDicePair', () {
    testWidgets('shows outcome badge and doubles label, and handles tap-to-roll',
        (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AnimatedDicePair(
              die1: 4,
              die2: 4,
              rollTick: 1,
              canRoll: true,
              rollPrompt: 'TAP DICE',
              onTap: () => taps++,
            ),
          ),
        ),
      );

      expect(find.text('8 • DOUBLES!'), findsOneWidget);
      expect(find.text('TAP DICE'), findsOneWidget);

      await tester.tap(find.byType(AnimatedDicePair));
      await tester.pump();
      expect(taps, equals(1));
    });

    testWidgets('does not invoke onTap when canRoll is false', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AnimatedDicePair(
              die1: 3,
              die2: 5,
              rollTick: 1,
              canRoll: false,
              onTap: () => taps++,
            ),
          ),
        ),
      );

      expect(find.text('Total 8'), findsOneWidget);
      await tester.tap(find.byType(AnimatedDicePair));
      await tester.pump();
      expect(taps, equals(0));
    });
  });
}
