import 'package:rules_engine/rules_engine.dart';

/// Strategy preference used to compare crop families in simulation.
enum BotCropPreference { balanced, preferStaples, preferCashCrops, preferPerishables }

/// Deterministic heuristic bot that only emits valid [GameAction]s.
class HeuristicBot {
  final BotCropPreference cropPreference;
  final int cashReserve;

  const HeuristicBot({
    this.cropPreference = BotCropPreference.balanced,
    this.cashReserve = 60,
  });

  /// Chooses the next valid action for [state].
  GameAction chooseAction(GameState state, GameConfig config) {
    switch (state.phase) {
      case TurnPhase.gameOver:
        throw StateError('Cannot choose action when game is over.');

      case TurnPhase.weatherTurn:
        return const TriggerWeatherDisaster();

      case TurnPhase.awaitingTradeResponse:
        return RejectTrade(state.pendingTrade!.toPlayerId);

      case TurnPhase.awaitingBuyDecision:
        final player = _player(state, state.currentPlayerId);
        final tileDef = config.tiles[player.position];
        final price = tileDef.price ?? 0;
        final reserve = tileDef.type == TileType.depot ? 20 : cashReserve;
        if (player.money >= price + reserve) {
          return BuyTile(player.position);
        }
        return const DeclineBuy();

      case TurnPhase.auction:
        final auction = state.auction!;
        final bidder = _player(state, auction.currentBidderId);
        final tileDef = config.tiles[auction.tileIndex];
        final basePrice = tileDef.price ?? 50;
        var maxBid = (basePrice * 85) ~/ 100;
        if (tileDef.type == TileType.depot && _ownedCount(state, config, bidder.id, TileType.depot) == 0) {
          maxBid = basePrice;
        }
        final nextBid = auction.highestBid == 0 ? 10 : auction.highestBid + 5;
        if (nextBid <= maxBid && bidder.money >= nextBid + 20) {
          return PlaceBid(playerId: bidder.id, amount: nextBid);
        }
        return PassAuction(bidder.id);

      case TurnPhase.resolvingDebt:
        final debt = state.pendingDebt!;
        final debtor = _player(state, debt.debtorId);
        if (debtor.money >= debt.amount) {
          return const PayDebt();
        }
        if (debtor.storage.isNotEmpty) {
          return EmergencySellCrop(debtor.storage.first.cropId, 1);
        }
        for (final t in state.tiles) {
          if (t.ownerId == debtor.id && t.upgrades.isNotEmpty) {
            if (t.upgrades.contains(UpgradeType.greenhouse)) {
              return SellUpgrade(t.index, UpgradeType.greenhouse);
            }
            if (t.upgrades.contains(UpgradeType.irrigation)) {
              return SellUpgrade(t.index, UpgradeType.irrigation);
            }
            return SellUpgrade(t.index, UpgradeType.soil);
          }
        }
        for (final t in state.tiles) {
          if (t.ownerId == debtor.id && !t.isMortgaged && t.upgrades.isEmpty) {
            return MortgageTile(t.index);
          }
        }
        return const DeclareBankruptcy();

      case TurnPhase.awaitingRoll:
        final player = _player(state, state.currentPlayerId);
        final harvest = _firstHarvestableAction(state, config, player);
        if (harvest != null) return harvest;

        final plant = _firstPlantableAction(state, config, player);
        if (plant != null) return plant;

        if (player.inCustomsHold) {
          if (player.getOutCards > 0) {
            return const UseGetOutCard();
          }
          if (player.money >= config.rules.customsHoldFee + 150) {
            return const PayCustomsHoldFee();
          }
        }
        return const RollDice();

      case TurnPhase.postRoll:
        final player = _player(state, state.currentPlayerId);
        final harvest = _firstHarvestableAction(state, config, player);
        if (harvest != null) return harvest;

        final plant = _firstPlantableAction(state, config, player);
        if (plant != null) return plant;

        final landedDef = config.tiles[player.position];
        if (landedDef.type == TileType.marketStall && player.storage.isNotEmpty) {
          final lot = player.storage.first;
          return SellCrop(lot.cropId, lot.batches);
        }

        final upgrade = _firstUpgradeAction(state, config, player);
        if (upgrade != null) return upgrade;

        final unmortgage = _firstUnmortgageAction(state, config, player);
        if (unmortgage != null) return unmortgage;

        if (state.canRollAgain) {
          return const RollDice();
        }
        return const EndTurn();
    }
  }

  GameAction? _firstHarvestableAction(
    GameState state,
    GameConfig config,
    Player player,
  ) {
    final freeSpace = _freeStorage(state, config, player);
    if (freeSpace <= 0) return null;

    for (final planted in player.plantings) {
      final tileState = state.tiles[planted.tileIndex];
      if (tileState.isMortgaged) continue;
      final crop = config.cropsById[planted.cropId]!;
      if (planted.seasonsGrown < crop.growSeasons) continue;

      final def = config.tiles[planted.tileIndex];
      final regionBonus =
          _hasRegionBonus(state, config, player.id, def.effectiveColorGroup)
              ? 1
              : 0;
      final soilBonus = tileState.upgrades.contains(UpgradeType.soil) ? 1 : 0;
      final greenhouses = tileState.greenhouseCount > 0
          ? tileState.greenhouseCount
          : (tileState.upgrades.contains(UpgradeType.greenhouse) ? 1 : 0);
      final greenhouseBonus =
          greenhouses * config.rules.greenhouseHarvestBonusBatches;
      final needed = 1 + regionBonus + soilBonus + greenhouseBonus;
      if (freeSpace >= needed) {
        return HarvestCrop(planted.tileIndex);
      }
    }
    return null;
  }

  GameAction? _firstPlantableAction(
    GameState state,
    GameConfig config,
    Player player,
  ) {
    if (state.season != Season.planting) return null;
    for (final t in state.tiles) {
      final def = config.tiles[t.index];
      if (t.ownerId == player.id &&
          def.type == TileType.farm &&
          !t.isMortgaged &&
          !player.plantings.any((p) => p.tileIndex == t.index)) {
        final crop = _pickCrop(state, config, player);
        if (crop != null && player.money >= crop.plantCost + 20) {
          return PlantCrop(t.index, crop.id);
        }
      }
    }
    return null;
  }

  CropDef? _pickCrop(GameState state, GameConfig config, Player player) {
    final affordable = config.cropsById.values
        .where((c) => player.money >= c.plantCost + 20)
        .toList();
    if (affordable.isEmpty) return null;

    final preferredType = switch (cropPreference) {
      BotCropPreference.preferStaples => CropType.staple,
      BotCropPreference.preferCashCrops => CropType.cashCrop,
      BotCropPreference.preferPerishables => CropType.perishable,
      BotCropPreference.balanced => null,
    };

    final pool = preferredType == null
        ? affordable
        : affordable.where((c) => c.type == preferredType).toList();
    final candidates = pool.isNotEmpty ? pool : affordable;

    candidates.sort((a, b) {
      final scoreA =
          (state.market.prices[a.id] ?? a.basePrice) - a.plantCost;
      final scoreB =
          (state.market.prices[b.id] ?? b.basePrice) - b.plantCost;
      return scoreB.compareTo(scoreA);
    });
    return candidates.first;
  }

  GameAction? _firstUpgradeAction(
    GameState state,
    GameConfig config,
    Player player,
  ) {
    for (final t in state.tiles) {
      final def = config.tiles[t.index];
      if (t.ownerId == player.id &&
          def.type == TileType.farm &&
          !t.isMortgaged &&
          _hasRegionBonus(state, config, player.id, def.effectiveColorGroup)) {
        for (final tier in [
          UpgradeType.soil,
          UpgradeType.irrigation,
          UpgradeType.greenhouse,
        ]) {
          final canBuild = tier == UpgradeType.greenhouse
              ? t.greenhouseCount < config.rules.maxGreenhousesPerFarm
              : !t.upgrades.contains(tier);
          if (canBuild) {
            final cost = config.upgradeCostFor(t.index, tier);
            if (player.money >= cost + 120) {
              return BuyUpgrade(t.index, tier);
            }
            break;
          }
        }
      }
    }
    return null;
  }

  GameAction? _firstUnmortgageAction(
    GameState state,
    GameConfig config,
    Player player,
  ) {
    for (final t in state.tiles) {
      if (t.ownerId == player.id && t.isMortgaged) {
        final loan = config.tiles[t.index].price! ~/ 2;
        final payoff = (loan * 11 + 9) ~/ 10;
        if (player.money >= payoff + 150) {
          return UnmortgageTile(t.index);
        }
      }
    }
    return null;
  }

  Player _player(GameState state, String id) =>
      state.players.firstWhere((p) => p.id == id);

  int _ownedCount(
    GameState state,
    GameConfig config,
    String ownerId,
    TileType type,
  ) {
    var count = 0;
    for (var i = 0; i < config.tiles.length; i++) {
      if (config.tiles[i].type == type &&
          state.tiles[i].ownerId == ownerId &&
          !state.tiles[i].isMortgaged) {
        count++;
      }
    }
    return count;
  }

  int _freeStorage(GameState state, GameConfig config, Player player) {
    final depots = _ownedCount(state, config, player.id, TileType.depot);
    final total = config.rules.baseStorageCapacity +
        depots * config.rules.depotCapacity +
        player.tempStorageCapacity;
    final used = player.storage.fold<int>(0, (sum, l) => sum + l.batches);
    return total - used;
  }

  bool _hasRegionBonus(
    GameState state,
    GameConfig config,
    String playerId,
    int? groupId,
  ) {
    if (groupId == null) return false;
    var count = 0;
    for (var i = 0; i < config.tiles.length; i++) {
      final def = config.tiles[i];
      if (def.effectiveColorGroup == groupId && def.type == TileType.farm) {
        count++;
        if (state.tiles[i].ownerId != playerId || state.tiles[i].isMortgaged) {
          return false;
        }
      }
    }
    return count > 0;
  }
}
