import 'actions.dart';
import 'config.dart';
import 'enums.dart';
import 'rng.dart';
import 'state.dart';

/// Thrown when an action violates the current rules or turn phase.
class RuleViolationException implements Exception {
  final String message;
  const RuleViolationException(this.message);

  @override
  String toString() => 'RuleViolationException: $message';
}

/// Creates a deterministic initial [GameState] from [config] and [seed].
GameState createInitialState({
  required GameConfig config,
  required List<({String id, String name})> players,
  required int seed,
  GameMode mode = GameMode.competitive,
  List<PlayerToken>? playerTokens,
}) {
  if (players.length < 2 || players.length > 8) {
    throw ArgumentError.value(
      players.length,
      'players',
      'Between 2 and 8 players are supported.',
    );
  }
  final seenIds = <String>{};
  for (final p in players) {
    if (p.id.isEmpty || p.name.isEmpty) {
      throw ArgumentError('Player id and name must be non-empty.');
    }
    if (!seenIds.add(p.id)) {
      throw ArgumentError('Duplicate player id "${p.id}".');
    }
  }

  final initialPlayers = List<Player>.unmodifiable([
    for (var i = 0; i < players.length; i++)
      Player(
        id: players[i].id,
        name: players[i].name,
        token: playerTokens != null && i < playerTokens.length
            ? playerTokens[i]
            : PlayerToken.values[i % PlayerToken.values.length],
        money: config.rules.startingMoney,
      ),
  ]);

  final initialTiles = List<TileState>.unmodifiable([
    for (final t in config.tiles) TileState(index: t.index),
  ]);

  final initialPrices = <String, int>{
    for (final entry in config.cropsById.entries)
      entry.key: entry.value.basePrice,
  };

  final byDeck = <String, List<String>>{};
  for (final card in config.eventCardsById.values) {
    byDeck.putIfAbsent(card.deck, () => <String>[]).add(card.id);
  }
  final deckNames = byDeck.keys.toList()..sort();
  var counter = 0;
  final shuffledDecks = <String, List<String>>{};
  final emptyDiscards = <String, List<String>>{};
  for (final deckName in deckNames) {
    final ids = byDeck[deckName]!..sort();
    final (shuffled, nextCounter) = SeededRng.shuffle(seed, counter, ids);
    shuffledDecks[deckName] = shuffled;
    emptyDiscards[deckName] = const [];
    counter = nextCounter;
  }

  final disasterIds = config.disasterCardsById.keys.toList()..sort();
  final (shuffledDisasters, counterAfterDisasters) =
      SeededRng.shuffle(seed, counter, disasterIds);

  return GameState(
    mode: mode,
    seed: seed,
    rngCounter: counterAfterDisasters,
    year: 1,
    season: Season.planting,
    roundNumber: 1,
    phase: TurnPhase.awaitingRoll,
    currentPlayerId: initialPlayers.first.id,
    players: initialPlayers,
    tiles: initialTiles,
    market: MarketState(initialPrices),
    eventDeck: shuffledDecks['default'] ?? const [],
    eventDecks: Map<String, List<String>>.unmodifiable(shuffledDecks),
    eventDiscards: Map<String, List<String>>.unmodifiable(emptyDiscards),
    disasterDeck: shuffledDisasters,
  );
}

/// Pure, deterministic rules transition: `(state, action, config) -> newState`.
GameState applyAction(
  GameState state,
  GameAction action,
  GameConfig config,
) {
  if (state.phase == TurnPhase.gameOver) {
    throw const RuleViolationException('Game is already over.');
  }

  final nextState = switch (action) {
    RollDice() => _handleRollDice(state, config),
    BuyTile(:final tileIndex) => _handleBuyTile(state, tileIndex, config),
    DeclineBuy() => _handleDeclineBuy(state, config),
    PlaceBid(:final playerId, :final amount) =>
      _handlePlaceBid(state, playerId, amount, config),
    PassAuction(:final playerId) => _handlePassAuction(state, playerId, config),
    PayCustomsHoldFee() => _handlePayCustomsHoldFee(state, config),
    UseGetOutCard() => _handleUseGetOutCard(state, config),
    PlantCrop(:final tileIndex, :final cropId) =>
      _handlePlantCrop(state, tileIndex, cropId, config),
    HarvestCrop(:final tileIndex) =>
      _handleHarvestCrop(state, tileIndex, config),
    SellCrop(:final cropId, :final batches) =>
      _handleSellCrop(state, cropId, batches, config),
    EmergencySellCrop(:final cropId, :final batches) =>
      _handleEmergencySellCrop(state, cropId, batches, config),
    BuyUpgrade(:final tileIndex, :final upgrade) =>
      _handleBuyUpgrade(state, tileIndex, upgrade, config),
    SellUpgrade(:final tileIndex, :final upgrade) =>
      _handleSellUpgrade(state, tileIndex, upgrade, config),
    MortgageTile(:final tileIndex) =>
      _handleMortgageTile(state, tileIndex, config),
    UnmortgageTile(:final tileIndex) =>
      _handleUnmortgageTile(state, tileIndex, config),
    PayDebt() => _handlePayDebt(state, config),
    DeclareBankruptcy() => _handleDeclareBankruptcy(state, config),
    SellPropertyToBank(:final tileIndex) =>
      _handleSellPropertyToBank(state, tileIndex, config),
    AutoResolveDebt() => _handleAutoResolveDebt(state, config),
    OfferTrade(
      :final toPlayerId,
      :final offerTileIndices,
      :final requestTileIndices,
      :final offerMoney,
      :final requestMoney,
      :final offerGetOutCards,
      :final requestGetOutCards,
    ) =>
      _handleOfferTrade(
        state,
        toPlayerId: toPlayerId,
        offerTileIndices: offerTileIndices,
        requestTileIndices: requestTileIndices,
        offerMoney: offerMoney,
        requestMoney: requestMoney,
        offerGetOutCards: offerGetOutCards,
        requestGetOutCards: requestGetOutCards,
        config: config,
      ),
    AcceptTrade(:final playerId) => _handleAcceptTrade(state, playerId, config),
    RejectTrade(:final playerId) => _handleRejectTrade(state, playerId),
    EndTurn() => _handleEndTurn(state, config),
    TriggerWeatherDisaster() => _handleTriggerWeatherDisaster(state, config),
  };

  return _checkCoopVictory(nextState, config);
}

// ----------------------------------------------------------------- movement

GameState _handleRollDice(GameState state, GameConfig config) {
  final canRoll = state.phase == TurnPhase.awaitingRoll ||
      (state.phase == TurnPhase.postRoll && state.canRollAgain);
  if (!canRoll) {
    throw RuleViolationException(
      'Cannot roll dice during phase ${state.phase.name}.',
    );
  }

  final player = _currentPlayer(state);
  if (player.role != PlayerRole.active) {
    throw const RuleViolationException('Only active players can roll dice.');
  }

  final (d1Zero, c1) = SeededRng.nextInt(state.seed, state.rngCounter, 6);
  final (d2Zero, c2) = SeededRng.nextInt(state.seed, c1, 6);
  final roll = DiceRoll(d1Zero + 1, d2Zero + 1);
  var nextState = state.copyWith(rngCounter: c2, lastRoll: roll);

  if (player.inCustomsHold) {
    return _rollInCustomsHold(nextState, player, roll, config);
  }

  if (roll.isDoubles) {
    final newStreak = player.doublesStreak + 1;
    if (newStreak >= 3) {
      return _sendToCustomsHold(
        nextState,
        player.id,
        config,
        clearRollAgain: true,
      );
    }
    nextState = _replacePlayer(
      nextState,
      player.copyWith(doublesStreak: newStreak),
    ).copyWith(canRollAgain: true);
  } else {
    nextState = _replacePlayer(
      nextState,
      player.copyWith(doublesStreak: 0),
    ).copyWith(canRollAgain: false);
  }

  return _moveAndLand(nextState, player.id, roll.total, config);
}

GameState _rollInCustomsHold(
  GameState state,
  Player player,
  DiceRoll roll,
  GameConfig config,
) {
  final nextTries = player.customsHoldTries + 1;

  if (roll.isDoubles) {
    final released = player.copyWith(
      inCustomsHold: false,
      customsHoldTries: 0,
      doublesStreak: 0,
    );
    final updated = _replacePlayer(state, released).copyWith(
      canRollAgain: false,
    );
    return _moveAndLand(updated, player.id, roll.total, config);
  }

  if (nextTries >= 3) {
    final fee = config.rules.customsHoldFee;
    if (player.money < fee) {
      final stuck = player.copyWith(customsHoldTries: nextTries);
      return _replacePlayer(state, stuck).copyWith(
        canRollAgain: false,
        phase: TurnPhase.resolvingDebt,
        pendingDebt: PendingDebt(
          debtorId: player.id,
          amount: fee,
          reason: 'customsHoldExit',
        ),
      );
    }
    final released = player.copyWith(
      money: player.money - fee,
      inCustomsHold: false,
      customsHoldTries: 0,
      doublesStreak: 0,
    );
    final updated = _replacePlayer(state, released).copyWith(
      canRollAgain: false,
    );
    return _moveAndLand(updated, player.id, roll.total, config);
  }

  final held = player.copyWith(customsHoldTries: nextTries);
  return _replacePlayer(state, held).copyWith(
    canRollAgain: false,
    phase: TurnPhase.postRoll,
  );
}

GameState _moveAndLand(
  GameState state,
  String playerId,
  int steps,
  GameConfig config,
) {
  final boardSize = config.tiles.length;
  final player = _findPlayer(state, playerId);
  final startIndex = _findTileIndex(config, TileType.start);

  var passes = 0;
  for (var s = 1; s <= steps; s++) {
    if ((player.position + s) % boardSize == startIndex) {
      passes++;
    }
  }

  final newPos = (player.position + steps) % boardSize;
  return _applyPositionChangeAndLand(
    state,
    playerId,
    newPos: newPos,
    startPasses: passes,
    config: config,
  );
}

GameState _applyPositionChangeAndLand(
  GameState state,
  String playerId, {
  required int newPos,
  required int startPasses,
  required GameConfig config,
  int tollMultiplier = 1,
}) {
  final player = _findPlayer(state, playerId);
  final newStartPassCount = player.startPassCount + startPasses;
  final updatedPlayer = player.copyWith(
    position: newPos,
    startPassCount: newStartPassCount,
    money: player.money + startPasses * config.rules.startPayout,
  );

  var nextState = _replacePlayer(state, updatedPlayer);

  if (startPasses > 0 &&
      config.rules.seasonAdvanceRule == SeasonAdvanceRule.leaderStartPasses) {
    final milestone = newStartPassCount ~/ config.rules.startPassesPerSeason;
    if (milestone > nextState.seasonPassEpoch) {
      nextState = _advanceSeason(nextState, config).copyWith(
        seasonPassEpoch: milestone,
      );
    }
  }

  return _resolveLanding(
    nextState,
    playerId,
    newPos,
    config,
    tollMultiplier: tollMultiplier,
  );
}

GameState _resolveLanding(
  GameState state,
  String playerId,
  int pos,
  GameConfig config, {
  int tollMultiplier = 1,
}) {
  final landedDef = config.tiles[pos];
  if (landedDef.type == TileType.goToCustomsHold) {
    return _sendToCustomsHold(
      state,
      playerId,
      config,
      clearRollAgain: true,
    );
  }

  if (landedDef.type == TileType.levy) {
    final levy = _calculateLevy(state, config, playerId);
    if (levy > 0) {
      final payer = _findPlayer(state, playerId);
      if (payer.money < levy) {
        return state.copyWith(
          phase: TurnPhase.resolvingDebt,
          pendingDebt: PendingDebt(
            debtorId: playerId,
            amount: levy,
            reason: 'levy',
          ),
        );
      }
      return _replacePlayer(
        state,
        payer.copyWith(money: payer.money - levy),
      ).copyWith(phase: TurnPhase.postRoll);
    }
    return state.copyWith(phase: TurnPhase.postRoll);
  }

  if (landedDef.type == TileType.event) {
    return _drawAndApplyEventCard(state, playerId, config);
  }

  final player = _findPlayer(state, playerId);
  final tileState = state.tiles[pos];
  if (landedDef.isOwnable &&
      tileState.ownerId == null &&
      player.startPassCount >= config.rules.lapsBeforeBuy) {
    return state.copyWith(phase: TurnPhase.awaitingBuyDecision);
  }

  if (landedDef.isOwnable &&
      tileState.ownerId != null &&
      tileState.ownerId != playerId &&
      !tileState.isMortgaged) {
    final ownerId = tileState.ownerId!;
    final toll =
        calculateTileToll(state, config, landedDef, ownerId) * tollMultiplier;
    if (toll > 0) {
      if (player.money < toll) {
        return state.copyWith(
          phase: TurnPhase.resolvingDebt,
          pendingDebt: PendingDebt(
            debtorId: playerId,
            creditorId: ownerId,
            amount: toll,
            reason: 'toll:${landedDef.type.name}',
          ),
        );
      }
      final owner = _findPlayer(state, ownerId);
      final newTempStorage = landedDef.type == TileType.depot
          ? player.tempStorageCapacity + config.rules.depotCapacity
          : player.tempStorageCapacity;
      var nextState = _replacePlayer(
        state,
        player.copyWith(
          money: player.money - toll,
          tempStorageCapacity: newTempStorage,
        ),
      );
      nextState = _replacePlayer(
        nextState,
        owner.copyWith(money: owner.money + toll),
      );
      return nextState.copyWith(phase: TurnPhase.postRoll);
    }
  }

  return state.copyWith(phase: TurnPhase.postRoll);
}

bool _stringListEquals(List<String> a, List<String> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

GameState _drawAndApplyEventCard(
  GameState state,
  String playerId,
  GameConfig config,
) {
  final currentPos = _findPlayer(state, playerId).position;
  final deckId = config.tiles[currentPos].deckId ?? 'default';

  final useLegacyDefault = deckId == 'default' &&
      (!state.eventDecks.containsKey('default') ||
          !_stringListEquals(state.eventDeck, state.eventDecks['default']!) ||
          !_stringListEquals(
            state.eventDiscard,
            state.eventDiscards['default'] ?? const [],
          ));

  var deck = useLegacyDefault
      ? state.eventDeck
      : (state.eventDecks[deckId] ?? const <String>[]);
  var discard = useLegacyDefault
      ? state.eventDiscard
      : (state.eventDiscards[deckId] ?? const <String>[]);

  if (deck.isEmpty && discard.isEmpty) {
    return state.copyWith(phase: TurnPhase.postRoll);
  }

  var counter = state.rngCounter;

  if (deck.isEmpty) {
    final (reshuffled, nextCounter) =
        SeededRng.shuffle(state.seed, counter, discard);
    deck = reshuffled;
    discard = const [];
    counter = nextCounter;
  }

  final cardId = deck.first;
  final tail = deck.sublist(1);
  final card = config.eventCardsById[cardId]!;
  late final List<String> remainingDeck;
  if (card.keepable) {
    remainingDeck = List<String>.unmodifiable(tail);
  } else if (tail.isEmpty) {
    remainingDeck = List<String>.unmodifiable([cardId]);
  } else {
    final minIndex = (tail.length ~/ 2) + 1;
    final span = tail.length - minIndex + 1;
    final (offset, nextCounter) =
        SeededRng.nextInt(state.seed, counter, span);
    counter = nextCounter;
    final mutable = List<String>.of(tail)..insert(minIndex + offset, cardId);
    remainingDeck = List<String>.unmodifiable(mutable);
  }
  final nextDiscard = List<String>.unmodifiable(discard);

  final nextDecks = Map<String, List<String>>.unmodifiable({
    ...state.eventDecks,
    deckId: remainingDeck,
  });
  final nextDiscards = Map<String, List<String>>.unmodifiable({
    ...state.eventDiscards,
    deckId: nextDiscard,
  });

  var nextState = state.copyWith(
    rngCounter: counter,
    eventDeck: deckId == 'default' ? remainingDeck : null,
    eventDiscard: deckId == 'default' ? nextDiscard : null,
    eventDecks: nextDecks,
    eventDiscards: nextDiscards,
    lastEventCardId: cardId,
    eventDrawSeq: state.eventDrawSeq + 1,
  );

  final player = _findPlayer(nextState, playerId);
  switch (card.effectKind) {
    case EventEffectKind.getOutOfCustomsHold:
      nextState = _replacePlayer(
        nextState,
        player.copyWith(getOutCards: player.getOutCards + 1),
      );
      return nextState.copyWith(phase: TurnPhase.postRoll);

    case EventEffectKind.changeMoney:
      return _applyCashDeltaOrDebt(
        nextState,
        playerId,
        card.amount ?? 0,
        reason: 'event:${card.id}',
      );

    case EventEffectKind.moveToTile:
      final target = card.targetTileIndex!;
      final boardSize = config.tiles.length;
      final steps = (target - player.position + boardSize) % boardSize;
      final startIndex = _findTileIndex(config, TileType.start);
      var passes = 0;
      if (steps == 0) {
        if (target == startIndex) passes = 1;
      } else {
        for (var s = 1; s <= steps; s++) {
          if ((player.position + s) % boardSize == startIndex) {
            passes++;
          }
        }
      }
      return _applyPositionChangeAndLand(
        nextState,
        playerId,
        newPos: target,
        startPasses: passes,
        config: config,
      );

    case EventEffectKind.moveRelative:
      final delta = card.amount ?? 0;
      if (delta >= 0) {
        return _moveAndLand(nextState, playerId, delta, config);
      }
      final boardSize = config.tiles.length;
      final backPos =
          ((player.position + delta) % boardSize + boardSize) % boardSize;
      return _applyPositionChangeAndLand(
        nextState,
        playerId,
        newPos: backPos,
        startPasses: 0,
        config: config,
      );

    case EventEffectKind.moveToNearestRouteDoubleToll:
      return _moveToNextMatchingTileAndLand(
        nextState,
        playerId,
        config,
        matches: (t) => t.type == TileType.route,
        tollMultiplier: 2,
      );

    case EventEffectKind.moveToNearestUtilityDoubleToll:
      return _moveToNextMatchingTileAndLand(
        nextState,
        playerId,
        config,
        matches: (t) =>
            t.type == TileType.depot || t.type == TileType.marketStall,
        tollMultiplier: 2,
      );

    case EventEffectKind.perUpgradeAssessment:
      final perGh = card.amount ?? 0;
      final perCon = card.conservatoryAmount ?? 0;
      var totalCost = 0;
      for (var i = 0; i < config.tiles.length; i++) {
        if (config.tiles[i].type == TileType.farm &&
            nextState.tiles[i].ownerId == playerId) {
          final ts = nextState.tiles[i];
          if (ts.upgrades.contains(UpgradeType.conservatory)) {
            totalCost += perCon;
          } else {
            totalCost += _effectiveGreenhouses(ts) * perGh;
          }
        }
      }
      if (totalCost <= 0) {
        return nextState.copyWith(phase: TurnPhase.postRoll);
      }
      return _applyCashDeltaOrDebt(
        nextState,
        playerId,
        -totalCost,
        reason: 'event:${card.id}',
      );

    case EventEffectKind.collectFromEachPlayer:
      final perPlayer = card.amount ?? 0;
      if (perPlayer <= 0) {
        return nextState.copyWith(phase: TurnPhase.postRoll);
      }
      var collected = 0;
      for (final other in nextState.players) {
        if (other.id == playerId || other.role != PlayerRole.active) continue;
        final paid = other.money < perPlayer ? other.money : perPlayer;
        if (paid > 0) {
          nextState = _replacePlayer(
            nextState,
            other.copyWith(money: other.money - paid),
          );
          collected += paid;
        }
      }
      final updatedDrawer = _findPlayer(nextState, playerId);
      nextState = _replacePlayer(
        nextState,
        updatedDrawer.copyWith(money: updatedDrawer.money + collected),
      );
      return nextState.copyWith(phase: TurnPhase.postRoll);

    case EventEffectKind.changeMarketPrice:
      final cropId = card.cropId!;
      final delta = card.amount ?? 0;
      final current = nextState.market.prices[cropId] ??
          config.cropsById[cropId]!.basePrice;
      final updatedPrice = current + delta < 1 ? 1 : current + delta;
      final updatedPrices = Map<String, int>.from(nextState.market.prices)
        ..[cropId] = updatedPrice;
      return nextState.copyWith(
        market: MarketState(updatedPrices),
        phase: TurnPhase.postRoll,
      );

    case EventEffectKind.addCrop:
      final cropId = card.cropId!;
      final requested = card.amount ?? 1;
      final freeSpace = _freeStorageCapacity(nextState, config, player);
      final toAdd = requested < freeSpace ? requested : freeSpace;
      if (toAdd > 0) {
        nextState = _replacePlayer(
          nextState,
          player.copyWith(
            storage: List<CropLot>.unmodifiable([
              ...player.storage,
              CropLot(cropId: cropId, batches: toAdd, ageInSeasons: 0),
            ]),
          ),
        );
      }
      return nextState.copyWith(phase: TurnPhase.postRoll);

    case EventEffectKind.removeCrop:
      final cropId = card.cropId!;
      final toRemove = card.amount ?? 1;
      final available = player.storage
          .where((l) => l.cropId == cropId)
          .fold<int>(0, (sum, l) => sum + l.batches);
      final actualRemove = toRemove < available ? toRemove : available;
      if (actualRemove > 0) {
        final compact = _consumeFifoCrop(player.storage, cropId, actualRemove);
        nextState = _replacePlayer(
          nextState,
          player.copyWith(storage: compact),
        );
      }
      return nextState.copyWith(phase: TurnPhase.postRoll);

<<<<<<< HEAD
    case EventEffectKind.advanceGrowingCrops:
      final growth = card.amount ?? 1;
      if (growth > 0 && player.plantings.isNotEmpty) {
        final boosted = List<PlantedCrop>.unmodifiable([
          for (final p in player.plantings)
            p.copyWith(seasonsGrown: p.seasonsGrown + growth),
        ]);
        nextState = _replacePlayer(
          nextState,
          player.copyWith(plantings: boosted),
        );
      }
      return nextState.copyWith(phase: TurnPhase.postRoll);

    case EventEffectKind.perFarmMoney:
      final perFarm = card.amount ?? 0;
      var ownedFarms = 0;
      for (var i = 0; i < config.tiles.length; i++) {
        if (config.tiles[i].type == TileType.farm &&
            nextState.tiles[i].ownerId == playerId) {
          ownedFarms++;
        }
      }
      final delta = ownedFarms * perFarm;
      if (delta == 0) {
        return nextState.copyWith(phase: TurnPhase.postRoll);
      }
      return _applyCashDeltaOrDebt(
        nextState,
        playerId,
        delta,
        reason: 'event:${card.id}',
      );
=======
    case EventEffectKind.modifyNextHarvestYield:
      final delta = card.amount ?? 0;
      nextState = _replacePlayer(
        nextState,
        player.copyWith(
          nextHarvestYieldDelta: player.nextHarvestYieldDelta + delta,
        ),
      );
      return nextState.copyWith(phase: TurnPhase.postRoll);

    case EventEffectKind.modifyNextPlantCost:
      final delta = card.amount ?? 0;
      nextState = _replacePlayer(
        nextState,
        player.copyWith(
          nextPlantCostDelta: player.nextPlantCostDelta + delta,
        ),
      );
      return nextState.copyWith(phase: TurnPhase.postRoll);
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36

    case EventEffectKind.sendToCustomsHold:
      return _sendToCustomsHold(
        nextState,
        playerId,
        config,
        clearRollAgain: true,
      );

    case EventEffectKind.triggerDisaster:
      return _drawAndApplyDisasterCard(nextState, config).copyWith(
        phase: TurnPhase.postRoll,
      );
  }
}

GameState _applyCashDeltaOrDebt(
  GameState state,
  String playerId,
  int delta, {
  required String reason,
}) {
  final player = _findPlayer(state, playerId);
  if (delta >= 0) {
    return _replacePlayer(
      state,
      player.copyWith(money: player.money + delta),
    ).copyWith(phase: TurnPhase.postRoll);
  }
  final cost = -delta;
  if (player.money < cost) {
    return state.copyWith(
      phase: TurnPhase.resolvingDebt,
      pendingDebt: PendingDebt(
        debtorId: playerId,
        amount: cost,
        reason: reason,
      ),
    );
  }
  return _replacePlayer(
    state,
    player.copyWith(money: player.money - cost),
  ).copyWith(phase: TurnPhase.postRoll);
}

GameState _moveToNextMatchingTileAndLand(
  GameState state,
  String playerId,
  GameConfig config, {
  required bool Function(TileDef) matches,
  int tollMultiplier = 1,
}) {
  final player = _findPlayer(state, playerId);
  final boardSize = config.tiles.length;
  final startIndex = _findTileIndex(config, TileType.start);
  for (var step = 1; step <= boardSize; step++) {
    final idx = (player.position + step) % boardSize;
    if (matches(config.tiles[idx])) {
      var passes = 0;
      for (var s = 1; s <= step; s++) {
        if ((player.position + s) % boardSize == startIndex) {
          passes++;
        }
      }
      return _applyPositionChangeAndLand(
        state,
        playerId,
        newPos: idx,
        startPasses: passes,
        config: config,
        tollMultiplier: tollMultiplier,
      );
    }
  }
  return state.copyWith(phase: TurnPhase.postRoll);
}

GameState _sendToCustomsHold(
  GameState state,
  String playerId,
  GameConfig config, {
  required bool clearRollAgain,
}) {
  final customsIndex = _findTileIndex(config, TileType.customsHold);
  final player = _findPlayer(state, playerId);
  final updated = player.copyWith(
    position: customsIndex,
    inCustomsHold: true,
    customsHoldTries: 0,
    doublesStreak: 0,
  );
  return _replacePlayer(state, updated).copyWith(
    canRollAgain: clearRollAgain ? false : state.canRollAgain,
    phase: TurnPhase.postRoll,
  );
}

// ------------------------------------------------------------ buy & auctions

GameState _handleBuyTile(
  GameState state,
  int tileIndex,
  GameConfig config,
) {
  if (state.phase != TurnPhase.awaitingBuyDecision) {
    throw RuleViolationException(
      'Cannot buy tile during phase ${state.phase.name}.',
    );
  }
  final player = _currentPlayer(state);
  if (tileIndex != player.position) {
    throw RuleViolationException(
      'You may only buy the tile you landed on (${player.position}), not $tileIndex.',
    );
  }
  if (player.startPassCount < config.rules.lapsBeforeBuy) {
    throw const RuleViolationException(
      'Player has not passed Start enough times to buy tiles.',
    );
  }
  final tileDef = config.tiles[tileIndex];
  final tileState = state.tiles[tileIndex];
  if (!tileDef.isOwnable || tileState.ownerId != null) {
    throw RuleViolationException('Tile $tileIndex is not available to buy.');
  }
  final price = tileDef.price!;
  if (player.money < price) {
    throw RuleViolationException(
      'Insufficient funds ($price required, ${player.money} available).',
    );
  }

  final updatedPlayer = player.copyWith(money: player.money - price);
  final updatedTile = tileState.copyWith(ownerId: player.id);

  return _replaceTile(
    _replacePlayer(state, updatedPlayer),
    updatedTile,
  ).copyWith(phase: TurnPhase.postRoll);
}

GameState _handleDeclineBuy(GameState state, GameConfig config) {
  if (state.phase != TurnPhase.awaitingBuyDecision) {
    throw RuleViolationException(
      'Cannot decline purchase during phase ${state.phase.name}.',
    );
  }
  final player = _currentPlayer(state);
  final tileIndex = player.position;
  final tileDef = config.tiles[tileIndex];
  final tileState = state.tiles[tileIndex];
  if (!tileDef.isOwnable || tileState.ownerId != null) {
    throw RuleViolationException('Tile $tileIndex is not open for auction.');
  }

  final activePlayers = _activePlayers(state);
  final firstBidder = _nextActivePlayerIdAfter(state, player.id) ??
      activePlayers.first.id;

  return state.copyWith(
    phase: TurnPhase.auction,
    auction: AuctionState(
      tileIndex: tileIndex,
      currentBidderId: firstBidder,
    ),
  );
}

GameState _handlePlaceBid(
  GameState state,
  String playerId,
  int amount,
  GameConfig config,
) {
  if (state.phase != TurnPhase.auction || state.auction == null) {
    throw const RuleViolationException('No active auction.');
  }
  final auction = state.auction!;
  if (playerId != auction.currentBidderId) {
    throw RuleViolationException(
      'It is ${auction.currentBidderId}\'s turn to bid, not $playerId.',
    );
  }
  if (auction.passedPlayerIds.contains(playerId)) {
    throw RuleViolationException('Player $playerId already passed.');
  }
  final bidder = _findPlayer(state, playerId);
  if (bidder.role != PlayerRole.active) {
    throw RuleViolationException('Eliminated player $playerId cannot bid.');
  }
  if (amount <= auction.highestBid) {
    throw RuleViolationException(
      'Bid $amount must exceed current highest bid ${auction.highestBid}.',
    );
  }
  if (bidder.money < amount) {
    throw RuleViolationException(
      'Insufficient funds for bid ($amount > ${bidder.money}).',
    );
  }

  final activePlayers = _activePlayers(state);
  final remainingCount = activePlayers
      .where((p) => !auction.passedPlayerIds.contains(p.id))
      .length;

  if (remainingCount == 1) {
    return _awardAuctionWinner(
      state,
      auction.tileIndex,
      playerId,
      amount,
      config,
    );
  }

  final nextBidder = _nextAuctionBidder(
    state,
    afterPlayerId: playerId,
    passed: auction.passedPlayerIds,
  );

  return state.copyWith(
    auction: AuctionState(
      tileIndex: auction.tileIndex,
      highestBid: amount,
      highestBidderId: playerId,
      passedPlayerIds: auction.passedPlayerIds,
      currentBidderId: nextBidder,
    ),
  );
}

GameState _handlePassAuction(
  GameState state,
  String playerId,
  GameConfig config,
) {
  if (state.phase != TurnPhase.auction || state.auction == null) {
    throw const RuleViolationException('No active auction.');
  }
  final auction = state.auction!;
  if (playerId != auction.currentBidderId) {
    throw RuleViolationException(
      'It is ${auction.currentBidderId}\'s turn to act in auction, not $playerId.',
    );
  }
  if (auction.passedPlayerIds.contains(playerId)) {
    throw RuleViolationException('Player $playerId already passed.');
  }

  final newPassed =
      Set<String>.unmodifiable({...auction.passedPlayerIds, playerId});
  final remaining = _activePlayers(state)
      .where((p) => !newPassed.contains(p.id))
      .toList();

  if (remaining.isEmpty) {
    return _finishAuction(state, config);
  }

  if (remaining.length == 1 && auction.highestBidderId == remaining.first.id) {
    return _awardAuctionWinner(
      state,
      auction.tileIndex,
      auction.highestBidderId!,
      auction.highestBid,
      config,
    );
  }

  final nextBidder = _nextAuctionBidder(
    state,
    afterPlayerId: playerId,
    passed: newPassed,
  );

  return state.copyWith(
    auction: AuctionState(
      tileIndex: auction.tileIndex,
      highestBid: auction.highestBid,
      highestBidderId: auction.highestBidderId,
      passedPlayerIds: newPassed,
      currentBidderId: nextBidder,
    ),
  );
}

GameState _awardAuctionWinner(
  GameState state,
  int tileIndex,
  String winnerId,
  int amount,
  GameConfig config,
) {
  final winner = _findPlayer(state, winnerId);
  final updatedWinner = winner.copyWith(money: winner.money - amount);
  final updatedTile = state.tiles[tileIndex].copyWith(ownerId: winnerId);

  final updated = _replaceTile(
    _replacePlayer(state, updatedWinner),
    updatedTile,
  );
  return _finishAuction(updated, config);
}

GameState _finishAuction(GameState state, GameConfig config) {
  if (state.pendingAuctionTiles.isNotEmpty) {
    final nextTile = state.pendingAuctionTiles.first;
    final rest = List<int>.unmodifiable(state.pendingAuctionTiles.sublist(1));
    final active = _activePlayers(state);
    return state.copyWith(
      phase: TurnPhase.auction,
      pendingAuctionTiles: rest,
      auction: AuctionState(
        tileIndex: nextTile,
        currentBidderId: active.first.id,
      ),
    );
  }

  final cleared = state.copyWith(
    clearAuction: true,
    pendingAuctionTiles: const [],
  );
  if (cleared.advanceTurnAfterAuction) {
    return _advanceToNextTurn(
      cleared.copyWith(advanceTurnAfterAuction: false),
      config,
    );
  }
  return cleared.copyWith(phase: TurnPhase.postRoll);
}

// -------------------------------------------------------------- customs hold

GameState _handlePayCustomsHoldFee(GameState state, GameConfig config) {
  if (state.phase != TurnPhase.awaitingRoll) {
    throw RuleViolationException(
      'PayCustomsHoldFee is only allowed before rolling (phase ${state.phase.name}).',
    );
  }
  final player = _currentPlayer(state);
  if (!player.inCustomsHold) {
    throw const RuleViolationException('Player is not in Customs Hold.');
  }
  final fee = config.rules.customsHoldFee;
  if (player.money < fee) {
    throw RuleViolationException(
      'Insufficient funds to pay Customs Hold fee ($fee > ${player.money}).',
    );
  }

  final released = player.copyWith(
    money: player.money - fee,
    inCustomsHold: false,
    customsHoldTries: 0,
  );
  return _replacePlayer(state, released);
}

GameState _handleUseGetOutCard(GameState state, GameConfig config) {
  if (state.phase != TurnPhase.awaitingRoll) {
    throw RuleViolationException(
      'UseGetOutCard is only allowed before rolling (phase ${state.phase.name}).',
    );
  }
  final player = _currentPlayer(state);
  if (!player.inCustomsHold) {
    throw const RuleViolationException('Player is not in Customs Hold.');
  }
  if (player.getOutCards <= 0) {
    throw const RuleViolationException(
      'Player has no Get Out of Customs Hold card.',
    );
  }

  EventCard? cardToReturn;
  for (final card in config.eventCardsById.values) {
    if (card.effectKind != EventEffectKind.getOutOfCustomsHold) continue;
    final deckId = card.deck;
    final inDeck = deckId == 'default' && !state.eventDecks.containsKey('default')
        ? state.eventDeck.contains(card.id)
        : (state.eventDecks[deckId]?.contains(card.id) ?? false);
    final inDiscard =
        deckId == 'default' && !state.eventDiscards.containsKey('default')
            ? state.eventDiscard.contains(card.id)
            : (state.eventDiscards[deckId]?.contains(card.id) ?? false);
    if (!inDeck && !inDiscard) {
      cardToReturn = card;
      break;
    }
    cardToReturn ??= card;
  }

  var counter = state.rngCounter;
  var nextDefaultDeck = state.eventDeck;
  var nextDecks = state.eventDecks;
  if (cardToReturn != null) {
    final deckId = cardToReturn.deck;
    final useLegacyDefault = deckId == 'default' &&
        (!state.eventDecks.containsKey('default') ||
            !_stringListEquals(
                state.eventDeck, state.eventDecks['default']!));
    final existingDeck = useLegacyDefault
        ? state.eventDeck
        : (state.eventDecks[deckId] ?? const <String>[]);

    late final List<String> updatedDeck;
    if (existingDeck.isEmpty) {
      updatedDeck = List<String>.unmodifiable([cardToReturn.id]);
    } else {
      final minIndex = (existingDeck.length ~/ 2) + 1;
      final span = existingDeck.length - minIndex + 1;
      final (offset, nextCounter) =
          SeededRng.nextInt(state.seed, counter, span);
      counter = nextCounter;
      final mutable = List<String>.of(existingDeck)
        ..insert(minIndex + offset, cardToReturn.id);
      updatedDeck = List<String>.unmodifiable(mutable);
    }

    if (deckId == 'default') {
      nextDefaultDeck = updatedDeck;
    }
    if (nextDecks.containsKey(deckId) || deckId != 'default') {
      nextDecks = Map<String, List<String>>.unmodifiable({
        ...nextDecks,
        deckId: updatedDeck,
      });
    }
  }

  final released = player.copyWith(
    getOutCards: player.getOutCards - 1,
    inCustomsHold: false,
    customsHoldTries: 0,
  );
  return _replacePlayer(state, released).copyWith(
    rngCounter: counter,
    eventDeck: nextDefaultDeck,
    eventDecks: nextDecks,
  );
}

// --------------------------------------------------------------- supply chain

GameState _handlePlantCrop(
  GameState state,
  int tileIndex,
  String cropId,
  GameConfig config,
) {
  if (state.phase != TurnPhase.awaitingRoll &&
      state.phase != TurnPhase.postRoll) {
    throw RuleViolationException(
      'Cannot plant crops during phase ${state.phase.name}.',
    );
  }
  if (state.season != Season.planting) {
    throw RuleViolationException(
      'Crops can only be planted during Planting season (current: ${state.season.name}).',
    );
  }
  _validateTileIndex(tileIndex, config);
  final player = _currentPlayer(state);
  final tileDef = config.tiles[tileIndex];
  final tileState = state.tiles[tileIndex];
  if (tileDef.type != TileType.farm) {
    throw RuleViolationException('Tile $tileIndex is not a farm.');
  }
  if (tileState.ownerId != player.id) {
    throw RuleViolationException('You do not own farm tile $tileIndex.');
  }
  if (!canSellUpgradeEvenly(state, config, tileIndex)) {
    throw const RuleViolationException(
      'Upgrades must be sold evenly across the color group.',
    );
  }
  if (tileState.isMortgaged) {
    throw RuleViolationException('Farm tile $tileIndex is mortgaged.');
  }
  if (player.plantings.any((p) => p.tileIndex == tileIndex)) {
    throw RuleViolationException('Farm tile $tileIndex already has a crop.');
  }
  final crop = config.cropsById[cropId];
  if (crop == null) {
    throw RuleViolationException('Unknown crop "$cropId".');
  }
  final cost = effectivePlantCost(crop, player);
  if (player.money < cost) {
    throw RuleViolationException(
      'Insufficient funds to plant ${crop.name} ($cost required, ${player.money} available).',
    );
  }

  final updatedPlayer = player.copyWith(
    money: player.money - cost,
    nextPlantCostDelta: 0,
    plantings: List<PlantedCrop>.unmodifiable([
      ...player.plantings,
      PlantedCrop(tileIndex: tileIndex, cropId: cropId, seasonsGrown: 0),
    ]),
  );
  return _replacePlayer(state, updatedPlayer);
}

GameState _handleHarvestCrop(
  GameState state,
  int tileIndex,
  GameConfig config,
) {
  if (state.phase != TurnPhase.awaitingRoll &&
      state.phase != TurnPhase.postRoll) {
    throw RuleViolationException(
      'Cannot harvest crops during phase ${state.phase.name}.',
    );
  }
  _validateTileIndex(tileIndex, config);
  final player = _currentPlayer(state);
  final tileDef = config.tiles[tileIndex];
  final tileState = state.tiles[tileIndex];
  if (tileDef.type != TileType.farm) {
    throw RuleViolationException('Tile $tileIndex is not a farm.');
  }
  if (tileState.ownerId != player.id) {
    throw RuleViolationException('You do not own farm tile $tileIndex.');
  }
  if (!canSellUpgradeEvenly(state, config, tileIndex)) {
    throw const RuleViolationException(
      'Upgrades must be sold evenly across the color group.',
    );
  }
  if (tileState.isMortgaged) {
    throw RuleViolationException('Farm tile $tileIndex is mortgaged.');
  }

  final plantedIndex =
      player.plantings.indexWhere((p) => p.tileIndex == tileIndex);
  if (plantedIndex == -1) {
    throw RuleViolationException('No crop planted on farm tile $tileIndex.');
  }
  final planted = player.plantings[plantedIndex];
  final crop = config.cropsById[planted.cropId]!;
  if (planted.seasonsGrown < crop.growSeasons) {
    throw RuleViolationException(
      '${crop.name} on tile $tileIndex is not ripe yet (${planted.seasonsGrown}/${crop.growSeasons} seasons).',
    );
  }

  final buildingLevel = _effectiveUpgradeLevel(tileState, config);
  final yieldBatches = expectedHarvestYield(state, config, tileIndex, player);
  final freeSpace = _freeStorageCapacity(state, config, player);
  if (freeSpace < yieldBatches) {
    throw RuleViolationException(
      'Insufficient storage space ($yieldBatches needed, $freeSpace free).',
    );
  }

  final remainingPlantings = [
    for (var i = 0; i < player.plantings.length; i++)
      if (i != plantedIndex) player.plantings[i],
  ];
  final updatedStorage = [
    ...player.storage,
    CropLot(cropId: crop.id, batches: yieldBatches, ageInSeasons: 0),
  ];
  final cashGain = buildingLevel * config.rules.greenhouseHarvestCashBonus;

  final updatedPlayer = player.copyWith(
    money: player.money + cashGain,
    nextHarvestYieldDelta: 0,
    plantings: List<PlantedCrop>.unmodifiable(remainingPlantings),
    storage: List<CropLot>.unmodifiable(updatedStorage),
  );
  return _replacePlayer(state, updatedPlayer);
}

GameState _handleSellCrop(
  GameState state,
  String cropId,
  int batches,
  GameConfig config,
) {
  if (state.phase != TurnPhase.postRoll) {
    throw RuleViolationException(
      'Crops can only be sold after landing on a market stall (phase ${state.phase.name}).',
    );
  }
  final player = _currentPlayer(state);
  final landedDef = config.tiles[player.position];
  final landedState = state.tiles[player.position];
  if (landedDef.type != TileType.marketStall) {
    throw const RuleViolationException(
      'Crops can only be sold while standing on a market stall.',
    );
  }
  final crop = config.cropsById[cropId];
  if (crop == null) {
    throw RuleViolationException('Unknown crop "$cropId".');
  }
  if (batches <= 0) {
    throw RuleViolationException('Must sell at least 1 batch.');
  }

  final available = player.storage
      .where((lot) => lot.cropId == cropId)
      .fold<int>(0, (sum, lot) => sum + lot.batches);
  if (available < batches) {
    throw RuleViolationException(
      'Not enough ${crop.name} in storage ($batches requested, $available held).',
    );
  }

  final compactStorage = _consumeFifoCrop(player.storage, cropId, batches);
  final stallBonus =
      (landedState.ownerId == player.id && !landedState.isMortgaged)
          ? config.rules.marketSellBonus
          : 0;

  var marketPrice = state.market.prices[cropId] ?? crop.basePrice;
  var revenue = 0;
  for (var i = 0; i < batches; i++) {
    final unitPrice = marketPrice + stallBonus;
    revenue += unitPrice < 1 ? 1 : unitPrice;
    final dropped = marketPrice - crop.sellImpact;
    marketPrice = dropped < 1 ? 1 : dropped;
  }

  final newPrices = Map<String, int>.from(state.market.prices)
    ..[cropId] = marketPrice;

  final updatedPlayer = player.copyWith(
    money: player.money + revenue,
    storage: compactStorage,
  );
  return _replacePlayer(state, updatedPlayer).copyWith(
    market: MarketState(newPrices),
  );
}

GameState _handleEmergencySellCrop(
  GameState state,
  String cropId,
  int batches,
  GameConfig config,
) {
  if (state.phase != TurnPhase.resolvingDebt || state.pendingDebt == null) {
    throw const RuleViolationException(
      'Emergency crop sales are only allowed while resolving a debt.',
    );
  }
  final debtor = _findPlayer(state, state.pendingDebt!.debtorId);
  final crop = config.cropsById[cropId];
  if (crop == null) {
    throw RuleViolationException('Unknown crop "$cropId".');
  }
  if (batches <= 0) {
    throw RuleViolationException('Must sell at least 1 batch.');
  }

  final available = debtor.storage
      .where((lot) => lot.cropId == cropId)
      .fold<int>(0, (sum, lot) => sum + lot.batches);
  if (available < batches) {
    throw RuleViolationException(
      'Not enough ${crop.name} in storage ($batches requested, $available held).',
    );
  }

  final compactStorage = _consumeFifoCrop(debtor.storage, cropId, batches);
  final num = config.rules.emergencySaleMultiplierNumerator;
  final den = config.rules.emergencySaleMultiplierDenominator;

  var marketPrice = state.market.prices[cropId] ?? crop.basePrice;
  var revenue = 0;
  for (var i = 0; i < batches; i++) {
    final distress = (marketPrice * num) ~/ den;
    revenue += distress < 1 ? 1 : distress;
    final dropped = marketPrice - crop.sellImpact;
    marketPrice = dropped < 1 ? 1 : dropped;
  }

  final newPrices = Map<String, int>.from(state.market.prices)
    ..[cropId] = marketPrice;

  final updatedDebtor = debtor.copyWith(
    money: debtor.money + revenue,
    storage: compactStorage,
  );
  return _replacePlayer(state, updatedDebtor).copyWith(
    market: MarketState(newPrices),
  );
}

// ------------------------------------------------------ upgrades & mortgages

const _upgradeOrder = [
  UpgradeType.soil,
  UpgradeType.irrigation,
  UpgradeType.greenhouse,
  UpgradeType.conservatory,
];

GameState _handleBuyUpgrade(
  GameState state,
  int tileIndex,
  UpgradeType upgrade,
  GameConfig config,
) {
  if (state.phase != TurnPhase.awaitingRoll &&
      state.phase != TurnPhase.postRoll) {
    throw RuleViolationException(
      'Cannot buy upgrades during phase ${state.phase.name}.',
    );
  }
  _validateTileIndex(tileIndex, config);
  final player = _currentPlayer(state);
  final tileDef = config.tiles[tileIndex];
  final tileState = state.tiles[tileIndex];
  if (tileDef.type != TileType.farm) {
    throw RuleViolationException('Only farm tiles can be upgraded.');
  }
  if (tileState.ownerId != player.id) {
    throw RuleViolationException('You do not own farm tile $tileIndex.');
  }
  if (!canSellUpgradeEvenly(state, config, tileIndex)) {
    throw const RuleViolationException(
      'Upgrades must be sold evenly across the color group.',
    );
  }
  if (!_hasActiveRegionBonus(
      state, config, player.id, tileDef.effectiveColorGroup)) {
    throw const RuleViolationException(
      'Upgrading a farm requires owning all unmortgaged farms in its color group.',
    );
  }
  if (!canBuildUpgradeEvenly(state, config, tileIndex)) {
    throw const RuleViolationException(
      'Upgrades must be built evenly across the color group.',
    );
  }
  final currentGreenhouses = _effectiveGreenhouses(tileState);
  final hasConservatory = tileState.upgrades.contains(UpgradeType.conservatory);

  if (upgrade == UpgradeType.conservatory) {
    if (!config.rules.conservatoryEnabled) {
      throw const RuleViolationException(
        'Export Conservatory upgrades are not enabled in this config.',
      );
    }
    if (hasConservatory) {
      throw RuleViolationException(
        'Farm $tileIndex already has upgrade ${upgrade.name}.',
      );
    }
    if (currentGreenhouses < config.rules.maxGreenhousesPerFarm) {
      throw RuleViolationException(
        'Must build ${config.rules.maxGreenhousesPerFarm} greenhouses before ${upgrade.name}.',
      );
    }
    if (config.rules.maxBankConservatories > 0 &&
        bankConservatoriesRemaining(state, config) <= 0) {
      throw RuleViolationException(
        'Bank is out of conservatories (${config.rules.maxBankConservatories} built on board).',
      );
    }
  } else if (upgrade == UpgradeType.greenhouse) {
    if (hasConservatory) {
      throw RuleViolationException(
        'Farm $tileIndex already has an Export Conservatory.',
      );
    }
    if (currentGreenhouses >= config.rules.maxGreenhousesPerFarm) {
      throw RuleViolationException(
        'Farm $tileIndex already has max greenhouses (${config.rules.maxGreenhousesPerFarm}).',
      );
    }
    if (!tileState.upgrades.contains(UpgradeType.irrigation)) {
      throw const RuleViolationException(
        'Must install irrigation before greenhouse.',
      );
    }
    if (config.rules.maxBankGreenhouses > 0 &&
        bankGreenhousesRemaining(state, config) <= 0) {
      throw RuleViolationException(
        'Bank is out of greenhouses (${config.rules.maxBankGreenhouses} built on board).',
      );
    }
  } else {
    if (tileState.upgrades.contains(upgrade)) {
      throw RuleViolationException(
        'Farm $tileIndex already has upgrade ${upgrade.name}.',
      );
    }
    final tierIndex = _upgradeOrder.indexOf(upgrade);
    if (tierIndex > 0) {
      final prevUpgrade = _upgradeOrder[tierIndex - 1];
      if (!tileState.upgrades.contains(prevUpgrade)) {
        throw RuleViolationException(
          'Must install ${prevUpgrade.name} before ${upgrade.name}.',
        );
      }
    }
  }

  final cost = config.upgradeCostFor(tileIndex, upgrade);
  if (player.money < cost) {
    throw RuleViolationException(
      'Insufficient funds for ${upgrade.name} ($cost required, ${player.money} available).',
    );
  }

  final updatedPlayer = player.copyWith(money: player.money - cost);
  late final Set<UpgradeType> nextUpgrades;
  late final int nextGreenhouses;
  if (upgrade == UpgradeType.conservatory) {
    // Trading in 4 greenhouses returns them to the bank pool.
    nextUpgrades = Set<UpgradeType>.unmodifiable({
      for (final u in tileState.upgrades)
        if (u != UpgradeType.greenhouse) u,
      UpgradeType.conservatory,
    });
    nextGreenhouses = 0;
  } else if (upgrade == UpgradeType.greenhouse) {
    nextUpgrades =
        Set<UpgradeType>.unmodifiable({...tileState.upgrades, upgrade});
    nextGreenhouses = currentGreenhouses + 1;
  } else {
    nextUpgrades =
        Set<UpgradeType>.unmodifiable({...tileState.upgrades, upgrade});
    nextGreenhouses = currentGreenhouses;
  }

  final updatedTile = tileState.copyWith(
    upgrades: nextUpgrades,
    greenhouseCount: nextGreenhouses,
  );
  return _replaceTile(_replacePlayer(state, updatedPlayer), updatedTile);
}

GameState _handleSellUpgrade(
  GameState state,
  int tileIndex,
  UpgradeType upgrade,
  GameConfig config,
) {
  final isDebtPhase = state.phase == TurnPhase.resolvingDebt &&
      state.pendingDebt?.debtorId == state.currentPlayerId;
  if (state.phase != TurnPhase.awaitingRoll &&
      state.phase != TurnPhase.postRoll &&
      !isDebtPhase) {
    throw RuleViolationException(
      'Cannot sell upgrades during phase ${state.phase.name}.',
    );
  }
  _validateTileIndex(tileIndex, config);
  final player = _currentPlayer(state);
  final tileState = state.tiles[tileIndex];
  if (tileState.ownerId != player.id) {
    throw RuleViolationException('You do not own farm tile $tileIndex.');
  }
  if (!canSellUpgradeEvenly(state, config, tileIndex)) {
    throw const RuleViolationException(
      'Upgrades must be sold evenly across the color group.',
    );
  }
  final currentGreenhouses = _effectiveGreenhouses(tileState);
  final hasConservatory = tileState.upgrades.contains(UpgradeType.conservatory);

  if (upgrade == UpgradeType.conservatory) {
    if (!hasConservatory) {
      throw RuleViolationException(
        'Farm $tileIndex does not have upgrade ${upgrade.name}.',
      );
    }
  } else if (upgrade == UpgradeType.greenhouse) {
    if (hasConservatory) {
      throw const RuleViolationException(
        'Must sell conservatory before greenhouse.',
      );
    }
    if (currentGreenhouses <= 0) {
      throw RuleViolationException('Farm $tileIndex has no greenhouse to sell.');
    }
  } else {
    if (!tileState.upgrades.contains(upgrade)) {
      throw RuleViolationException(
        'Farm $tileIndex does not have upgrade ${upgrade.name}.',
      );
    }
    if (upgrade == UpgradeType.irrigation &&
        (currentGreenhouses > 0 || hasConservatory)) {
      throw RuleViolationException(
        'Must sell ${hasConservatory ? 'conservatory' : 'greenhouse'} before irrigation.',
      );
    }
    if (upgrade == UpgradeType.soil &&
        tileState.upgrades.contains(UpgradeType.irrigation)) {
      throw const RuleViolationException(
        'Must sell irrigation before soil.',
      );
    }
  }

  final refund = config.upgradeCostFor(tileIndex, upgrade) ~/ 2;
  final updatedPlayer = player.copyWith(money: player.money + refund);
  late final Set<UpgradeType> remainingUpgrades;
  late final int nextGreenhouses;

  if (upgrade == UpgradeType.conservatory) {
    final availableGh = bankGreenhousesRemaining(state, config);
    final restoredGh = availableGh >= config.rules.maxGreenhousesPerFarm
        ? config.rules.maxGreenhousesPerFarm
        : availableGh;
    nextGreenhouses = restoredGh;
    remainingUpgrades = Set<UpgradeType>.unmodifiable({
      for (final u in tileState.upgrades)
        if (u != UpgradeType.conservatory) u,
      if (restoredGh > 0) UpgradeType.greenhouse,
    });
  } else if (upgrade == UpgradeType.greenhouse) {
    nextGreenhouses = currentGreenhouses - 1;
    remainingUpgrades = nextGreenhouses == 0
        ? Set<UpgradeType>.unmodifiable(
            tileState.upgrades.where((u) => u != UpgradeType.greenhouse),
          )
        : tileState.upgrades;
  } else {
    nextGreenhouses = currentGreenhouses;
    remainingUpgrades = Set<UpgradeType>.unmodifiable(
      tileState.upgrades.where((u) => u != upgrade),
    );
  }

  final updatedTile = tileState.copyWith(
    upgrades: remainingUpgrades,
    greenhouseCount: nextGreenhouses,
  );
  return _replaceTile(_replacePlayer(state, updatedPlayer), updatedTile);
}

GameState _handleMortgageTile(
  GameState state,
  int tileIndex,
  GameConfig config,
) {
  final isDebtPhase = state.phase == TurnPhase.resolvingDebt &&
      state.pendingDebt?.debtorId == state.currentPlayerId;
  if (state.phase != TurnPhase.awaitingRoll &&
      state.phase != TurnPhase.postRoll &&
      !isDebtPhase) {
    throw RuleViolationException(
      'Cannot mortgage tiles during phase ${state.phase.name}.',
    );
  }
  _validateTileIndex(tileIndex, config);
  final player = _currentPlayer(state);
  final tileDef = config.tiles[tileIndex];
  final tileState = state.tiles[tileIndex];
  if (!tileDef.isOwnable) {
    throw RuleViolationException('Tile $tileIndex cannot be mortgaged.');
  }
  if (tileState.ownerId != player.id) {
    throw RuleViolationException('You do not own tile $tileIndex.');
  }
  if (tileState.isMortgaged) {
    throw RuleViolationException('Tile $tileIndex is already mortgaged.');
  }
  if (tileState.upgrades.isNotEmpty) {
    throw RuleViolationException(
      'Must sell all upgrades on tile $tileIndex before mortgaging it.',
    );
  }

  final loan = tileDef.price! ~/ 2;
  final updatedPlayer = player.copyWith(money: player.money + loan);
  final updatedTile = tileState.copyWith(isMortgaged: true);
  return _replaceTile(_replacePlayer(state, updatedPlayer), updatedTile);
}

GameState _handleUnmortgageTile(
  GameState state,
  int tileIndex,
  GameConfig config,
) {
  if (state.phase != TurnPhase.awaitingRoll &&
      state.phase != TurnPhase.postRoll) {
    throw RuleViolationException(
      'Cannot unmortgage tiles during phase ${state.phase.name}.',
    );
  }
  _validateTileIndex(tileIndex, config);
  final player = _currentPlayer(state);
  final tileDef = config.tiles[tileIndex];
  final tileState = state.tiles[tileIndex];
  if (tileState.ownerId != player.id) {
    throw RuleViolationException('You do not own tile $tileIndex.');
  }
  if (!tileState.isMortgaged) {
    throw RuleViolationException('Tile $tileIndex is not mortgaged.');
  }

  final loan = tileDef.price! ~/ 2;
  final payoff = (loan * 11 + 9) ~/ 10; // loan + 10% rounded up
  if (player.money < payoff) {
    throw RuleViolationException(
      'Insufficient funds to lift mortgage ($payoff required, ${player.money} available).',
    );
  }

  final updatedPlayer = player.copyWith(money: player.money - payoff);
  final updatedTile = tileState.copyWith(isMortgaged: false);
  return _replaceTile(_replacePlayer(state, updatedPlayer), updatedTile);
}

// ------------------------------------------------------------------- trading

GameState _handleOfferTrade(
  GameState state, {
  required String toPlayerId,
  required List<int> offerTileIndices,
  required List<int> requestTileIndices,
  required int offerMoney,
  required int requestMoney,
  required int offerGetOutCards,
  required int requestGetOutCards,
  required GameConfig config,
}) {
  if (state.phase != TurnPhase.awaitingRoll &&
      state.phase != TurnPhase.postRoll) {
    throw RuleViolationException(
      'Cannot offer trade during phase ${state.phase.name}.',
    );
  }
  final fromPlayer = _currentPlayer(state);
  if (toPlayerId == fromPlayer.id) {
    throw const RuleViolationException('Cannot trade with yourself.');
  }
  final toPlayer = _findPlayer(state, toPlayerId);
  if (toPlayer.role != PlayerRole.active) {
    throw const RuleViolationException('Cannot trade with an eliminated player.');
  }
  if (offerMoney < 0 ||
      requestMoney < 0 ||
      offerGetOutCards < 0 ||
      requestGetOutCards < 0) {
    throw const RuleViolationException('Trade amounts cannot be negative.');
  }
  if (offerMoney > fromPlayer.money || requestMoney > toPlayer.money) {
    throw const RuleViolationException('Insufficient money for trade.');
  }
  if (offerGetOutCards > fromPlayer.getOutCards ||
      requestGetOutCards > toPlayer.getOutCards) {
    throw const RuleViolationException('Insufficient Get Out cards for trade.');
  }

  final offerSet = offerTileIndices.toSet();
  final requestSet = requestTileIndices.toSet();
  if (offerSet.length != offerTileIndices.length ||
      requestSet.length != requestTileIndices.length ||
      offerSet.intersection(requestSet).isNotEmpty) {
    throw const RuleViolationException('Duplicate tiles in trade offer.');
  }

  for (final idx in offerTileIndices) {
    _validateTileIndex(idx, config);
    final t = state.tiles[idx];
    if (t.ownerId != fromPlayer.id) {
      throw RuleViolationException('You do not own offered tile $idx.');
    }
    if (t.upgrades.isNotEmpty) {
      throw RuleViolationException(
        'Upgrades on tile $idx must be sold back before trading.',
      );
    }
  }
  for (final idx in requestTileIndices) {
    _validateTileIndex(idx, config);
    final t = state.tiles[idx];
    if (t.ownerId != toPlayer.id) {
      throw RuleViolationException(
        'Recipient does not own requested tile $idx.',
      );
    }
    if (t.upgrades.isNotEmpty) {
      throw RuleViolationException(
        'Upgrades on tile $idx must be sold back before trading.',
      );
    }
  }

  return state.copyWith(
    phase: TurnPhase.awaitingTradeResponse,
    tradeAttemptedThisTurn: true,
    pendingTrade: PendingTrade(
      fromPlayerId: fromPlayer.id,
      toPlayerId: toPlayer.id,
      offerTileIndices: List<int>.unmodifiable(offerTileIndices),
      requestTileIndices: List<int>.unmodifiable(requestTileIndices),
      offerMoney: offerMoney,
      requestMoney: requestMoney,
      offerGetOutCards: offerGetOutCards,
      requestGetOutCards: requestGetOutCards,
      returnPhase: state.phase,
    ),
  );
}

GameState _handleRejectTrade(GameState state, String playerId) {
  if (state.phase != TurnPhase.awaitingTradeResponse ||
      state.pendingTrade == null) {
    throw const RuleViolationException('No pending trade to reject.');
  }
  final trade = state.pendingTrade!;
  if (playerId != trade.toPlayerId) {
    throw RuleViolationException(
      'Only ${trade.toPlayerId} can respond to this trade, not $playerId.',
    );
  }
  return state.copyWith(clearPendingTrade: true, phase: trade.returnPhase);
}

GameState _handleAcceptTrade(
  GameState state,
  String playerId,
  GameConfig config,
) {
  if (state.phase != TurnPhase.awaitingTradeResponse ||
      state.pendingTrade == null) {
    throw const RuleViolationException('No pending trade to accept.');
  }
  final trade = state.pendingTrade!;
  if (playerId != trade.toPlayerId) {
    throw RuleViolationException(
      'Only ${trade.toPlayerId} can respond to this trade, not $playerId.',
    );
  }
  final fromPlayer = _findPlayer(state, trade.fromPlayerId);
  final toPlayer = _findPlayer(state, trade.toPlayerId);

  final fromCompleteBefore = _completeFarmRegionsOwned(
    state,
    config,
    fromPlayer.id,
  );
  final toCompleteBefore = _completeFarmRegionsOwned(
    state,
    config,
    toPlayer.id,
  );

  final offeredSet = trade.offerTileIndices.toSet();
  final requestedSet = trade.requestTileIndices.toSet();
  final movedToRecipient = [
    for (final p in fromPlayer.plantings)
      if (offeredSet.contains(p.tileIndex)) p,
  ];
  final movedToProposer = [
    for (final p in toPlayer.plantings)
      if (requestedSet.contains(p.tileIndex)) p,
  ];

  final updatedFrom = fromPlayer.copyWith(
    money: fromPlayer.money - trade.offerMoney + trade.requestMoney,
    getOutCards:
        fromPlayer.getOutCards - trade.offerGetOutCards + trade.requestGetOutCards,
    plantings: List<PlantedCrop>.unmodifiable([
      for (final p in fromPlayer.plantings)
        if (!offeredSet.contains(p.tileIndex)) p,
      ...movedToProposer,
    ]),
  );
  final updatedTo = toPlayer.copyWith(
    money: toPlayer.money + trade.offerMoney - trade.requestMoney,
    getOutCards:
        toPlayer.getOutCards + trade.offerGetOutCards - trade.requestGetOutCards,
    plantings: List<PlantedCrop>.unmodifiable([
      for (final p in toPlayer.plantings)
        if (!requestedSet.contains(p.tileIndex)) p,
      ...movedToRecipient,
    ]),
  );

  var nextState = _replacePlayer(_replacePlayer(state, updatedFrom), updatedTo);

  for (final idx in trade.offerTileIndices) {
    nextState = _replaceTile(
      nextState,
      nextState.tiles[idx].copyWith(ownerId: toPlayer.id),
    );
  }
  for (final idx in trade.requestTileIndices) {
    nextState = _replaceTile(
      nextState,
      nextState.tiles[idx].copyWith(ownerId: fromPlayer.id),
    );
  }

  // If a trade broke a complete region, lose upgrades on remaining farms there.
  nextState = _stripUpgradesFromBrokenRegions(
    nextState,
    config,
    fromPlayer.id,
    fromCompleteBefore,
  );
  nextState = _stripUpgradesFromBrokenRegions(
    nextState,
    config,
    toPlayer.id,
    toCompleteBefore,
  );

  return nextState.copyWith(
    clearPendingTrade: true,
    phase: trade.returnPhase,
  );
}

// ---------------------------------------------------------- debt & bankruptcy

GameState _handlePayDebt(GameState state, GameConfig config) {
  if (state.phase != TurnPhase.resolvingDebt || state.pendingDebt == null) {
    throw const RuleViolationException('No pending debt to pay.');
  }
  final debt = state.pendingDebt!;
  final debtor = _findPlayer(state, debt.debtorId);
  if (debtor.money < debt.amount) {
    throw RuleViolationException(
      'Insufficient funds to pay debt (${debt.amount} required, ${debtor.money} available).',
    );
  }

  var updatedDebtor = debtor.copyWith(money: debtor.money - debt.amount);
  if (debt.reason == 'toll:depot') {
    updatedDebtor = updatedDebtor.copyWith(
      tempStorageCapacity:
          updatedDebtor.tempStorageCapacity + config.rules.depotCapacity,
    );
  }

  var nextState = _replacePlayer(state, updatedDebtor);
  if (debt.creditorId != null) {
    final creditor = _findPlayer(nextState, debt.creditorId!);
    nextState = _replacePlayer(
      nextState,
      creditor.copyWith(money: creditor.money + debt.amount),
    );
  }

  nextState = nextState.copyWith(clearPendingDebt: true);

  if (debt.reason == 'customsHoldExit') {
    final freed = _findPlayer(nextState, debtor.id).copyWith(
      inCustomsHold: false,
      customsHoldTries: 0,
      doublesStreak: 0,
    );
    nextState = _replacePlayer(nextState, freed);
    return _moveAndLand(nextState, debtor.id, state.lastRoll!.total, config);
  }

  return nextState.copyWith(phase: TurnPhase.postRoll);
}

/// Outstanding mortgage loan for [tileIndex] (`50%` of purchase price).
int tileMortgageLoanValue(GameConfig config, int tileIndex) =>
    (config.tiles[tileIndex].price ?? 0) ~/ 2;

/// Cash proceeds from selling [tileIndex] directly to the bank under Case 3:
/// `50%` of purchase price minus outstanding mortgage loan (if mortgaged).
int tileBankSaleValue(GameState state, GameConfig config, int tileIndex) {
  final def = config.tiles[tileIndex];
  final tile = state.tiles[tileIndex];
  if (!def.isOwnable || def.price == null || tile.ownerId == null) return 0;
  final bankPrice = (def.price! * config.rules.bankSaleMultiplierNumerator) ~/
      config.rules.bankSaleMultiplierDenominator;
  if (!tile.isMortgaged) return bankPrice;
  final net = bankPrice - tileMortgageLoanValue(config, tileIndex);
  return net < 0 ? 0 : net;
}

/// Exact cash obtainable by emergency distress-selling all stored crops of [player].
int maxDistressCropCash(GameState state, GameConfig config, Player player) {
  final simPrices = Map<String, int>.from(state.market.prices);
  final num = config.rules.emergencySaleMultiplierNumerator;
  final den = config.rules.emergencySaleMultiplierDenominator;
  var total = 0;
  for (final lot in player.storage) {
    final crop = config.cropsById[lot.cropId];
    if (crop == null) continue;
    var marketPrice = simPrices[lot.cropId] ?? crop.basePrice;
    for (var i = 0; i < lot.batches; i++) {
      final distress = (marketPrice * num) ~/ den;
      total += distress < 1 ? 1 : distress;
      final dropped = marketPrice - crop.sellImpact;
      marketPrice = dropped < 1 ? 1 : dropped;
    }
    simPrices[lot.cropId] = marketPrice;
  }
  return total;
}

/// Exact cash obtainable by selling all farm upgrades owned by [playerId] at 50%.
int maxUpgradeLiquidationCash(
  GameState state,
  GameConfig config,
  String playerId,
) {
  var sim = state;
  var total = 0;
  while (true) {
    final sellable = [
      for (final t in sim.tiles)
        if (t.ownerId == playerId &&
            t.upgrades.isNotEmpty &&
            canSellUpgradeEvenly(sim, config, t.index))
          t,
    ];
    if (sellable.isEmpty) break;
    sellable.sort(
      (a, b) => upgradeTierRank(b, config).compareTo(upgradeTierRank(a, config)),
    );
    final target = sellable.first;
    final up = target.upgrades.contains(UpgradeType.conservatory)
        ? UpgradeType.conservatory
        : (target.upgrades.contains(UpgradeType.greenhouse)
            ? UpgradeType.greenhouse
            : (target.upgrades.contains(UpgradeType.irrigation)
                ? UpgradeType.irrigation
                : UpgradeType.soil));
    final beforeCash = _findPlayer(sim, playerId).money;
    sim = _handleSellUpgradeForPlayer(sim, playerId, target.index, up, config);
    total += _findPlayer(sim, playerId).money - beforeCash;
  }
  return total;
}

/// Total additional cash obtainable from [playerId]'s owned tiles (mortgaging or selling to bank).
int totalPropertyLiquidationCash(
  GameState state,
  GameConfig config,
  String playerId,
) {
  var total = 0;
  for (var i = 0; i < state.tiles.length; i++) {
    final tile = state.tiles[i];
    if (tile.ownerId != playerId || !config.tiles[i].isOwnable) continue;
    final saleVal = tileBankSaleValue(state, config, i);
    if (tile.isMortgaged) {
      total += saleVal;
    } else {
      final loanVal = tileMortgageLoanValue(config, i);
      total += saleVal > loanVal ? saleVal : loanVal;
    }
  }
  return total;
}

/// Maximum total cash [playerId] can raise via cash + crops + upgrades + properties.
int maxDebtRaisableCash(GameState state, GameConfig config, String playerId) {
  final player = _findPlayer(state, playerId);
  return player.money +
      maxDistressCropCash(state, config, player) +
      maxUpgradeLiquidationCash(state, config, playerId) +
      totalPropertyLiquidationCash(state, config, playerId);
}

/// Case 3 check: true when cash plus bank-sale value of properties covers [debtAmount].
bool canAvoidBankruptcyBySellingProperties(
  GameState state,
  GameConfig config,
  String playerId,
  int debtAmount,
) {
  final player = _findPlayer(state, playerId);
  var sumSales = 0;
  for (var i = 0; i < state.tiles.length; i++) {
    if (state.tiles[i].ownerId == playerId) {
      sumSales += tileBankSaleValue(state, config, i);
    }
  }
  return player.money + sumSales >= debtAmount;
}

/// True when [playerId] can reach [debtAmount] by any combination of Steps 1–3.
bool canEverPayDebt(
  GameState state,
  GameConfig config,
  String playerId,
  int debtAmount,
) =>
    maxDebtRaisableCash(state, config, playerId) >= debtAmount;

/// Deterministic Case 3 selection: lowest bank-sale price first, stopping once [targetAmount] is covered.
List<int> autoSelectPropertiesForDebt(
  GameState state,
  GameConfig config,
  String playerId,
  int targetAmount,
) {
  final player = _findPlayer(state, playerId);
  if (player.money >= targetAmount) return const [];
  final candidates = <({int index, int value})>[
    for (var i = 0; i < state.tiles.length; i++)
      if (state.tiles[i].ownerId == playerId)
        (index: i, value: tileBankSaleValue(state, config, i)),
  ].where((c) => c.value > 0).toList()
    ..sort((a, b) {
      final byVal = a.value.compareTo(b.value);
      return byVal != 0 ? byVal : a.index.compareTo(b.index);
    });

  final chosen = <int>[];
  var cash = player.money;
  for (final c in candidates) {
    if (cash >= targetAmount) break;
    chosen.add(c.index);
    cash += c.value;
  }
  return List<int>.unmodifiable(chosen);
}

/// Highest single landing charge or levy [playerId] currently faces on the board.
int maxOpponentLandingThreat(
  GameState state,
  GameConfig config,
  String playerId,
) {
  var maxThreat = 0;
  var farmsOwned = 0;
  var upgradesOwned = 0;

  for (var i = 0; i < state.tiles.length; i++) {
    final def = config.tiles[i];
    final tile = state.tiles[i];
    if (tile.ownerId == playerId && def.type == TileType.farm) {
      farmsOwned++;
      if (tile.upgrades.contains(UpgradeType.soil)) upgradesOwned++;
      if (tile.upgrades.contains(UpgradeType.irrigation)) upgradesOwned++;
      if (tile.upgrades.contains(UpgradeType.conservatory)) {
        upgradesOwned += 1 + config.rules.maxGreenhousesPerFarm;
      } else {
        upgradesOwned += tile.greenhouseCount;
      }
    }
    if (tile.ownerId == null || tile.ownerId == playerId || tile.isMortgaged) {
      continue;
    }
    final charge = calculateTileToll(state, config, def, tile.ownerId!);
    if (charge > maxThreat) maxThreat = charge;
  }

  final hasLevyTile = config.tiles.any((t) => t.type == TileType.levy);
  if (hasLevyTile && farmsOwned > 0) {
    final levyCharge = farmsOwned * config.rules.levyPerFarm +
        upgradesOwned * config.rules.levyPerUpgrade;
    if (levyCharge > maxThreat) maxThreat = levyCharge;
  }
  return maxThreat;
}

/// True when active [playerId] is in debt resolution or holds less cash than the worst immediate board charge.
bool isNearInsolvency(GameState state, GameConfig config, String playerId) {
  final player = _findPlayer(state, playerId);
  if (player.role != PlayerRole.active) return false;
  if (state.phase == TurnPhase.resolvingDebt &&
      state.pendingDebt?.debtorId == playerId) {
    return true;
  }
  final threat = maxOpponentLandingThreat(state, config, playerId);
  return threat > 0 && player.money < threat;
}

GameState _handleSellUpgradeForPlayer(
  GameState state,
  String playerId,
  int tileIndex,
  UpgradeType upgrade,
  GameConfig config,
) {
  final player = _findPlayer(state, playerId);
  final tileState = state.tiles[tileIndex];
  final currentGreenhouses = tileState.greenhouseCount;
  final refund = config.upgradeCostFor(tileIndex, upgrade) ~/ 2;
  final updatedPlayer = player.copyWith(money: player.money + refund);
  late final Set<UpgradeType> remainingUpgrades;
  late final int nextGreenhouses;

  if (upgrade == UpgradeType.conservatory) {
    final availableGh = bankGreenhousesRemaining(state, config);
    final restoredGh = availableGh >= config.rules.maxGreenhousesPerFarm
        ? config.rules.maxGreenhousesPerFarm
        : availableGh;
    nextGreenhouses = restoredGh;
    remainingUpgrades = Set<UpgradeType>.unmodifiable({
      for (final u in tileState.upgrades)
        if (u != UpgradeType.conservatory) u,
      if (restoredGh > 0) UpgradeType.greenhouse,
    });
  } else if (upgrade == UpgradeType.greenhouse) {
    nextGreenhouses = currentGreenhouses - 1;
    remainingUpgrades = nextGreenhouses == 0
        ? Set<UpgradeType>.unmodifiable(
            tileState.upgrades.where((u) => u != UpgradeType.greenhouse),
          )
        : tileState.upgrades;
  } else {
    nextGreenhouses = currentGreenhouses;
    remainingUpgrades = Set<UpgradeType>.unmodifiable(
      tileState.upgrades.where((u) => u != upgrade),
    );
  }

  final updatedTile = tileState.copyWith(
    upgrades: remainingUpgrades,
    greenhouseCount: nextGreenhouses,
  );
  return _replaceTile(_replacePlayer(state, updatedPlayer), updatedTile);
}

GameState _handleSellPropertyToBank(
  GameState state,
  int tileIndex,
  GameConfig config,
) {
  if (state.phase != TurnPhase.resolvingDebt || state.pendingDebt == null) {
    throw const RuleViolationException(
      'Selling properties to the bank is only allowed while resolving a debt.',
    );
  }
  _validateTileIndex(tileIndex, config);
  final debt = state.pendingDebt!;
  final debtor = _findPlayer(state, debt.debtorId);
  if (debtor.money >= debt.amount) {
    throw const RuleViolationException(
      'Cash already covers the debt; pay the debt instead of selling more properties.',
    );
  }
  final tileDef = config.tiles[tileIndex];
  final tileState = state.tiles[tileIndex];
  if (!tileDef.isOwnable) {
    throw RuleViolationException('${tileDef.name} cannot be sold to the bank.');
  }
  if (tileState.ownerId != debtor.id) {
    throw RuleViolationException('Debtor does not own ${tileDef.name}.');
  }
  final proceeds = tileBankSaleValue(state, config, tileIndex);
  if (proceeds <= 0) {
    throw RuleViolationException(
      '${tileDef.name} has \$0 net bank sale value (already mortgaged).',
    );
  }

  final completeBefore = _completeFarmRegionsOwned(state, config, debtor.id);
  final updatedDebtor = debtor.copyWith(
    money: debtor.money + proceeds,
    plantings: List<PlantedCrop>.unmodifiable([
      for (final p in debtor.plantings)
        if (p.tileIndex != tileIndex) p,
    ]),
  );
  var nextState = _replacePlayer(state, updatedDebtor);
  nextState = _replaceTile(
    nextState,
    tileState.copyWith(
      clearOwner: true,
      isMortgaged: false,
      upgrades: const {},
      greenhouseCount: 0,
    ),
  );
  return _stripUpgradesFromBrokenRegions(
    nextState,
    config,
    debtor.id,
    completeBefore,
  );
}

GameState _handleAutoResolveDebt(GameState state, GameConfig config) {
  if (state.phase != TurnPhase.resolvingDebt || state.pendingDebt == null) {
    throw const RuleViolationException(
      'Auto-resolve is only allowed while resolving a debt.',
    );
  }
  var nextState = state;
  final debt = nextState.pendingDebt!;

  if (_findPlayer(nextState, debt.debtorId).money >= debt.amount) {
    return _handlePayDebt(nextState, config);
  }

  // Case 3: sell only as many properties to the bank (lowest bank price first) as needed.
  if (canAvoidBankruptcyBySellingProperties(
    nextState,
    config,
    debt.debtorId,
    debt.amount,
  )) {
    final toSell = autoSelectPropertiesForDebt(
      nextState,
      config,
      debt.debtorId,
      debt.amount,
    );
    for (final tileIdx in toSell) {
      if (_findPlayer(nextState, debt.debtorId).money >= debt.amount) break;
      nextState = _handleSellPropertyToBank(nextState, tileIdx, config);
    }
    return _handlePayDebt(nextState, config);
  }

  // Step 1 + 3 combined: liquidate upgrades, emergency crops, then lowest-value properties if solvable.
  if (canEverPayDebt(nextState, config, debt.debtorId, debt.amount)) {
    while (_findPlayer(nextState, debt.debtorId).money < debt.amount) {
      final debtor = _findPlayer(nextState, debt.debtorId);
      final sellableUpgrades = [
        for (final t in nextState.tiles)
          if (t.ownerId == debtor.id &&
              t.upgrades.isNotEmpty &&
              canSellUpgradeEvenly(nextState, config, t.index))
            t,
      ];
      if (sellableUpgrades.isNotEmpty) {
        sellableUpgrades.sort(
          (a, b) => upgradeTierRank(b, config).compareTo(upgradeTierRank(a, config)),
        );
        final target = sellableUpgrades.first;
        final up = target.upgrades.contains(UpgradeType.conservatory)
            ? UpgradeType.conservatory
            : (target.upgrades.contains(UpgradeType.greenhouse)
                ? UpgradeType.greenhouse
                : (target.upgrades.contains(UpgradeType.irrigation)
                    ? UpgradeType.irrigation
                    : UpgradeType.soil));
        nextState = _handleSellUpgrade(nextState, target.index, up, config);
        continue;
      }
      if (debtor.storage.isNotEmpty) {
        nextState = _handleEmergencySellCrop(
          nextState,
          debtor.storage.first.cropId,
          1,
          config,
        );
        continue;
      }
      final candidates = autoSelectPropertiesForDebt(
        nextState,
        config,
        debtor.id,
        debt.amount,
      );
      if (candidates.isNotEmpty) {
        nextState = _handleSellPropertyToBank(nextState, candidates.first, config);
        continue;
      }
      final mortgageable = [
        for (final t in nextState.tiles)
          if (t.ownerId == debtor.id && !t.isMortgaged && t.upgrades.isEmpty)
            t.index,
      ];
      if (mortgageable.isNotEmpty) {
        mortgageable.sort(
          (a, b) => tileMortgageLoanValue(config, a)
              .compareTo(tileMortgageLoanValue(config, b)),
        );
        nextState = _handleMortgageTile(nextState, mortgageable.first, config);
        continue;
      }
      break;
    }
    if (_findPlayer(nextState, debt.debtorId).money >= debt.amount) {
      return _handlePayDebt(nextState, config);
    }
  }

  return _handleDeclareBankruptcy(nextState, config);
}

GameState _handleDeclareBankruptcy(GameState state, GameConfig config) {
  if (state.phase != TurnPhase.resolvingDebt || state.pendingDebt == null) {
    throw const RuleViolationException(
      'Cannot declare bankruptcy outside debt resolution.',
    );
  }
  final debt = state.pendingDebt!;
  final debtor = _findPlayer(state, debt.debtorId);
  if (debtor.money >= debt.amount) {
    throw const RuleViolationException(
      'Cannot declare bankruptcy when you have enough cash to pay the debt.',
    );
  }
  if (canEverPayDebt(state, config, debtor.id, debt.amount)) {
    throw const RuleViolationException(
      'Cannot declare bankruptcy when crops, upgrades, or bank-sellable properties can cover the debt.',
    );
  }

  if (state.mode == GameMode.coop) {
    return state.copyWith(
      phase: TurnPhase.gameOver,
      clearPendingDebt: true,
      clearAuction: true,
      pendingAuctionTiles: const [],
      advanceTurnAfterAuction: false,
      canRollAgain: false,
      outcome: const GameOutcome(
        coopWon: false,
        reason: 'coopDebtFailed',
      ),
    );
  }

  final debtorTiles = [
    for (final t in state.tiles)
      if (t.ownerId == debtor.id) t.index,
  ];

  final eliminatedDebtor = debtor.copyWith(
    money: 0,
    role: PlayerRole.weather,
    inCustomsHold: false,
    customsHoldTries: 0,
    doublesStreak: 0,
    getOutCards: 0,
    tempStorageCapacity: 0,
    nextHarvestYieldDelta: 0,
    nextPlantCostDelta: 0,
    plantings: const [],
    storage: const [],
  );

  var nextState = _replacePlayer(state, eliminatedDebtor).copyWith(
    clearPendingDebt: true,
    canRollAgain: false,
  );

  if (debt.creditorId != null) {
    final creditor = _findPlayer(nextState, debt.creditorId!);
    nextState = _replacePlayer(
      nextState,
      creditor.copyWith(
        money: creditor.money + debtor.money,
        getOutCards: creditor.getOutCards + debtor.getOutCards,
      ),
    );
    for (final idx in debtorTiles) {
      nextState = _replaceTile(
        nextState,
        nextState.tiles[idx].copyWith(ownerId: creditor.id),
      );
    }

    final winChecked = _checkCompetitiveSoleSurvivor(nextState);
    if (winChecked != null) return winChecked;
    return _advanceToNextTurn(nextState, config);
  }

  // Case 5: Bank debt returns all properties to bank as unowned (no auction).
  for (final idx in debtorTiles) {
    nextState = _replaceTile(
      nextState,
      nextState.tiles[idx].copyWith(
        clearOwner: true,
        isMortgaged: false,
        upgrades: const {},
        greenhouseCount: 0,
      ),
    );
  }

  final winChecked = _checkCompetitiveSoleSurvivor(nextState);
  if (winChecked != null) return winChecked;

  return _advanceToNextTurn(nextState, config);
}

GameState? _checkCompetitiveSoleSurvivor(GameState state) {
  if (state.mode != GameMode.competitive) return null;
  final active = _activePlayers(state);
  if (active.length == 1) {
    return state.copyWith(
      phase: TurnPhase.gameOver,
      clearAuction: true,
      pendingAuctionTiles: const [],
      advanceTurnAfterAuction: false,
      outcome: GameOutcome(
        coopWon: false,
        winnerPlayerId: active.first.id,
        reason: 'lastPlayerSolvent',
      ),
    );
  }
  return null;
}

GameState _checkCoopVictory(GameState state, GameConfig config) {
  if (state.mode != GameMode.coop ||
      state.phase == TurnPhase.gameOver ||
      state.pendingDebt != null) {
    return state;
  }
  final combinedCash = state.players.fold<int>(0, (sum, p) => sum + p.money);
  if (combinedCash >= config.rules.coopWealthTarget) {
    return state.copyWith(
      phase: TurnPhase.gameOver,
      clearAuction: true,
      clearPendingDebt: true,
      clearPendingTrade: true,
      pendingAuctionTiles: const [],
      advanceTurnAfterAuction: false,
      canRollAgain: false,
      outcome: const GameOutcome(
        coopWon: true,
        reason: 'coopWealthTargetReached',
      ),
    );
  }
  return state;
}

// -------------------------------------------------------- weather & disasters

GameState _handleTriggerWeatherDisaster(GameState state, GameConfig config) {
  if (state.phase != TurnPhase.weatherTurn) {
    throw RuleViolationException(
      'Cannot trigger weather disaster during phase ${state.phase.name}.',
    );
  }
  final afterDisaster = _drawAndApplyDisasterCard(state, config);
  final current = _currentPlayer(afterDisaster);
  if (current.role == PlayerRole.weather) {
    return _advanceToNextTurn(afterDisaster, config);
  }
  // Co-op round disaster resolved; active player can now roll.
  return afterDisaster.copyWith(phase: TurnPhase.awaitingRoll);
}

GameState _drawAndApplyDisasterCard(GameState state, GameConfig config) {
  if (state.disasterDeck.isEmpty && state.disasterDiscard.isEmpty) {
    return state;
  }

  var deck = state.disasterDeck;
  var discard = state.disasterDiscard;
  var counter = state.rngCounter;

  if (deck.isEmpty) {
    final (reshuffled, nextCounter) =
        SeededRng.shuffle(state.seed, counter, discard);
    deck = reshuffled;
    discard = const [];
    counter = nextCounter;
  }

  final cardId = deck.first;
  final remainingDeck = List<String>.unmodifiable(deck.sublist(1));
  final nextDiscard = List<String>.unmodifiable([...discard, cardId]);
  final card = config.disasterCardsById[cardId]!;

  var nextState = state.copyWith(
    rngCounter: counter,
    disasterDeck: remainingDeck,
    disasterDiscard: nextDiscard,
    lastDisasterCardId: cardId,
  );

  final escalation = state.mode == GameMode.coop
      ? (state.year - 1) * config.rules.coopDisasterEscalationPerYear
      : 0;
  final baseSeverity = card.severity + escalation;

  for (var i = 0; i < config.tiles.length; i++) {
    final def = config.tiles[i];
    final targeted = card.targetTiles.contains(i) ||
        card.targetRegions.contains(def.region);
    if (!targeted) continue;

    final tileState = nextState.tiles[i];
    final ownerId = tileState.ownerId;
    if (ownerId == null) continue; // unowned tiles are unaffected

    var effectiveSeverity = baseSeverity;
    if (tileState.upgrades.contains(UpgradeType.irrigation)) {
      effectiveSeverity -= 1;
    }
    final buildingLevel = _effectiveUpgradeLevel(tileState, config);
    if (effectiveSeverity > 0 && buildingLevel > 0) {
      final rawPct = buildingLevel * config.rules.greenhouseMitigationPercent;
      final cappedPct = rawPct > 100 ? 100 : rawPct;
      effectiveSeverity =
          (effectiveSeverity * (100 - cappedPct) + 99) ~/ 100;
    }
    if (effectiveSeverity <= 0) continue;

    final effectiveEffect =
        (card.effectKind == DisasterEffectKind.destroyGrowingCrops &&
                buildingLevel > 0)
            ? DisasterEffectKind.reduceYield
            : card.effectKind;

    final owner = _findPlayer(nextState, ownerId);
    switch (effectiveEffect) {
      case DisasterEffectKind.destroyGrowingCrops:
        final updatedPlantings = List<PlantedCrop>.unmodifiable([
          for (final p in owner.plantings)
            if (p.tileIndex != i) p,
        ]);
        if (updatedPlantings.length != owner.plantings.length) {
          nextState = _replacePlayer(
            nextState,
            owner.copyWith(plantings: updatedPlantings),
          );
        }

      case DisasterEffectKind.reduceYield:
        final updatedPlantings = List<PlantedCrop>.unmodifiable([
          for (final p in owner.plantings)
            if (p.tileIndex == i)
              p.copyWith(
                seasonsGrown: (p.seasonsGrown - effectiveSeverity) < 0
                    ? 0
                    : p.seasonsGrown - effectiveSeverity,
              )
            else
              p,
        ]);
        nextState = _replacePlayer(
          nextState,
          owner.copyWith(plantings: updatedPlantings),
        );

      case DisasterEffectKind.damageStorage:
        final remainingStorage =
            _removeOldestBatchesFromStorage(owner.storage, effectiveSeverity);
        nextState = _replacePlayer(
          nextState,
          owner.copyWith(storage: remainingStorage),
        );
    }
  }

  return nextState;
}

List<CropLot> _removeOldestBatchesFromStorage(
  List<CropLot> storage,
  int count,
) {
  if (count <= 0 || storage.isEmpty) return storage;
  final order = [for (var i = 0; i < storage.length; i++) i]..sort((a, b) {
      final ageCmp =
          storage[b].ageInSeasons.compareTo(storage[a].ageInSeasons);
      return ageCmp != 0 ? ageCmp : a.compareTo(b);
    });

  final updatedLots = List<CropLot?>.from(storage);
  var toRemove = count;
  for (final idx in order) {
    if (toRemove == 0) break;
    final lot = updatedLots[idx]!;
    if (lot.batches <= toRemove) {
      toRemove -= lot.batches;
      updatedLots[idx] = null;
    } else {
      updatedLots[idx] = lot.copyWith(batches: lot.batches - toRemove);
      toRemove = 0;
    }
  }
  return List<CropLot>.unmodifiable([
    for (final lot in updatedLots)
      if (lot != null) lot,
  ]);
}

// ------------------------------------------------------------------ end turn

GameState _handleEndTurn(GameState state, GameConfig config) {
  if (state.phase != TurnPhase.postRoll) {
    throw RuleViolationException(
      'Cannot end turn during phase ${state.phase.name}.',
    );
  }
  if (state.canRollAgain) {
    throw const RuleViolationException(
      'Must roll again after rolling doubles.',
    );
  }
  return _advanceToNextTurn(state, config);
}

GameState _advanceToNextTurn(GameState state, GameConfig config) {
  if (_activePlayers(state).isEmpty) {
    throw const RuleViolationException('No active players remain.');
  }
  final currentIndex =
      state.players.indexWhere((p) => p.id == state.currentPlayerId);
  final nextIndex = (currentIndex + 1) % state.players.length;
  final nextPlayer = state.players[nextIndex];

  final endingPlayer = _currentPlayer(state).copyWith(doublesStreak: 0);
  var nextState = _replacePlayer(state, endingPlayer).copyWith(
    currentPlayerId: nextPlayer.id,
    canRollAgain: false,
    tradeAttemptedThisTurn: false,
    clearLastRoll: true,
  );

  var coopRoundDisasterDue = false;
  if (nextIndex <= currentIndex) {
    final newRound = nextState.roundNumber + 1;
    nextState = nextState.copyWith(roundNumber: newRound);
    if (config.rules.seasonAdvanceRule == SeasonAdvanceRule.everyRound) {
      nextState = _advanceSeason(nextState, config);
    } else if (config.rules.seasonAdvanceRule ==
            SeasonAdvanceRule.everyNRounds &&
        (newRound - 1) % config.rules.seasonsEveryNRounds == 0) {
      nextState = _advanceSeason(nextState, config);
    }
    if (nextState.mode == GameMode.coop &&
        config.rules.coopAutoDisasterEveryNRounds > 0 &&
        (newRound - 1) % config.rules.coopAutoDisasterEveryNRounds == 0) {
      coopRoundDisasterDue = true;
    }
  }

  final nextPhase =
      (nextPlayer.role == PlayerRole.weather || coopRoundDisasterDue)
          ? TurnPhase.weatherTurn
          : TurnPhase.awaitingRoll;

  return nextState.copyWith(phase: nextPhase);
}

// ------------------------------------------------------------------- helpers

/// Number of Greenhouses currently placed across all farm tiles.
int bankGreenhousesUsed(GameState state) {
  var used = 0;
  for (final t in state.tiles) {
    used += _effectiveGreenhouses(t);
  }
  return used;
}

/// Number of Greenhouses remaining in the bank pool (or 9999 if uncapped).
int bankGreenhousesRemaining(GameState state, GameConfig config) {
  final cap = config.rules.maxBankGreenhouses;
  if (cap <= 0) return 9999;
  final rem = cap - bankGreenhousesUsed(state);
  return rem < 0 ? 0 : rem;
}

/// Number of Export Conservatories currently placed across all farm tiles.
int bankConservatoriesUsed(GameState state) {
  var used = 0;
  for (final t in state.tiles) {
    if (t.upgrades.contains(UpgradeType.conservatory)) used++;
  }
  return used;
}

/// Number of Export Conservatories remaining in the bank pool (or 9999 if uncapped).
int bankConservatoriesRemaining(GameState state, GameConfig config) {
  final cap = config.rules.maxBankConservatories;
  if (cap <= 0) return 9999;
  final rem = cap - bankConservatoriesUsed(state);
  return rem < 0 ? 0 : rem;
}

int _effectiveGreenhouses(TileState tile) {
  if (tile.upgrades.contains(UpgradeType.conservatory)) return 0;
  if (tile.greenhouseCount > 0) return tile.greenhouseCount;
  return tile.upgrades.contains(UpgradeType.greenhouse) ? 1 : 0;
}

int _effectiveUpgradeLevel(TileState tile, GameConfig config) {
  if (tile.upgrades.contains(UpgradeType.conservatory)) {
    return config.rules.maxGreenhousesPerFarm + 1;
  }
  return _effectiveGreenhouses(tile);
}

<<<<<<< HEAD
/// Monotonic upgrade tier (0 = un-upgraded, 1 = soil, 2 = irrigation,
/// 3..(2+maxGH) = greenhouses, 3+maxGH = conservatory).
int farmUpgradeLevel(TileState tile, GameConfig config) {
=======
/// Normalized upgrade tier rank on a farm across all upgrade levels:
/// 0 = none, 1 = soil, 2 = irrigation, 3..(2+maxGH) = greenhouses 1..maxGH,
/// (3+maxGH) = conservatory.
int upgradeTierRank(TileState tile, GameConfig config) {
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
  if (tile.upgrades.contains(UpgradeType.conservatory)) {
    return 3 + config.rules.maxGreenhousesPerFarm;
  }
  final gh = _effectiveGreenhouses(tile);
  if (gh > 0) return 2 + gh;
  if (tile.upgrades.contains(UpgradeType.irrigation)) return 2;
  if (tile.upgrades.contains(UpgradeType.soil)) return 1;
  return 0;
}

<<<<<<< HEAD
/// Returns true when [tileIndex] is at the minimum upgrade level in its color
/// group, so buying one upgrade keeps all farms within 1 level of each other.
bool canBuildUpgradeEvenly(
  GameState state,
  GameConfig config,
  int tileIndex,
) {
  final groupId = config.tiles[tileIndex].effectiveColorGroup;
  if (groupId == null) return true;
  final current = farmUpgradeLevel(state.tiles[tileIndex], config);
  for (var i = 0; i < config.tiles.length; i++) {
    final def = config.tiles[i];
    if (def.type == TileType.farm && def.effectiveColorGroup == groupId) {
      if (farmUpgradeLevel(state.tiles[i], config) < current) {
=======
/// Whether [tileIndex] is at the lowest upgrade tier rank in its color group,
/// allowing the next upgrade step without violating the even-building rule.
bool canBuildUpgradeEvenly(GameState state, GameConfig config, int tileIndex) {
  final def = config.tiles[tileIndex];
  final gid = def.effectiveColorGroup;
  if (def.type != TileType.farm || gid == null) return false;
  final myRank = upgradeTierRank(state.tiles[tileIndex], config);
  for (var i = 0; i < config.tiles.length; i++) {
    final siblingDef = config.tiles[i];
    if (siblingDef.type == TileType.farm && siblingDef.effectiveColorGroup == gid) {
      if (upgradeTierRank(state.tiles[i], config) < myRank) {
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
        return false;
      }
    }
  }
  return true;
}

<<<<<<< HEAD
/// Returns true when [tileIndex] is at the maximum upgrade level in its color
/// group, so selling one upgrade keeps all farms within 1 level of each other.
bool canSellUpgradeEvenly(
  GameState state,
  GameConfig config,
  int tileIndex,
) {
  final groupId = config.tiles[tileIndex].effectiveColorGroup;
  if (groupId == null) return true;
  final current = farmUpgradeLevel(state.tiles[tileIndex], config);
  for (var i = 0; i < config.tiles.length; i++) {
    final def = config.tiles[i];
    if (def.type == TileType.farm && def.effectiveColorGroup == groupId) {
      if (farmUpgradeLevel(state.tiles[i], config) > current) {
=======
/// Whether [tileIndex] is at the highest upgrade tier rank in its color group,
/// allowing an upgrade sell-back without violating the even-selling rule.
bool canSellUpgradeEvenly(GameState state, GameConfig config, int tileIndex) {
  final def = config.tiles[tileIndex];
  final gid = def.effectiveColorGroup;
  if (def.type != TileType.farm || gid == null) return false;
  final myRank = upgradeTierRank(state.tiles[tileIndex], config);
  if (myRank <= 0) return false;
  for (var i = 0; i < config.tiles.length; i++) {
    final siblingDef = config.tiles[i];
    if (siblingDef.type == TileType.farm && siblingDef.effectiveColorGroup == gid) {
      if (upgradeTierRank(state.tiles[i], config) > myRank) {
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
        return false;
      }
    }
  }
  return true;
}

<<<<<<< HEAD
=======
/// Effective planting cost for [player] planting [crop], including any active
/// planting-cost event modifier (clamped at 0).
int effectivePlantCost(CropDef crop, Player player) {
  final adjusted = crop.plantCost + player.nextPlantCostDelta;
  return adjusted < 0 ? 0 : adjusted;
}

/// Expected harvest yield in batches for [player] harvesting [tileIndex],
/// combining base (1), full color group (+1), soil (+1), greenhouse bonus,
/// and any active next-harvest yield event modifier (clamped to at least 1).
int expectedHarvestYield(
  GameState state,
  GameConfig config,
  int tileIndex,
  Player player,
) {
  final tileDef = config.tiles[tileIndex];
  final tileState = state.tiles[tileIndex];
  final regionBonus = _hasActiveRegionBonus(
    state,
    config,
    player.id,
    tileDef.effectiveColorGroup,
  )
      ? 1
      : 0;
  final soilBonus = tileState.upgrades.contains(UpgradeType.soil) ? 1 : 0;
  final buildingLevel = _effectiveUpgradeLevel(tileState, config);
  final greenhouseBonus =
      buildingLevel * config.rules.greenhouseHarvestBonusBatches;
  final total = 1 +
      regionBonus +
      soilBonus +
      greenhouseBonus +
      player.nextHarvestYieldDelta;
  return total < 1 ? 1 : total;
}

>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
void _validateTileIndex(int tileIndex, GameConfig config) {
  if (tileIndex < 0 || tileIndex >= config.tiles.length) {
    throw RuleViolationException('Invalid tile index $tileIndex.');
  }
}

List<CropLot> _consumeFifoCrop(
  List<CropLot> storage,
  String cropId,
  int batches,
) {
  final matchingIndices = <int>[
    for (var i = 0; i < storage.length; i++)
      if (storage[i].cropId == cropId) i,
  ]..sort((a, b) {
      final ageCmp =
          storage[b].ageInSeasons.compareTo(storage[a].ageInSeasons);
      return ageCmp != 0 ? ageCmp : a.compareTo(b);
    });

  final updatedLots = List<CropLot?>.from(storage);
  var toConsume = batches;
  for (final idx in matchingIndices) {
    if (toConsume == 0) break;
    final lot = updatedLots[idx]!;
    if (lot.batches <= toConsume) {
      toConsume -= lot.batches;
      updatedLots[idx] = null;
    } else {
      updatedLots[idx] = lot.copyWith(batches: lot.batches - toConsume);
      toConsume = 0;
    }
  }
  return List<CropLot>.unmodifiable([
    for (final lot in updatedLots)
      if (lot != null) lot,
  ]);
}

int _calculateLevy(GameState state, GameConfig config, String playerId) {
  var farms = 0;
  var upgrades = 0;
  for (var i = 0; i < config.tiles.length; i++) {
    if (config.tiles[i].type == TileType.farm &&
        state.tiles[i].ownerId == playerId) {
      farms++;
      final t = state.tiles[i];
      final nonBuilding = t.upgrades
          .where((u) =>
              u != UpgradeType.greenhouse && u != UpgradeType.conservatory)
          .length;
      upgrades += nonBuilding + _effectiveUpgradeLevel(t, config);
    }
  }
  return farms * config.rules.levyPerFarm +
      upgrades * config.rules.levyPerUpgrade;
}

/// Computes the landing toll / rent owed when a non-owner lands on an
/// unmortgaged ownable tile.
int calculateTileToll(
  GameState state,
  GameConfig config,
  TileDef tileDef,
  String ownerId,
) {
  switch (tileDef.type) {
    case TileType.farm:
      final schedule = config.farmRentSchedule(tileDef.index);
      if (schedule == null) return 0;
      final tileState = state.tiles[tileDef.index];
      final hasFullSet = _hasActiveRegionBonus(
        state,
        config,
        ownerId,
        tileDef.effectiveColorGroup,
      );
      if (!hasFullSet) return schedule.base;
      if (tileState.upgrades.contains(UpgradeType.conservatory) &&
          schedule.conservatory != null) {
        return schedule.conservatory!;
      }
      final gh = _effectiveGreenhouses(tileState);
      if (gh > 0 && schedule.greenhouses.isNotEmpty) {
        return schedule
            .greenhouses[(gh - 1).clamp(0, schedule.greenhouses.length - 1)];
      }
      if (tileState.upgrades.contains(UpgradeType.irrigation)) {
        return schedule.irrigation;
      }
      if (tileState.upgrades.contains(UpgradeType.soil)) {
        return schedule.soil;
      }
      return schedule.fullSet;
    case TileType.depot:
    case TileType.marketStall:
      return tileDef.fee ?? 0;
    case TileType.route:
      final owned =
          _countOwnedUnmortgagedTiles(state, config, ownerId, TileType.route);
      if (owned <= 0) return 0;
      final baseFee = tileDef.fee ?? 0;
      if (config.rules.exponentialRouteTolls) {
        return baseFee * (1 << (owned - 1));
      }
      return baseFee * owned;
    default:
      return 0;
  }
}

int _countOwnedUnmortgagedTiles(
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

int _permanentStorageCapacity(
  GameState state,
  GameConfig config,
  String playerId,
) {
  final ownedDepots = _countOwnedUnmortgagedTiles(
    state,
    config,
    playerId,
    TileType.depot,
  );
  return config.rules.baseStorageCapacity +
      ownedDepots * config.rules.depotCapacity;
}

int _usedStorage(Player player) =>
    player.storage.fold<int>(0, (sum, lot) => sum + lot.batches);

int _freeStorageCapacity(
  GameState state,
  GameConfig config,
  Player player,
) {
  final total = _permanentStorageCapacity(state, config, player.id) +
      player.tempStorageCapacity;
  final free = total - _usedStorage(player);
  return free < 0 ? 0 : free;
}

bool _hasActiveRegionBonus(
  GameState state,
  GameConfig config,
  String playerId,
  int? groupId,
) {
  if (groupId == null) return false;
  var farmCount = 0;
  for (var i = 0; i < config.tiles.length; i++) {
    final def = config.tiles[i];
    if (def.effectiveColorGroup == groupId && def.type == TileType.farm) {
      farmCount++;
      if (state.tiles[i].ownerId != playerId || state.tiles[i].isMortgaged) {
        return false;
      }
    }
  }
  return farmCount > 0;
}

Set<int> _completeFarmRegionsOwned(
  GameState state,
  GameConfig config,
  String playerId,
) {
  final groupIds = <int>{};
  for (final def in config.tiles) {
    final gid = def.effectiveColorGroup;
    if (def.type == TileType.farm && gid != null) {
      groupIds.add(gid);
    }
  }
  final result = <int>{};
  for (final gid in groupIds) {
    var farmCount = 0;
    var ownsAll = true;
    for (var i = 0; i < config.tiles.length; i++) {
      final def = config.tiles[i];
      if (def.effectiveColorGroup == gid && def.type == TileType.farm) {
        farmCount++;
        if (state.tiles[i].ownerId != playerId) {
          ownsAll = false;
          break;
        }
      }
    }
    if (farmCount > 0 && ownsAll) {
      result.add(gid);
    }
  }
  return result;
}

GameState _stripUpgradesFromBrokenRegions(
  GameState state,
  GameConfig config,
  String playerId,
  Set<int> previouslyCompleteRegions,
) {
  if (previouslyCompleteRegions.isEmpty) return state;
  final stillComplete = _completeFarmRegionsOwned(state, config, playerId);
  final broken = previouslyCompleteRegions.difference(stillComplete);
  if (broken.isEmpty) return state;

  var nextState = state;
  for (var i = 0; i < config.tiles.length; i++) {
    final def = config.tiles[i];
    final tile = nextState.tiles[i];
    if (def.type == TileType.farm &&
        broken.contains(def.effectiveColorGroup) &&
        tile.ownerId == playerId &&
        tile.upgrades.isNotEmpty) {
      nextState = _replaceTile(
        nextState,
        tile.copyWith(upgrades: const {}, greenhouseCount: 0),
      );
    }
  }
  return nextState;
}

Player _currentPlayer(GameState state) =>
    _findPlayer(state, state.currentPlayerId);

Player _findPlayer(GameState state, String id) => state.players.firstWhere(
      (p) => p.id == id,
      orElse: () => throw RuleViolationException('Unknown player "$id".'),
    );

List<Player> _activePlayers(GameState state) =>
    state.players.where((p) => p.role == PlayerRole.active).toList();

String? _nextActivePlayerIdAfter(GameState state, String playerId) {
  final start = state.players.indexWhere((p) => p.id == playerId);
  for (var offset = 1; offset <= state.players.length; offset++) {
    final candidate = state.players[(start + offset) % state.players.length];
    if (candidate.role == PlayerRole.active) {
      return candidate.id;
    }
  }
  return null;
}

String _nextAuctionBidder(
  GameState state, {
  required String afterPlayerId,
  required Set<String> passed,
}) {
  final start = state.players.indexWhere((p) => p.id == afterPlayerId);
  for (var offset = 1; offset <= state.players.length; offset++) {
    final candidate = state.players[(start + offset) % state.players.length];
    if (candidate.role == PlayerRole.active && !passed.contains(candidate.id)) {
      return candidate.id;
    }
  }
  throw const RuleViolationException('No eligible auction bidders remain.');
}

GameState _replacePlayer(GameState state, Player updated) {
  return state.copyWith(
    players: List<Player>.unmodifiable([
      for (final p in state.players)
        if (p.id == updated.id) updated else p,
    ]),
  );
}

GameState _replaceTile(GameState state, TileState updated) {
  return state.copyWith(
    tiles: List<TileState>.unmodifiable([
      for (final t in state.tiles)
        if (t.index == updated.index) updated else t,
    ]),
  );
}

int _findTileIndex(GameConfig config, TileType type) {
  for (final t in config.tiles) {
    if (t.type == type) return t.index;
  }
  throw RuleViolationException('Board has no ${type.name} tile.');
}

GameState _advanceSeason(GameState state, GameConfig config) {
  final nextOrdinal = (state.season.index + 1) % Season.values.length;
  final wrapped = nextOrdinal == 0;
  final nextSeason = Season.values[nextOrdinal];

  final updatedPlayers = <Player>[];
  for (final p in state.players) {
    final agedPlantings = List<PlantedCrop>.unmodifiable([
      for (final planted in p.plantings)
        planted.copyWith(seasonsGrown: planted.seasonsGrown + 1),
    ]);

    final survivingLots = <CropLot>[];
    for (final lot in p.storage) {
      final newAge = lot.ageInSeasons + 1;
      final shelfLife = config.cropsById[lot.cropId]!.shelfLifeSeasons;
      if (newAge <= shelfLife) {
        survivingLots.add(lot.copyWith(ageInSeasons: newAge));
      }
    }

    updatedPlayers.add(
      p.copyWith(
        tempStorageCapacity: 0,
        plantings: agedPlantings,
        storage: List<CropLot>.unmodifiable(survivingLots),
      ),
    );
  }

  final updatedPrices = <String, int>{};
  for (final entry in config.cropsById.entries) {
    final cropId = entry.key;
    final crop = entry.value;
    var price = state.market.prices[cropId] ?? crop.basePrice;

    final step = config.rules.marketRecoveryPerSeason;
    if (price < crop.basePrice) {
      final recovered = price + step;
      price = recovered > crop.basePrice ? crop.basePrice : recovered;
    } else if (price > crop.basePrice) {
      final recovered = price - step;
      price = recovered < crop.basePrice ? crop.basePrice : recovered;
    }

    if (nextSeason == Season.harvest) {
      price -= crop.volatility;
    } else if (nextSeason == Season.offSeason) {
      price += crop.volatility;
    }

    updatedPrices[cropId] = price < 1 ? 1 : price;
  }

  final afterSeason = state.copyWith(
    season: nextSeason,
    year: wrapped ? state.year + 1 : state.year,
    players: List<Player>.unmodifiable(updatedPlayers),
    market: MarketState(updatedPrices),
  );

  if (afterSeason.mode == GameMode.coop &&
      config.rules.coopDisasterOnSeasonChange) {
    return _drawAndApplyDisasterCard(afterSeason, config);
  }
  return afterSeason;
}
