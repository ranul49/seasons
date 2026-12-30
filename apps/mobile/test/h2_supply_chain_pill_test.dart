import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';
import 'package:seasons_mobile/src/game_controller.dart';
import 'package:seasons_mobile/src/screens/farm_screen.dart';
import 'package:seasons_mobile/src/screens/game_screen.dart';
import 'package:seasons_mobile/src/widgets/supply_chain_pill.dart';

GameConfig _loadTunedConfig() {
  final cropsJson = jsonDecode(
    File('assets/game_data/tuned_crops.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final boardJson = jsonDecode(
    File('assets/game_data/tuned_board_and_cards.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  return GameConfig.fromJson(
    cropsJson: cropsJson,
    boardAndCardsJson: boardJson,
  );
}

void main() {
  testWidgets(
      'H.2 SupplyChainMiniPill shows Plant, Grow, Store, and Market Stall batches on Farm and Board screens',
      (tester) async {
    final config = _loadTunedConfig();
    final base = createInitialState(
      config: config,
      players: const [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
      seed: 202,
    );

    // Tile 1 & 3 owned by p1 (full Loam Brown = 2 batches/farm):
    // - Tile 1: empty in Planting season => Plant = 2
    // - Tile 3: planted wheat => Grow = 2
    // - Storage: 3 corn => Store = 3
    // - Standing on Market Stall (tile 5) in postRoll => Market Stall = 3
    final testState = base.copyWith(
      season: Season.planting,
      phase: TurnPhase.postRoll,
      tiles: [
        for (final t in base.tiles)
          if (t.index == 1 || t.index == 3)
            t.copyWith(ownerId: 'p1')
          else
            t,
      ],
      players: [
        base.players[0].copyWith(
          position: 5,
          plantings: const [
            PlantedCrop(tileIndex: 3, cropId: 'wheat', seasonsGrown: 1),
          ],
          storage: const [
            CropLot(cropId: 'corn', batches: 3, ageInSeasons: 0),
          ],
        ),
        base.players[1],
      ],
    );

    final farmCtrl = GameController(
      config: config,
      seats: const [
        SeatSetup(id: 'p1', name: 'Ada', isBot: false),
        SeatSetup(id: 'p2', name: 'Tunde', isBot: false),
      ],
      seed: 202,
      initialState: testState,
    );
    addTearDown(farmCtrl.dispose);

    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: FarmScreen(controller: farmCtrl))),
    );
    await tester.pump();

    expect(find.byType(SupplyChainMiniPill), findsOneWidget);
    expect(find.text('Plant'), findsOneWidget);
    expect(find.text('Grow'), findsOneWidget);
    expect(find.text('Store'), findsOneWidget);
    expect(find.text('Market Stall'), findsOneWidget);
    expect(find.text('2'), findsNWidgets(2)); // Plant=2, Grow=2
    expect(find.text('3'), findsNWidgets(2)); // Store=3, Market Stall=3

    final boardCtrl = GameController(
      config: config,
      seats: const [
        SeatSetup(id: 'p1', name: 'Ada', isBot: false),
        SeatSetup(id: 'p2', name: 'Tunde', isBot: false),
      ],
      seed: 202,
      initialState: testState,
    );
    await tester.pumpWidget(
      MaterialApp(home: GameScreen(controller: boardCtrl)),
    );
    await tester.pump();
    expect(find.byType(SupplyChainMiniPill), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
