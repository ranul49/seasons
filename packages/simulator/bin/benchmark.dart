import 'dart:convert';
import 'dart:io';

import 'package:rules_engine/rules_engine.dart';
import 'package:simulator/simulator.dart';

void main(List<String> args) {
  final games = args.isNotEmpty ? (int.tryParse(args.first) ?? 120) : 120;
  final cropsFile =
      args.length > 1 ? args[1] : '../game_data/tuned_crops.json';
  final boardFile =
      args.length > 2 ? args[2] : '../game_data/tuned_board_and_cards.json';

  final cropsJson = jsonDecode(
    File(cropsFile).readAsStringSync(),
  ) as Map<String, dynamic>;
  final boardJson = jsonDecode(
    File(boardFile).readAsStringSync(),
  ) as Map<String, dynamic>;
  final config = GameConfig.fromJson(
    cropsJson: cropsJson,
    boardAndCardsJson: boardJson,
  );

  final symmetricSeats = const [
    (id: 'p1', name: 'Seat1', bot: HeuristicBot(cropPreference: BotCropPreference.balanced)),
    (id: 'p2', name: 'Seat2', bot: HeuristicBot(cropPreference: BotCropPreference.balanced)),
    (id: 'p3', name: 'Seat3', bot: HeuristicBot(cropPreference: BotCropPreference.balanced)),
    (id: 'p4', name: 'Seat4', bot: HeuristicBot(cropPreference: BotCropPreference.balanced)),
  ];

  final mixedSeats = const [
    (id: 'p1', name: 'Balanced', bot: HeuristicBot(cropPreference: BotCropPreference.balanced)),
    (id: 'p2', name: 'Staples', bot: HeuristicBot(cropPreference: BotCropPreference.preferStaples)),
    (id: 'p3', name: 'CashCrops', bot: HeuristicBot(cropPreference: BotCropPreference.preferCashCrops)),
    (id: 'p4', name: 'Perishables', bot: HeuristicBot(cropPreference: BotCropPreference.preferPerishables)),
  ];

  final compSym = SimulationRunner.runBatch(
    config: config,
    seats: symmetricSeats,
    games: games,
    startSeed: 1000,
    mode: GameMode.competitive,
    maxActionsPerGame: 6000,
  );

  _printCompetitiveReport(
    title: 'COMPETITIVE BENCHMARK - SYMMETRIC SEATS ($games games, 4x Balanced)',
    config: config,
    summary: compSym,
    seatLabels: const ['p1', 'p2', 'p3', 'p4'],
  );

  final compMix = SimulationRunner.runBatch(
    config: config,
    seats: mixedSeats,
    games: games,
    startSeed: 2000,
    mode: GameMode.competitive,
    maxActionsPerGame: 6000,
  );

  _printCompetitiveReport(
    title: 'COMPETITIVE BENCHMARK - MIXED STRATEGIES ($games games)',
    config: config,
    summary: compMix,
    seatLabels: const ['p1', 'p2', 'p3', 'p4'],
    compact: true,
  );

  final coopGames = games ~/ 2;
  final coop = SimulationRunner.runBatch(
    config: config,
    seats: symmetricSeats,
    games: coopGames,
    startSeed: 5000,
    mode: GameMode.coop,
    maxActionsPerGame: 6000,
  );

  final coopWinRate =
      coop.gamesRun == 0 ? 0.0 : coop.coopWins * 100.0 / coop.gamesRun;
  print(
    '\n=== CO-OP BENCHMARK ($coopGames games, target \$${config.rules.coopWealthTarget}, '
    'onSeason=${config.rules.coopDisasterOnSeasonChange}, '
    'autoEveryNRounds=${config.rules.coopAutoDisasterEveryNRounds}, '
    'escalationPerYear=${config.rules.coopDisasterEscalationPerYear}) ===',
  );
  print(
    'Co-op Win Rate: ${coopWinRate.toStringAsFixed(1)}% '
    '(Wins: ${coop.coopWins}, Losses: ${coop.coopLosses}, '
    'Stalemates/Limits: ${coop.stalemates}), '
    'EndReasons: ${coop.endReasonCounts}, '
    'Avg Rounds: ${coop.avgRounds.toStringAsFixed(1)}',
  );
  print(
    'Stall Landings: ${coop.stallLandingsPerPlayerPerGame.toStringAsFixed(2)}/player/game '
    '(${coop.stallLandingRatePct.toStringAsFixed(1)}% of moves), '
    'Market Sales: ${coop.avgMarketSalesPerPlayerPerGame.toStringAsFixed(2)}/player/game, '
    'Blocked Harvests: ${(coop.totalHarvestsBlockedByStorage / coop.gamesRun).toStringAsFixed(2)}/game',
  );
  print(
    'Money IN (per game): Start \$${(coop.totalMoneyInStartPayouts / coop.gamesRun).toStringAsFixed(0)}, '
    'Sales \$${(coop.totalMoneyInMarketSales / coop.gamesRun).toStringAsFixed(0)} | '
    'Money OUT (per game): Levies \$${(coop.totalMoneyOutLevies / coop.gamesRun).toStringAsFixed(0)}',
  );
  print(
    'Upgrades: ${coop.totalUpgrades}, Conservatories: ${coop.totalConservatories}, '
    'Disasters: ${coop.totalDisasters}, Bankruptcies: ${coop.totalBankruptcies} '
    '(Case3=${coop.totalCase3DebtsResolved}/${coop.totalCase3PropertiesSold}props, '
    'Case4=${coop.totalCase4Bankruptcies}, Case5=${coop.totalCase5Bankruptcies})',
  );
}

void _printCompetitiveReport({
  required String title,
  required GameConfig config,
  required BatchSummary summary,
  required List<String> seatLabels,
  bool compact = false,
}) {
  print('\n=== $title ===');
  print(
    'Completed: ${summary.completedGames}/${summary.gamesRun} '
    '(${(summary.completedGames * 100 / summary.gamesRun).toStringAsFixed(1)}%), '
    'Limits/Stalls: ${summary.stalemates}, '
    'EndReasons: ${summary.endReasonCounts}',
  );
  print(
    'Avg Rounds: ${summary.avgRounds.toStringAsFixed(1)}, '
    'Avg Years: ${summary.avgYears.toStringAsFixed(1)}, '
    'First Purchase Round: ${summary.avgFirstPurchaseRound.toStringAsFixed(1)} '
    '(${summary.gamesWithPurchase}/${summary.gamesRun} games)',
  );
  print(
    'Stall Landings: ${summary.stallLandingsPerPlayerPerGame.toStringAsFixed(2)}/player/game '
    '(${summary.stallLandingRatePct.toStringAsFixed(1)}% of ${summary.totalMoveLandings} moves), '
    'Market Sales: ${summary.avgMarketSalesPerPlayerPerGame.toStringAsFixed(2)}/player/game',
  );
  print(
    'Harvests Blocked (no storage): '
    '${(summary.totalHarvestsBlockedByStorage / summary.gamesRun).toStringAsFixed(2)}/game '
    '(${(summary.totalHarvestsBlockedByStorage / (summary.gamesRun * summary.seatCount)).toStringAsFixed(2)}/player/game)',
  );

  final g = summary.gamesRun;
  final moneyInStart = summary.totalMoneyInStartPayouts / g;
  final moneyInSales = summary.totalMoneyInMarketSales / g;
  final moneyInEmerg = summary.totalMoneyInEmergencySales / g;
  final moneyOutRent = summary.totalMoneyOutFarmRent / g;
  final moneyOutInfra = summary.totalMoneyOutInfraTolls / g;
  final moneyOutLevy = summary.totalMoneyOutLevies / g;
  print(
    'Money IN (per game): Start=\$${moneyInStart.toStringAsFixed(0)}, '
    'Sales=\$${moneyInSales.toStringAsFixed(0)}, '
    'Emerg=\$${moneyInEmerg.toStringAsFixed(0)} '
    '(Total Bank-In=\$${(moneyInStart + moneyInSales + moneyInEmerg).toStringAsFixed(0)})',
  );
  print(
    'Money OUT (per game): FarmRent=\$${moneyOutRent.toStringAsFixed(0)}, '
    'InfraTolls=\$${moneyOutInfra.toStringAsFixed(0)}, '
    'Levies=\$${moneyOutLevy.toStringAsFixed(0)} '
    '(P2P Rent+Tolls=\$${(moneyOutRent + moneyOutInfra).toStringAsFixed(0)})',
  );

  final seatRates = [
    for (final seat in seatLabels)
      '$seat:${summary.winsByPlayerId[seat] ?? 0}'
      '(${((summary.winsByPlayerId[seat] ?? 0) * 100 / summary.gamesRun).toStringAsFixed(1)}%)',
  ].join(', ');
  print('Wins by Seat: $seatRates');
  print(
    'Debt Cases: Case3=${summary.totalCase3DebtsResolved} '
    '(${(summary.totalCase3DebtsResolved / g).toStringAsFixed(2)}/game, '
    '${summary.totalCase3PropertiesSold} props), '
    'Case4(ToPlayer)=${summary.totalCase4Bankruptcies} '
    '(${(summary.totalCase4Bankruptcies / g).toStringAsFixed(2)}/game), '
    'Case5(ToBank)=${summary.totalCase5Bankruptcies} '
    '(${(summary.totalCase5Bankruptcies / g).toStringAsFixed(2)}/game)',
  );

  if (!compact) {
    print('Crop Harvest -> Sell / Spoil:');
    for (final cropId in config.cropsById.keys) {
      final harv = summary.harvestedBatchesByCrop[cropId] ?? 0;
      final sold = summary.soldBatchesByCrop[cropId] ?? 0;
      final emerg = summary.emergencySoldBatchesByCrop[cropId] ?? 0;
      final spoil = summary.spoiledBatchesByCrop[cropId] ?? 0;
      final spoilPct = harv > 0 ? (spoil * 100.0 / harv).toStringAsFixed(1) : '0.0';
      print(
        '  $cropId: planted=${summary.plantedByCrop[cropId] ?? 0}, '
        'harv=$harv, sold=$sold, emerg=$emerg, spoil=$spoil ($spoilPct%)',
      );
    }
    print(
      'Trades: ${summary.totalTradesAccepted}, '
      'Upgrades: ${summary.totalUpgrades}, '
      'Conservatories: ${summary.totalConservatories}, '
      '32-GH Shortages: ${summary.shortageGames} games, '
      'Bankruptcies: ${summary.totalBankruptcies}, '
      'Disasters: ${summary.totalDisasters}',
    );
  }
}
