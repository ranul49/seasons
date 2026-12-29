import 'dart:convert';
import 'dart:io';

import 'package:rules_engine/rules_engine.dart';
import 'package:simulator/simulator.dart';
import 'package:test/test.dart';

void main() {
  late GameConfig config;

  setUp(() {
    final cropsJson = jsonDecode(
      File('../game_data/crops.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final boardJson = jsonDecode(
      File('../game_data/default_board_and_cards.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    config = GameConfig.fromJson(
      cropsJson: cropsJson,
      boardAndCardsJson: boardJson,
    );
  });

  test('SimulationRunner.runMatch runs cleanly and is deterministic by seed',
      () {
    final seats = [
      for (var i = 1; i <= 4; i++)
        (id: 'p$i', name: 'Bot$i', bot: const HeuristicBot()),
    ];

    final r1 = SimulationRunner.runMatch(
      config: config,
      seats: seats,
      seed: 42,
      maxActions: 2000,
    );
    final r2 = SimulationRunner.runMatch(
      config: config,
      seats: seats,
      seed: 42,
      maxActions: 2000,
    );

    expect(r1.actionsExecuted, r2.actionsExecuted);
    expect(r1.rounds, r2.rounds);
    expect(r1.outcome?.winnerPlayerId, r2.outcome?.winnerPlayerId);
    expect(r1.plantedByCrop, r2.plantedByCrop);
    expect(r1.soldBatchesByCrop, r2.soldBatchesByCrop);
  });

  test('Co-op batch runs cleanly across multiple seeds without rule violations',
      () {
    final seats = [
      for (var i = 1; i <= 4; i++)
        (id: 'p$i', name: 'Coop$i', bot: const HeuristicBot()),
    ];

    final summary = SimulationRunner.runBatch(
      config: config,
      seats: seats,
      games: 10,
      startSeed: 500,
      mode: GameMode.coop,
      maxActionsPerGame: 2000,
    );

    expect(summary.gamesRun, 10);
    expect(summary.completedGames + summary.stalemates, 10);
  });

  test('Tuned Monopoly 44-tile config completes competitive and co-op batches cleanly',
      () {
    final tunedCrops = jsonDecode(
      File('../game_data/tuned_crops.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final tunedBoard = jsonDecode(
      File('../game_data/tuned_board_and_cards.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final tunedConfig = GameConfig.fromJson(
      cropsJson: tunedCrops,
      boardAndCardsJson: tunedBoard,
    );

    final seats = [
      for (var i = 1; i <= 4; i++)
        (id: 'p$i', name: 'Mono$i', bot: const HeuristicBot()),
    ];

    final comp = SimulationRunner.runBatch(
      config: tunedConfig,
      seats: seats,
      games: 12,
      startSeed: 1000,
      mode: GameMode.competitive,
      maxActionsPerGame: 6000,
    );
    expect(comp.gamesRun, 12);
    expect(comp.completedGames, greaterThan(0));
    expect(comp.totalTradesAccepted, greaterThan(0));
    expect(comp.totalConservatories, greaterThan(0));
    expect(comp.avgFirstPurchaseRound, greaterThan(0));
    expect(comp.totalStallLandings, greaterThan(0));
    expect(comp.totalMoneyInStartPayouts, greaterThan(0));

    final coop = SimulationRunner.runBatch(
      config: tunedConfig,
      seats: seats,
      games: 6,
      startSeed: 5000,
      mode: GameMode.coop,
      maxActionsPerGame: 6000,
    );
    expect(coop.gamesRun, 6);
    expect(coop.completedGames + coop.stalemates, 6);
  });

  test('8-player tuned Monopoly match executes cleanly and deterministically',
      () {
    final tunedCrops = jsonDecode(
      File('../game_data/tuned_crops.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final tunedBoard = jsonDecode(
      File('../game_data/tuned_board_and_cards.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final tunedConfig = GameConfig.fromJson(
      cropsJson: tunedCrops,
      boardAndCardsJson: tunedBoard,
    );

    final seats = [
      for (var i = 1; i <= 8; i++)
        (id: 'p$i', name: 'Farmer$i', bot: const HeuristicBot()),
    ];

    final r1 = SimulationRunner.runMatch(
      config: tunedConfig,
      seats: seats,
      seed: 909,
      maxActions: 8000,
    );
    final r2 = SimulationRunner.runMatch(
      config: tunedConfig,
      seats: seats,
      seed: 909,
      maxActions: 8000,
    );

    expect(r1.actionsExecuted, greaterThan(100));
    expect(r1.actionsExecuted, r2.actionsExecuted);
    expect(r1.rounds, r2.rounds);
    expect(r1.outcome?.winnerPlayerId, r2.outcome?.winnerPlayerId);
  });
}
