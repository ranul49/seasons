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

  test('HeuristicBot uses Case 3 lowest-bank-price SellPropertyToBank before DeclareBankruptcy',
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
    const bot = HeuristicBot();

    var state = createInitialState(
      config: tunedConfig,
      players: const [(id: 'p1', name: 'Bot1'), (id: 'p2', name: 'Bot2')],
      seed: 777,
    );
    // Isolated farms 1 ($60 -> bank sale $30) and 7 ($100 -> bank sale $50), debt $45, cash $20.
    state = state.copyWith(
      phase: TurnPhase.resolvingDebt,
      pendingDebt: const PendingDebt(
        debtorId: 'p1',
        creditorId: 'p2',
        amount: 45,
        reason: 'toll:farm',
      ),
      players: [
        state.players[0].copyWith(money: 20),
        state.players[1],
      ],
      tiles: [
        for (final t in state.tiles)
          if (t.index == 1 || t.index == 7) t.copyWith(ownerId: 'p1') else t,
      ],
    );

    final action1 = bot.chooseAction(state, tunedConfig);
    expect(action1, isA<SellPropertyToBank>());
    expect((action1 as SellPropertyToBank).tileIndex, 1);

    state = applyAction(state, action1, tunedConfig);
    expect(bot.chooseAction(state, tunedConfig), isA<PayDebt>());

    // When only mortgaged $0-equity asset remains and cash < debt, bot picks DeclareBankruptcy.
    final unpayable = state.copyWith(
      players: [
        state.players[0].copyWith(money: 5),
        state.players[1],
      ],
      tiles: [
        for (final t in state.tiles)
          if (t.index == 7) t.copyWith(isMortgaged: true) else t,
      ],
    );
    expect(bot.chooseAction(unpayable, tunedConfig), isA<DeclareBankruptcy>());
  });
}
