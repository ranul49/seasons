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
    test('farm charges nothing; depot grants temp capacity; route scales by owned routes',
        () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 100,
      );
      // p2 owns farm (1), depot (4, fee 8), and 2 routes (5 and 14, fee 10 each).
      state = _ownTiles(state, 'p2', [1, 4, 5, 14]);
      state = state.copyWith(
        players: [
          state.players[0].copyWith(position: 0, startPassCount: 2),
          state.players[1],
        ],
      );

      // Roll 1+2=3? Wait: farm is 1, depot is 4, route is 5. Roll (1,3)=4 -> depot 4.
      state = _primeNextRoll(state, 1, 3);
      state = applyAction(state, const RollDice(), config);
      expect(state.players[0].position, 4);
      expect(state.players[0].money, 500 - 8);
      expect(state.players[1].money, 500 + 8);
      expect(state.players[0].tempStorageCapacity, config.rules.depotCapacity);
      state = applyAction(state, const EndTurn(), config);

      // Next turn for p1: reset back to p1 at pos 3, roll (1, 1)? No, (1, 1)=2 -> route 5 (2 routes owned => 20 toll).
      state = state.copyWith(
        currentPlayerId: 'p1',
        phase: TurnPhase.awaitingRoll,
        players: [
          state.players[0].copyWith(position: 3),
          state.players[1],
        ],
      );
      state = _primeNextRoll(state, 1, 2); // pos 6 (farm) -> wait, let's hit 5!
      state = state.copyWith(
        players: [state.players[0].copyWith(position: 2), state.players[1]],
      );
      state = _primeNextRoll(state, 1, 2); // 2+3=5 (Timber Road)
      state = applyAction(state, const RollDice(), config);
      expect(state.players[0].position, 5);
      expect(state.players[0].money, 492 - 20);
      expect(state.players[1].money, 508 + 20);
    });

    test('mortgaged depot charges no toll and grants no temporary storage', () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 101,
      );
      state = _ownTiles(state, 'p2', [4], mortgaged: true);
      state = _primeNextRoll(state, 1, 3); // pos 4 (depot)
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
      state = _ownTiles(state, 'p2', [5, 14]); // 20 toll at tile 5
      state = state.copyWith(
        players: [state.players[0].copyWith(money: 10), state.players[1]],
      );
      state = _primeNextRoll(state, 2, 3); // lands on 5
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
          state.players[0].copyWith(position: 9, inCustomsHold: true),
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
      // Region 0 farms: indices 1, 3, 6. Give all to p1, plus no depot yet.
      state = _ownTiles(state, 'p1', [1, 3, 6]);
      state = applyAction(state, const PlantCrop(1, 'tomatoes'), config);

      // Advance season via full round (everyRound default): p1 lands on fallow 18 and ends turn,
      // p2 lands on fallow 18 and ends turn -> round 2 (Growing!).
      state = state.copyWith(
        players: [
          state.players[0].copyWith(position: 15),
          state.players[1].copyWith(position: 15),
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

      // Give p1 a depot (tile 4) -> capacity 4. Harvest yields 2 batches (region bonus!).
      state = _ownTiles(state, 'p1', [4]);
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
      // depot 4, and stored tomatoes (age 0, shelfLife 1) + tempStorageCapacity 4.
      state = _ownTiles(state, 'p1', [1, 4]);
      state = state.copyWith(
        players: [
          state.players[0].copyWith(
            position: 15,
            tempStorageCapacity: 4,
            plantings: const [PlantedCrop(tileIndex: 1, cropId: 'tomatoes')],
            storage: const [CropLot(cropId: 'tomatoes', batches: 1, ageInSeasons: 0)],
          ),
          state.players[1].copyWith(position: 15),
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
          state.players[0].copyWith(position: 15),
          state.players[1].copyWith(position: 15),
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
      // p1 owns stall 7 (North Square Stall). Put newer lot before older lot to verify FIFO sorting!
      state = _ownTiles(state, 'p1', [7]);
      state = state.copyWith(
        players: [
          state.players[0].copyWith(
            position: 4,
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
        players: [state.players[0].copyWith(position: 7), state.players[1]],
      );
      expect(
        () => applyAction(onStallBeforeRoll, const SellCrop('coffee', 1), config),
        throwsA(isA<RuleViolationException>()),
      );

      // Roll 1+2=3 from pos 4 -> lands on stall 7!
      state = _primeNextRoll(state, 1, 2);
      state = applyAction(state, const RollDice(), config);
      expect(state.players[0].position, 7);

      // Coffee: basePrice 20, sellImpact 3, marketSellBonus 2 (own stall).
      // Sell 3 batches:
      //   batch 1: 20 + 2 = 22 (market -> 17)
      //   batch 2: 17 + 2 = 19 (market -> 14)
      //   batch 3: 14 + 2 = 16 (market -> 11)
      //   total = 57; remaining storage should be 1 batch at ageInSeasons 0 (oldest 2 consumed first!).
      state = applyAction(state, const SellCrop('coffee', 3), config);
      expect(state.players[0].money, 557);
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
          state.players[0].copyWith(position: 15),
          state.players[1].copyWith(position: 15),
        ],
      );

      // Advance Growing -> Harvest via full round:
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
          state.players[0].copyWith(position: 15),
          state.players[1].copyWith(position: 15),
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
  });
}
