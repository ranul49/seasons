import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:rules_engine/rules_engine.dart';
import 'package:simulator/simulator.dart';

import 'services/game_feedback.dart';
import 'services/room_client.dart';
import 'services/settings_store.dart';
import 'theme.dart';

enum ConfigPreset { tuned, baseline }

class SeasonRecapRecord {
  final int seq;
  final Season fromSeason;
  final Season toSeason;
  final int year;
  final int grownCount;
  final int newlyRipeCount;
  final List<String> spoiledSummaries;
  final List<String> marketChanges;

  const SeasonRecapRecord({
    required this.seq,
    required this.fromSeason,
    required this.toSeason,
    required this.year,
    required this.grownCount,
    required this.newlyRipeCount,
    required this.spoiledSummaries,
    required this.marketChanges,
  });
}

class DrawnCardRecord {
  final int seq;
  final bool isDisaster;
  final String actorId;
  final String actorName;
  final PlayerToken actorToken;
  final bool drawnByBot;
  final String deckId;
  final String deckTitle;
  final String cardId;
  final String title;
  final String description;
  final String effectBadge;
  final EventEffectKind? eventEffectKind;
  final DisasterEffectKind? disasterEffectKind;

  const DrawnCardRecord({
    required this.seq,
    required this.isDisaster,
    required this.actorId,
    required this.actorName,
    required this.actorToken,
    required this.drawnByBot,
    required this.deckId,
    required this.deckTitle,
    required this.cardId,
    required this.title,
    required this.description,
    required this.effectBadge,
    this.eventEffectKind,
    this.disasterEffectKind,
  });
}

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
  final ConfigPreset preset;
  final List<SeatSetup> seatsOrder;
  final Map<String, SeatSetup> seatsById;
  final Map<String, HeuristicBot> botsById;
  final RemoteRoomClient? remoteClient;
  final String? remoteRoomCode;
  final String? localPlayerId;
  final bool passAndPlayHandoff;

  GameState _state;
  String? _lastError;
  final List<String> _log = [];
  final List<GameAction> _actionHistory = [];
  Timer? _botTimer;
  bool _disposed = false;
  int _rollAnimationTick = 0;
  int _cardDrawSeq = 0;
  DrawnCardRecord? _latestDrawnCard;
  final List<DrawnCardRecord> _cardHistory = [];
  int _seasonRecapSeq = 0;
  SeasonRecapRecord? _latestSeasonRecap;
  String? _pendingHandoffPlayerId;
  bool _hapticsEnabled = SettingsStore.instance.hapticsEnabled;
  bool _soundEnabled = SettingsStore.instance.soundEnabled;

  GameController({
    required this.config,
    required List<SeatSetup> seats,
    required int seed,
    GameMode mode = GameMode.competitive,
    this.preset = ConfigPreset.tuned,
    this.passAndPlayHandoff = false,
    this.remoteClient,
    this.remoteRoomCode,
    this.localPlayerId,
    GameState? initialState,
    List<GameAction>? initialActions,
  })  : seatsOrder = List.unmodifiable(seats),
        seatsById = {for (final s in seats) s.id: s},
        botsById = {
          for (final s in seats)
            if (s.isBot && remoteClient == null)
              s.id: HeuristicBot(cropPreference: s.botPreference),
        },
        _state = initialState ??
            createInitialState(
              config: config,
              players: [for (final s in seats) (id: s.id, name: s.name)],
              playerTokens: [
                for (var i = 0; i < seats.length; i++) seats[i].token,
              ],
              seed: seed,
              mode: mode,
            ) {
    if (initialActions != null) {
      _actionHistory.addAll(initialActions);
    }
    _log.add(
      remoteClient != null
          ? 'Connected to online room ${remoteRoomCode ?? ''} (${mode.name}).'
          : 'Started ${mode.name} game (seed $seed) with ${seats.length} players.',
    );
    _attachRemoteCallbacks();
  }

  static Future<GameConfig> loadConfigForPreset(
    ConfigPreset preset, {
    int? lapsBeforeBuyOverride,
  }) async {
    final cropsPath = preset == ConfigPreset.tuned
        ? 'assets/game_data/tuned_crops.json'
        : 'assets/game_data/crops.json';
    final boardPath = preset == ConfigPreset.tuned
        ? 'assets/game_data/tuned_board_and_cards.json'
        : 'assets/game_data/default_board_and_cards.json';

    final cropsRaw = await rootBundle.loadString(cropsPath, cache: false);
    final boardRaw = await rootBundle.loadString(boardPath, cache: false);
    final boardJson = jsonDecode(boardRaw) as Map<String, dynamic>;
    if (lapsBeforeBuyOverride != null) {
      final rules =
          Map<String, dynamic>.from(boardJson['rules'] as Map? ?? const {});
      rules['lapsBeforeBuy'] = lapsBeforeBuyOverride;
      boardJson['rules'] = rules;
    }

    return GameConfig.fromJson(
      cropsJson: jsonDecode(cropsRaw) as Map<String, dynamic>,
      boardAndCardsJson: boardJson,
    );
  }

  static Future<GameController> createFromAssets({
    required ConfigPreset preset,
    required List<SeatSetup> seats,
    required int seed,
    required GameMode mode,
    bool passAndPlayHandoff = false,
    int? lapsBeforeBuyOverride,
  }) async {
    final config = await loadConfigForPreset(
      preset,
      lapsBeforeBuyOverride: lapsBeforeBuyOverride,
    );
    return GameController(
      config: config,
      seats: seats,
      seed: seed,
      mode: mode,
      preset: preset,
      passAndPlayHandoff: passAndPlayHandoff,
    );
  }

  static Future<GameController> fromReplayRecord(
    MatchReplayRecord record, {
    int? stepCount,
  }) async {
    final preset = record.presetId == 'baseline'
        ? ConfigPreset.baseline
        : ConfigPreset.tuned;
    final config = await loadConfigForPreset(preset);
    final seats = [
      for (final s in record.seats)
        SeatSetup(
          id: s.id,
          name: s.name,
          isBot: s.isBot,
          token: s.token,
        ),
    ];
    final state = record.replayState(config, stepCount: stepCount);
    final limit = (stepCount ?? record.actions.length)
        .clamp(0, record.actions.length);
    return GameController(
      config: config,
      seats: seats,
      seed: record.seed,
      mode: record.mode,
      preset: preset,
      initialState: state,
      initialActions: record.actions.take(limit).toList(),
    );
  }

  void _attachRemoteCallbacks() {
    final client = remoteClient;
    if (client == null) return;
    client.onError = (message) {
      if (_disposed) return;
      _lastError = message;
      notifyListeners();
    };
    client.onStateSnapshot = (newState, seats, _, actorName, action) {
      if (_disposed) return;
      _applyTransition(
        newState: newState,
        actorName: actorName,
        action: action,
        recordAction: action != null,
      );
    };
  }

  GameState get state => _state;
  String? get lastError => _lastError;
  List<String> get log => List.unmodifiable(_log);
  List<GameAction> get actionHistory => List.unmodifiable(_actionHistory);
  int get rollAnimationTick => _rollAnimationTick;
  int get cardDrawSeq => _cardDrawSeq;
  DrawnCardRecord? get latestDrawnCard => _latestDrawnCard;
  List<DrawnCardRecord> get cardHistory => List.unmodifiable(_cardHistory);
  int get seasonRecapSeq => _seasonRecapSeq;
  SeasonRecapRecord? get latestSeasonRecap => _latestSeasonRecap;
  bool get isOnline => remoteClient != null;
  String? get pendingHandoffPlayerId => _pendingHandoffPlayerId;
  bool get hapticsEnabled => _hapticsEnabled;
  bool get soundEnabled => _soundEnabled;

  void setHapticsEnabled(bool enabled) {
    _hapticsEnabled = enabled;
    SettingsStore.instance.setHapticsEnabled(enabled);
    notifyListeners();
  }

  void setSoundEnabled(bool enabled) {
    _soundEnabled = enabled;
    SettingsStore.instance.setSoundEnabled(enabled);
    notifyListeners();
  }

  void acknowledgeHandoff() {
    if (_pendingHandoffPlayerId != null) {
      _pendingHandoffPlayerId = null;
      if (_hapticsEnabled) GameFeedback.buttonTap();
      notifyListeners();
    }
  }

  bool get isWaitingForRemotePlayer =>
      isOnline &&
      localPlayerId != null &&
      _state.phase != TurnPhase.gameOver &&
      actingPlayerId != localPlayerId;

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

  bool isPlayerNearInsolvency(String playerId) =>
      isNearInsolvency(_state, config, playerId);

  int maxLandingThreatFor(String playerId) =>
      maxOpponentLandingThreat(_state, config, playerId);

  int tileBankSaleProceedsFor(int tileIndex) =>
      tileBankSaleValue(_state, config, tileIndex);

  bool canResolveByPropertySales(String playerId, int amount) =>
      canAvoidBankruptcyBySellingProperties(_state, config, playerId, amount);

  bool canAvoidBankruptcy(String playerId, int amount) =>
      canEverPayDebt(_state, config, playerId, amount);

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
    final player = playerById(playerId);
    return expectedHarvestYield(_state, config, tileIndex, player);
  }

  void clearError() {
    if (_lastError != null) {
      _lastError = null;
      notifyListeners();
    }
  }

  int _totalEventCardsInDecks(GameState s) {
    var total = s.eventDeck.length;
    for (final list in s.eventDecks.values) {
      total += list.length;
    }
    return total;
  }

  String _formatEventBadge(EventCard card) {
    return switch (card.effectKind) {
      EventEffectKind.getOutOfCustomsHold => 'Keepable Customs Pass',
      EventEffectKind.changeMoney => (card.amount ?? 0) >= 0
          ? 'Collect +\$${card.amount}'
          : 'Pay \$${-(card.amount ?? 0)}',
      EventEffectKind.moveToTile =>
        'Move → ${card.targetTileIndex != null ? config.tiles[card.targetTileIndex!].name : 'Tile'}',
      EventEffectKind.moveRelative => (card.amount ?? 0) >= 0
          ? 'Advance ${card.amount} spaces'
          : 'Step back ${-(card.amount ?? 0)} spaces',
      EventEffectKind.moveToNearestRouteDoubleToll =>
        'Nearest Route • 2× Toll',
      EventEffectKind.moveToNearestUtilityDoubleToll =>
        'Nearest Depot/Stall • 2× Toll',
      EventEffectKind.perUpgradeAssessment =>
        '\$${card.amount ?? 0}/GH • \$${card.conservatoryAmount ?? 0}/EC',
      EventEffectKind.collectFromEachPlayer =>
        'Collect \$${card.amount ?? 0}/Player',
      EventEffectKind.changeMarketPrice => (card.amount ?? 0) >= 0
          ? '${card.cropId ?? 'Crop'} +\$${card.amount}'
          : '${card.cropId ?? 'Crop'} -\$${-(card.amount ?? 0)}',
      EventEffectKind.addCrop => '+${card.amount ?? 1} ${card.cropId ?? 'Crop'}',
      EventEffectKind.removeCrop =>
        '-${card.amount ?? 1} ${card.cropId ?? 'Crop'}',
      EventEffectKind.modifyNextHarvestYield => (card.amount ?? 0) >= 0
          ? 'Next Harvest +${card.amount ?? 0} Batch'
          : 'Next Harvest ${card.amount ?? 0} Batch',
      EventEffectKind.modifyNextPlantCost => (card.amount ?? 0) <= 0
          ? 'Next Seed -\$${-(card.amount ?? 0)}'
          : 'Next Seed +\$${card.amount ?? 0}',
      EventEffectKind.sendToCustomsHold => 'Sent to Customs Hold',
      EventEffectKind.triggerDisaster => 'Triggers Weather Disaster',
    };
  }

  String _formatDisasterBadge(DisasterCard card) {
    final kind = switch (card.effectKind) {
      DisasterEffectKind.destroyGrowingCrops => 'Destroys Growing Crops',
      DisasterEffectKind.reduceYield => 'Reduces Crop Yield',
      DisasterEffectKind.damageStorage => 'Damages Depot Storage',
    };
    return 'Severity ${card.severity} • $kind';
  }

  String _formatDisasterDescription(DisasterCard card) {
    final parts = <String>[];
    if (card.targetRegions.isNotEmpty) {
      final names = [
        for (final r in card.targetRegions)
          config.regions.where((rg) => rg.id == r).firstOrNull?.name ??
              'Region $r',
      ];
      parts.add('Regions: ${names.join(', ')}');
    }
    if (card.targetTiles.isNotEmpty) {
      final names = [
        for (final idx in card.targetTiles)
          if (idx >= 0 && idx < config.tiles.length) config.tiles[idx].name,
      ];
      if (names.isNotEmpty) parts.add('Tiles: ${names.join(', ')}');
    }
    return parts.isEmpty ? 'Affects farms across the board.' : parts.join(' • ');
  }

  int plantableFarmsCount(String playerId) {
    if (_state.season != Season.planting) return 0;
    final p = playerById(playerId);
    final minCost = config.cropsById.values
        .map((c) => c.plantCost)
        .reduce((a, b) => a < b ? a : b);
    if (p.money < minCost) return 0;
    var count = 0;
    for (var i = 0; i < config.tiles.length; i++) {
      final def = config.tiles[i];
      final ts = _state.tiles[i];
      if (ts.ownerId == playerId &&
          def.type == TileType.farm &&
          !ts.isMortgaged &&
          !p.plantings.any((pl) => pl.tileIndex == i)) {
        count++;
      }
    }
    return count;
  }

  int harvestableFarmsCount(String playerId) {
    final p = playerById(playerId);
    final free = freeStorage(p);
    if (free <= 0) return 0;
    var count = 0;
    for (final planted in p.plantings) {
      final crop = config.cropsById[planted.cropId];
      final ts = _state.tiles[planted.tileIndex];
      if (crop == null || ts.ownerId != playerId || ts.isMortgaged) continue;
      if (planted.seasonsGrown >= crop.growSeasons) {
        final expected = expectedHarvestBatches(planted.tileIndex, playerId);
        if (free >= expected) count++;
      }
    }
    return count;
  }

  int get pendingFarmActionCount {
    if (isCurrentActorBot || isWaitingForRemotePlayer) return 0;
    if (_state.phase != TurnPhase.awaitingRoll &&
        _state.phase != TurnPhase.postRoll) {
      return 0;
    }
    final pid = _state.currentPlayerId;
    return plantableFarmsCount(pid) + harvestableFarmsCount(pid);
  }

  MatchReplayRecord exportReplayRecord() {
    return MatchReplayRecord(
      presetId: preset == ConfigPreset.tuned ? 'tuned' : 'baseline',
      mode: _state.mode,
      seed: _state.seed,
      seats: [
        for (final s in seatsOrder)
          (id: s.id, name: s.name, token: s.token, isBot: s.isBot),
      ],
      actions: List<GameAction>.from(_actionHistory),
    );
  }

  String exportReplayJson() => exportReplayRecord().toJsonString();

  bool dispatch(GameAction action) {
    if (remoteClient != null && remoteRoomCode != null) {
      if (isWaitingForRemotePlayer) {
        _lastError = 'Waiting for ${playerById(actingPlayerId).name} to act.';
        notifyListeners();
        return false;
      }
      if (_hapticsEnabled) _triggerHaptics(action);
      if (_soundEnabled) _triggerSound(action);
      remoteClient!.sendAction(remoteRoomCode!, action);
      return true;
    }

    try {
      final actor = playerById(actingPlayerId);
      final prevDisasters = _state.disasterDiscard.length;
      final nextState = applyAction(_state, action, config);
      final disasterTriggered =
          nextState.disasterDiscard.length > prevDisasters;
      if (_hapticsEnabled && !botsById.containsKey(actor.id)) {
        _triggerHaptics(action);
      }
      if (_soundEnabled && !botsById.containsKey(actor.id)) {
        _triggerSound(action, disasterOccurred: disasterTriggered);
      } else if (_soundEnabled && disasterTriggered) {
        GameFeedback.playSound(SoundEffect.stormThunder);
      }
      final drewCard = _applyTransition(
        newState: nextState,
        actorName: actor.name,
        actorId: actor.id,
        actorToken: actor.token,
        action: action,
        recordAction: true,
      );
      _scheduleBotStepIfNeeded(
        delay: drewCard
            ? const Duration(milliseconds: 1100)
            : (action is RollDice
                ? const Duration(milliseconds: 680)
                : const Duration(milliseconds: 220)),
      );
      return true;
    } on RuleViolationException catch (e) {
      _lastError = e.message;
      notifyListeners();
      return false;
    }
  }

  void _triggerHaptics(GameAction action) {
    switch (action) {
      case RollDice():
        GameFeedback.diceRoll();
      case BuyTile():
      case BuyUpgrade():
      case PlantCrop():
        GameFeedback.purchase();
      case DeclareBankruptcy():
      case AutoResolveDebt():
        GameFeedback.alert();
      default:
        GameFeedback.buttonTap();
    }
  }

  void _triggerSound(GameAction action, {bool disasterOccurred = false}) {
    if (disasterOccurred) {
      GameFeedback.playSound(SoundEffect.stormThunder);
      return;
    }
    switch (action) {
      case RollDice():
        GameFeedback.playSound(SoundEffect.diceTumble);
      case HarvestCrop():
        GameFeedback.playSound(SoundEffect.harvestPop);
      case TriggerWeatherDisaster():
        GameFeedback.playSound(SoundEffect.stormThunder);
      case DeclineBuy():
      case PlaceBid():
      case PassAuction():
        GameFeedback.playSound(SoundEffect.auctionGavel);
      case BuyTile():
      case BuyUpgrade():
      case SellUpgrade():
      case SellCrop():
      case EmergencySellCrop():
      case PayDebt():
      case MortgageTile():
      case UnmortgageTile():
      case PayCustomsHoldFee():
        GameFeedback.playSound(SoundEffect.coinClink);
      default:
        break;
    }
  }

  bool _applyTransition({
    required GameState newState,
    required String actorName,
    String? actorId,
    PlayerToken? actorToken,
    GameAction? action,
    bool recordAction = false,
  }) {
    final prevState = _state;
    final prevSeason = prevState.season;
    final prevEvent = prevState.lastEventCardId;
    final prevDisaster = prevState.lastDisasterCardId;
    final prevDeckCount = _totalEventCardsInDecks(prevState);
    final prevEventDiscardLen = prevState.eventDiscard.length +
        prevState.eventDiscards.values.fold<int>(0, (s, l) => s + l.length);
    final prevDisasterDiscardLen = prevState.disasterDiscard.length;

    final resolvedActorId = actorId ?? actingPlayerId;
    final resolvedActorToken =
        actorToken ?? playerById(resolvedActorId).token;
    final actorBot = botsById.containsKey(resolvedActorId);

    _state = newState;
    if (recordAction && action != null) {
      _actionHistory.add(action);
    }
    if (action is RollDice) {
      _rollAnimationTick++;
    }

    var drewCard = false;
    final nextDeckCount = _totalEventCardsInDecks(_state);
    final nextEventDiscardLen = _state.eventDiscard.length +
        _state.eventDiscards.values.fold<int>(0, (s, l) => s + l.length);

    if (_state.lastEventCardId != null &&
        (_state.eventDrawSeq != prevState.eventDrawSeq ||
            _state.lastEventCardId != prevEvent ||
            nextEventDiscardLen != prevEventDiscardLen ||
            nextDeckCount != prevDeckCount) &&
        action is! UseGetOutCard) {
      final card = config.eventCardsById[_state.lastEventCardId!];
      if (card != null) {
        _cardDrawSeq++;
        final rec = DrawnCardRecord(
          seq: _cardDrawSeq,
          isDisaster: false,
          actorId: resolvedActorId,
          actorName: actorName,
          actorToken: resolvedActorToken,
          drawnByBot: actorBot,
          deckId: card.deck,
          deckTitle: deckDisplayName(card.deck),
          cardId: card.id,
          title: card.name,
          description: card.description,
          effectBadge: _formatEventBadge(card),
          eventEffectKind: card.effectKind,
        );
        _latestDrawnCard = rec;
        _cardHistory.insert(0, rec);
        drewCard = true;
      }
    }

    if (_state.lastDisasterCardId != null &&
        (action is TriggerWeatherDisaster ||
            _state.lastDisasterCardId != prevDisaster ||
            _state.disasterDiscard.length != prevDisasterDiscardLen)) {
      final dCard = config.disasterCardsById[_state.lastDisasterCardId!];
      if (dCard != null) {
        _cardDrawSeq++;
        final rec = DrawnCardRecord(
          seq: _cardDrawSeq,
          isDisaster: true,
          actorId: resolvedActorId,
          actorName: action is TriggerWeatherDisaster
              ? '$actorName (Weather)'
              : 'Seasonal Storm',
          actorToken: resolvedActorToken,
          drawnByBot: actorBot,
          deckId: 'disaster',
          deckTitle: 'Weather Disaster',
          cardId: dCard.id,
          title: dCard.name,
          description: _formatDisasterDescription(dCard),
          effectBadge: _formatDisasterBadge(dCard),
          disasterEffectKind: dCard.effectKind,
        );
        _latestDrawnCard = rec;
        _cardHistory.insert(0, rec);
        drewCard = true;
      }
    }
    if (_cardHistory.length > 24) {
      _cardHistory.removeRange(24, _cardHistory.length);
    }

    // Track season transition recap (crop growth, ripe harvests, spoilage, price shifts).
    if (_state.season != prevSeason || _state.year != prevState.year) {
      _latestSeasonRecap = _buildSeasonRecap(prevState, _state);
      _seasonRecapSeq++;
    }

    // Pass-and-play turn handoff when control passes to a different local human.
    if (passAndPlayHandoff &&
        remoteClient == null &&
        _state.phase == TurnPhase.awaitingRoll &&
        _state.currentPlayerId != prevState.currentPlayerId &&
        !botsById.containsKey(_state.currentPlayerId)) {
      final humanCount =
          seatsOrder.where((s) => !s.isBot).length;
      if (humanCount >= 2) {
        _pendingHandoffPlayerId = _state.currentPlayerId;
      }
    }

    _lastError = null;
    if (action != null) {
      _recordLog(actorName, action, prevSeason, prevEvent, prevDisaster);
    }
    notifyListeners();
    return drewCard;
  }

  SeasonRecapRecord _buildSeasonRecap(GameState prev, GameState next) {
    var grownCount = 0;
    var newlyRipeCount = 0;
    final spoiled = <String>[];

    for (var i = 0; i < next.players.length; i++) {
      final oldP = prev.players[i];
      final newP = next.players[i];
      for (final np in newP.plantings) {
        final crop = config.cropsById[np.cropId];
        if (crop == null) continue;
        final op = oldP.plantings
            .where((x) => x.tileIndex == np.tileIndex)
            .firstOrNull;
        if (op != null && np.seasonsGrown > op.seasonsGrown) {
          grownCount++;
          if (op.seasonsGrown < crop.growSeasons &&
              np.seasonsGrown >= crop.growSeasons) {
            newlyRipeCount++;
          }
        }
      }
      // Estimate expired storage lots between seasons.
      for (final oldLot in oldP.storage) {
        final crop = config.cropsById[oldLot.cropId];
        if (crop != null && oldLot.ageInSeasons + 1 > crop.shelfLifeSeasons) {
          spoiled.add('${oldP.name}: ${oldLot.batches}× ${crop.name}');
        }
      }
    }

    final changes = <String>[];
    for (final crop in config.cropsById.values) {
      final oldPrice = prev.market.prices[crop.id] ?? crop.basePrice;
      final newPrice = next.market.prices[crop.id] ?? crop.basePrice;
      final delta = newPrice - oldPrice;
      if (delta != 0) {
        final sign = delta > 0 ? '+' : '-';
        changes.add('${crop.name}: \$$oldPrice → \$$newPrice ($sign\$${delta.abs()})');
      }
    }

    return SeasonRecapRecord(
      seq: _seasonRecapSeq + 1,
      fromSeason: prev.season,
      toSeason: next.season,
      year: next.year,
      grownCount: grownCount,
      newlyRipeCount: newlyRipeCount,
      spoiledSummaries: spoiled,
      marketChanges: changes.take(5).toList(),
    );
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
    if (_disposed || !isCurrentActorBot || remoteClient != null) return;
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
      SellPropertyToBank(:final tileIndex) =>
        '$actorName sold ${config.tiles[tileIndex].name} to the bank',
      AutoResolveDebt() => '$actorName auto-resolved debt (bank rule)',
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
    remoteClient?.dispose();
    super.dispose();
  }
}
