import 'package:rules_engine/rules_engine.dart';

import 'bot.dart';

/// Metrics captured from a single simulated match.
class MatchResult {
  final int seed;
  final GameMode mode;
  final bool completed;
  final GameOutcome? outcome;
  final int actionsExecuted;
  final int rounds;
  final int years;
  final Map<String, int> plantedByCrop;
  final Map<String, int> harvestedBatchesByCrop;
  final Map<String, int> soldBatchesByCrop;
  final Map<String, int> emergencySoldBatchesByCrop;
  final Map<String, int> spoiledBatchesByCrop;
  final int disastersTriggered;
  final int upgradesBuilt;
  final int bankruptcies;
  final int tradesAccepted;
  final int conservatoriesBuilt;
  final bool bankShortageHit;
  final List<int> winnerCompletedColorGroups;

  const MatchResult({
    required this.seed,
    required this.mode,
    required this.completed,
    required this.outcome,
    required this.actionsExecuted,
    required this.rounds,
    required this.years,
    required this.plantedByCrop,
    required this.harvestedBatchesByCrop,
    required this.soldBatchesByCrop,
    required this.emergencySoldBatchesByCrop,
    required this.spoiledBatchesByCrop,
    required this.disastersTriggered,
    required this.upgradesBuilt,
    required this.bankruptcies,
    this.tradesAccepted = 0,
    this.conservatoriesBuilt = 0,
    this.bankShortageHit = false,
    this.winnerCompletedColorGroups = const [],
  });
}

/// Aggregated summary across many simulated matches.
class BatchSummary {
  final GameMode mode;
  final int gamesRun;
  final int completedGames;
  final int stalemates;
  final double avgRounds;
  final double avgYears;
  final Map<String, int> winsByPlayerId;
  final int coopWins;
  final int coopLosses;
  final Map<String, int> plantedByCrop;
  final Map<String, int> harvestedBatchesByCrop;
  final Map<String, int> soldBatchesByCrop;
  final Map<String, int> emergencySoldBatchesByCrop;
  final Map<String, int> spoiledBatchesByCrop;
  final int totalDisasters;
  final int totalUpgrades;
  final int totalBankruptcies;
  final int totalTradesAccepted;
  final int totalConservatories;
  final int shortageGames;
  final Map<int, int> winsByColorGroup;

  const BatchSummary({
    required this.mode,
    required this.gamesRun,
    required this.completedGames,
    required this.stalemates,
    required this.avgRounds,
    required this.avgYears,
    required this.winsByPlayerId,
    required this.coopWins,
    required this.coopLosses,
    required this.plantedByCrop,
    required this.harvestedBatchesByCrop,
    required this.soldBatchesByCrop,
    required this.emergencySoldBatchesByCrop,
    required this.spoiledBatchesByCrop,
    required this.totalDisasters,
    required this.totalUpgrades,
    required this.totalBankruptcies,
    this.totalTradesAccepted = 0,
    this.totalConservatories = 0,
    this.shortageGames = 0,
    this.winsByColorGroup = const {},
  });
}

/// Runs deterministic bot-vs-bot matches against [rules_engine].
class SimulationRunner {
  const SimulationRunner._();

  static MatchResult runMatch({
    required GameConfig config,
    required List<({String id, String name, HeuristicBot bot})> seats,
    required int seed,
    GameMode mode = GameMode.competitive,
    int maxActions = 5000,
  }) {
    var state = createInitialState(
      config: config,
      players: [for (final s in seats) (id: s.id, name: s.name)],
      seed: seed,
      mode: mode,
    );
    final botsById = {for (final s in seats) s.id: s.bot};

    final plantedByCrop = <String, int>{};
    final harvestedByCrop = <String, int>{};
    final soldByCrop = <String, int>{};
    final emergencySoldByCrop = <String, int>{};
    final spoiledByCrop = <String, int>{};
    var disasters = 0;
    var upgrades = 0;
    var bankruptcies = 0;
    var tradesAccepted = 0;
    var conservatories = 0;
    var bankShortageHit = false;
    var actions = 0;

    while (state.phase != TurnPhase.gameOver && actions < maxActions) {
      final actorId = _actingPlayerId(state);
      final bot = botsById[actorId]!;
      final action = bot.chooseAction(state, config);

      final prevStorage = _storageTotalsByCrop(state);
      final prevSeason = state.season;
      final prevDisasterCount = state.disasterDiscard.length;

      state = applyAction(state, action, config);
      actions++;

      if (action is PlantCrop) {
        plantedByCrop[action.cropId] = (plantedByCrop[action.cropId] ?? 0) + 1;
      } else if (action is BuyUpgrade) {
        upgrades++;
        if (action.upgrade == UpgradeType.conservatory) {
          conservatories++;
        }
      } else if (action is AcceptTrade) {
        tradesAccepted++;
      } else if (action is DeclareBankruptcy) {
        bankruptcies++;
      } else if (action is HarvestCrop) {
        final nextStorage = _storageTotalsByCrop(state);
        for (final entry in nextStorage.entries) {
          final delta = entry.value - (prevStorage[entry.key] ?? 0);
          if (delta > 0) {
            harvestedByCrop[entry.key] =
                (harvestedByCrop[entry.key] ?? 0) + delta;
          }
        }
      } else if (action is SellCrop) {
        soldByCrop[action.cropId] =
            (soldByCrop[action.cropId] ?? 0) + action.batches;
      } else if (action is EmergencySellCrop) {
        emergencySoldByCrop[action.cropId] =
            (emergencySoldByCrop[action.cropId] ?? 0) + action.batches;
      }

      if (config.rules.maxBankGreenhouses > 0 &&
          bankGreenhousesRemaining(state, config) == 0) {
        bankShortageHit = true;
      }

      if (state.disasterDiscard.length > prevDisasterCount) {
        disasters += state.disasterDiscard.length - prevDisasterCount;
      }

      // Track spoilage when season advances.
      if (state.season != prevSeason) {
        final nextStorage = _storageTotalsByCrop(state);
        for (final entry in prevStorage.entries) {
          final lost = entry.value - (nextStorage[entry.key] ?? 0);
          if (lost > 0) {
            spoiledByCrop[entry.key] = (spoiledByCrop[entry.key] ?? 0) + lost;
          }
        }
      }
    }

    final winnerId = state.outcome?.winnerPlayerId;
    final winnerGroups = winnerId != null
        ? _completedGroupsFor(state, config, winnerId)
        : const <int>[];

    return MatchResult(
      seed: seed,
      mode: mode,
      completed: state.phase == TurnPhase.gameOver,
      outcome: state.outcome,
      actionsExecuted: actions,
      rounds: state.roundNumber,
      years: state.year,
      plantedByCrop: plantedByCrop,
      harvestedBatchesByCrop: harvestedByCrop,
      soldBatchesByCrop: soldByCrop,
      emergencySoldBatchesByCrop: emergencySoldByCrop,
      spoiledBatchesByCrop: spoiledByCrop,
      disastersTriggered: disasters,
      upgradesBuilt: upgrades,
      bankruptcies: bankruptcies,
      tradesAccepted: tradesAccepted,
      conservatoriesBuilt: conservatories,
      bankShortageHit: bankShortageHit,
      winnerCompletedColorGroups: winnerGroups,
    );
  }

  static List<int> _completedGroupsFor(
    GameState state,
    GameConfig config,
    String playerId,
  ) {
    final groupTiles = <int, List<int>>{};
    for (final def in config.tiles) {
      final gid = def.effectiveColorGroup;
      if (def.type == TileType.farm && gid != null) {
        groupTiles.putIfAbsent(gid, () => []).add(def.index);
      }
    }
    return [
      for (final entry in groupTiles.entries)
        if (entry.value.every((i) => state.tiles[i].ownerId == playerId))
          entry.key,
    ];
  }

  static BatchSummary runBatch({
    required GameConfig config,
    required List<({String id, String name, HeuristicBot bot})> seats,
    required int games,
    int startSeed = 1,
    GameMode mode = GameMode.competitive,
    int maxActionsPerGame = 5000,
  }) {
    final winsByPlayer = <String, int>{};
    var completed = 0;
    var stalemates = 0;
    var totalRounds = 0;
    var totalYears = 0;
    var coopWins = 0;
    var coopLosses = 0;
    final planted = <String, int>{};
    final harvested = <String, int>{};
    final sold = <String, int>{};
    final emergencySold = <String, int>{};
    final spoiled = <String, int>{};
    var disasters = 0;
    var upgrades = 0;
    var bankruptcies = 0;
    var tradesAccepted = 0;
    var conservatories = 0;
    var shortageGames = 0;
    final winsByColorGroup = <int, int>{};

    for (var i = 0; i < games; i++) {
      final result = runMatch(
        config: config,
        seats: seats,
        seed: startSeed + i,
        mode: mode,
        maxActions: maxActionsPerGame,
      );
      if (result.completed) {
        completed++;
        final outcome = result.outcome;
        if (outcome != null) {
          if (outcome.winnerPlayerId != null) {
            final w = outcome.winnerPlayerId!;
            winsByPlayer[w] = (winsByPlayer[w] ?? 0) + 1;
            for (final gid in result.winnerCompletedColorGroups) {
              winsByColorGroup[gid] = (winsByColorGroup[gid] ?? 0) + 1;
            }
          } else if (outcome.coopWon) {
            coopWins++;
          } else {
            coopLosses++;
          }
        }
      } else {
        stalemates++;
      }

      totalRounds += result.rounds;
      totalYears += result.years;
      _addInto(planted, result.plantedByCrop);
      _addInto(harvested, result.harvestedBatchesByCrop);
      _addInto(sold, result.soldBatchesByCrop);
      _addInto(emergencySold, result.emergencySoldBatchesByCrop);
      _addInto(spoiled, result.spoiledBatchesByCrop);
      disasters += result.disastersTriggered;
      upgrades += result.upgradesBuilt;
      bankruptcies += result.bankruptcies;
      tradesAccepted += result.tradesAccepted;
      conservatories += result.conservatoriesBuilt;
      if (result.bankShortageHit) shortageGames++;
    }

    return BatchSummary(
      mode: mode,
      gamesRun: games,
      completedGames: completed,
      stalemates: stalemates,
      avgRounds: totalRounds / games,
      avgYears: totalYears / games,
      winsByPlayerId: winsByPlayer,
      coopWins: coopWins,
      coopLosses: coopLosses,
      plantedByCrop: planted,
      harvestedBatchesByCrop: harvested,
      soldBatchesByCrop: sold,
      emergencySoldBatchesByCrop: emergencySold,
      spoiledBatchesByCrop: spoiled,
      totalDisasters: disasters,
      totalUpgrades: upgrades,
      totalBankruptcies: bankruptcies,
      totalTradesAccepted: tradesAccepted,
      totalConservatories: conservatories,
      shortageGames: shortageGames,
      winsByColorGroup: Map.unmodifiable(winsByColorGroup),
    );
  }

  static String _actingPlayerId(GameState state) {
    if (state.phase == TurnPhase.auction && state.auction != null) {
      return state.auction!.currentBidderId;
    }
    if (state.phase == TurnPhase.awaitingTradeResponse &&
        state.pendingTrade != null) {
      return state.pendingTrade!.toPlayerId;
    }
    if (state.phase == TurnPhase.resolvingDebt && state.pendingDebt != null) {
      return state.pendingDebt!.debtorId;
    }
    return state.currentPlayerId;
  }

  static Map<String, int> _storageTotalsByCrop(GameState state) {
    final totals = <String, int>{};
    for (final p in state.players) {
      for (final lot in p.storage) {
        totals[lot.cropId] = (totals[lot.cropId] ?? 0) + lot.batches;
      }
    }
    return totals;
  }

  static void _addInto(Map<String, int> target, Map<String, int> source) {
    for (final e in source.entries) {
      target[e.key] = (target[e.key] ?? 0) + e.value;
    }
  }
}
