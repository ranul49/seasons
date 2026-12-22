import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';
import 'package:seasons_mobile/main.dart';
import 'package:seasons_mobile/src/game_controller.dart';
import 'package:seasons_mobile/src/screens/game_screen.dart';
import 'package:seasons_mobile/src/widgets/property_card.dart';

void main() {
  testWidgets('Lobby renders and starts a game onto Board, Farm, and Market tabs',
      (tester) async {
    await tester.pumpWidget(const SeasonsApp());
    expect(find.text('Seasons • Farm to Market'), findsOneWidget);
    expect(find.text('Start Game'), findsOneWidget);

    await tester.tap(find.text('Start Game'));
    await tester.pumpAndSettle();

    expect(find.text('Roll 2d6'), findsOneWidget);
    expect(find.text('Planting • Year 1'), findsOneWidget);

    // Roll 2d6 for Player 1
    await tester.tap(find.text('Roll 2d6'));
    await tester.pumpAndSettle();

    // Switch to My Farm tab and Market tab
    await tester.tap(find.text('My Farm'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Depot Storage'), findsOneWidget);

    await tester.tap(find.text('Market'));
    await tester.pumpAndSettle();
    expect(find.text('Live Crop Prices'), findsOneWidget);
    expect(find.text('Wheat'), findsOneWidget);
  });

  testWidgets('GameController loads tuned assets and steps bot turns cleanly',
      (tester) async {
    final cropsJson = jsonDecode(
      File('assets/game_data/tuned_crops.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final boardJson = jsonDecode(
      File('assets/game_data/tuned_board_and_cards.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final config = GameConfig.fromJson(
      cropsJson: cropsJson,
      boardAndCardsJson: boardJson,
    );

    final controller = GameController(
      config: config,
      seats: const [
        SeatSetup(id: 'p1', name: 'Human', isBot: false),
        SeatSetup(id: 'p2', name: 'Bot', isBot: true),
      ],
      seed: 77,
      mode: GameMode.competitive,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(controller: controller, ownsController: false),
      ),
    );
    expect(controller.state.currentPlayerId, 'p1');
    expect(controller.dispatch(const RollDice()), isTrue);
    await tester.pump();

    if (controller.state.phase == TurnPhase.postRoll &&
        !controller.state.canRollAgain) {
      expect(controller.dispatch(const EndTurn()), isTrue);
      expect(controller.isCurrentActorBot, isTrue);
      expect(controller.stepBotOnce(), isTrue);
      await tester.pump();
    }

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('PropertyDeedCard shows upgrade costs, returns, and mortgage values',
      (tester) async {
    final cropsJson = jsonDecode(
      File('assets/game_data/tuned_crops.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final boardJson = jsonDecode(
      File('assets/game_data/tuned_board_and_cards.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final config = GameConfig.fromJson(
      cropsJson: cropsJson,
      boardAndCardsJson: boardJson,
    );

    final controller = GameController(
      config: config,
      seats: const [
        SeatSetup(id: 'p1', name: 'Ada', isBot: false),
        SeatSetup(id: 'p2', name: 'Tunde', isBot: false),
      ],
      seed: 88,
    );

    // Tile 1 is Riverside Farm (price 60)
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(controller: controller, ownsController: false),
      ),
    );
    await tester.tap(find.textContaining('Riverside Farm').first);
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Deed Card'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Deed Card'), findsOneWidget);
    await tester.tap(find.text('Deed Card'));
    await tester.pumpAndSettle();

    expect(find.text('Purchase Price'), findsOneWidget);
    expect(find.text('\$60'), findsOneWidget);
    expect(find.text('With Full Region + Soil'), findsOneWidget);
    expect(find.text('With 4 Greenhouses'), findsOneWidget);
    expect(find.text('Mortgage Return'), findsOneWidget);
    expect(find.text('+\$30'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    // Verify Route PropertyDeedCard (Tile 5: Timber Road, fee 18 -> 1..4 routes: $18..$72)
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: PropertyDeedCard(controller: controller, tileIndex: 5),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('If 1 Route Owned'), findsOneWidget);
    expect(find.text('\$18 toll'), findsOneWidget);
    expect(find.text('If 4 Routes Owned'), findsOneWidget);
    expect(find.text('\$72 toll'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });
}
