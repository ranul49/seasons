import 'dart:convert';

import 'actions.dart';
import 'config.dart';
import 'engine.dart';
import 'enums.dart';
import 'state.dart';

/// Serializes any [GameAction] into a JSON-compatible map.
Map<String, dynamic> actionToJson(GameAction action) {
  return switch (action) {
    RollDice() => {'type': 'rollDice'},
    BuyTile(:final tileIndex) => {'type': 'buyTile', 'tileIndex': tileIndex},
    DeclineBuy() => {'type': 'declineBuy'},
    PlaceBid(:final playerId, :final amount) => {
      'type': 'placeBid',
      'playerId': playerId,
      'amount': amount,
    },
    PassAuction(:final playerId) => {
      'type': 'passAuction',
      'playerId': playerId,
    },
    PlantCrop(:final tileIndex, :final cropId) => {
      'type': 'plantCrop',
      'tileIndex': tileIndex,
      'cropId': cropId,
    },
    HarvestCrop(:final tileIndex) => {
      'type': 'harvestCrop',
      'tileIndex': tileIndex,
    },
    SellCrop(:final cropId, :final batches) => {
      'type': 'sellCrop',
      'cropId': cropId,
      'batches': batches,
    },
    EmergencySellCrop(:final cropId, :final batches) => {
      'type': 'emergencySellCrop',
      'cropId': cropId,
      'batches': batches,
    },
    BuyUpgrade(:final tileIndex, :final upgrade) => {
      'type': 'buyUpgrade',
      'tileIndex': tileIndex,
      'upgrade': upgrade.name,
    },
    SellUpgrade(:final tileIndex, :final upgrade) => {
      'type': 'sellUpgrade',
      'tileIndex': tileIndex,
      'upgrade': upgrade.name,
    },
    MortgageTile(:final tileIndex) => {
      'type': 'mortgageTile',
      'tileIndex': tileIndex,
    },
    UnmortgageTile(:final tileIndex) => {
      'type': 'unmortgageTile',
      'tileIndex': tileIndex,
    },
    PayDebt() => {'type': 'payDebt'},
    DeclareBankruptcy() => {'type': 'declareBankruptcy'},
    SellPropertyToBank(:final tileIndex) => {
      'type': 'sellPropertyToBank',
      'tileIndex': tileIndex,
    },
    AutoResolveDebt() => {'type': 'autoResolveDebt'},
    OfferTrade(
      :final toPlayerId,
      :final offerTileIndices,
      :final requestTileIndices,
      :final offerMoney,
      :final requestMoney,
      :final offerGetOutCards,
      :final requestGetOutCards,
    ) =>
      {
        'type': 'offerTrade',
        'toPlayerId': toPlayerId,
        'offerTileIndices': offerTileIndices,
        'requestTileIndices': requestTileIndices,
        'offerMoney': offerMoney,
        'requestMoney': requestMoney,
        'offerGetOutCards': offerGetOutCards,
        'requestGetOutCards': requestGetOutCards,
      },
    AcceptTrade(:final playerId) => {
      'type': 'acceptTrade',
      'playerId': playerId,
    },
    RejectTrade(:final playerId) => {
      'type': 'rejectTrade',
      'playerId': playerId,
    },
    PayCustomsHoldFee() => {'type': 'payCustomsHoldFee'},
    UseGetOutCard() => {'type': 'useGetOutCard'},
    TriggerWeatherDisaster() => {'type': 'triggerWeatherDisaster'},
    EndTurn() => {'type': 'endTurn'},
  };
}

/// Deserializes a [GameAction] from JSON.
GameAction actionFromJson(Map<String, dynamic> json) {
  final type = json['type'] as String;
  return switch (type) {
    'rollDice' => const RollDice(),
    'buyTile' => BuyTile(json['tileIndex'] as int),
    'declineBuy' => const DeclineBuy(),
    'placeBid' => PlaceBid(
      playerId: json['playerId'] as String,
      amount: json['amount'] as int,
    ),
    'passAuction' => PassAuction(json['playerId'] as String),
    'plantCrop' => PlantCrop(
      json['tileIndex'] as int,
      json['cropId'] as String,
    ),
    'harvestCrop' => HarvestCrop(json['tileIndex'] as int),
    'sellCrop' => SellCrop(
      json['cropId'] as String,
      json['batches'] as int,
    ),
    'emergencySellCrop' => EmergencySellCrop(
      json['cropId'] as String,
      json['batches'] as int,
    ),
    'buyUpgrade' => BuyUpgrade(
      json['tileIndex'] as int,
      UpgradeType.values.byName(json['upgrade'] as String),
    ),
    'sellUpgrade' => SellUpgrade(
      json['tileIndex'] as int,
      UpgradeType.values.byName(json['upgrade'] as String),
    ),
    'mortgageTile' => MortgageTile(json['tileIndex'] as int),
    'unmortgageTile' => UnmortgageTile(json['tileIndex'] as int),
    'payDebt' => const PayDebt(),
    'declareBankruptcy' => const DeclareBankruptcy(),
    'sellPropertyToBank' => SellPropertyToBank(json['tileIndex'] as int),
    'autoResolveDebt' => const AutoResolveDebt(),
    'offerTrade' => OfferTrade(
      toPlayerId: json['toPlayerId'] as String,
      offerTileIndices: (json['offerTileIndices'] as List? ?? const [])
          .cast<int>()
          .toList(),
      requestTileIndices: (json['requestTileIndices'] as List? ?? const [])
          .cast<int>()
          .toList(),
      offerMoney: (json['offerMoney'] as int?) ?? 0,
      requestMoney: (json['requestMoney'] as int?) ?? 0,
      offerGetOutCards: (json['offerGetOutCards'] as int?) ?? 0,
      requestGetOutCards: (json['requestGetOutCards'] as int?) ?? 0,
    ),
    'acceptTrade' => AcceptTrade(json['playerId'] as String),
    'rejectTrade' => RejectTrade(json['playerId'] as String),
    'payCustomsHoldFee' => const PayCustomsHoldFee(),
    'useGetOutCard' => const UseGetOutCard(),
    'triggerWeatherDisaster' => const TriggerWeatherDisaster(),
    'endTurn' => const EndTurn(),
    _ => throw FormatException('Unknown GameAction type: $type'),
  };
}

/// Serializes an entire immutable [GameState] into JSON.
Map<String, dynamic> stateToJson(GameState state) {
  return {
    'mode': state.mode.name,
    'seed': state.seed,
    'rngCounter': state.rngCounter,
    'year': state.year,
    'season': state.season.name,
    'roundNumber': state.roundNumber,
    'seasonPassEpoch': state.seasonPassEpoch,
    'phase': state.phase.name,
    'currentPlayerId': state.currentPlayerId,
    'canRollAgain': state.canRollAgain,
    'lastRoll': state.lastRoll == null
        ? null
        : {'die1': state.lastRoll!.die1, 'die2': state.lastRoll!.die2},
    'players': [
      for (final p in state.players)
        {
          'id': p.id,
          'name': p.name,
          'token': p.token.name,
          'money': p.money,
          'position': p.position,
          'role': p.role.name,
          'startPassCount': p.startPassCount,
          'doublesStreak': p.doublesStreak,
          'inCustomsHold': p.inCustomsHold,
          'customsHoldTries': p.customsHoldTries,
          'getOutCards': p.getOutCards,
          'tempStorageCapacity': p.tempStorageCapacity,
          'nextHarvestYieldDelta': p.nextHarvestYieldDelta,
          'nextPlantCostDelta': p.nextPlantCostDelta,
          'plantings': [
            for (final pl in p.plantings)
              {
                'tileIndex': pl.tileIndex,
                'cropId': pl.cropId,
                'seasonsGrown': pl.seasonsGrown,
              },
          ],
          'storage': [
            for (final lot in p.storage)
              {
                'cropId': lot.cropId,
                'batches': lot.batches,
                'ageInSeasons': lot.ageInSeasons,
              },
          ],
        },
    ],
    'tiles': [
      for (final t in state.tiles)
        {
          'index': t.index,
          'ownerId': t.ownerId,
          'isMortgaged': t.isMortgaged,
          'upgrades': [for (final u in t.upgrades) u.name],
          'greenhouseCount': t.greenhouseCount,
        },
    ],
    'market': {'prices': state.market.prices},
    'eventDeck': state.eventDeck,
    'eventDiscard': state.eventDiscard,
    'eventDecks': state.eventDecks,
    'eventDiscards': state.eventDiscards,
    'disasterDeck': state.disasterDeck,
    'disasterDiscard': state.disasterDiscard,
    'auction': state.auction == null
        ? null
        : {
            'tileIndex': state.auction!.tileIndex,
            'highestBid': state.auction!.highestBid,
            'highestBidderId': state.auction!.highestBidderId,
            'passedPlayerIds': state.auction!.passedPlayerIds.toList(),
            'currentBidderId': state.auction!.currentBidderId,
          },
    'pendingAuctionTiles': state.pendingAuctionTiles,
    'advanceTurnAfterAuction': state.advanceTurnAfterAuction,
    'pendingDebt': state.pendingDebt == null
        ? null
        : {
            'debtorId': state.pendingDebt!.debtorId,
            'creditorId': state.pendingDebt!.creditorId,
            'amount': state.pendingDebt!.amount,
            'reason': state.pendingDebt!.reason,
          },
    'pendingTrade': state.pendingTrade == null
        ? null
        : {
            'fromPlayerId': state.pendingTrade!.fromPlayerId,
            'toPlayerId': state.pendingTrade!.toPlayerId,
            'offerTileIndices': state.pendingTrade!.offerTileIndices,
            'requestTileIndices': state.pendingTrade!.requestTileIndices,
            'offerMoney': state.pendingTrade!.offerMoney,
            'requestMoney': state.pendingTrade!.requestMoney,
            'offerGetOutCards': state.pendingTrade!.offerGetOutCards,
            'requestGetOutCards': state.pendingTrade!.requestGetOutCards,
            'returnPhase': state.pendingTrade!.returnPhase.name,
          },
    'lastDisasterCardId': state.lastDisasterCardId,
    'lastEventCardId': state.lastEventCardId,
    'eventDrawSeq': state.eventDrawSeq,
    'tradeAttemptedThisTurn': state.tradeAttemptedThisTurn,
    'outcome': state.outcome == null
        ? null
        : {
            'coopWon': state.outcome!.coopWon,
            'winnerPlayerId': state.outcome!.winnerPlayerId,
            'reason': state.outcome!.reason,
          },
  };
}

/// Deserializes a full [GameState] from JSON.
GameState stateFromJson(Map<String, dynamic> json) {
  final lastRollRaw = json['lastRoll'] as Map<String, dynamic>?;
  final auctionRaw = json['auction'] as Map<String, dynamic>?;
  final debtRaw = json['pendingDebt'] as Map<String, dynamic>?;
  final tradeRaw = json['pendingTrade'] as Map<String, dynamic>?;
  final outcomeRaw = json['outcome'] as Map<String, dynamic>?;

  return GameState(
    mode: GameMode.values.byName(json['mode'] as String),
    seed: json['seed'] as int,
    rngCounter: json['rngCounter'] as int,
    year: json['year'] as int,
    season: Season.values.byName(json['season'] as String),
    roundNumber: json['roundNumber'] as int,
    seasonPassEpoch: json['seasonPassEpoch'] as int,
    phase: TurnPhase.values.byName(json['phase'] as String),
    currentPlayerId: json['currentPlayerId'] as String,
    canRollAgain: json['canRollAgain'] as bool,
    lastRoll: lastRollRaw == null
        ? null
        : DiceRoll(lastRollRaw['die1'] as int, lastRollRaw['die2'] as int),
    players: [
      for (final pRaw in (json['players'] as List).cast<Map<String, dynamic>>())
        Player(
          id: pRaw['id'] as String,
          name: pRaw['name'] as String,
          token: PlayerToken.values.byName(
            (pRaw['token'] as String?) ?? PlayerToken.tractor.name,
          ),
          money: pRaw['money'] as int,
          position: pRaw['position'] as int,
          role: PlayerRole.values.byName(pRaw['role'] as String),
          startPassCount: pRaw['startPassCount'] as int,
          doublesStreak: pRaw['doublesStreak'] as int,
          inCustomsHold: pRaw['inCustomsHold'] as bool,
          customsHoldTries: pRaw['customsHoldTries'] as int,
          getOutCards: pRaw['getOutCards'] as int,
          tempStorageCapacity: pRaw['tempStorageCapacity'] as int,
          nextHarvestYieldDelta: (pRaw['nextHarvestYieldDelta'] as int?) ?? 0,
          nextPlantCostDelta: (pRaw['nextPlantCostDelta'] as int?) ?? 0,
          plantings: [
            for (final pl
                in (pRaw['plantings'] as List).cast<Map<String, dynamic>>())
              PlantedCrop(
                tileIndex: pl['tileIndex'] as int,
                cropId: pl['cropId'] as String,
                seasonsGrown: pl['seasonsGrown'] as int,
              ),
          ],
          storage: [
            for (final lot
                in (pRaw['storage'] as List).cast<Map<String, dynamic>>())
              CropLot(
                cropId: lot['cropId'] as String,
                batches: lot['batches'] as int,
                ageInSeasons: lot['ageInSeasons'] as int,
              ),
          ],
        ),
    ],
    tiles: [
      for (final tRaw in (json['tiles'] as List).cast<Map<String, dynamic>>())
        TileState(
          index: tRaw['index'] as int,
          ownerId: tRaw['ownerId'] as String?,
          isMortgaged: tRaw['isMortgaged'] as bool,
          upgrades: {
            for (final u in (tRaw['upgrades'] as List).cast<String>())
              UpgradeType.values.byName(u),
          },
          greenhouseCount: (tRaw['greenhouseCount'] as int?) ?? 0,
        ),
    ],
    market: MarketState(
      Map<String, int>.from(
        ((json['market'] as Map<String, dynamic>)['prices'] as Map),
      ),
    ),
    eventDeck: (json['eventDeck'] as List).cast<String>().toList(),
    eventDiscard: (json['eventDiscard'] as List).cast<String>().toList(),
    eventDecks: {
      for (final e
          in (json['eventDecks'] as Map<String, dynamic>).entries)
        e.key: (e.value as List).cast<String>().toList(),
    },
    eventDiscards: {
      for (final e
          in (json['eventDiscards'] as Map<String, dynamic>).entries)
        e.key: (e.value as List).cast<String>().toList(),
    },
    disasterDeck: (json['disasterDeck'] as List).cast<String>().toList(),
    disasterDiscard: (json['disasterDiscard'] as List).cast<String>().toList(),
    auction: auctionRaw == null
        ? null
        : AuctionState(
            tileIndex: auctionRaw['tileIndex'] as int,
            highestBid: auctionRaw['highestBid'] as int,
            highestBidderId: auctionRaw['highestBidderId'] as String?,
            passedPlayerIds:
                (auctionRaw['passedPlayerIds'] as List).cast<String>().toSet(),
            currentBidderId: auctionRaw['currentBidderId'] as String,
          ),
    pendingAuctionTiles:
        (json['pendingAuctionTiles'] as List).cast<int>().toList(),
    advanceTurnAfterAuction: json['advanceTurnAfterAuction'] as bool,
    pendingDebt: debtRaw == null
        ? null
        : PendingDebt(
            debtorId: debtRaw['debtorId'] as String,
            creditorId: debtRaw['creditorId'] as String?,
            amount: debtRaw['amount'] as int,
            reason: debtRaw['reason'] as String,
          ),
    pendingTrade: tradeRaw == null
        ? null
        : PendingTrade(
            fromPlayerId: tradeRaw['fromPlayerId'] as String,
            toPlayerId: tradeRaw['toPlayerId'] as String,
            offerTileIndices:
                (tradeRaw['offerTileIndices'] as List).cast<int>().toList(),
            requestTileIndices:
                (tradeRaw['requestTileIndices'] as List).cast<int>().toList(),
            offerMoney: tradeRaw['offerMoney'] as int,
            requestMoney: tradeRaw['requestMoney'] as int,
            offerGetOutCards: tradeRaw['offerGetOutCards'] as int,
            requestGetOutCards: tradeRaw['requestGetOutCards'] as int,
            returnPhase: TurnPhase.values.byName(
              tradeRaw['returnPhase'] as String,
            ),
          ),
    lastDisasterCardId: json['lastDisasterCardId'] as String?,
    lastEventCardId: json['lastEventCardId'] as String?,
    eventDrawSeq: (json['eventDrawSeq'] as int?) ?? 0,
    tradeAttemptedThisTurn: json['tradeAttemptedThisTurn'] as bool,
    outcome: outcomeRaw == null
        ? null
        : GameOutcome(
            coopWon: outcomeRaw['coopWon'] as bool,
            winnerPlayerId: outcomeRaw['winnerPlayerId'] as String?,
            reason: outcomeRaw['reason'] as String,
          ),
  );
}

/// Complete deterministic save/replay bundle containing setup + ordered actions.
class MatchReplayRecord {
  final String presetId;
  final GameMode mode;
  final int seed;
  final List<({String id, String name, PlayerToken token, bool isBot})> seats;
  final List<GameAction> actions;

  const MatchReplayRecord({
    this.presetId = 'tuned',
    required this.mode,
    required this.seed,
    required this.seats,
    required this.actions,
  });

  Map<String, dynamic> toJson() => {
    'version': 2,
    'presetId': presetId,
    'mode': mode.name,
    'seed': seed,
    'seats': [
      for (final s in seats)
        {
          'id': s.id,
          'name': s.name,
          'token': s.token.name,
          'isBot': s.isBot,
        },
    ],
    'actions': [for (final a in actions) actionToJson(a)],
  };

  String toJsonString() => const JsonEncoder.withIndent('  ').convert(toJson());

  factory MatchReplayRecord.fromJson(Map<String, dynamic> json) {
    final version = (json['version'] as int?) ?? 1;
    if (version < 1 || version > 2) {
      throw FormatException('Unsupported replay format version: $version');
    }
    return MatchReplayRecord(
      presetId: (json['presetId'] as String?) ?? 'tuned',
      mode: GameMode.values.byName(json['mode'] as String),
      seed: json['seed'] as int,
      seats: [
        for (final s
            in (json['seats'] as List).cast<Map<String, dynamic>>())
          (
            id: s['id'] as String,
            name: s['name'] as String,
            token: PlayerToken.values.byName(
              (s['token'] as String?) ?? PlayerToken.tractor.name,
            ),
            isBot: (s['isBot'] as bool?) ?? false,
          ),
      ],
      actions: [
        for (final a
            in (json['actions'] as List).cast<Map<String, dynamic>>())
          actionFromJson(a),
      ],
    );
  }

  factory MatchReplayRecord.fromJsonString(String raw) =>
      MatchReplayRecord.fromJson(jsonDecode(raw) as Map<String, dynamic>);

  /// Deterministically reconstructs the [GameState] after [stepCount] actions.
  GameState replayState(GameConfig config, {int? stepCount}) {
    final limit = (stepCount ?? actions.length).clamp(0, actions.length);
    var state = createInitialState(
      config: config,
      players: [for (final s in seats) (id: s.id, name: s.name)],
      playerTokens: [for (final s in seats) s.token],
      seed: seed,
      mode: mode,
    );
    for (var i = 0; i < limit; i++) {
      state = applyAction(state, actions[i], config);
    }
    return state;
  }
}
