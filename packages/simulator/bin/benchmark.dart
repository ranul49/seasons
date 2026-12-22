import 'dart:convert';
import 'dart:io';

import 'package:rules_engine/rules_engine.dart';
import 'package:simulator/simulator.dart';

void main(List<String> args) {
  final games = args.isNotEmpty ? (int.tryParse(args.first) ?? 120) : 120;
  final cropsJson = jsonDecode(
    File('../game_data/tuned_crops.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final boardJson = jsonDecode(
    File('../game_data/tuned_board_and_cards.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final config = GameConfig.fromJson(
    cropsJson: cropsJson,
    boardAndCardsJson: boardJson,
  );

  final seats = const [
    (id: 'p1', name: 'Balanced', bot: HeuristicBot(cropPreference: BotCropPreference.balanced)),
    (id: 'p2', name: 'Staples', bot: HeuristicBot(cropPreference: BotCropPreference.preferStaples)),
    (id: 'p3', name: 'CashCrops', bot: HeuristicBot(cropPreference: BotCropPreference.preferCashCrops)),
    (id: 'p4', name: 'Perishables', bot: HeuristicBot(cropPreference: BotCropPreference.preferPerishables)),
  ];

  final comp = SimulationRunner.runBatch(
    config: config,
    seats: seats,
    games: games,
    startSeed: 1000,
    mode: GameMode.competitive,
    maxActionsPerGame: 6000,
  );

  print('=== COMPETITIVE MONOPOLY BENCHMARK ($games games, 4 bots) ===');
  print(
    'Completed: ${comp.completedGames}/${comp.gamesRun} '
    '(${(comp.completedGames * 100 / comp.gamesRun).toStringAsFixed(1)}%), '
    'Stalemates: ${comp.stalemates}',
  );
  print(
    'Avg Rounds: ${comp.avgRounds.toStringAsFixed(1)}, '
    'Avg Years: ${comp.avgYears.toStringAsFixed(1)}',
  );
  print(
    'Trades Accepted: ${comp.totalTradesAccepted}, '
    'Upgrades Built: ${comp.totalUpgrades}, '
    'Conservatories Built: ${comp.totalConservatories}, '
    '32-GH Shortages Hit: ${comp.shortageGames} games, '
    'Bankruptcies: ${comp.totalBankruptcies}, '
    'Disasters: ${comp.totalDisasters}',
  );
  print('Wins by Seat/Strategy: ${comp.winsByPlayerId}');
  print('Winner Completed Color Groups:');
  for (final group in config.colorGroups) {
    final wins = comp.winsByColorGroup[group.id] ?? 0;
    final pct = comp.completedGames > 0
        ? (wins * 100 / comp.completedGames).toStringAsFixed(1)
        : '0.0';
    print('  Group ${group.id} (${group.name}, H\$${group.houseCost}): $wins ($pct% of completed games)');
  }
  print('Sold Batches by Crop: ${comp.soldBatchesByCrop}');
  print('Spoiled Batches by Crop: ${comp.spoiledBatchesByCrop}');

  final coopGames = games ~/ 2;
  final coop = SimulationRunner.runBatch(
    config: config,
    seats: seats,
    games: coopGames,
    startSeed: 5000,
    mode: GameMode.coop,
    maxActionsPerGame: 6000,
  );

  print('\n=== CO-OP BENCHMARK ($coopGames games, target \$${config.rules.coopWealthTarget}) ===');
  print(
    'Co-op Wins: ${coop.coopWins}, Co-op Losses: ${coop.coopLosses}, '
    'Stalemates: ${coop.stalemates}, Avg Rounds: ${coop.avgRounds.toStringAsFixed(1)}',
  );
  print(
    'Upgrades: ${coop.totalUpgrades}, Conservatories: ${coop.totalConservatories}, '
    'Disasters: ${coop.totalDisasters}, Bankruptcies: ${coop.totalBankruptcies}',
  );
}
