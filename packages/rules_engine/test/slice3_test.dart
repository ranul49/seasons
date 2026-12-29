import 'dart:convert';
import 'dart:io';

import 'package:rules_engine/rules_engine.dart';
import 'package:test/test.dart';

Map<String, dynamic> _readJson(String relativeToRepoRoot) {
  final file = File('../../$relativeToRepoRoot');
  return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
}

int _findCounterForRoll(int seed, int startCounter, int wantD1, int wantD2) {
  var c = startCounter;
  while (true) {
    final (r1, c1) = SeededRng.nextInt(seed, c, 6);
    final (r2, _) = SeededRng.nextInt(seed, c1, 6);
    if (r1 + 1 == wantD1 && r2 + 1 == wantD2) {
      return c;
    }
    c++;
  }
}

GameState _primeNextRoll(GameState state, int d1, int d2) {
  final counter = _findCounterForRoll(state.seed, state.rngCounter, d1, d2);
  return state.copyWith(rngCounter: counter);
}

GameState _ownTiles(
  GameState state,
  String ownerId,
  List<int> tileIndices, {
  bool mortgaged = false,
}) {
  final updated = [
    for (final t in state.tiles)
      if (tileIndices.contains(t.index))
        t.copyWith(ownerId: ownerId, isMortgaged: mortgaged)
      else
        t,
  ];
  return state.copyWith(tiles: List<TileState>.unmodifiable(updated));
}

void main() {
  late GameConfig config;

  setUp(() {
    config = GameConfig.fromJson(
      cropsJson: _readJson('packages/game_data/crops.json'),
      boardAndCardsJson:
          _readJson('packages/game_data/default_board_and_cards.json'),
    );
  });

  group('Forced tolls and depot temporary storage', () {
    test('farm charges baseRent; depot grants temp capacity; route scales by owned routes',
        () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 100,
      );
      // p2 owns farm 1 (baseRent 2), depot 13 (fee 10), and 2 routes (6 and 16, fee 10 exponential => 20).
      state = _ownTiles(state, 'p2', [1, 13, 6, 16]);
      state = state.copyWith(
        players: [
          state.players[0].copyWith(position: 0, startPassCount: 2),
          state.players[1],
        ],
      );

      // Roll 2+4=6 from pos 0 -> Route 6 (2 routes owned => 20 toll).
      state = _primeNextRoll(state, 2, 4);
      state = applyAction(state, const RollDice(), config);
      expect(state.players[0].position, 6);
      expect(state.players[0].money, 500 - 20);
      expect(state.players[1].money, 500 + 20);
      state = applyAction(state, const EndTurn(), config);

      // Next turn for p1 from pos 7: roll 2+4=6 -> Depot 13 (fee 10, grants tempStorageCapacity 4).
      state = state.copyWith(
        currentPlayerId: 'p1',
        phase: TurnPhase.awaitingRoll,
        players: [
          state.players[0].copyWith(position: 7),
          state.players[1],
        ],
      );
      state = _primeNextRoll(state, 2, 4);
      state = applyAction(state, const RollDice(), config);
      expect(state.players[0].position, 13);
      expect(state.players[0].money, 480 - 10);
      expect(state.players[1].money, 520 + 10);
      expect(state.players[0].tempStorageCapacity, config.rules.depotCapacity);

      // Farm 1 (not full color set) charges its baseRent ($2).
      expect(calculateTileToll(state, config, config.tiles[1], 'p2'), 2);
    });

    test('mortgaged depot charges no toll and grants no temporary storage', () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 101,
      );
      state = _ownTiles(state, 'p2', [13], mortgaged: true);
      state = state.copyWith(
        players: [state.players[0].copyWith(position: 9), state.players[1]],
      );
      state = _primeNextRoll(state, 1, 3); // pos 13 (depot)
      state = applyAction(state, const RollDice(), config);

      expect(state.players[0].money, 500);
      expect(state.players[1].money, 500);
      expect(state.players[0].tempStorageCapacity, 0);
    });

    test('insufficient money for toll enters resolvingDebt phase', () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 102,
      );
      state = _ownTiles(state, 'p2', [6, 16]); // 20 toll at tile 6
      state = state.copyWith(
        players: [state.players[0].copyWith(money: 10), state.players[1]],
      );
      state = _primeNextRoll(state, 2, 4); // lands on 6
      state = applyAction(state, const RollDice(), config);

      expect(state.phase, TurnPhase.resolvingDebt);
      expect(state.pendingDebt?.amount, 20);
      expect(state.pendingDebt?.creditorId, 'p2');
    });
  });

  group('Planting, harvesting, and region bonus', () {
    test('PlantCrop requires Planting season, deducts plantCost, and allows Customs Hold planting',
        () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 110,
      );
      state = _ownTiles(state, 'p1', [1]);
      state = state.copyWith(
        players: [
          state.players[0].copyWith(position: 11, inCustomsHold: true),
          state.players[1],
        ],
      );

      // Allowed in Customs Hold during Planting season!
      state = applyAction(state, const PlantCrop(1, 'wheat'), config);
      expect(state.players[0].money, 500 - config.cropsById['wheat']!.plantCost);
      expect(state.players[0].plantings.length, 1);

      // Cannot double-plant same tile.
      expect(
        () => applyAction(state, const PlantCrop(1, 'corn'), config),
        throwsA(isA<RuleViolationException>()),
      );

      // Cannot plant outside Planting season.
      final growingState = state.copyWith(season: Season.growing);
      expect(
        () => applyAction(growingState, const PlantCrop(1, 'corn'), config),
        throwsA(isA<RuleViolationException>()),
      );
    });

    test('HarvestCrop requires storage space and grants +1 batch for full region ownership',
        () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 111,
      );
      // Color Group 0 farms: indices 1, 3. Give all to p1, no depot yet.
      state = _ownTiles(state, 'p1', [1, 3]);
      state = applyAction(state, const PlantCrop(1, 'tomatoes'), config);

      // Advance season via full round (everyRound default): p1 lands on fallow 22 and ends turn,
      // p2 lands on fallow 22 and ends turn -> round 2 (Growing!).
      state = state.copyWith(
        players: [
          state.players[0].copyWith(position: 19),
          state.players[1].copyWith(position: 19),
        ],
      );
      state = _primeNextRoll(state, 1, 2);
      state = applyAction(state, const RollDice(), config);
      state = applyAction(state, const EndTurn(), config);
      state = _primeNextRoll(state, 1, 2);
      state = applyAction(state, const RollDice(), config);
      state = applyAction(state, const EndTurn(), config);
      expect(state.season, Season.growing);
      expect(state.players[0].plantings.first.seasonsGrown, 1);

      // With 0 storage capacity, cannot harvest!
      expect(
        () => applyAction(state, const HarvestCrop(1), config),
        throwsA(isA<RuleViolationException>()),
      );

      // Give p1 a depot (tile 13) -> capacity 4. Harvest yields 2 batches (color group bonus!).
      state = _ownTiles(state, 'p1', [13]);
      state = applyAction(state, const HarvestCrop(1), config);
      expect(state.players[0].plantings, isEmpty);
      expect(state.players[0].storage.length, 1);
      expect(state.players[0].storage.first.cropId, 'tomatoes');
      expect(state.players[0].storage.first.batches, 2);
    });

    test('ripe crops in field wait without spoiling, while stored crops spoil past shelfLife',
        () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 112,
      );
      // Give p1 farm 1 (planted tomatoes, growSeasons 1),
      // depot 13, and stored tomatoes (age 0, shelfLife 1) + tempStorageCapacity 4.
      state = _ownTiles(state, 'p1', [1, 13]);
      state = state.copyWith(
        players: [
          state.players[0].copyWith(
            position: 19,
            tempStorageCapacity: 4,
            plantings: const [PlantedCrop(tileIndex: 1, cropId: 'tomatoes')],
            storage: const [CropLot(cropId: 'tomatoes', batches: 1, ageInSeasons: 0)],
          ),
          state.players[1].copyWith(position: 19),
        ],
      );

      // Season advance #1 (Planting -> Growing via full round):
      // Stored tomatoes age 0 -> 1 (<= 1, still fresh!). Temp storage resets to 0.
      // Field tomatoes grow 0 -> 1 (ripe!).
      state = _primeNextRoll(state, 1, 2);
      state = applyAction(state, const RollDice(), config);
      state = applyAction(state, const EndTurn(), config);
      state = _primeNextRoll(state, 1, 2);
      state = applyAction(state, const RollDice(), config);
      state = applyAction(state, const EndTurn(), config);
      expect(state.season, Season.growing);
      expect(state.players[0].tempStorageCapacity, 0);
      expect(state.players[0].storage.length, 1);
      expect(state.players[0].storage.first.ageInSeasons, 1);
      expect(state.players[0].plantings.length, 1);

      // Season advance #2 (Growing -> Harvest via full round):
      // Stored tomatoes age 1 -> 2 (> 1, SPOILED and removed!).
      // Ripe field tomatoes STILL wait in the field without spoiling!
      state = state.copyWith(
        players: [
          state.players[0].copyWith(position: 19),
          state.players[1].copyWith(position: 19),
        ],
      );
      state = _primeNextRoll(state, 1, 2);
      state = applyAction(state, const RollDice(), config);
      state = applyAction(state, const EndTurn(), config);
      state = _primeNextRoll(state, 1, 2);
      state = applyAction(state, const RollDice(), config);
      state = applyAction(state, const EndTurn(), config);
      expect(state.season, Season.harvest);
      expect(state.players[0].storage, isEmpty);
      expect(state.players[0].plantings.length, 1);
      expect(state.players[0].plantings.first.seasonsGrown, 2);
    });
  });

  group('Stall-only FIFO selling and seasonal market', () {
    test('SellCrop requires landing on a marketStall, sells FIFO, drops price by sellImpact, and applies own-stall bonus',
        () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 120,
      );
      // p1 owns stall 5 (North Square Stall). Put newer lot before older lot to verify FIFO sorting!
      state = _ownTiles(state, 'p1', [5]);
      state = state.copyWith(
        players: [
          state.players[0].copyWith(
            position: 2,
            storage: const [
              CropLot(cropId: 'coffee', batches: 2, ageInSeasons: 0),
              CropLot(cropId: 'coffee', batches: 2, ageInSeasons: 3),
            ],
          ),
          state.players[1],
        ],
      );

      // Cannot sell before rolling even if standing on a stall.
      final onStallBeforeRoll = state.copyWith(
        players: [state.players[0].copyWith(position: 5), state.players[1]],
      );
      expect(
        () => applyAction(onStallBeforeRoll, const SellCrop('coffee', 1), config),
        throwsA(isA<RuleViolationException>()),
      );

      // Roll 1+2=3 from pos 2 -> lands on stall 5!
      state = _primeNextRoll(state, 1, 2);
      state = applyAction(state, const RollDice(), config);
      expect(state.players[0].position, 5);

      // Coffee: basePrice 20, sellImpact 3, marketSellBonus 3 (own stall).
      // Sell 3 batches:
      //   batch 1: 20 + 3 = 23 (market -> 17)
      //   batch 2: 17 + 3 = 20 (market -> 14)
      //   batch 3: 14 + 3 = 17 (market -> 11)
      //   total = 60; remaining storage should be 1 batch at ageInSeasons 0 (oldest 2 consumed first!).
      state = applyAction(state, const SellCrop('coffee', 3), config);
      expect(state.players[0].money, 560);
      expect(state.market.prices['coffee'], 11);
      expect(state.players[0].storage.length, 1);
      expect(state.players[0].storage.first.ageInSeasons, 0);
      expect(state.players[0].storage.first.batches, 1);
    });

    test('season changes recover prices 1 step toward basePrice and apply Harvest/Off-season nudges',
        () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 121,
      );
      // Set coffee (base 20, vol 3) low at 10, wheat (base 6, vol 1) high at 9.
      final customMarket = Map<String, int>.from(state.market.prices)
        ..['coffee'] = 10
        ..['wheat'] = 9;
      state = state.copyWith(
        season: Season.growing,
        market: MarketState(customMarket),
        players: [
          state.players[0].copyWith(position: 19),
          state.players[1].copyWith(position: 19),
        ],
      );

      // Advance Growing -> Harvest via full round (fallow 22):
      // coffee: 10 -> +1 recovery (11) -> -3 harvest nudge => 8
      // wheat:  9  -> -1 recovery (8)  -> -1 harvest nudge => 7
      state = _primeNextRoll(state, 1, 2);
      state = applyAction(state, const RollDice(), config);
      state = applyAction(state, const EndTurn(), config);
      state = _primeNextRoll(state, 1, 2);
      state = applyAction(state, const RollDice(), config);
      state = applyAction(state, const EndTurn(), config);
      expect(state.season, Season.harvest);
      expect(state.market.prices['coffee'], 8);
      expect(state.market.prices['wheat'], 7);

      // Advance Harvest -> Off-season via full round:
      // coffee: 8 -> +1 recovery (9) -> +3 off-season nudge => 12
      // wheat:  7 -> -1 recovery (6) -> +1 off-season nudge => 7
      state = state.copyWith(
        players: [
          state.players[0].copyWith(position: 19),
          state.players[1].copyWith(position: 19),
        ],
      );
      state = _primeNextRoll(state, 1, 2);
      state = applyAction(state, const RollDice(), config);
      state = applyAction(state, const EndTurn(), config);
      state = _primeNextRoll(state, 1, 2);
      state = applyAction(state, const RollDice(), config);
      state = applyAction(state, const EndTurn(), config);
      expect(state.season, Season.offSeason);
      expect(state.market.prices['coffee'], 12);
      expect(state.market.prices['wheat'], 7);
    });

    test('configurable marketRecoveryPerSeason recovers without overshooting basePrice',
        () {
      final tunedBoard = _readJson('packages/game_data/tuned_board_and_cards.json');
      final fastRecoveryConfig = GameConfig.fromJson(
        cropsJson: _readJson('packages/game_data/crops.json'),
        boardAndCardsJson: <String, dynamic>{
          ...tunedBoard,
          'rules': <String, dynamic>{
            ...tunedBoard['rules'] as Map<String, dynamic>,
            'marketRecoveryPerSeason': 5,
          },
        },
      );
      var state = createInitialState(
        config: fastRecoveryConfig,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 122,
      );
      // coffee base 20 -> set to 17 (within 5, should clamp at 20).
      // wheat base 6 -> set to 9 (within 5, should clamp at 6).
      final customMarket = Map<String, int>.from(state.market.prices)
        ..['coffee'] = 17
        ..['wheat'] = 9;
      state = state.copyWith(
        season: Season.planting,
        market: MarketState(customMarket),
        players: [
          state.players[0].copyWith(position: 19),
          state.players[1].copyWith(position: 19),
        ],
      );
      state = _primeNextRoll(state, 1, 2);
      state = applyAction(state, const RollDice(), fastRecoveryConfig);
      state = applyAction(state, const EndTurn(), fastRecoveryConfig);
      state = _primeNextRoll(state, 1, 2);
      state = applyAction(state, const RollDice(), fastRecoveryConfig);
      state = applyAction(state, const EndTurn(), fastRecoveryConfig);

      expect(state.season, Season.growing);
      expect(state.market.prices['coffee'], 20);
      expect(state.market.prices['wheat'], 6);
    });
  });
}
