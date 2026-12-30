import 'package:rules_engine/rules_engine.dart';

/// Strategy preference used to compare crop families in simulation.
enum BotCropPreference { balanced, preferStaples, preferCashCrops, preferPerishables }

/// Deterministic Monopoly-aware heuristic bot that only emits valid [GameAction]s.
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
        final trade = state.pendingTrade!;
        return _shouldAcceptTrade(state, config, trade)
            ? AcceptTrade(trade.toPlayerId)
            : RejectTrade(trade.toPlayerId);

      case TurnPhase.awaitingBuyDecision:
        final player = _player(state, state.currentPlayerId);
        final tileDef = config.tiles[player.position];
        final price = tileDef.price ?? 0;
        final completesSet =
            _wouldCompleteGroup(state, config, player.id, tileDef);
        final isUtilityUrgent =
            (tileDef.type == TileType.depot || tileDef.type == TileType.route) &&
                _ownedCount(state, config, player.id, tileDef.type) == 0;
        final reserve =
            (completesSet || isUtilityUrgent) ? 15 : cashReserve;
        if (player.money >= price + reserve) {
          return BuyTile(player.position);
        }
        return const DeclineBuy();

      case TurnPhase.auction:
        final auction = state.auction!;
        final bidder = _player(state, auction.currentBidderId);
        final tileDef = config.tiles[auction.tileIndex];
        final basePrice = tileDef.price ?? 50;
        var maxBid = (basePrice * 90) ~/ 100;

        if (_wouldCompleteGroup(state, config, bidder.id, tileDef)) {
          maxBid = (basePrice * 165) ~/ 100;
        } else if (_anyOpponentOneShort(state, config, bidder.id, tileDef)) {
          // Block opponents from completing sets cheaply.
          maxBid = (basePrice * 125) ~/ 100;
        } else if (tileDef.type == TileType.route) {
          final ownedRoutes =
              _ownedCount(state, config, bidder.id, TileType.route);
          maxBid = basePrice + ownedRoutes * 75;
        } else if (tileDef.type == TileType.depot &&
            _ownedCount(state, config, bidder.id, TileType.depot) == 0) {
          maxBid = (basePrice * 135) ~/ 100;
        } else if (tileDef.type == TileType.marketStall) {
          maxBid = bidder.storage.isNotEmpty
              ? basePrice + 60
              : (basePrice * 110) ~/ 100;
        }

        final nextBid = auction.highestBid == 0 ? 10 : auction.highestBid + 10;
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
        final sellableFarms = [
          for (final t in state.tiles)
            if (t.ownerId == debtor.id &&
                t.upgrades.isNotEmpty &&
                canSellUpgradeEvenly(state, config, t.index))
              t,
        ]..sort((a, b) => upgradeTierRank(b, config)
            .compareTo(upgradeTierRank(a, config)));
        if (sellableFarms.isNotEmpty) {
          final t = sellableFarms.first;
          if (t.upgrades.contains(UpgradeType.conservatory)) {
            return SellUpgrade(t.index, UpgradeType.conservatory);
          }
          if (t.upgrades.contains(UpgradeType.greenhouse)) {
            return SellUpgrade(t.index, UpgradeType.greenhouse);
          }
          if (t.upgrades.contains(UpgradeType.irrigation)) {
            return SellUpgrade(t.index, UpgradeType.irrigation);
          }
          return SellUpgrade(t.index, UpgradeType.soil);
        }
        final ownedInGroup = <int, int>{};
        for (final t in state.tiles) {
<<<<<<< HEAD
          if (t.ownerId == debtor.id &&
              t.upgrades.isNotEmpty &&
              canSellUpgradeEvenly(state, config, t.index)) {
            if (t.upgrades.contains(UpgradeType.conservatory)) {
              return SellUpgrade(t.index, UpgradeType.conservatory);
            }
            if (t.upgrades.contains(UpgradeType.greenhouse)) {
              return SellUpgrade(t.index, UpgradeType.greenhouse);
            }
            if (t.upgrades.contains(UpgradeType.irrigation)) {
              return SellUpgrade(t.index, UpgradeType.irrigation);
            }
            return SellUpgrade(t.index, UpgradeType.soil);
=======
          final def = config.tiles[t.index];
          final gid = def.effectiveColorGroup;
          if (t.ownerId == debtor.id &&
              def.type == TileType.farm &&
              gid != null) {
            ownedInGroup[gid] = (ownedInGroup[gid] ?? 0) + 1;
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
          }
        }
        // Step 1: mortgage strategic tiles (multi-farm sets, routes, depots, stalls) first.
        final strategicMortgage = [
          for (final t in state.tiles)
            if (t.ownerId == debtor.id &&
                !t.isMortgaged &&
                t.upgrades.isEmpty &&
                (config.tiles[t.index].type != TileType.farm ||
                    (ownedInGroup[config.tiles[t.index].effectiveColorGroup] ??
                            0) >=
                        2))
              t,
        ]..sort(
            (a, b) => (config.tiles[a.index].price ?? 0)
                .compareTo(config.tiles[b.index].price ?? 0),
          );
        if (strategicMortgage.isNotEmpty) {
          return MortgageTile(strategicMortgage.first.index);
        }

        // Case 3: sell remaining unmortgaged / bank-sellable tiles to bank (lowest bank price first).
        final bankSaleCandidates = autoSelectPropertiesForDebt(
          state,
          config,
          debtor.id,
          debt.amount,
        );
        if (bankSaleCandidates.isNotEmpty) {
          return SellPropertyToBank(bankSaleCandidates.first);
        }

        // Fallback: mortgage any leftover unmortgaged tile if any remains.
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
          final stayAsSafeHouse = _shouldStayInCustomsHold(state, config, player);
          if (!stayAsSafeHouse) {
            if (player.getOutCards > 0) {
              return const UseGetOutCard();
            }
            if (player.money >= config.rules.customsHoldFee + 120) {
              return const PayCustomsHoldFee();
            }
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
          final sortedLots = [...player.storage]..sort((a, b) {
              final cropA = config.cropsById[a.cropId]!;
              final cropB = config.cropsById[b.cropId]!;
              final remA = cropA.shelfLifeSeasons - a.ageInSeasons;
              final remB = cropB.shelfLifeSeasons - b.ageInSeasons;
              if (remA != remB) return remA.compareTo(remB);
              final revA = (state.market.prices[a.cropId] ?? cropA.basePrice);
              final revB = (state.market.prices[b.cropId] ?? cropB.basePrice);
              return revB.compareTo(revA);
            });
          final lot = sortedLots.first;
          return SellCrop(lot.cropId, lot.batches);
        }

        final upgrade = _firstUpgradeAction(state, config, player);
        if (upgrade != null) return upgrade;

        final unmortgage = _firstUnmortgageAction(state, config, player);
        if (unmortgage != null) return unmortgage;

        if (!state.tradeAttemptedThisTurn && !state.canRollAgain) {
          final tradeOffer = _maybeProposeTrade(state, config, player);
          if (tradeOffer != null) return tradeOffer;
        }

        if (state.canRollAgain) {
          return const RollDice();
        }
        return const EndTurn();
    }
  }

  /// Phase 3 safe-house check: stay in Customs Hold late-game when lethal
  /// opponent monopolies exist and few unowned tiles remain to grab.
  bool _shouldStayInCustomsHold(
    GameState state,
    GameConfig config,
    Player player,
  ) {
    if (state.mode == GameMode.coop) return false;
    // Urgent perishable crops waiting to sell -> leave hold to hit Market Stall.
    if (player.storage.length >= 3) return false;

    var unownedCount = 0;
    for (var i = 0; i < config.tiles.length; i++) {
      if (config.tiles[i].isOwnable && state.tiles[i].ownerId == null) {
        unownedCount++;
      }
    }
    if (unownedCount >= 6) return false;

    final maxOppRent = _maxOpponentRent(state, config, player.id);
    return maxOppRent >= 400;
  }

  int _maxOpponentRent(GameState state, GameConfig config, String selfId) {
    var maxRent = 0;
    for (var i = 0; i < config.tiles.length; i++) {
      final t = state.tiles[i];
      if (t.ownerId != null && t.ownerId != selfId && !t.isMortgaged) {
        final toll =
            calculateTileToll(state, config, config.tiles[i], t.ownerId!);
        if (toll > maxRent) maxRent = toll;
      }
    }
    return maxRent;
  }

  bool _shouldAcceptTrade(
    GameState state,
    GameConfig config,
    PendingTrade trade,
  ) {
    final responder = _player(state, trade.toPlayerId);
    final proposer = _player(state, trade.fromPlayerId);
    if (responder.money < trade.requestMoney) return false;

    // Never give up cash reserves dangerously below toll threshold.
    if (responder.money - trade.requestMoney + trade.offerMoney < 50) {
      return false;
    }

    final responderGain = _evaluateTradeFor(
      state,
      config,
      self: responder,
      opponent: proposer,
      gainedTiles: trade.offerTileIndices,
      lostTiles: trade.requestTileIndices,
      cashDelta: trade.offerMoney - trade.requestMoney,
      cardDelta: trade.offerGetOutCards - trade.requestGetOutCards,
    );
    return responderGain >= 20;
  }

  int _evaluateTradeFor(
    GameState state,
    GameConfig config, {
    required Player self,
    required Player opponent,
    required List<int> gainedTiles,
    required List<int> lostTiles,
    required int cashDelta,
    required int cardDelta,
  }) {
    var score = cashDelta + cardDelta * 45;

    final selfNewGroups = _newCompletedGroups(
      state,
      config,
      playerId: self.id,
      gained: gainedTiles,
      lost: lostTiles,
    );
    final oppNewGroups = _newCompletedGroups(
      state,
      config,
      playerId: opponent.id,
      gained: lostTiles,
      lost: gainedTiles,
    );

    final postCash = self.money + cashDelta;
    for (final gid in selfNewGroups) {
      final houseCost = config.colorGroupById(gid)?.houseCost ?? 100;
      // Monopoly timing: completing a set you can immediately upgrade is huge!
      score += postCash >= houseCost * 3 ? 420 : 240;
    }
    final oppPostCash = opponent.money - cashDelta;
    for (final gid in oppNewGroups) {
      final houseCost = config.colorGroupById(gid)?.houseCost ?? 100;
      score -= oppPostCash >= houseCost * 3 ? 340 : 180;
    }

    for (final idx in gainedTiles) {
      final def = config.tiles[idx];
      score += def.price ?? 60;
      if (def.type == TileType.route) score += 60;
    }
    for (final idx in lostTiles) {
      final def = config.tiles[idx];
      score -= def.price ?? 60;
      if (def.type == TileType.route) score -= 60;
    }
    return score;
  }

  Set<int> _newCompletedGroups(
    GameState state,
    GameConfig config, {
    required String playerId,
    required List<int> gained,
    required List<int> lost,
  }) {
    final gainedSet = gained.toSet();
    final lostSet = lost.toSet();
    final groupTiles = <int, List<int>>{};
    for (final def in config.tiles) {
      final gid = def.effectiveColorGroup;
      if (def.type == TileType.farm && gid != null) {
        groupTiles.putIfAbsent(gid, () => []).add(def.index);
      }
    }

    final completed = <int>{};
    for (final entry in groupTiles.entries) {
      final indices = entry.value;
      final beforeOwned = indices
          .where((i) => state.tiles[i].ownerId == playerId)
          .length;
      final afterOwned = indices.where((i) {
        if (lostSet.contains(i)) return false;
        if (gainedSet.contains(i)) return true;
        return state.tiles[i].ownerId == playerId;
      }).length;
      if (beforeOwned < indices.length && afterOwned == indices.length) {
        completed.add(entry.key);
      }
    }
    return completed;
  }

  OfferTrade? _maybeProposeTrade(
    GameState state,
    GameConfig config,
    Player player,
  ) {
    final groupTiles = <int, List<int>>{};
    for (final def in config.tiles) {
      final gid = def.effectiveColorGroup;
      if (def.type == TileType.farm && gid != null) {
        groupTiles.putIfAbsent(gid, () => []).add(def.index);
      }
    }

    for (final entry in groupTiles.entries) {
      final indices = entry.value;
      final missing = <int>[];
      var owned = 0;
      for (final idx in indices) {
        final owner = state.tiles[idx].ownerId;
        if (owner == player.id) {
          owned++;
        } else if (owner != null && state.tiles[idx].upgrades.isEmpty) {
          missing.add(idx);
        }
      }
      if (owned != indices.length - 1 || missing.length != 1) continue;

      final targetIdx = missing.first;
      final targetOwnerId = state.tiles[targetIdx].ownerId!;
      final targetOwner = _player(state, targetOwnerId);
      if (targetOwner.role != PlayerRole.active) continue;

      final houseCost = config.colorGroupById(entry.key)?.houseCost ?? 100;
      // Only push for a monopoly when we can build at least 1-2 houses after.
      if (player.money < houseCost * 2 + 80) continue;

      // Look for an unupgraded spare farm we own to swap cleanly.
      for (final candidate in state.tiles) {
        final cDef = config.tiles[candidate.index];
        if (candidate.ownerId != player.id ||
            candidate.upgrades.isNotEmpty ||
            !cDef.isOwnable ||
            cDef.effectiveColorGroup == entry.key) {
          continue;
        }
        // Do not give up a set we already completed or hold 2/3 of if opponent is rich.
        if (_hasRegionBonus(state, config, player.id, cDef.effectiveColorGroup)) {
          continue;
        }
        final targetPrice = config.tiles[targetIdx].price ?? 100;
        final offerPrice = cDef.price ?? 100;
        final cashSweetener =
            targetPrice > offerPrice ? (targetPrice - offerPrice) + 60 : 40;
        if (player.money < cashSweetener + houseCost * 2 + 50) continue;

        final recipientEval = _evaluateTradeFor(
          state,
          config,
          self: targetOwner,
          opponent: player,
          gainedTiles: [candidate.index],
          lostTiles: [targetIdx],
          cashDelta: cashSweetener,
          cardDelta: 0,
        );
        if (recipientEval >= 20) {
          return OfferTrade(
            toPlayerId: targetOwnerId,
            offerTileIndices: [candidate.index],
            requestTileIndices: [targetIdx],
            offerMoney: cashSweetener,
          );
        }
      }
    }
    return null;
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
      if (tileState.ownerId != player.id || tileState.isMortgaged) continue;
      final crop = config.cropsById[planted.cropId]!;
      if (planted.seasonsGrown < crop.growSeasons) continue;

      final needed = expectedHarvestYield(state, config, planted.tileIndex, player);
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
        if (crop != null &&
            player.money >= effectivePlantCost(crop, player) + 20) {
          return PlantCrop(t.index, crop.id);
        }
      }
    }
    return null;
  }

  CropDef? _pickCrop(GameState state, GameConfig config, Player player) {
    final affordable = config.cropsById.values
        .where((c) => player.money >= effectivePlantCost(c, player) + 20)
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
    final hasDepot = _ownedCount(state, config, player.id, TileType.depot) > 0;

    candidates.sort((a, b) {
      double score(CropDef c) {
        final price = state.market.prices[c.id] ?? c.basePrice;
        final cost = effectivePlantCost(c, player);
        final margin = (price - cost).toDouble();
        // Fast-turnaround crops free plots sooner; shelf life protects value.
        final cycleFactor = 1.0 + (4 - c.growSeasons).clamp(0, 3) * 0.14;
        var total = margin * cycleFactor;
        if (!hasDepot && c.shelfLifeSeasons <= 2) {
          total *= 0.65;
        }
        return total;
      }

      return score(b).compareTo(score(a));
    });
    return candidates.first;
  }

  GameAction? _firstUpgradeAction(
    GameState state,
    GameConfig config,
    Player player,
  ) {
    final bankGh = bankGreenhousesRemaining(state, config);
    final bankCon = bankConservatoriesRemaining(state, config);
    final maxOppRent = _maxOpponentRent(state, config, player.id);
    final safetyReserve = (maxOppRent ~/ 4).clamp(120, 320);

    final eligibleFarms = <TileState>[
      for (final t in state.tiles)
        if (t.ownerId == player.id &&
            config.tiles[t.index].type == TileType.farm &&
            !t.isMortgaged &&
            _hasRegionBonus(
              state,
              config,
              player.id,
              config.tiles[t.index].effectiveColorGroup,
            ))
          t,
    ];
    if (eligibleFarms.isEmpty) return null;

<<<<<<< HEAD
    // Step 1: Soil & Irrigation first on any owned monopoly set (evenly).
    for (final t in eligibleFarms) {
      if (!canBuildUpgradeEvenly(state, config, t.index)) continue;
      if (!t.upgrades.contains(UpgradeType.soil)) {
=======
    // Step 1a: Soil evenly across completed color sets.
    for (final t in eligibleFarms) {
      if (!t.upgrades.contains(UpgradeType.soil) &&
          canBuildUpgradeEvenly(state, config, t.index)) {
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
        final cost = config.upgradeCostFor(t.index, UpgradeType.soil);
        if (player.money >= cost + safetyReserve) {
          return BuyUpgrade(t.index, UpgradeType.soil);
        }
      }
    }

    // Step 1b: Irrigation evenly once every farm in the group has Soil.
    for (final t in eligibleFarms) {
      if (t.upgrades.contains(UpgradeType.soil) &&
          !t.upgrades.contains(UpgradeType.irrigation) &&
          canBuildUpgradeEvenly(state, config, t.index)) {
        final cost = config.upgradeCostFor(t.index, UpgradeType.irrigation);
        if (player.money >= cost + safetyReserve) {
          return BuyUpgrade(t.index, UpgradeType.irrigation);
        }
      }
    }

    // Step 2: Build evenly up to 3 Greenhouses first (the 3-House Sweet Spot),
    // prioritizing high-ROI groups (e.g., 6-9 spaces out of Customs Hold).
    if (bankGh > 0) {
      for (var targetGh = 1; targetGh <= 3; targetGh++) {
        final candidates = [
          for (final t in eligibleFarms)
            if (t.upgrades.contains(UpgradeType.irrigation) &&
                !t.upgrades.contains(UpgradeType.conservatory) &&
                t.greenhouseCount < targetGh &&
                t.greenhouseCount < config.rules.maxGreenhousesPerFarm &&
                canBuildUpgradeEvenly(state, config, t.index))
              t,
        ]..sort((a, b) {
            final defA = config.tiles[a.index];
            final defB = config.tiles[b.index];
            final roiA =
                (defA.houseRents.length > 2 ? defA.houseRents[2] : 100) /
                    config.upgradeCostFor(a.index, UpgradeType.greenhouse);
            final roiB =
                (defB.houseRents.length > 2 ? defB.houseRents[2] : 100) /
                    config.upgradeCostFor(b.index, UpgradeType.greenhouse);
            return roiB.compareTo(roiA);
          });

        for (final t in candidates) {
          final cost = config.upgradeCostFor(t.index, UpgradeType.greenhouse);
          if (player.money >= cost + safetyReserve) {
            return BuyUpgrade(t.index, UpgradeType.greenhouse);
          }
        }
      }

      // Step 3: Push evenly to 4 Greenhouses (triggers Housing Shortage Lock when low).
      for (final t in eligibleFarms) {
        if (t.upgrades.contains(UpgradeType.irrigation) &&
            !t.upgrades.contains(UpgradeType.conservatory) &&
            t.greenhouseCount < config.rules.maxGreenhousesPerFarm &&
            canBuildUpgradeEvenly(state, config, t.index)) {
          final cost = config.upgradeCostFor(t.index, UpgradeType.greenhouse);
          if (player.money >= cost + safetyReserve + 80) {
            return BuyUpgrade(t.index, UpgradeType.greenhouse);
          }
        }
      }
    }

    // Step 4: Trade 4 Greenhouses -> Export Conservatory evenly when holding ample
    // cash AND not intentionally locking a tight greenhouse shortage on cheap groups.
    if (config.rules.conservatoryEnabled && bankCon > 0) {
      for (final t in eligibleFarms) {
        if (t.greenhouseCount >= config.rules.maxGreenhousesPerFarm &&
            !t.upgrades.contains(UpgradeType.conservatory) &&
            canBuildUpgradeEvenly(state, config, t.index)) {
          final cost = config.upgradeCostFor(t.index, UpgradeType.conservatory);
          final lockingShortage =
              config.rules.maxBankGreenhouses > 0 && bankGh <= 6 && cost <= 100;
          if (!lockingShortage && player.money >= cost + safetyReserve + 250) {
            return BuyUpgrade(t.index, UpgradeType.conservatory);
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

  bool _wouldCompleteGroup(
    GameState state,
    GameConfig config,
    String playerId,
    TileDef tileDef,
  ) {
    final gid = tileDef.effectiveColorGroup;
    if (tileDef.type != TileType.farm || gid == null) return false;
    var total = 0;
    var owned = 0;
    for (var i = 0; i < config.tiles.length; i++) {
      final d = config.tiles[i];
      if (d.type == TileType.farm && d.effectiveColorGroup == gid) {
        total++;
        if (i == tileDef.index || state.tiles[i].ownerId == playerId) {
          owned++;
        }
      }
    }
    return total > 0 && owned == total;
  }

  bool _anyOpponentOneShort(
    GameState state,
    GameConfig config,
    String selfId,
    TileDef tileDef,
  ) {
    final gid = tileDef.effectiveColorGroup;
    if (tileDef.type != TileType.farm || gid == null) return false;
    for (final p in state.players) {
      if (p.id == selfId || p.role != PlayerRole.active) continue;
      if (_wouldCompleteGroup(state, config, p.id, tileDef)) return true;
    }
    return false;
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
