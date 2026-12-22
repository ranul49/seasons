import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';
import 'package:seasons_mobile/main.dart';
import 'package:seasons_mobile/src/game_controller.dart';
import 'package:seasons_mobile/src/screens/game_screen.dart';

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
}
