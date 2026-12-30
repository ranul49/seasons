import 'enums.dart';

/// Mutable state of a board tile during play.
class TileState {
  final int index;
  final String? ownerId;
  final bool isMortgaged;
  final Set<UpgradeType> upgrades;
  final int greenhouseCount;

  const TileState({
    required this.index,
    this.ownerId,
    this.isMortgaged = false,
    this.upgrades = const {},
    this.greenhouseCount = 0,
  });

  /// Pass `clearOwner: true` to set `ownerId` back to `null` (unowned).
  TileState copyWith({
    String? ownerId,
    bool clearOwner = false,
    bool? isMortgaged,
    Set<UpgradeType>? upgrades,
    int? greenhouseCount,
  }) {
    return TileState(
      index: index,
      ownerId: clearOwner ? null : (ownerId ?? this.ownerId),
      isMortgaged: isMortgaged ?? this.isMortgaged,
      upgrades: upgrades ?? this.upgrades,
      greenhouseCount: greenhouseCount ?? this.greenhouseCount,
    );
  }
}

/// A crop growing on a farm tile.
class PlantedCrop {
  final int tileIndex;
  final String cropId;
  final int seasonsGrown;

  const PlantedCrop({
    required this.tileIndex,
    required this.cropId,
    this.seasonsGrown = 0,
  });

  PlantedCrop copyWith({int? seasonsGrown}) {
    return PlantedCrop(
      tileIndex: tileIndex,
      cropId: cropId,
      seasonsGrown: seasonsGrown ?? this.seasonsGrown,
    );
  }
}

/// Harvested batches held in storage. Spoils when age exceeds shelf life.
class CropLot {
  final String cropId;
  final int batches;
  final int ageInSeasons;

  const CropLot({
    required this.cropId,
    required this.batches,
    this.ageInSeasons = 0,
  });

  CropLot copyWith({int? batches, int? ageInSeasons}) {
    return CropLot(
      cropId: cropId,
      batches: batches ?? this.batches,
      ageInSeasons: ageInSeasons ?? this.ageInSeasons,
    );
  }
}

/// Player state.
class Player {
  final String id;
  final String name;
  final PlayerToken token;
  final int money;
  final int position;
  final PlayerRole role;
  final int startPassCount;
  final int doublesStreak;
  final bool inCustomsHold;
  final int customsHoldTries;
  final int getOutCards;
  final int tempStorageCapacity;
  final int nextHarvestYieldDelta;
  final int nextPlantCostDelta;
  final List<PlantedCrop> plantings;
  final List<CropLot> storage;

  const Player({
    required this.id,
    required this.name,
    this.token = PlayerToken.tractor,
    required this.money,
    this.position = 0,
    this.role = PlayerRole.active,
    this.startPassCount = 0,
    this.doublesStreak = 0,
    this.inCustomsHold = false,
    this.customsHoldTries = 0,
    this.getOutCards = 0,
    this.tempStorageCapacity = 0,
    this.nextHarvestYieldDelta = 0,
    this.nextPlantCostDelta = 0,
    this.plantings = const [],
    this.storage = const [],
  });

  Player copyWith({
    PlayerToken? token,
    int? money,
    int? position,
    PlayerRole? role,
    int? startPassCount,
    int? doublesStreak,
    bool? inCustomsHold,
    int? customsHoldTries,
    int? getOutCards,
    int? tempStorageCapacity,
    int? nextHarvestYieldDelta,
    int? nextPlantCostDelta,
    List<PlantedCrop>? plantings,
    List<CropLot>? storage,
  }) {
    return Player(
      id: id,
      name: name,
      token: token ?? this.token,
      money: money ?? this.money,
      position: position ?? this.position,
      role: role ?? this.role,
      startPassCount: startPassCount ?? this.startPassCount,
      doublesStreak: doublesStreak ?? this.doublesStreak,
      inCustomsHold: inCustomsHold ?? this.inCustomsHold,
      customsHoldTries: customsHoldTries ?? this.customsHoldTries,
      getOutCards: getOutCards ?? this.getOutCards,
      tempStorageCapacity: tempStorageCapacity ?? this.tempStorageCapacity,
      nextHarvestYieldDelta:
          nextHarvestYieldDelta ?? this.nextHarvestYieldDelta,
      nextPlantCostDelta: nextPlantCostDelta ?? this.nextPlantCostDelta,
      plantings: plantings ?? this.plantings,
      storage: storage ?? this.storage,
    );
  }
}

/// Current market prices per crop id.
class MarketState {
  final Map<String, int> prices;

  MarketState(Map<String, int> prices) : prices = Map.unmodifiable(prices);

  MarketState copyWith({Map<String, int>? prices}) =>
      MarketState(prices ?? this.prices);
}

/// Live auction state when a player declines to buy a landed tile.
class AuctionState {
  final int tileIndex;
  final int highestBid;
  final String? highestBidderId;
  final Set<String> passedPlayerIds;
  final String currentBidderId;

  const AuctionState({
    required this.tileIndex,
    this.highestBid = 0,
    this.highestBidderId,
    this.passedPlayerIds = const {},
    required this.currentBidderId,
  });
}

/// Active debt that pauses the turn until paid or the player goes bankrupt.
class PendingDebt {
  final String debtorId;
  final String? creditorId; // null = bank
  final int amount;
  final String reason;

  const PendingDebt({
    required this.debtorId,
    this.creditorId,
    required this.amount,
    required this.reason,
  });
}

/// Proposed player-to-player trade awaiting recipient response.
class PendingTrade {
  final String fromPlayerId;
  final String toPlayerId;
  final List<int> offerTileIndices;
  final List<int> requestTileIndices;
  final int offerMoney;
  final int requestMoney;
  final int offerGetOutCards;
  final int requestGetOutCards;
  final TurnPhase returnPhase;

  const PendingTrade({
    required this.fromPlayerId,
    required this.toPlayerId,
    required this.offerTileIndices,
    required this.requestTileIndices,
    required this.offerMoney,
    required this.requestMoney,
    required this.offerGetOutCards,
    required this.requestGetOutCards,
    required this.returnPhase,
  });
}

/// Outcome recorded when a game ends.
class GameOutcome {
  final bool coopWon;
  final String? winnerPlayerId;
  final String reason;

  const GameOutcome({
    required this.coopWon,
    this.winnerPlayerId,
    required this.reason,
  });
}

/// Outcome of rolling two six-sided dice.
class DiceRoll {
  final int die1;
  final int die2;

  const DiceRoll(this.die1, this.die2);

  int get total => die1 + die2;
  bool get isDoubles => die1 == die2;
}

/// Complete serializable game snapshot.
class GameState {
  final GameMode mode;
  final int seed;
  final int rngCounter;
  final int year;
  final Season season;
  final int roundNumber;
  final int seasonPassEpoch;
  final TurnPhase phase;
  final String currentPlayerId;
  final bool canRollAgain;
  final DiceRoll? lastRoll;
  final List<Player> players;
  final List<TileState> tiles;
  final MarketState market;
  final List<String> eventDeck;
  final List<String> eventDiscard;
  final Map<String, List<String>> eventDecks;
  final Map<String, List<String>> eventDiscards;
  final List<String> disasterDeck;
  final List<String> disasterDiscard;
  final AuctionState? auction;
  final List<int> pendingAuctionTiles;
  final bool advanceTurnAfterAuction;
  final PendingDebt? pendingDebt;
  final PendingTrade? pendingTrade;
  final String? lastDisasterCardId;
  final String? lastEventCardId;
  final int eventDrawSeq;
  final bool tradeAttemptedThisTurn;
  final GameOutcome? outcome;

  const GameState({
    required this.mode,
    required this.seed,
    this.rngCounter = 0,
    this.year = 1,
    this.season = Season.planting,
    this.roundNumber = 1,
    this.seasonPassEpoch = 0,
    this.phase = TurnPhase.awaitingRoll,
    required this.currentPlayerId,
    this.canRollAgain = false,
    this.lastRoll,
    required this.players,
    required this.tiles,
    required this.market,
    required this.eventDeck,
    this.eventDiscard = const [],
    this.eventDecks = const {},
    this.eventDiscards = const {},
    required this.disasterDeck,
    this.disasterDiscard = const [],
    this.auction,
    this.pendingAuctionTiles = const [],
    this.advanceTurnAfterAuction = false,
    this.pendingDebt,
    this.pendingTrade,
    this.lastDisasterCardId,
    this.lastEventCardId,
    this.eventDrawSeq = 0,
    this.tradeAttemptedThisTurn = false,
    this.outcome,
  });

  GameState copyWith({
    int? rngCounter,
    int? year,
    Season? season,
    int? roundNumber,
    int? seasonPassEpoch,
    TurnPhase? phase,
    String? currentPlayerId,
    bool? canRollAgain,
    DiceRoll? lastRoll,
    bool clearLastRoll = false,
    List<Player>? players,
    List<TileState>? tiles,
    MarketState? market,
    List<String>? eventDeck,
    List<String>? eventDiscard,
    Map<String, List<String>>? eventDecks,
    Map<String, List<String>>? eventDiscards,
    List<String>? disasterDeck,
    List<String>? disasterDiscard,
    AuctionState? auction,
    bool clearAuction = false,
    List<int>? pendingAuctionTiles,
    bool? advanceTurnAfterAuction,
    PendingDebt? pendingDebt,
    bool clearPendingDebt = false,
    PendingTrade? pendingTrade,
    bool clearPendingTrade = false,
    String? lastDisasterCardId,
    String? lastEventCardId,
    int? eventDrawSeq,
    bool? tradeAttemptedThisTurn,
    GameOutcome? outcome,
  }) {
    return GameState(
      mode: mode,
      seed: seed,
      rngCounter: rngCounter ?? this.rngCounter,
      year: year ?? this.year,
      season: season ?? this.season,
      roundNumber: roundNumber ?? this.roundNumber,
      seasonPassEpoch: seasonPassEpoch ?? this.seasonPassEpoch,
      phase: phase ?? this.phase,
      currentPlayerId: currentPlayerId ?? this.currentPlayerId,
      canRollAgain: canRollAgain ?? this.canRollAgain,
      lastRoll: clearLastRoll ? null : (lastRoll ?? this.lastRoll),
      players: players ?? this.players,
      tiles: tiles ?? this.tiles,
      market: market ?? this.market,
      eventDeck: eventDeck ?? this.eventDeck,
      eventDiscard: eventDiscard ?? this.eventDiscard,
      eventDecks: eventDecks ?? this.eventDecks,
      eventDiscards: eventDiscards ?? this.eventDiscards,
      disasterDeck: disasterDeck ?? this.disasterDeck,
      disasterDiscard: disasterDiscard ?? this.disasterDiscard,
      auction: clearAuction ? null : (auction ?? this.auction),
      pendingAuctionTiles: pendingAuctionTiles ?? this.pendingAuctionTiles,
      advanceTurnAfterAuction:
          advanceTurnAfterAuction ?? this.advanceTurnAfterAuction,
      pendingDebt: clearPendingDebt ? null : (pendingDebt ?? this.pendingDebt),
      pendingTrade:
          clearPendingTrade ? null : (pendingTrade ?? this.pendingTrade),
      lastDisasterCardId: lastDisasterCardId ?? this.lastDisasterCardId,
      lastEventCardId: lastEventCardId ?? this.lastEventCardId,
      eventDrawSeq: eventDrawSeq ?? this.eventDrawSeq,
      tradeAttemptedThisTurn:
          tradeAttemptedThisTurn ?? this.tradeAttemptedThisTurn,
      outcome: outcome ?? this.outcome,
    );
  }
}
