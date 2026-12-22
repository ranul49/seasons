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
}
