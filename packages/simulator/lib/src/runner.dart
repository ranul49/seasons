import 'package:rules_engine/rules_engine.dart';

import 'bot.dart';

/// Metrics captured from a single simulated match.
class MatchResult {
  final int seed;
  final GameMode mode;
  final bool completed;
  final String endReason;
  final GameOutcome? outcome;
  final int actionsExecuted;
  final int rounds;
  final int years;
  final int? firstPurchaseRound;
  final int totalMoveLandings;
  final int stallLandings;
  final int marketSaleEvents;
  final int harvestsBlockedByStorage;
  final Map<String, int> plantedByCrop;
  final Map<String, int> harvestedBatchesByCrop;
  final Map<String, int> soldBatchesByCrop;
  final Map<String, int> emergencySoldBatchesByCrop;
  final Map<String, int> spoiledBatchesByCrop;
  final int moneyInStartPayouts;
  final int moneyInMarketSales;
  final int moneyInEmergencySales;
  final int moneyOutFarmRent;
  final int moneyOutInfraTolls;
  final int moneyOutLevies;
  final int disastersTriggered;
  final int upgradesBuilt;
  final int bankruptcies;
  final int case3DebtsResolvedByPropertySale;
  final int case3PropertiesSoldToBank;
  final int case4BankruptciesToPlayer;
  final int case5BankruptciesToBank;
  final int tradesAccepted;
  final int conservatoriesBuilt;
  final bool bankShortageHit;
  final List<int> winnerCompletedColorGroups;

  const MatchResult({
    required this.seed,
    required this.mode,
    required this.completed,
    this.endReason = 'unknown',
    required this.outcome,
    required this.actionsExecuted,
    required this.rounds,
    required this.years,
    this.firstPurchaseRound,
    this.totalMoveLandings = 0,
    this.stallLandings = 0,
    this.marketSaleEvents = 0,
    this.harvestsBlockedByStorage = 0,
    required this.plantedByCrop,
    required this.harvestedBatchesByCrop,
    required this.soldBatchesByCrop,
    required this.emergencySoldBatchesByCrop,
    required this.spoiledBatchesByCrop,
    this.moneyInStartPayouts = 0,
    this.moneyInMarketSales = 0,
    this.moneyInEmergencySales = 0,
    this.moneyOutFarmRent = 0,
    this.moneyOutInfraTolls = 0,
    this.moneyOutLevies = 0,
    required this.disastersTriggered,
    required this.upgradesBuilt,
    required this.bankruptcies,
    this.case3DebtsResolvedByPropertySale = 0,
    this.case3PropertiesSoldToBank = 0,
    this.case4BankruptciesToPlayer = 0,
    this.case5BankruptciesToBank = 0,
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
  final int seatCount;
  final int completedGames;
  final int stalemates;
  final Map<String, int> endReasonCounts;
  final double avgRounds;
  final double avgYears;
  final double avgFirstPurchaseRound;
  final int gamesWithPurchase;
  final Map<String, int> winsByPlayerId;
  final int coopWins;
  final int coopLosses;
  final int totalMoveLandings;
  final int totalStallLandings;
  final int totalMarketSaleEvents;
  final int totalHarvestsBlockedByStorage;
  final Map<String, int> plantedByCrop;
  final Map<String, int> harvestedBatchesByCrop;
  final Map<String, int> soldBatchesByCrop;
  final Map<String, int> emergencySoldBatchesByCrop;
  final Map<String, int> spoiledBatchesByCrop;
  final int totalMoneyInStartPayouts;
  final int totalMoneyInMarketSales;
  final int totalMoneyInEmergencySales;
  final int totalMoneyOutFarmRent;
  final int totalMoneyOutInfraTolls;
  final int totalMoneyOutLevies;
  final int totalDisasters;
  final int totalUpgrades;
  final int totalBankruptcies;
  final int totalCase3DebtsResolved;
  final int totalCase3PropertiesSold;
  final int totalCase4Bankruptcies;
  final int totalCase5Bankruptcies;
  final int totalTradesAccepted;
  final int totalConservatories;
  final int shortageGames;
  final Map<int, int> winsByColorGroup;

  const BatchSummary({
    required this.mode,
    required this.gamesRun,
    this.seatCount = 4,
    required this.completedGames,
    required this.stalemates,
    this.endReasonCounts = const {},
    required this.avgRounds,
    required this.avgYears,
    this.avgFirstPurchaseRound = 0,
    this.gamesWithPurchase = 0,
    required this.winsByPlayerId,
    required this.coopWins,
    required this.coopLosses,
    this.totalMoveLandings = 0,
    this.totalStallLandings = 0,
    this.totalMarketSaleEvents = 0,
    this.totalHarvestsBlockedByStorage = 0,
    required this.plantedByCrop,
    required this.harvestedBatchesByCrop,
    required this.soldBatchesByCrop,
    required this.emergencySoldBatchesByCrop,
    required this.spoiledBatchesByCrop,
    this.totalMoneyInStartPayouts = 0,
    this.totalMoneyInMarketSales = 0,
    this.totalMoneyInEmergencySales = 0,
    this.totalMoneyOutFarmRent = 0,
    this.totalMoneyOutInfraTolls = 0,
    this.totalMoneyOutLevies = 0,
    required this.totalDisasters,
    required this.totalUpgrades,
    required this.totalBankruptcies,
    this.totalCase3DebtsResolved = 0,
    this.totalCase3PropertiesSold = 0,
    this.totalCase4Bankruptcies = 0,
    this.totalCase5Bankruptcies = 0,
    this.totalTradesAccepted = 0,
    this.totalConservatories = 0,
    this.shortageGames = 0,
    this.winsByColorGroup = const {},
  });

  double get avgMarketSalesPerPlayerPerGame =>
      gamesRun == 0 || seatCount == 0
          ? 0
          : totalMarketSaleEvents / (gamesRun * seatCount);

  double get stallLandingsPerPlayerPerGame =>
      gamesRun == 0 || seatCount == 0
          ? 0
          : totalStallLandings / (gamesRun * seatCount);

  double get stallLandingRatePct =>
      totalMoveLandings == 0 ? 0 : (totalStallLandings * 100.0) / totalMoveLandings;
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
    int? maxRounds,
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
    int? firstPurchaseRound;
    var totalMoveLandings = 0;
    var stallLandings = 0;
    var marketSaleEvents = 0;
    var harvestsBlockedByStorage = 0;
    var moneyInStartPayouts = 0;
    var moneyInMarketSales = 0;
    var moneyInEmergencySales = 0;
    var moneyOutFarmRent = 0;
    var moneyOutInfraTolls = 0;
    var moneyOutLevies = 0;
    var disasters = 0;
    var upgrades = 0;
    var bankruptcies = 0;
    var case3DebtsResolved = 0;
    var case3PropertiesSold = 0;
    var case4BankruptciesToPlayer = 0;
    var case5BankruptciesToBank = 0;
    var usedCase3InCurrentDebt = false;
    var tradesAccepted = 0;
    var conservatories = 0;
    var bankShortageHit = false;
    var actions = 0;

    while (state.phase != TurnPhase.gameOver &&
        actions < maxActions &&
        (maxRounds == null || state.roundNumber <= maxRounds)) {
      final actorId = _actingPlayerId(state);
      final bot = botsById[actorId]!;
      final action = bot.chooseAction(state, config);

      final prevState = state;
      final prevStorage = _storageTotalsByCrop(prevState);
      final prevSeason = prevState.season;
      final prevDisasterCount = prevState.disasterDiscard.length;
      final prevOwnedCount = prevState.tiles.where((t) => t.ownerId != null).length;

      // Count ripe harvests blocked by zero available storage before EndTurn.
      if (action is EndTurn && prevState.phase == TurnPhase.postRoll) {
        final actor = prevState.players.firstWhere((p) => p.id == prevState.currentPlayerId);
        var ownedDepots = 0;
        for (var i = 0; i < prevState.tiles.length; i++) {
          if (config.tiles[i].type == TileType.depot &&
              prevState.tiles[i].ownerId == actor.id &&
              !prevState.tiles[i].isMortgaged) {
            ownedDepots++;
          }
        }
        final totalCap = config.rules.baseStorageCapacity +
            ownedDepots * config.rules.depotCapacity +
            actor.tempStorageCapacity;
        final used = actor.storage.fold<int>(0, (sum, lot) => sum + lot.batches);
        final freeSpace = totalCap - used;
        for (final planted in actor.plantings) {
          final tileState = prevState.tiles[planted.tileIndex];
          if (tileState.ownerId != actor.id || tileState.isMortgaged) continue;
          final crop = config.cropsById[planted.cropId]!;
          if (planted.seasonsGrown < crop.growSeasons) continue;
          final needed = expectedHarvestYield(prevState, config, planted.tileIndex, actor);
          if (freeSpace < needed) {
            harvestsBlockedByStorage++;
          }
        }
      }

      state = applyAction(prevState, action, config);
      actions++;

      // First purchase round detection (via BuyTile or auction win).
      if (firstPurchaseRound == null) {
        final nextOwnedCount = state.tiles.where((t) => t.ownerId != null).length;
        if (nextOwnedCount > prevOwnedCount) {
          firstPurchaseRound = prevState.roundNumber;
        }
      }

      // Start payouts across all players.
      for (var i = 0; i < prevState.players.length; i++) {
        final dPass = state.players[i].startPassCount - prevState.players[i].startPassCount;
        if (dPass > 0) {
          moneyInStartPayouts += dPass * config.rules.startPayout;
        }
      }

      // Track board move landings, stall landings, direct rent/toll/levy payments.
      final prevActor = prevState.players.firstWhere((p) => p.id == actorId);
      final nextActor = state.players.firstWhere((p) => p.id == actorId);
      final movedByDiceOrForcedExit =
          (action is RollDice || (action is EndTurn && prevActor.inCustomsHold && !nextActor.inCustomsHold)) &&
              !nextActor.inCustomsHold &&
              (!prevActor.inCustomsHold || nextActor.position != prevActor.position);
      if (movedByDiceOrForcedExit) {
        totalMoveLandings++;
        final landedDef = config.tiles[nextActor.position];
        if (landedDef.type == TileType.marketStall) {
          stallLandings++;
        }
        if (state.pendingDebt == null) {
          if (landedDef.type == TileType.levy) {
            var farms = 0;
            var ups = 0;
            for (var i = 0; i < prevState.tiles.length; i++) {
              final tState = prevState.tiles[i];
              if (tState.ownerId == actorId && config.tiles[i].type == TileType.farm) {
                farms++;
                if (tState.upgrades.contains(UpgradeType.soil)) ups++;
                if (tState.upgrades.contains(UpgradeType.irrigation)) ups++;
                if (tState.upgrades.contains(UpgradeType.conservatory)) {
                  ups += 1 + config.rules.maxGreenhousesPerFarm;
                } else {
                  ups += tState.greenhouseCount;
                }
              }
            }
            moneyOutLevies += farms * config.rules.levyPerFarm +
                ups * config.rules.levyPerUpgrade;
          } else if (landedDef.isOwnable) {
            final ownerId = prevState.tiles[nextActor.position].ownerId;
            if (ownerId != null &&
                ownerId != actorId &&
                !prevState.tiles[nextActor.position].isMortgaged) {
              final prevOwner = prevState.players.firstWhere((p) => p.id == ownerId);
              final nextOwner = state.players.firstWhere((p) => p.id == ownerId);
              final paid = nextOwner.money - prevOwner.money;
              if (paid > 0) {
                if (landedDef.type == TileType.farm) {
                  moneyOutFarmRent += paid;
                } else {
                  moneyOutInfraTolls += paid;
                }
              }
            }
          }
        }
      }

      if (action is PayDebt && prevState.pendingDebt != null) {
        final debt = prevState.pendingDebt!;
        if (debt.reason == 'levy') {
          moneyOutLevies += debt.amount;
        } else if (debt.reason == 'toll:farm') {
          moneyOutFarmRent += debt.amount;
        } else if (debt.reason.startsWith('toll:')) {
          moneyOutInfraTolls += debt.amount;
        }
        if (usedCase3InCurrentDebt) {
          case3DebtsResolved++;
          usedCase3InCurrentDebt = false;
        }
      }

      if (action is PlantCrop) {
        plantedByCrop[action.cropId] = (plantedByCrop[action.cropId] ?? 0) + 1;
      } else if (action is BuyUpgrade) {
        upgrades++;
        if (action.upgrade == UpgradeType.conservatory) {
          conservatories++;
        }
      } else if (action is AcceptTrade) {
        tradesAccepted++;
      } else if (action is SellPropertyToBank) {
        case3PropertiesSold++;
        usedCase3InCurrentDebt = true;
      } else if (action is AutoResolveDebt && prevState.pendingDebt != null) {
        final debt = prevState.pendingDebt!;
        final nextDebtor = state.players.firstWhere((p) => p.id == debt.debtorId);
        if (nextDebtor.role == PlayerRole.weather) {
          bankruptcies++;
          if (debt.creditorId != null) {
            case4BankruptciesToPlayer++;
          } else {
            case5BankruptciesToBank++;
          }
          usedCase3InCurrentDebt = false;
        } else if (state.pendingDebt == null) {
          final prevOwnerTiles = prevState.tiles
              .where((t) => t.ownerId == debt.debtorId)
              .length;
          final nextOwnerTiles = state.tiles
              .where((t) => t.ownerId == debt.debtorId)
              .length;
          final soldCount = prevOwnerTiles - nextOwnerTiles;
          if (soldCount > 0) {
            case3PropertiesSold += soldCount;
            usedCase3InCurrentDebt = true;
          }
          if (usedCase3InCurrentDebt) {
            case3DebtsResolved++;
            usedCase3InCurrentDebt = false;
          }
        }
      } else if (action is DeclareBankruptcy) {
        bankruptcies++;
        if (prevState.pendingDebt?.creditorId != null) {
          case4BankruptciesToPlayer++;
        } else {
          case5BankruptciesToBank++;
        }
        usedCase3InCurrentDebt = false;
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
        marketSaleEvents++;
        soldByCrop[action.cropId] =
            (soldByCrop[action.cropId] ?? 0) + action.batches;
        final rev = nextActor.money - prevActor.money;
        if (rev > 0) moneyInMarketSales += rev;
      } else if (action is EmergencySellCrop) {
        emergencySoldByCrop[action.cropId] =
            (emergencySoldByCrop[action.cropId] ?? 0) + action.batches;
        final rev = nextActor.money - prevActor.money;
        if (rev > 0) moneyInEmergencySales += rev;
      }

      if (config.rules.maxBankGreenhouses > 0 &&
          bankGreenhousesRemaining(state, config) == 0) {
        bankShortageHit = true;
      }

      if (state.disasterDiscard.length > prevDisasterCount) {
        disasters += state.disasterDiscard.length - prevDisasterCount;
      }

      // Track exact seasonal spoilage from shelf life expiration (excluding disaster storage loss).
      if (state.season != prevSeason) {
        for (final p in prevState.players) {
          for (final lot in p.storage) {
            final shelfLife = config.cropsById[lot.cropId]!.shelfLifeSeasons;
            if (lot.ageInSeasons + 1 > shelfLife) {
              spoiledByCrop[lot.cropId] =
                  (spoiledByCrop[lot.cropId] ?? 0) + lot.batches;
            }
          }
        }
      }
    }

    final String endReason;
    if (state.phase == TurnPhase.gameOver) {
      final reason = state.outcome?.reason;
      if (reason == 'lastSolventPlayer') {
        endReason = 'bankruptcy';
      } else if (reason == 'coopWealthTargetReached') {
        endReason = 'coopWin';
      } else if (reason == 'coopDebtFailed') {
        endReason = 'coopLoss';
      } else {
        endReason = reason ?? 'gameOver';
      }
    } else if (maxRounds != null && state.roundNumber > maxRounds) {
      endReason = 'roundLimit';
    } else {
      endReason = 'actionLimit';
    }

    final winnerId = state.outcome?.winnerPlayerId;
    final winnerGroups = winnerId != null
        ? _completedGroupsFor(state, config, winnerId)
        : const <int>[];

    return MatchResult(
      seed: seed,
      mode: mode,
      completed: state.phase == TurnPhase.gameOver,
      endReason: endReason,
      outcome: state.outcome,
      actionsExecuted: actions,
      rounds: state.roundNumber,
      years: state.year,
      firstPurchaseRound: firstPurchaseRound,
      totalMoveLandings: totalMoveLandings,
      stallLandings: stallLandings,
      marketSaleEvents: marketSaleEvents,
      harvestsBlockedByStorage: harvestsBlockedByStorage,
      plantedByCrop: plantedByCrop,
      harvestedBatchesByCrop: harvestedByCrop,
      soldBatchesByCrop: soldByCrop,
      emergencySoldBatchesByCrop: emergencySoldByCrop,
      spoiledBatchesByCrop: spoiledByCrop,
      moneyInStartPayouts: moneyInStartPayouts,
      moneyInMarketSales: moneyInMarketSales,
      moneyInEmergencySales: moneyInEmergencySales,
      moneyOutFarmRent: moneyOutFarmRent,
      moneyOutInfraTolls: moneyOutInfraTolls,
      moneyOutLevies: moneyOutLevies,
      disastersTriggered: disasters,
      upgradesBuilt: upgrades,
      bankruptcies: bankruptcies,
      case3DebtsResolvedByPropertySale: case3DebtsResolved,
      case3PropertiesSoldToBank: case3PropertiesSold,
      case4BankruptciesToPlayer: case4BankruptciesToPlayer,
      case5BankruptciesToBank: case5BankruptciesToBank,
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
    int? maxRoundsPerGame,
  }) {
    final winsByPlayer = <String, int>{};
    final endReasonCounts = <String, int>{};
    var completed = 0;
    var stalemates = 0;
    var totalRounds = 0;
    var totalYears = 0;
    var totalFirstPurchaseRound = 0;
    var gamesWithPurchase = 0;
    var coopWins = 0;
    var coopLosses = 0;
    var totalMoveLandings = 0;
    var totalStallLandings = 0;
    var totalMarketSaleEvents = 0;
    var totalHarvestsBlocked = 0;
    final planted = <String, int>{};
    final harvested = <String, int>{};
    final sold = <String, int>{};
    final emergencySold = <String, int>{};
    final spoiled = <String, int>{};
    var totalMoneyInStartPayouts = 0;
    var totalMoneyInMarketSales = 0;
    var totalMoneyInEmergencySales = 0;
    var totalMoneyOutFarmRent = 0;
    var totalMoneyOutInfraTolls = 0;
    var totalMoneyOutLevies = 0;
    var disasters = 0;
    var upgrades = 0;
    var bankruptcies = 0;
    var case3DebtsResolved = 0;
    var case3PropertiesSold = 0;
    var case4BankruptciesToPlayer = 0;
    var case5BankruptciesToBank = 0;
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
        maxRounds: maxRoundsPerGame,
      );
      endReasonCounts[result.endReason] =
          (endReasonCounts[result.endReason] ?? 0) + 1;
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
      if (result.firstPurchaseRound != null) {
        totalFirstPurchaseRound += result.firstPurchaseRound!;
        gamesWithPurchase++;
      }
      totalMoveLandings += result.totalMoveLandings;
      totalStallLandings += result.stallLandings;
      totalMarketSaleEvents += result.marketSaleEvents;
      totalHarvestsBlocked += result.harvestsBlockedByStorage;
      _addInto(planted, result.plantedByCrop);
      _addInto(harvested, result.harvestedBatchesByCrop);
      _addInto(sold, result.soldBatchesByCrop);
      _addInto(emergencySold, result.emergencySoldBatchesByCrop);
      _addInto(spoiled, result.spoiledBatchesByCrop);
      totalMoneyInStartPayouts += result.moneyInStartPayouts;
      totalMoneyInMarketSales += result.moneyInMarketSales;
      totalMoneyInEmergencySales += result.moneyInEmergencySales;
      totalMoneyOutFarmRent += result.moneyOutFarmRent;
      totalMoneyOutInfraTolls += result.moneyOutInfraTolls;
      totalMoneyOutLevies += result.moneyOutLevies;
      disasters += result.disastersTriggered;
      upgrades += result.upgradesBuilt;
      bankruptcies += result.bankruptcies;
      case3DebtsResolved += result.case3DebtsResolvedByPropertySale;
      case3PropertiesSold += result.case3PropertiesSoldToBank;
      case4BankruptciesToPlayer += result.case4BankruptciesToPlayer;
      case5BankruptciesToBank += result.case5BankruptciesToBank;
      tradesAccepted += result.tradesAccepted;
      conservatories += result.conservatoriesBuilt;
      if (result.bankShortageHit) shortageGames++;
    }

    return BatchSummary(
      mode: mode,
      gamesRun: games,
      seatCount: seats.length,
      completedGames: completed,
      stalemates: stalemates,
      endReasonCounts: Map.unmodifiable(endReasonCounts),
      avgRounds: totalRounds / games,
      avgYears: totalYears / games,
      avgFirstPurchaseRound:
          gamesWithPurchase == 0 ? 0 : totalFirstPurchaseRound / gamesWithPurchase,
      gamesWithPurchase: gamesWithPurchase,
      winsByPlayerId: winsByPlayer,
      coopWins: coopWins,
      coopLosses: coopLosses,
      totalMoveLandings: totalMoveLandings,
      totalStallLandings: totalStallLandings,
      totalMarketSaleEvents: totalMarketSaleEvents,
      totalHarvestsBlockedByStorage: totalHarvestsBlocked,
      plantedByCrop: planted,
      harvestedBatchesByCrop: harvested,
      soldBatchesByCrop: sold,
      emergencySoldBatchesByCrop: emergencySold,
      spoiledBatchesByCrop: spoiled,
      totalMoneyInStartPayouts: totalMoneyInStartPayouts,
      totalMoneyInMarketSales: totalMoneyInMarketSales,
      totalMoneyInEmergencySales: totalMoneyInEmergencySales,
      totalMoneyOutFarmRent: totalMoneyOutFarmRent,
      totalMoneyOutInfraTolls: totalMoneyOutInfraTolls,
      totalMoneyOutLevies: totalMoneyOutLevies,
      totalDisasters: disasters,
      totalUpgrades: upgrades,
      totalBankruptcies: bankruptcies,
      totalCase3DebtsResolved: case3DebtsResolved,
      totalCase3PropertiesSold: case3PropertiesSold,
      totalCase4Bankruptcies: case4BankruptciesToPlayer,
      totalCase5Bankruptcies: case5BankruptciesToBank,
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
