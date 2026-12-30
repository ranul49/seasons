import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';
import 'package:seasons_mobile/src/game_controller.dart';
import 'package:seasons_mobile/src/screens/farm_screen.dart';
import 'package:seasons_mobile/src/screens/game_screen.dart';
import 'package:seasons_mobile/src/widgets/turn_modals.dart';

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

const _seats = [
  SeatSetup(id: 'p1', name: 'Ada', isBot: false),
  SeatSetup(id: 'p2', name: 'Tunde', isBot: false),
];

void main() {
  testWidgets(
      'H.1 BuyTile shows inline Start-pass lock and insufficient-funds reasons',
      (tester) async {
    final config = _loadTunedConfig();
    final base = createInitialState(
      config: config,
      players: const [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
      seed: 101,
    );

    // 1) Locked by Start pass (1/2) on unowned Riverside Farm (tile 1, $60)
    final lockedState = base.copyWith(
      phase: TurnPhase.postRoll,
      lastRoll: const DiceRoll(1, 2),
      players: [
        base.players[0].copyWith(position: 1, startPassCount: 1),
        base.players[1],
      ],
    );
    final ctrl1 = GameController(
      config: config,
      seats: _seats,
      seed: 101,
      initialState: lockedState,
    );

    await tester.pumpWidget(
      MaterialApp(home: GameScreen(controller: ctrl1)),
    );
    await tester.pump();
    expect(find.text('Pass Start 1 more time'), findsOneWidget);

    // 2) Unlocked in awaitingBuyDecision but insufficient cash ($20 < $60)
    final brokeState = base.copyWith(
      phase: TurnPhase.awaitingBuyDecision,
      lastRoll: const DiceRoll(1, 2),
      players: [
        base.players[0].copyWith(
          position: 1,
          startPassCount: 2,
          money: 20,
        ),
        base.players[1],
      ],
    );
    final ctrl2 = GameController(
      config: config,
      seats: _seats,
      seed: 101,
      initialState: brokeState,
    );

    await tester.pumpWidget(
      MaterialApp(home: GameScreen(controller: ctrl2)),
    );
    await tester.pump();
    expect(find.text('Need \$40 more (\$20/\$60)'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'H.1 FarmScreen shows inline HarvestCrop, BuyUpgrade, and Mortgage reasons',
      (tester) async {
    final config = _loadTunedConfig();
    final base = createInitialState(
      config: config,
      players: const [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
      seed: 102,
    );

    // Partial Loam Brown ownership (only tile 1) with ripe wheat and full base storage (2/2)
    final partialState = base.copyWith(
      phase: TurnPhase.postRoll,
      tiles: [
        for (final t in base.tiles)
          if (t.index == 1) t.copyWith(ownerId: 'p1') else t,
      ],
      players: [
        base.players[0].copyWith(
          position: 1,
          startPassCount: 2,
          storage: const [
            CropLot(cropId: 'corn', batches: 2, ageInSeasons: 0),
          ],
          plantings: const [
            PlantedCrop(tileIndex: 1, cropId: 'wheat', seasonsGrown: 2),
          ],
        ),
        base.players[1],
      ],
    );
    final ctrl1 = GameController(
      config: config,
      seats: _seats,
      seed: 102,
      initialState: partialState,
    );
    addTearDown(ctrl1.dispose);

    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: FarmScreen(controller: ctrl1))),
    );
    await tester.pump();

    expect(find.text('Need depot space (0/1)'), findsOneWidget);
    expect(find.text('Need the full Loam Brown set'), findsWidgets);

    // Full Loam Brown set with Soil built -> Mortgage disabled with inline reason
    final upgradedState = base.copyWith(
      phase: TurnPhase.postRoll,
      tiles: [
        for (final t in base.tiles)
          if (t.index == 1)
            t.copyWith(ownerId: 'p1', upgrades: const {UpgradeType.soil})
          else if (t.index == 3)
            t.copyWith(ownerId: 'p1')
          else
            t,
      ],
    );
    final ctrl2 = GameController(
      config: config,
      seats: _seats,
      seed: 102,
      initialState: upgradedState,
    );
    addTearDown(ctrl2.dispose);

    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: FarmScreen(controller: ctrl2))),
    );
    await tester.pump();
    expect(find.text('Sell upgrades before mortgaging'), findsOneWidget);
  });

  testWidgets(
      'H.1 DebtResolutionPanel shows inline PayDebt and DeclareBankruptcy reasons',
      (tester) async {
    final config = _loadTunedConfig();
    final base = createInitialState(
      config: config,
      players: const [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
      seed: 103,
    );

    // Case 3: $20 cash, owns tile 14 ($140 -> $70 bank sale), owes $50 to p2
    final debtState = base.copyWith(
      phase: TurnPhase.resolvingDebt,
      pendingDebt: const PendingDebt(
        debtorId: 'p1',
        creditorId: 'p2',
        amount: 50,
        reason: 'rent',
      ),
      tiles: [
        for (final t in base.tiles)
          if (t.index == 14) t.copyWith(ownerId: 'p1') else t,
      ],
      players: [
        base.players[0].copyWith(money: 20),
        base.players[1],
      ],
    );
    final ctrl = GameController(
      config: config,
      seats: _seats,
      seed: 103,
      initialState: debtState,
    );
    addTearDown(ctrl.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: DebtResolutionPanel(controller: ctrl)),
      ),
    );
    await tester.pump();

    expect(find.text('Need \$30 more to pay'), findsOneWidget);
    expect(
      find.text('Can stay solvent by selling a property (Case 3)'),
      findsOneWidget,
    );
  });
}
