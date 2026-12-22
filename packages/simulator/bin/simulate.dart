import 'dart:convert';
import 'dart:io';

import 'package:rules_engine/rules_engine.dart';
import 'package:simulator/simulator.dart';

GameConfig _loadConfig(String cropsPath, String boardPath) {
  final cropsJson =
      jsonDecode(File(cropsPath).readAsStringSync()) as Map<String, dynamic>;
  final boardJson =
      jsonDecode(File(boardPath).readAsStringSync()) as Map<String, dynamic>;
  return GameConfig.fromJson(
    cropsJson: cropsJson,
    boardAndCardsJson: boardJson,
  );
}

void main() {
  final baselineConfig = _loadConfig(
    '../game_data/crops.json',
    '../game_data/default_board_and_cards.json',
  );
  final tunedConfig = _loadConfig(
    '../game_data/tuned_crops.json',
    '../game_data/tuned_board_and_cards.json',
  );

  final compSeats = [
    (
      id: 'p1',
      name: 'StapleBot',
      bot: const HeuristicBot(cropPreference: BotCropPreference.preferStaples),
    ),
    (
      id: 'p2',
      name: 'CashBot',
      bot: const HeuristicBot(cropPreference: BotCropPreference.preferCashCrops),
    ),
    (
      id: 'p3',
      name: 'PerishBot',
      bot: const HeuristicBot(
          cropPreference: BotCropPreference.preferPerishables),
    ),
    (
      id: 'p4',
      name: 'BalancedBot',
      bot: const HeuristicBot(cropPreference: BotCropPreference.balanced),
    ),
  ];

  final coopSeats = [
    for (var i = 1; i <= 4; i++)
      (
        id: 'p$i',
        name: 'CoopBot$i',
        bot: const HeuristicBot(cropPreference: BotCropPreference.balanced),
      ),
  ];

  _printSummary(
    'BASELINE Competitive (100 games)',
    SimulationRunner.runBatch(
      config: baselineConfig,
      seats: compSeats,
      games: 100,
      startSeed: 1,
      mode: GameMode.competitive,
      maxActionsPerGame: 6000,
    ),
  );
  _printSummary(
    'BASELINE Co-op (100 games, target ${baselineConfig.rules.coopWealthTarget})',
    SimulationRunner.runBatch(
      config: baselineConfig,
      seats: coopSeats,
      games: 100,
      startSeed: 1001,
      mode: GameMode.coop,
      maxActionsPerGame: 6000,
    ),
  );

  _printSummary(
    'TUNED Competitive (100 games)',
    SimulationRunner.runBatch(
      config: tunedConfig,
      seats: compSeats,
      games: 100,
      startSeed: 1,
      mode: GameMode.competitive,
      maxActionsPerGame: 6000,
    ),
  );
  _printSummary(
    'TUNED HARD Co-op (100 games, target ${tunedConfig.rules.coopWealthTarget})',
    SimulationRunner.runBatch(
      config: tunedConfig,
      seats: coopSeats,
      games: 100,
      startSeed: 1001,
      mode: GameMode.coop,
      maxActionsPerGame: 6000,
    ),
  );
}

void _printSummary(String title, BatchSummary s) {
  print('=== $title ===');
  print(
    'Completed: ${s.completedGames}/${s.gamesRun}, Stalemates: ${s.stalemates}, '
    'Avg rounds: ${s.avgRounds.toStringAsFixed(1)}, Avg years: ${s.avgYears.toStringAsFixed(1)}',
  );
  if (s.mode == GameMode.competitive) {
    print('Wins by seat: ${s.winsByPlayerId}');
  } else {
    print('Co-op wins: ${s.coopWins}, Co-op losses: ${s.coopLosses}');
  }
  print(
    'Disasters: ${s.totalDisasters}, Upgrades: ${s.totalUpgrades}, Bankruptcies: ${s.totalBankruptcies}',
  );
  print('Planted:   ${s.plantedByCrop}');
  print('Sold:      ${s.soldBatchesByCrop}');
  print('Spoiled:   ${s.spoiledBatchesByCrop}');
  print('');
}
