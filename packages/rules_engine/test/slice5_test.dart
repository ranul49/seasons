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
  Set<UpgradeType> upgrades = const {},
}) {
  final updated = [
    for (final t in state.tiles)
      if (tileIndices.contains(t.index))
        t.copyWith(ownerId: ownerId, upgrades: upgrades)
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

  group('Competitive weather turns and disaster effects', () {
    test('eliminated player takes weatherTurn and draws/applies disaster card automatically',
        () {
      var state = createInitialState(
        config: config,
        players: [
          (id: 'p1', name: 'Ada'),
          (id: 'p2', name: 'Tunde'),
          (id: 'p3', name: 'Chidi'),
        ],
        seed: 300,
      );
      // p2 is eliminated (weather role). p1 is current player on postRoll.
      // p3 owns farm 1 (unprotected, planted) and farm 3 (irrigated, planted).
      // Tile 6 is unowned (must stay unaffected).
      state = _ownTiles(state, 'p3', [1]);
      state = _ownTiles(
        state,
        'p3',
        [3],
        upgrades: {UpgradeType.soil, UpgradeType.irrigation},
      );
      state = state.copyWith(
        phase: TurnPhase.postRoll,
        disasterDeck: const ['flash_flood', 'northern_drought'],
        disasterDiscard: const [],
        players: [
          state.players[0],
          state.players[1].copyWith(role: PlayerRole.weather),
          state.players[2].copyWith(
            plantings: const [
              PlantedCrop(tileIndex: 1, cropId: 'wheat', seasonsGrown: 1),
              PlantedCrop(tileIndex: 3, cropId: 'wheat', seasonsGrown: 1),
            ],
          ),
        ],
      );

      // p1 ends turn -> p2 is weather, so phase becomes weatherTurn!
      state = applyAction(state, const EndTurn(), config);
      expect(state.currentPlayerId, 'p2');
      expect(state.phase, TurnPhase.weatherTurn);

      // TriggerWeatherDisaster draws flash_flood (targets [1, 3], severity 1):
      // - farm 1 (no irrigation) loses its planted crop.
      // - farm 3 (irrigation: 1 - 1 = 0) keeps its planted crop!
      // - turn advances to p3 awaitingRoll.
      state = applyAction(state, const TriggerWeatherDisaster(), config);
      expect(state.lastDisasterCardId, 'flash_flood');
      expect(state.disasterDiscard, equals(['flash_flood']));
      expect(state.currentPlayerId, 'p3');
      expect(state.phase, TurnPhase.awaitingRoll);
      expect(state.players[2].plantings.length, 1);
      expect(state.players[2].plantings.first.tileIndex, 3);
    });

    test('reduceYield and damageStorage respect irrigation reduction and FIFO order',
        () {
      var state = createInitialState(
        config: config,
        players: [
          (id: 'p1', name: 'Ada'),
          (id: 'p2', name: 'Tunde'),
          (id: 'p3', name: 'Chidi'),
        ],
        seed: 301,
      );
      // p1 owns farm 1 (unprotected, seasonsGrown 2) and farm 3 (irrigated, seasonsGrown 2) in region 0,
      // plus farm 23 in region 2 (unprotected) with stored crops.
      state = _ownTiles(state, 'p1', [1, 23]);
      state = _ownTiles(
        state,
        'p1',
        [3],
        upgrades: {UpgradeType.soil, UpgradeType.irrigation},
      );
      state = state.copyWith(
        currentPlayerId: 'p2',
        phase: TurnPhase.weatherTurn,
        disasterDeck: const ['northern_drought', 'storage_rot'],
        disasterDiscard: const [],
        players: [
          state.players[0].copyWith(
            plantings: const [
              PlantedCrop(tileIndex: 1, cropId: 'wheat', seasonsGrown: 2),
              PlantedCrop(tileIndex: 3, cropId: 'wheat', seasonsGrown: 2),
            ],
            storage: const [
              CropLot(cropId: 'coffee', batches: 1, ageInSeasons: 0),
              CropLot(cropId: 'wheat', batches: 2, ageInSeasons: 3),
            ],
          ),
          state.players[1].copyWith(role: PlayerRole.weather),
          state.players[2],
        ],
      );

      // northern_drought (regions [0], reduceYield, severity 2):
      // - farm 1 drops 2 -> 0
      // - farm 3 (irrigated) drops 2 -> 1!
      state = applyAction(state, const TriggerWeatherDisaster(), config);
      final p1AfterDrought = state.players[0];
      expect(
        p1AfterDrought.plantings
            .firstWhere((p) => p.tileIndex == 1)
            .seasonsGrown,
        0,
      );
      expect(
        p1AfterDrought.plantings
            .firstWhere((p) => p.tileIndex == 3)
            .seasonsGrown,
        1,
      );

      // Now trigger storage_rot (regions [2, 3], damageStorage, severity 2):
      // Removes 2 oldest batches from p1's storage (the age-3 wheat lot)!
      state = state.copyWith(
        currentPlayerId: 'p2',
        phase: TurnPhase.weatherTurn,
      );
      state = applyAction(state, const TriggerWeatherDisaster(), config);
      expect(state.players[0].storage.length, 1);
      expect(state.players[0].storage.first.cropId, 'coffee');
    });

    test('soil adds +1 batch, multi-greenhouse adds +1 batch per house, and 25% mitigation reduces severity progressively',
        () {
      var state = createInitialState(
        config: config,
        players: [
          (id: 'p1', name: 'Ada'),
          (id: 'p2', name: 'Tunde'),
          (id: 'p3', name: 'Chidi'),
        ],
        seed: 302,
      );
<<<<<<< HEAD
      // Region 1 farms: 10, 12, 15. Give all to p1 plus two depots (13, 22 -> cap 8).
      // To test unprotected vs greenhouse-mitigated under even-building, keep 10 at 2 GH
      // and 12, 15 at 1 GH (max difference 1).
      state = _ownTiles(
        state,
        'p1',
        [10, 12, 15],
        upgrades: {UpgradeType.soil, UpgradeType.irrigation},
      );
      state = _ownTiles(state, 'p1', [13, 22]);
=======
      // Region 1 (Group 2) farms: 12, 14, 15. Give all to p1 plus two depots (13, 25 -> cap 8),
      // and unprotected farm 27 (also targeted by eastern_blight).
      state = _ownTiles(
        state,
        'p1',
        [12, 14, 15],
        upgrades: {UpgradeType.soil, UpgradeType.irrigation},
      );
      state = _ownTiles(state, 'p1', [13, 25, 27]);
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
      state = state.copyWith(
        players: [
          state.players[0].copyWith(money: 1000),
          state.players[1],
          state.players[2],
        ],
      );

<<<<<<< HEAD
      // Build evenly: 1 greenhouse each on 10, 12, 15, then a 2nd greenhouse on 10.
      state = applyAction(
        state,
        const BuyUpgrade(10, UpgradeType.greenhouse),
        config,
      );
      state = applyAction(
        state,
        const BuyUpgrade(12, UpgradeType.greenhouse),
        config,
      );
      state = applyAction(
        state,
        const BuyUpgrade(15, UpgradeType.greenhouse),
        config,
      );
      state = applyAction(
        state,
        const BuyUpgrade(10, UpgradeType.greenhouse),
        config,
      );
      expect(state.tiles[10].greenhouseCount, 2);
=======
      // Build 1 greenhouse evenly across 12, 14, 15, then a 2nd on farm 12.
      state = applyAction(state, const BuyUpgrade(12, UpgradeType.greenhouse), config);
      state = applyAction(state, const BuyUpgrade(14, UpgradeType.greenhouse), config);
      state = applyAction(state, const BuyUpgrade(15, UpgradeType.greenhouse), config);
      state = applyAction(state, const BuyUpgrade(12, UpgradeType.greenhouse), config);
      expect(state.tiles[12].greenhouseCount, 2);
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36

      // Region 0 farm 1 (unprotected) + farm 10 (2 GH) with flash_flood / eastern_blight:
      // Use eastern_blight (targets region 1, destroyGrowingCrops, severity 3) on 10 (2 GH)
      // and un-upgraded farm 24 (in southern tiles targeted by eastern_blight).
      state = _ownTiles(state, 'p1', [24]);
      state = state.copyWith(
        currentPlayerId: 'p2',
        phase: TurnPhase.weatherTurn,
<<<<<<< HEAD
        disasterDeck: const ['eastern_blight'], // targets region 1 + tile 24, destroyGrowingCrops, severity 3
=======
        disasterDeck: const ['eastern_blight'], // targets region 1 & tile 27, destroyGrowingCrops, severity 3
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
        disasterDiscard: const [],
        players: [
          state.players[0].copyWith(
            plantings: const [
<<<<<<< HEAD
              PlantedCrop(tileIndex: 10, cropId: 'coffee', seasonsGrown: 4),
              PlantedCrop(tileIndex: 24, cropId: 'coffee', seasonsGrown: 4),
=======
              PlantedCrop(tileIndex: 12, cropId: 'coffee', seasonsGrown: 4),
              PlantedCrop(tileIndex: 27, cropId: 'coffee', seasonsGrown: 4),
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
            ],
          ),
          state.players[1].copyWith(role: PlayerRole.weather),
          state.players[2],
        ],
      );

      // eastern_blight (severity 3):
<<<<<<< HEAD
      // - farm 24 (unprotected): crop destroyed!
      // - farm 10 (irrigation: 3-1=2; 2 greenhouses => 50% mitigation => severity 1, downgraded to reduceYield):
=======
      // - farm 27 (unprotected): crop destroyed!
      // - farm 12 (irrigation: 3-1=2; 2 greenhouses => 50% mitigation => severity 1, downgraded to reduceYield):
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
      //   crop survives with seasonsGrown 4 -> 3!
      state = applyAction(state, const TriggerWeatherDisaster(), config);
      expect(state.players[0].plantings.length, 1);
      expect(state.players[0].plantings.first.tileIndex, 12);
      expect(state.players[0].plantings.first.seasonsGrown, 3);

      // Switch back to p1 to harvest farm 12:
      state = state.copyWith(
        currentPlayerId: 'p1',
        phase: TurnPhase.postRoll,
        players: [
          state.players[0].copyWith(
            plantings: const [
              PlantedCrop(tileIndex: 12, cropId: 'coffee', seasonsGrown: 4),
            ],
          ),
          state.players[1],
          state.players[2],
        ],
      );
      // Harvest farm 12: base 1 + region 1 + soil 1 + 2 greenhouses = 5 batches!
      state = applyAction(state, const HarvestCrop(12), config);
      expect(state.players[0].storage.first.batches, 5);

      // Selling 1 greenhouse leaves 1 greenhouse remaining.
      state = applyAction(
        state,
        const SellUpgrade(12, UpgradeType.greenhouse),
        config,
      );
      expect(state.tiles[12].greenhouseCount, 1);
      expect(state.tiles[12].upgrades.contains(UpgradeType.greenhouse), isTrue);
    });
  });

  group('Co-op mode: wealth target, debt loss, and card-triggered disasters', () {
    test('Co-op wins immediately when combined cash reaches coopWealthTarget',
        () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 310,
        mode: GameMode.coop,
      );
      // Set cash so combined = 3995 (target 4000), p1 on stall 5 with 1 coffee (basePrice 20).
      state = state.copyWith(
        phase: TurnPhase.postRoll,
        players: [
          state.players[0].copyWith(
            money: 2000,
            position: 5,
            storage: const [CropLot(cropId: 'coffee', batches: 1)],
          ),
          state.players[1].copyWith(money: 1995),
        ],
      );

      state = applyAction(state, const SellCrop('coffee', 1), config);
      expect(state.phase, TurnPhase.gameOver);
      expect(state.outcome?.coopWon, isTrue);
      expect(state.outcome?.reason, 'coopWealthTargetReached');
    });

    test('Co-op draws a disaster automatically when a season advances', () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 313,
        mode: GameMode.coop,
      );
      state = _ownTiles(state, 'p1', [1]);
      state = state.copyWith(
        disasterDeck: const ['flash_flood'],
        disasterDiscard: const [],
        players: [
          state.players[0].copyWith(
            position: 19,
            plantings: const [
              PlantedCrop(tileIndex: 1, cropId: 'coffee', seasonsGrown: 0),
            ],
          ),
          state.players[1].copyWith(position: 19),
        ],
      );

      // Completing a full round (everyRound default) advances season (Planting -> Growing)
      // and triggers Co-op season disaster!
      state = _primeNextRoll(state, 1, 2);
      state = applyAction(state, const RollDice(), config);
      state = applyAction(state, const EndTurn(), config);
      state = _primeNextRoll(state, 1, 2);
      state = applyAction(state, const RollDice(), config);
      state = applyAction(state, const EndTurn(), config);
      expect(state.season, Season.growing);
      expect(state.lastDisasterCardId, 'flash_flood');
      expect(state.players[0].plantings, isEmpty);
    });

    test('Co-op loses for everyone if a player declares bankruptcy on a debt',
        () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 311,
        mode: GameMode.coop,
      );
      state = state.copyWith(
        phase: TurnPhase.resolvingDebt,
        pendingDebt: const PendingDebt(
          debtorId: 'p1',
          amount: 100,
          reason: 'levy',
        ),
        players: [
          state.players[0].copyWith(money: 10),
          state.players[1].copyWith(money: 1000),
        ],
      );

      state = applyAction(state, const DeclareBankruptcy(), config);
      expect(state.phase, TurnPhase.gameOver);
      expect(state.outcome?.coopWon, isFalse);
      expect(state.outcome?.reason, 'coopDebtFailed');
    });

    test('Event card triggerDisaster applies escalating Co-op disaster by year',
        () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 312,
        mode: GameMode.coop,
      );
      // Year 2 => escalation +1; northern_drought (severity 2) becomes severity 3!
      // p1 owns irrigated farm 3 (effective 3 - 1 = 2) with seasonsGrown = 3.
      state = _ownTiles(
        state,
        'p1',
        [3],
        upgrades: {UpgradeType.soil, UpgradeType.irrigation},
      );
      state = state.copyWith(
        year: 2,
        eventDecks: {
          'farmersGuild': const ['fg_storm_front_alert'],
          'courierPost': state.eventDecks['courierPost'] ?? const [],
        },
        disasterDeck: const ['northern_drought'],
        players: [
          state.players[0].copyWith(
            position: 0,
            plantings: const [
              PlantedCrop(tileIndex: 3, cropId: 'coffee', seasonsGrown: 3),
            ],
          ),
          state.players[1],
        ],
      );

      state = _primeNextRoll(state, 1, 1); // lands on Event tile 2 -> draws fg_storm_front_alert
      state = applyAction(state, const RollDice(), config);

      expect(state.lastEventCardId, 'fg_storm_front_alert');
      expect(state.lastDisasterCardId, 'northern_drought');
      // 3 - (2 + 1 escalation - 1 irrigation) = 1 season grown remaining!
      expect(state.players[0].plantings.first.seasonsGrown, 1);
    });
  });

  group('Deterministic end-to-end replay', () {
    test('replaying identical actions with identical seed produces identical states',
        () {
      final actions = <GameAction>[
        const RollDice(),
        const EndTurn(),
        const RollDice(),
        const EndTurn(),
        const RollDice(),
      ];

      GameState run(int seed) {
        var s = createInitialState(
          config: config,
          players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
          seed: seed,
        );
        for (final a in actions) {
          if (s.phase == TurnPhase.awaitingBuyDecision) {
            s = applyAction(s, const DeclineBuy(), config);
          }
          while (a is EndTurn && s.canRollAgain) {
            s = applyAction(s, const RollDice(), config);
            if (s.phase == TurnPhase.awaitingBuyDecision) {
              s = applyAction(s, const DeclineBuy(), config);
            }
          }
          s = applyAction(s, a, config);
        }
        return s;
      }

      final a = run(999);
      final b = run(999);

      expect(a.rngCounter, b.rngCounter);
      expect(a.currentPlayerId, b.currentPlayerId);
      expect(a.players.map((p) => p.position), b.players.map((p) => p.position));
      expect(a.players.map((p) => p.money), b.players.map((p) => p.money));
      expect(a.eventDeck, b.eventDeck);
      expect(a.disasterDeck, b.disasterDeck);
    });
  });
}
