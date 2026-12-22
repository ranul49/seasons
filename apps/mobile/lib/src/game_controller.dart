import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:rules_engine/rules_engine.dart';
import 'package:simulator/simulator.dart';

import 'theme.dart';

enum ConfigPreset { tuned, baseline }

class SeatSetup {
  final String id;
  final String name;
  final bool isBot;
  final BotCropPreference botPreference;
  final PlayerToken token;

  const SeatSetup({
    required this.id,
    required this.name,
    this.isBot = false,
    this.botPreference = BotCropPreference.balanced,
    this.token = PlayerToken.tractor,
  });

  SeatSetup copyWith({
    String? name,
    bool? isBot,
    BotCropPreference? botPreference,
    PlayerToken? token,
  }) {
    return SeatSetup(
      id: id,
      name: name ?? this.name,
      isBot: isBot ?? this.isBot,
      botPreference: botPreference ?? this.botPreference,
      token: token ?? this.token,
    );
  }
}

class GameController extends ChangeNotifier {
  final GameConfig config;
  final Map<String, SeatSetup> seatsById;
  final Map<String, HeuristicBot> botsById;

  GameState _state;
  String? _lastError;
  final List<String> _log = [];
  Timer? _botTimer;
  bool _disposed = false;
  int _rollAnimationTick = 0;

  GameController({
    required this.config,
    required List<SeatSetup> seats,
    required int seed,
    GameMode mode = GameMode.competitive,
  })  : seatsById = {for (final s in seats) s.id: s},
        botsById = {
          for (final s in seats)
            if (s.isBot)
              s.id: HeuristicBot(cropPreference: s.botPreference),
        },
        _state = createInitialState(
          config: config,
          players: [for (final s in seats) (id: s.id, name: s.name)],
          playerTokens: [
            for (var i = 0; i < seats.length; i++) seats[i].token,
          ],
          seed: seed,
          mode: mode,
        ) {
    _log.add(
      'Started ${mode.name} game (seed $seed) with ${seats.length} players.',
    );
  }

  static Future<GameController> createFromAssets({
    required ConfigPreset preset,
    required List<SeatSetup> seats,
    required int seed,
    required GameMode mode,
  }) async {
    final cropsPath = preset == ConfigPreset.tuned
        ? 'assets/game_data/tuned_crops.json'
        : 'assets/game_data/crops.json';
    final boardPath = preset == ConfigPreset.tuned
        ? 'assets/game_data/tuned_board_and_cards.json'
        : 'assets/game_data/default_board_and_cards.json';

    final cropsRaw = await rootBundle.loadString(cropsPath, cache: false);
    final boardRaw = await rootBundle.loadString(boardPath, cache: false);

    final config = GameConfig.fromJson(
      cropsJson: jsonDecode(cropsRaw) as Map<String, dynamic>,
      boardAndCardsJson: jsonDecode(boardRaw) as Map<String, dynamic>,
    );
    return GameController(
      config: config,
      seats: seats,
      seed: seed,
      mode: mode,
    );
  }

  GameState get state => _state;
  String? get lastError => _lastError;
  List<String> get log => List.unmodifiable(_log);
  int get rollAnimationTick => _rollAnimationTick;

  String get actingPlayerId {
    if (_state.phase == TurnPhase.auction && _state.auction != null) {
      return _state.auction!.currentBidderId;
    }
    if (_state.phase == TurnPhase.awaitingTradeResponse &&
        _state.pendingTrade != null) {
      return _state.pendingTrade!.toPlayerId;
    }
    if (_state.phase == TurnPhase.resolvingDebt &&
        _state.pendingDebt != null) {
      return _state.pendingDebt!.debtorId;
    }
    return _state.currentPlayerId;
  }

  bool get isCurrentActorBot =>
      _state.phase != TurnPhase.gameOver &&
      botsById.containsKey(actingPlayerId);

  Player playerById(String id) =>
      _state.players.firstWhere((p) => p.id == id);

  Player get currentPlayer => playerById(_state.currentPlayerId);

  int playerIndex(String id) =>
      _state.players.indexWhere((p) => p.id == id);

  int permanentCapacity(String playerId) {
    var depots = 0;
    for (var i = 0; i < config.tiles.length; i++) {
      if (config.tiles[i].type == TileType.depot &&
          _state.tiles[i].ownerId == playerId &&
          !_state.tiles[i].isMortgaged) {
        depots++;
      }
    }
    return config.rules.baseStorageCapacity +
        depots * config.rules.depotCapacity;
  }

  int totalCapacity(Player p) =>
      permanentCapacity(p.id) + p.tempStorageCapacity;

  int usedStorage(Player p) =>
      p.storage.fold<int>(0, (sum, lot) => sum + lot.batches);

  int freeStorage(Player p) {
    final free = totalCapacity(p) - usedStorage(p);
    return free < 0 ? 0 : free;
  }

  bool ownsFullColorGroup(String playerId, int? groupId) {
    if (groupId == null) return false;
    var count = 0;
    for (var i = 0; i < config.tiles.length; i++) {
      final def = config.tiles[i];
      if (def.effectiveColorGroup == groupId && def.type == TileType.farm) {
        count++;
        if (_state.tiles[i].ownerId != playerId ||
            _state.tiles[i].isMortgaged) {
          return false;
        }
      }
    }
    return count > 0;
  }

  String tileGroupLabel(TileDef def) {
    if (def.type == TileType.farm) {
      final group = config.colorGroupById(def.effectiveColorGroup);
      if (group != null) return group.name;
      return config.regions.firstWhere((r) => r.id == def.region).name;
    }
    if (def.type == TileType.event && def.deckId != null) {
      return deckDisplayName(def.deckId!);
    }
    return tileTypeLabel(def.type);
  }

  String deckDisplayName(String deckId) {
    return switch (deckId) {
      'courierPost' => 'Courier Post',
      'farmersGuild' => "Farmer's Guild",
      'tradeWinds' => 'Trade Winds',
      'villageGranary' => 'Village Granary',
      _ => 'Events',
    };
  }

  List<String> get deckIds {
    final ids = <String>[];
    for (final tile in config.tiles) {
      if (tile.type == TileType.event) {
        final d = tile.deckId ?? 'default';
        if (!ids.contains(d)) ids.add(d);
      }
    }
    if (ids.isEmpty && _state.eventDecks.isNotEmpty) {
      ids.addAll(_state.eventDecks.keys);
    }
    return ids;
  }

  int deckRemainingCount(String deckId) {
    if (_state.eventDecks.containsKey(deckId)) {
      return _state.eventDecks[deckId]!.length;
    }
    if (deckId == 'default') {
      return _state.eventDeck.length;
    }
    return 0;
  }

  int expectedHarvestBatches(int tileIndex, String playerId) {
    final def = config.tiles[tileIndex];
    final tileState = _state.tiles[tileIndex];
    final groupBonus =
        ownsFullColorGroup(playerId, def.effectiveColorGroup) ? 1 : 0;
    final soilBonus = tileState.upgrades.contains(UpgradeType.soil) ? 1 : 0;
    final greenhouses = tileState.greenhouseCount > 0
        ? tileState.greenhouseCount
        : (tileState.upgrades.contains(UpgradeType.greenhouse) ? 1 : 0);
    return 1 +
        groupBonus +
        soilBonus +
        greenhouses * config.rules.greenhouseHarvestBonusBatches;
  }

  void clearError() {
    if (_lastError != null) {
      _lastError = null;
      notifyListeners();
    }
  }

  bool dispatch(GameAction action) {
    try {
      final prevSeason = _state.season;
      final prevEvent = _state.lastEventCardId;
      final prevDisaster = _state.lastDisasterCardId;
      final actor = playerById(actingPlayerId);

      _state = applyAction(_state, action, config);
      if (action is RollDice) {
        _rollAnimationTick++;
      }
      _lastError = null;
      _recordLog(actor.name, action, prevSeason, prevEvent, prevDisaster);
      notifyListeners();
      _scheduleBotStepIfNeeded(
        delay: action is RollDice
            ? const Duration(milliseconds: 680)
            : const Duration(milliseconds: 220),
      );
      return true;
    } on RuleViolationException catch (e) {
      _lastError = e.message;
      notifyListeners();
      return false;
    }
  }

  /// Runs a single bot action synchronously (useful in tests or step-through).
  bool stepBotOnce() {
    if (!isCurrentActorBot) return false;
    final bot = botsById[actingPlayerId]!;
    final action = bot.chooseAction(_state, config);
    return dispatch(action);
  }

  void startBotsIfNeeded() {
    _scheduleBotStepIfNeeded();
  }

  void _scheduleBotStepIfNeeded({
    Duration delay = const Duration(milliseconds: 220),
  }) {
    _botTimer?.cancel();
    if (_disposed || !isCurrentActorBot) return;
    _botTimer = Timer(delay, () {
      if (!_disposed && isCurrentActorBot) {
        stepBotOnce();
      }
    });
  }

  void _recordLog(
    String actorName,
    GameAction action,
    Season prevSeason,
    String? prevEvent,
    String? prevDisaster,
  ) {
    final msg = switch (action) {
      RollDice() =>
        '$actorName rolled ${_state.lastRoll?.die1}+${_state.lastRoll?.die2} → ${config.tiles[playerById(_state.currentPlayerId).position].name}',
      BuyTile(:final tileIndex) =>
        '$actorName bought ${config.tiles[tileIndex].name}',
      DeclineBuy() =>
        '$actorName declined purchase → Auction started',
      PlaceBid(:final amount) => '$actorName bid \$$amount',
      PassAuction() => '$actorName passed auction',
      PlantCrop(:final tileIndex, :final cropId) =>
        '$actorName planted $cropId on ${config.tiles[tileIndex].name}',
      HarvestCrop(:final tileIndex) =>
        '$actorName harvested ${config.tiles[tileIndex].name}',
      SellCrop(:final cropId, :final batches) =>
        '$actorName sold $batches× $cropId',
      EmergencySellCrop(:final cropId, :final batches) =>
        '$actorName distress-sold $batches× $cropId',
      BuyUpgrade(:final tileIndex, :final upgrade) =>
        '$actorName upgraded ${config.tiles[tileIndex].name} (${upgrade.name})',
      SellUpgrade(:final tileIndex, :final upgrade) =>
        '$actorName sold ${upgrade.name} on ${config.tiles[tileIndex].name}',
      MortgageTile(:final tileIndex) =>
        '$actorName mortgaged ${config.tiles[tileIndex].name}',
      UnmortgageTile(:final tileIndex) =>
        '$actorName unmortgaged ${config.tiles[tileIndex].name}',
      PayDebt() => '$actorName paid debt',
      DeclareBankruptcy() => '$actorName declared bankruptcy!',
      OfferTrade(:final toPlayerId) =>
        '$actorName offered trade to ${playerById(toPlayerId).name}',
      AcceptTrade() => '$actorName accepted trade',
      RejectTrade() => '$actorName rejected trade',
      PayCustomsHoldFee() => '$actorName paid Customs Hold fee',
      UseGetOutCard() => '$actorName used Customs Clearance Pass',
      TriggerWeatherDisaster() =>
        'Weather drew ${config.disasterCardsById[_state.lastDisasterCardId]?.name ?? 'Disaster'}',
      EndTurn() => '$actorName ended turn',
    };
    _log.insert(0, msg);

    if (_state.lastEventCardId != null && _state.lastEventCardId != prevEvent) {
      final card = config.eventCardsById[_state.lastEventCardId];
      if (card != null) {
        _log.insert(0, 'Event: ${card.name} — ${card.description}');
      }
    }
    if (_state.lastDisasterCardId != null &&
        _state.lastDisasterCardId != prevDisaster &&
        action is! TriggerWeatherDisaster) {
      final card = config.disasterCardsById[_state.lastDisasterCardId];
      if (card != null) {
        _log.insert(0, 'Disaster: ${card.name} (${card.effectKind.name})');
      }
    }
    if (_state.season != prevSeason) {
      _log.insert(
        0,
        'Season changed to ${seasonLabel(_state.season)} (Year ${_state.year})',
      );
    }
    if (_state.phase == TurnPhase.gameOver && _state.outcome != null) {
      final o = _state.outcome!;
      _log.insert(
        0,
        o.coopWon
            ? 'CO-OP VICTORY! Group reached wealth target!'
            : (o.winnerPlayerId != null
                ? '${playerById(o.winnerPlayerId!).name} won the game!'
                : 'CO-OP DEFEAT: ${o.reason}'),
      );
    }
    if (_log.length > 60) {
      _log.removeRange(60, _log.length);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _botTimer?.cancel();
    super.dispose();
  }
}
