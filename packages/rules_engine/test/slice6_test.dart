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

void main() {
  late GameConfig tunedConfig;

  setUp(() {
    tunedConfig = GameConfig.fromJson(
      cropsJson: _readJson('packages/game_data/crops.json'),
      boardAndCardsJson:
          _readJson('packages/game_data/tuned_board_and_cards.json'),
    );
  });

  group('44-tile 8-color-group board & 2 event card stacks', () {
    test('board has 44 tiles, 8 farm color groups (6x3 + 2x2), 3 depots, 3 stalls, and 6 split event tiles',
        () {
      expect(tunedConfig.tiles.length, equals(44));
      expect(tunedConfig.colorGroups.length, equals(8));

      final farmsByGroup = <int, int>{};
      var routeCount = 0;
      var depotCount = 0;
      var stallCount = 0;
      var levyCount = 0;
      var courierPostTiles = 0;
      var farmersGuildTiles = 0;

      for (final tile in tunedConfig.tiles) {
        if (tile.type == TileType.farm) {
          expect(tile.effectiveColorGroup, isNotNull);
          farmsByGroup[tile.effectiveColorGroup!] =
              (farmsByGroup[tile.effectiveColorGroup!] ?? 0) + 1;
        } else {
          expect(
            tile.effectiveColorGroup,
            isNull,
            reason: 'Non-farm tile ${tile.name} must not belong to a color group',
          );
        }
        if (tile.type == TileType.route) routeCount++;
        if (tile.type == TileType.depot) depotCount++;
        if (tile.type == TileType.marketStall) stallCount++;
        if (tile.type == TileType.levy) levyCount++;
        if (tile.type == TileType.event) {
          if (tile.deckId == 'courierPost') courierPostTiles++;
          if (tile.deckId == 'farmersGuild') farmersGuildTiles++;
        }
      }

      final sizes = farmsByGroup.values.toList()..sort();
      expect(sizes, equals([2, 2, 3, 3, 3, 3, 3, 3]));
      expect(routeCount, equals(4));
      expect(depotCount, equals(3));
      expect(stallCount, equals(3));
      expect(levyCount, equals(2));
      expect(courierPostTiles, equals(3));
      expect(farmersGuildTiles, equals(3));
    });

    test('createInitialState creates separate shuffled decks and drawing draws only from matching deck',
        () {
      var state = createInitialState(
        config: tunedConfig,
        players: const [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 7,
      );

      final initialCp = List<String>.from(state.eventDecks['courierPost']!);
      final initialFg = List<String>.from(state.eventDecks['farmersGuild']!);
      expect(initialCp, hasLength(16));
      expect(initialFg, hasLength(16));

      const courierAllowed = {
        EventEffectKind.getOutOfCustomsHold,
        EventEffectKind.changeMoney,
        EventEffectKind.moveToTile,
        EventEffectKind.moveRelative,
        EventEffectKind.moveToNearestRouteDoubleToll,
        EventEffectKind.moveToNearestUtilityDoubleToll,
        EventEffectKind.sendToCustomsHold,
        EventEffectKind.collectFromEachPlayer,
      };
      const guildAllowed = {
        EventEffectKind.addCrop,
        EventEffectKind.removeCrop,
        EventEffectKind.changeMarketPrice,
        EventEffectKind.modifyNextHarvestYield,
        EventEffectKind.modifyNextPlantCost,
        EventEffectKind.perUpgradeAssessment,
        EventEffectKind.triggerDisaster,
      };

      for (final cardId in initialCp) {
        expect(
          courierAllowed.contains(tunedConfig.eventCardsById[cardId]!.effectKind),
          isTrue,
          reason: '$cardId in courierPost must be movement/cash/customs',
        );
      }
      for (final cardId in initialFg) {
        expect(
          guildAllowed.contains(tunedConfig.eventCardsById[cardId]!.effectKind),
          isTrue,
          reason: '$cardId in farmersGuild must be farm/market/yield/seed',
        );
      }

      // Place p1 at tile 0 and roll 1+1=2 to land on tile 2 (Farmer's Guild).
      state = state.copyWith(
        eventDecks: {
          'courierPost': initialCp,
<<<<<<< HEAD
          'farmersGuild': ['fg_coffee_shortage', 'fg_seed_cost_spike'],
=======
          'farmersGuild': ['fg_coffee_shortage', 'fg_soil_inoculant'],
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
        },
        eventDiscards: const {
          'courierPost': [],
          'farmersGuild': [],
        },
      );
      final c1 = _findCounterForRoll(state.seed, state.rngCounter, 1, 1);
      state = applyAction(
        state.copyWith(rngCounter: c1),
        const RollDice(),
        tunedConfig,
      );

      expect(state.lastEventCardId, equals('fg_coffee_shortage'));
      expect(
        state.eventDecks['farmersGuild'],
<<<<<<< HEAD
        equals(['fg_seed_cost_spike']),
      );
      expect(state.eventDiscards['farmersGuild'], equals(['fg_coffee_shortage']));
=======
        equals(['fg_soil_inoculant', 'fg_coffee_shortage']),
      );
      expect(state.eventDiscards['farmersGuild'], isEmpty);
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
      expect(state.eventDecks['courierPost'], equals(initialCp));
      expect(state.eventDiscards['courierPost'], isEmpty);

      // Move p1 onto tile 8 (Courier Post) by rolling 2+4=6 from tile 2.
      state = state.copyWith(
        eventDecks: {
<<<<<<< HEAD
          'courierPost': ['cp_bumper_grant'],
=======
          'courierPost': ['cp_bank_grant', 'cp_export_dividend'],
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
          'farmersGuild': state.eventDecks['farmersGuild']!,
        },
      );
      final c2 = _findCounterForRoll(state.seed, state.rngCounter, 2, 4);
      state = applyAction(
        state.copyWith(rngCounter: c2),
        const RollDice(),
        tunedConfig,
      );

<<<<<<< HEAD
      expect(state.lastEventCardId, equals('cp_bumper_grant'));
      expect(state.eventDecks['courierPost'], isEmpty);
      expect(state.eventDiscards['courierPost'], equals(['cp_bumper_grant']));
      expect(
        state.eventDecks['farmersGuild'],
        equals(['fg_seed_cost_spike']),
=======
      expect(state.lastEventCardId, equals('cp_bank_grant'));
      expect(
        state.eventDecks['courierPost'],
        equals(['cp_export_dividend', 'cp_bank_grant']),
      );
      expect(state.eventDiscards['courierPost'], isEmpty);
      expect(
        state.eventDecks['farmersGuild'],
        equals(['fg_soil_inoculant', 'fg_coffee_shortage']),
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
      );

      // Repeated Farmer's Guild draws keep count constant at 16 and shuffle picked card under.
      var fresh = createInitialState(
        config: tunedConfig,
        players: const [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 42,
      );
      final startFg = List<String>.from(fresh.eventDecks['farmersGuild']!);
      for (var d = 0; d < 10; d++) {
        final topCard = fresh.eventDecks['farmersGuild']!.first;
        final c = _findCounterForRoll(fresh.seed, fresh.rngCounter, 1, 1);
        fresh = fresh.copyWith(
          rngCounter: c,
          phase: TurnPhase.awaitingRoll,
          canRollAgain: false,
          players: [
            fresh.players[0].copyWith(
              position: 0,
              doublesStreak: 0,
              inCustomsHold: false,
            ),
            fresh.players[1],
          ],
        );
        fresh = applyAction(fresh, const RollDice(), tunedConfig);
        expect(fresh.eventDrawSeq, equals(d + 1));
        expect(fresh.eventDecks['farmersGuild']!.length, equals(startFg.length));
        expect(fresh.eventDecks['farmersGuild']!.first, isNot(equals(topCard)));
        expect(fresh.eventDiscards['farmersGuild'], isEmpty);
      }
    });

    test('decks are split by theme and only Courier Post holds Get Out of Customs Hold',
        () {
      final getOutCards = tunedConfig.eventCardsById.values
          .where((c) => c.effectKind == EventEffectKind.getOutOfCustomsHold)
          .toList();
      expect(getOutCards, hasLength(1));
      expect(getOutCards.first.deck, equals('courierPost'));

      for (final card in tunedConfig.eventCardsById.values) {
        if (card.deck == 'courierPost') {
          expect(
            card.effectKind,
            isNot(
              anyOf(
                EventEffectKind.changeMarketPrice,
                EventEffectKind.addCrop,
                EventEffectKind.removeCrop,
                EventEffectKind.advanceGrowingCrops,
                EventEffectKind.perFarmMoney,
                EventEffectKind.perUpgradeAssessment,
                EventEffectKind.triggerDisaster,
              ),
            ),
          );
        } else if (card.deck == 'farmersGuild') {
          expect(
            card.effectKind,
            isNot(
              anyOf(
                EventEffectKind.getOutOfCustomsHold,
                EventEffectKind.moveToTile,
                EventEffectKind.moveRelative,
                EventEffectKind.moveToNearestRouteDoubleToll,
                EventEffectKind.moveToNearestUtilityDoubleToll,
                EventEffectKind.sendToCustomsHold,
                EventEffectKind.changeMoney,
                EventEffectKind.collectFromEachPlayer,
              ),
            ),
          );
        }
      }
    });

    test('farm upgrade and harvest bonus follow 8 color groups rather than 4 geographic regions',
        () {
      var state = createInitialState(
        config: tunedConfig,
        players: const [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 19,
      );

      // Region 0 contains Color Group 0 (tiles 1, 3) AND Color Group 1 (tiles 7, 9, 10).
      // Owning tiles 1 & 3 (plus depot 13 for storage) gives complete Group 0 without needing 7, 9, 10.
      final tiles = [
        for (final t in state.tiles)
          if (t.index == 1 || t.index == 3 || t.index == 7 || t.index == 13)
            t.copyWith(ownerId: 'p1')
          else
            t,
      ];
      state = state.copyWith(tiles: List<TileState>.unmodifiable(tiles));

      // Upgrading tile 1 (Color Group 0) succeeds.
      state = applyAction(
        state,
        const BuyUpgrade(1, UpgradeType.soil),
        tunedConfig,
      );
      expect(state.tiles[1].upgrades, contains(UpgradeType.soil));

      // Upgrading tile 7 (Color Group 1, missing 9 & 10) fails.
      expect(
        () => applyAction(
          state,
          const BuyUpgrade(7, UpgradeType.soil),
          tunedConfig,
        ),
        throwsA(isA<RuleViolationException>()),
      );
    });

    test('using a kept Get Out card shuffles it back under its originating deck', () {
      var state = createInitialState(
        config: tunedConfig,
        players: const [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 31,
      );

      final cpWithoutPass = state.eventDecks['courierPost']!
          .where((id) => id != 'cp_customs_pass')
          .toList();
      final p1 = state.players[0].copyWith(
        getOutCards: 1,
        inCustomsHold: true,
        customsHoldTries: 1,
      );
      state = state.copyWith(
        players: [p1, state.players[1]],
        eventDecks: {
          'courierPost': cpWithoutPass,
          'farmersGuild': state.eventDecks['farmersGuild']!,
        },
        eventDiscards: const {
          'courierPost': [],
          'farmersGuild': [],
        },
      );

      state = applyAction(state, const UseGetOutCard(), tunedConfig);
      expect(state.players[0].inCustomsHold, isFalse);
      expect(state.eventDecks['courierPost'], contains('cp_customs_pass'));
      expect(state.eventDecks['courierPost']!.length, equals(cpWithoutPass.length + 1));
      expect(state.eventDiscards['courierPost'], isEmpty);
      expect(state.eventDiscards['farmersGuild'], isEmpty);
    });

    test('Monopoly pricing, per-group house costs, farm rent ladder, and exponential route tolls',
        () {
      var state = createInitialState(
        config: tunedConfig,
        players: const [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 55,
      );

      // Starting cash $1500, Start payout $150, Royal Valley $400.
      expect(state.players[0].money, equals(1500));
      expect(tunedConfig.rules.startPayout, equals(150));
      expect(tunedConfig.tiles[43].price, equals(400));

      // Per-group house costs: $50 on Group 0 (tile 1), $200 on Group 7 (tile 43).
      expect(tunedConfig.upgradeCostFor(1, UpgradeType.soil), equals(50));
      expect(tunedConfig.upgradeCostFor(43, UpgradeType.greenhouse), equals(200));

      // Partial ownership of Group 7 (tile 43 only): base rent $50.
      state = state.copyWith(
        tiles: [
          for (final t in state.tiles)
            if (t.index == 43) t.copyWith(ownerId: 'p2') else t,
        ],
      );
      expect(
        calculateTileToll(state, tunedConfig, tunedConfig.tiles[43], 'p2'),
        equals(50),
      );

      // Full Group 7 (tiles 41 & 43): unupgraded rent doubles to $100.
      state = state.copyWith(
        tiles: [
          for (final t in state.tiles)
            if (t.index == 41 || t.index == 43) t.copyWith(ownerId: 'p2') else t,
        ],
      );
      expect(
        calculateTileToll(state, tunedConfig, tunedConfig.tiles[43], 'p2'),
        equals(100),
      );

      // With Soil, Irrigation, and 1..4 Greenhouses, rent climbs to $1700.
      state = state.copyWith(
        tiles: [
          for (final t in state.tiles)
            if (t.index == 43)
              t.copyWith(
                ownerId: 'p2',
                upgrades: {
                  UpgradeType.soil,
                  UpgradeType.irrigation,
                  UpgradeType.greenhouse,
                },
                greenhouseCount: 4,
              )
            else
              t,
        ],
      );
      expect(
        calculateTileToll(state, tunedConfig, tunedConfig.tiles[43], 'p2'),
        equals(1700),
      );

      // Landing on tile 1 (baseRent $2) with p2 owning only tile 1 deducts $2.
      final landingState = createInitialState(
        config: tunedConfig,
        players: const [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 77,
      ).copyWith(
        tiles: [
          for (final t in state.tiles)
            if (t.index == 1)
              t.copyWith(ownerId: 'p2')
            else if (t.index == 6 || t.index == 16 || t.index == 28)
              t.copyWith(ownerId: 'p2')
            else
              t.copyWith(ownerId: null, upgrades: const {}, greenhouseCount: 0),
        ],
      );
      // 3 routes owned -> $25 * 2^(3-1) = $100.
      expect(
        calculateTileToll(
          landingState,
          tunedConfig,
          tunedConfig.tiles[6],
          'p2',
        ),
        equals(100),
      );

      // From pos 43, rolling 1+1=2 lands on tile 1 (passes Start +$150, pays $2 rent to p2).
      final p1At43 = landingState.players[0].copyWith(position: 43);
      final c = _findCounterForRoll(
        landingState.seed,
        landingState.rngCounter,
        1,
        1,
      );
      final afterRoll = applyAction(
        landingState.copyWith(
          players: [p1At43, landingState.players[1]],
          rngCounter: c,
        ),
        const RollDice(),
        tunedConfig,
      );
      expect(afterRoll.players[0].position, equals(1));
      expect(afterRoll.players[0].money, equals(1500 + 150 - 2));
      expect(afterRoll.players[1].money, equals(1500 + 2));
    });

    test('32-greenhouse bank cap blocks shortages and Export Conservatory trades 4 greenhouses back',
        () {
      var state = createInitialState(
        config: tunedConfig,
        players: const [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 91,
      );

<<<<<<< HEAD
      // Give p1 full Group 0 (1, 3 at 2 GH), Group 1 (6, 8, 9 at 4 GH),
      // Group 2 (11, 13, 14 at 4 GH), and Group 7 (37, 39 at 2 GH) (= 32 total on board).
      final fourGhFarms = {6, 8, 9, 11, 13, 14};
      final twoGhFarms = {1, 3, 37, 39};
=======
      // Give p1 full Group 0 (1, 3), full Group 1 (7, 9, 10), full Group 2 (12, 14, 15),
      // and full Group 7 (41, 43) with 8 tiles at 4 greenhouses each (= 32 total on board).
      final eightFarmsWithFour = {1, 3, 7, 9, 10, 12, 14, 15};
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
      state = state.copyWith(
        players: [state.players[0].copyWith(money: 5000), state.players[1]],
        tiles: [
          for (final t in state.tiles)
            if (fourGhFarms.contains(t.index))
              t.copyWith(
                ownerId: 'p1',
                upgrades: const {
                  UpgradeType.soil,
                  UpgradeType.irrigation,
                  UpgradeType.greenhouse,
                },
                greenhouseCount: 4,
              )
<<<<<<< HEAD
            else if (twoGhFarms.contains(t.index))
=======
            else if (t.index == 41 || t.index == 43)
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
              t.copyWith(
                ownerId: 'p1',
                upgrades: const {
                  UpgradeType.soil,
                  UpgradeType.irrigation,
                  UpgradeType.greenhouse,
                },
                greenhouseCount: 2,
              )
            else
              t,
        ],
      );

      expect(bankGreenhousesUsed(state), equals(32));
      expect(bankGreenhousesRemaining(state, tunedConfig), equals(0));

      // Bank out of greenhouses -> buying a 33rd greenhouse on tile 43 fails!
      expect(
        () => applyAction(
          state,
          const BuyUpgrade(43, UpgradeType.greenhouse),
          tunedConfig,
        ),
        throwsA(isA<RuleViolationException>()),
      );

      // Upgrading tile 15 (Blossom Ridge) to Export Conservatory returns 4 greenhouses!
      state = applyAction(
        state,
        const BuyUpgrade(15, UpgradeType.conservatory),
        tunedConfig,
      );
      expect(
        state.tiles[15].upgrades.contains(UpgradeType.conservatory),
        isTrue,
      );
      expect(state.tiles[15].greenhouseCount, equals(0));
      expect(bankGreenhousesUsed(state), equals(28));
      expect(bankGreenhousesRemaining(state, tunedConfig), equals(4));
      expect(bankConservatoriesRemaining(state, tunedConfig), equals(11));
      expect(
        calculateTileToll(state, tunedConfig, tunedConfig.tiles[15], 'p1'),
        equals(900),
      );

<<<<<<< HEAD
      // Now 4 greenhouses are available again for Group 7 (37 & 39: 2->3->4) -> Conservatory ($2,000)!
      for (var i = 0; i < 2; i++) {
        state = applyAction(
          state,
          const BuyUpgrade(37, UpgradeType.greenhouse),
          tunedConfig,
        );
        state = applyAction(
          state,
          const BuyUpgrade(39, UpgradeType.greenhouse),
          tunedConfig,
        );
=======
      // Now 4 greenhouses are available again! Build 41 & 43 evenly up to 2 GH,
      // then trade 12 to Conservatory to free 4 more GH, finish 41 & 43 to 4 GH,
      // and upgrade 43 -> Export Conservatory ($2,000 rent).
      for (var i = 0; i < 2; i++) {
        state = applyAction(state, const BuyUpgrade(41, UpgradeType.greenhouse), tunedConfig);
        state = applyAction(state, const BuyUpgrade(43, UpgradeType.greenhouse), tunedConfig);
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
      }
      state = applyAction(
        state,
        const BuyUpgrade(12, UpgradeType.conservatory),
        tunedConfig,
      );
      for (var i = 0; i < 2; i++) {
        state = applyAction(state, const BuyUpgrade(41, UpgradeType.greenhouse), tunedConfig);
        state = applyAction(state, const BuyUpgrade(43, UpgradeType.greenhouse), tunedConfig);
      }
      state = applyAction(
        state,
        const BuyUpgrade(43, UpgradeType.conservatory),
        tunedConfig,
      );
      expect(
        calculateTileToll(state, tunedConfig, tunedConfig.tiles[43], 'p1'),
        equals(2000),
      );

      // Selling Royal Valley conservatory refunds $100 and restores 4 greenhouses from bank.
      final moneyBeforeSell = state.players[0].money;
      state = applyAction(
        state,
        const SellUpgrade(43, UpgradeType.conservatory),
        tunedConfig,
      );
      expect(state.players[0].money, equals(moneyBeforeSell + 100));
      expect(state.tiles[43].upgrades.contains(UpgradeType.conservatory), isFalse);
      expect(state.tiles[43].greenhouseCount, equals(4));
    });

<<<<<<< HEAD
    test('Expanded 16-card events handle 2x nearest route, per-upgrade/per-farm assessments, crop growth, and gala collect',
=======
    test('Expanded 16-card events handle 2x nearest route, cash dividend, upgrade assessment, yield boost, and seed discount',
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
        () {
      var state = createInitialState(
        config: tunedConfig,
        players: const [
          (id: 'p1', name: 'Ada'),
          (id: 'p2', name: 'Tunde'),
          (id: 'p3', name: 'Chidi'),
        ],
        seed: 77,
      );

      // p2 owns 2 routes (6, 16). p1 on tile 2 rolls 2+4=6 onto tile 8 (Courier Post)
      // drawing cp_nearest_route_1 -> lands on tile 16 paying 2 * $50 = $100 toll!
      state = state.copyWith(
        players: [
          state.players[0].copyWith(
            position: 2,
            money: 1500,
            plantings: const [
              PlantedCrop(tileIndex: 1, cropId: 'wheat', seasonsGrown: 0),
            ],
          ),
          state.players[1].copyWith(money: 1500),
          state.players[2].copyWith(money: 1500),
        ],
        tiles: [
          for (final t in state.tiles)
            if (t.index == 6 || t.index == 16)
              t.copyWith(ownerId: 'p2')
            else if (t.index == 1)
              t.copyWith(
                ownerId: 'p1',
                upgrades: const {
                  UpgradeType.soil,
                  UpgradeType.irrigation,
                  UpgradeType.greenhouse,
                },
                greenhouseCount: 3,
              )
            else if (t.index == 3)
              t.copyWith(
                ownerId: 'p1',
                upgrades: const {
                  UpgradeType.soil,
                  UpgradeType.irrigation,
                  UpgradeType.conservatory,
                },
              )
            else if (t.index == 13)
              t.copyWith(ownerId: 'p1')
            else
              t,
        ],
        eventDecks: {
<<<<<<< HEAD
          'courierPost': [
            'cp_nearest_route_1',
            'cp_harvest_gala',
            'cp_back_three',
          ],
          'farmersGuild': ['fg_general_repairs', 'fg_ideal_rains', 'fg_yield_subsidy'],
=======
          'courierPost': ['cp_nearest_route_1', 'cp_bank_grant'],
          'farmersGuild': [
            'fg_general_repairs',
            'fg_seed_subsidy',
            'fg_soil_inoculant',
          ],
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
        },
      );

      final c1 = _findCounterForRoll(state.seed, state.rngCounter, 2, 4);
      state = applyAction(
        state.copyWith(rngCounter: c1),
        const RollDice(),
        tunedConfig,
      );
      expect(state.players[0].position, equals(16));
      expect(state.players[0].money, equals(1400)); // paid 2x $50 route toll
      expect(state.players[1].money, equals(1600));

<<<<<<< HEAD
      // Next roll 1+1=2 from tile 15 -> tile 17 (Farmer's Guild) draws fg_general_repairs
=======
      // Next roll 1+1=2 from tile 16 -> tile 18 (Farmer's Guild) draws fg_general_repairs
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
      // 3 greenhouses * $25 + 1 conservatory * $100 = $175.
      final c2 = _findCounterForRoll(state.seed, state.rngCounter, 1, 1);
      state = applyAction(
        state.copyWith(
          rngCounter: c2,
          phase: TurnPhase.awaitingRoll,
          canRollAgain: false,
        ),
        const RollDice(),
        tunedConfig,
      );
      expect(state.lastEventCardId, equals('fg_general_repairs'));
      expect(state.players[0].money, equals(1225));

<<<<<<< HEAD
      // Roll 2+3=5 from tile 17 -> tile 22 (Courier Post) draws cp_harvest_gala ($50 from p2 & p3)
      final c3 = _findCounterForRoll(state.seed, state.rngCounter, 2, 3);
=======
      // Roll 2+4=6 from tile 18 -> tile 24 (Courier Post) draws cp_bank_grant (+$200).
      final c3 = _findCounterForRoll(state.seed, state.rngCounter, 2, 4);
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
      state = applyAction(
        state.copyWith(
          rngCounter: c3,
          phase: TurnPhase.awaitingRoll,
          canRollAgain: false,
        ),
        const RollDice(),
        tunedConfig,
      );
<<<<<<< HEAD
      expect(state.lastEventCardId, equals('cp_harvest_gala'));
      expect(state.players[0].money, equals(1325)); // +50 from p2, +50 from p3
      expect(state.players[1].money, equals(1550));
      expect(state.players[2].money, equals(1450));

      // Roll 5+6=11 from tile 22 -> tile 33 (Farmer's Guild) draws fg_ideal_rains (+1 growth).
      final c4 = _findCounterForRoll(state.seed, state.rngCounter, 5, 6);
=======
      expect(state.lastEventCardId, equals('cp_bank_grant'));
      expect(state.players[0].money, equals(1425));

      // Move p1 to tile 34, roll 1+1=2 -> tile 36 (Farmer's Guild) draws fg_seed_subsidy (-$6 plant cost).
      final c4 = _findCounterForRoll(state.seed, state.rngCounter, 1, 1);
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
      state = applyAction(
        state.copyWith(
          rngCounter: c4,
          phase: TurnPhase.awaitingRoll,
          canRollAgain: false,
<<<<<<< HEAD
        ),
        const RollDice(),
        tunedConfig,
      );
      expect(state.lastEventCardId, equals('fg_ideal_rains'));
      expect(state.players[0].plantings.first.seasonsGrown, equals(1));

      // Roll 1+2=3 from tile 33 -> tile 36 (Courier Post) -> wait, test fg_yield_subsidy on tile 2:
      // Move to tile 31 and roll 1+1=2 -> tile 33 (Farmer's Guild) draws fg_yield_subsidy (+$35 * 2 farms = +$70).
      final c5 = _findCounterForRoll(state.seed, state.rngCounter, 1, 1);
      state = applyAction(
        state.copyWith(
          rngCounter: c5,
          phase: TurnPhase.awaitingRoll,
          canRollAgain: false,
          players: [
            state.players[0].copyWith(position: 31),
=======
          players: [
            state.players[0].copyWith(position: 34),
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
            state.players[1],
            state.players[2],
          ],
        ),
        const RollDice(),
        tunedConfig,
      );
<<<<<<< HEAD
      expect(state.lastEventCardId, equals('fg_yield_subsidy'));
      expect(state.players[0].money, equals(1395));
=======
      expect(state.lastEventCardId, equals('fg_seed_subsidy'));
      expect(state.players[0].nextPlantCostDelta, equals(-6));

      // Plant wheat (plantCost 2 - 6 clamped to 0), resetting nextPlantCostDelta to 0.
      final moneyBeforePlant = state.players[0].money;
      state = applyAction(state, const PlantCrop(1, 'wheat'), tunedConfig);
      expect(state.players[0].money, equals(moneyBeforePlant));
      expect(state.players[0].nextPlantCostDelta, equals(0));

      // Move p1 to tile 0, roll 1+1=2 -> tile 2 (Farmer's Guild) draws fg_soil_inoculant (+1 harvest yield).
      final c5 = _findCounterForRoll(state.seed, state.rngCounter, 1, 1);
      state = applyAction(
        state.copyWith(
          rngCounter: c5,
          phase: TurnPhase.awaitingRoll,
          canRollAgain: false,
          players: [
            state.players[0].copyWith(
              position: 0,
              tempStorageCapacity: 4,
              plantings: const [
                PlantedCrop(tileIndex: 1, cropId: 'wheat', seasonsGrown: 2),
              ],
            ),
            state.players[1],
            state.players[2],
          ],
        ),
        const RollDice(),
        tunedConfig,
      );
      expect(state.lastEventCardId, equals('fg_soil_inoculant'));
      expect(state.players[0].nextHarvestYieldDelta, equals(1));

      // Harvest tile 1: base 1 + group 1 + soil 1 + 3 GH + inoculant 1 = 7 batches, resetting delta to 0.
      state = applyAction(state, const HarvestCrop(1), tunedConfig);
      expect(state.players[0].storage.first.batches, equals(7));
      expect(state.players[0].nextHarvestYieldDelta, equals(0));
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
    });

    test('supports up to 8 players with distinct farm object tokens and rejects 9 players',
        () {
      final eightPlayers = [
        for (var i = 1; i <= 8; i++) (id: 'p$i', name: 'Farmer $i'),
      ];
      final state = createInitialState(
        config: tunedConfig,
        players: eightPlayers,
        seed: 808,
      );
      expect(state.players, hasLength(8));
      expect(
        state.players.map((p) => p.token).toSet(),
        equals(PlayerToken.values.toSet()),
      );

      final ninePlayers = [
        for (var i = 1; i <= 9; i++) (id: 'p$i', name: 'Farmer $i'),
      ];
      expect(
        () => createInitialState(
          config: tunedConfig,
          players: ninePlayers,
          seed: 808,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('even building & selling spans all 6 upgrade tiers and full group gives 2x rent + 1 harvest batch per farm',
        () {
      var state = createInitialState(
        config: tunedConfig,
        players: const [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 912,
      );
      // Group 0 farms: 1 and 3. Give p1 full Group 0 + depot 13 (cap 4 -> give temp 4 too so 2+2 fits).
      state = state.copyWith(
        players: [
          state.players[0].copyWith(
            money: 3000,
            tempStorageCapacity: 4,
            plantings: const [
              PlantedCrop(tileIndex: 1, cropId: 'wheat', seasonsGrown: 2),
              PlantedCrop(tileIndex: 3, cropId: 'wheat', seasonsGrown: 2),
            ],
          ),
          state.players[1],
        ],
        tiles: [
          for (final t in state.tiles)
            if (t.index == 1 || t.index == 3 || t.index == 13)
              t.copyWith(ownerId: 'p1')
            else
              t,
        ],
      );

      // Both un-upgraded farms double baseRent ($2->$4, $4->$8) and yield +1 batch each (1+1=2).
      expect(calculateTileToll(state, tunedConfig, tunedConfig.tiles[1], 'p1'), equals(4));
      expect(calculateTileToll(state, tunedConfig, tunedConfig.tiles[3], 'p1'), equals(8));

      state = applyAction(state, const HarvestCrop(1), tunedConfig);
      state = applyAction(state, const HarvestCrop(3), tunedConfig);
      expect(state.players[0].storage[0].batches, equals(2));
      expect(state.players[0].storage[1].batches, equals(2));

      // Even progression: tile 1 gets Soil, cannot skip to Irrigation before tile 3 gets Soil.
      state = applyAction(state, const BuyUpgrade(1, UpgradeType.soil), tunedConfig);
      expect(
        () => applyAction(state, const BuyUpgrade(1, UpgradeType.irrigation), tunedConfig),
        throwsA(isA<RuleViolationException>()),
      );
      state = applyAction(state, const BuyUpgrade(3, UpgradeType.soil), tunedConfig);
      state = applyAction(state, const BuyUpgrade(1, UpgradeType.irrigation), tunedConfig);
      expect(
        () => applyAction(state, const BuyUpgrade(1, UpgradeType.greenhouse), tunedConfig),
        throwsA(isA<RuleViolationException>()),
      );
      state = applyAction(state, const BuyUpgrade(3, UpgradeType.irrigation), tunedConfig);

      // Build 1..4 Greenhouses evenly across 1 & 3, blocking Conservatory until both reach 4 GH.
      for (var gh = 1; gh <= 4; gh++) {
        state = applyAction(state, const BuyUpgrade(1, UpgradeType.greenhouse), tunedConfig);
        if (gh == 4) {
          expect(
            () => applyAction(state, const BuyUpgrade(1, UpgradeType.conservatory), tunedConfig),
            throwsA(isA<RuleViolationException>()),
          );
        }
        state = applyAction(state, const BuyUpgrade(3, UpgradeType.greenhouse), tunedConfig);
      }
      state = applyAction(state, const BuyUpgrade(1, UpgradeType.conservatory), tunedConfig);

      // Even selling: cannot sell tile 3's greenhouse while tile 1 still has Conservatory.
      expect(
        () => applyAction(state, const SellUpgrade(3, UpgradeType.greenhouse), tunedConfig),
        throwsA(isA<RuleViolationException>()),
      );
      state = applyAction(state, const SellUpgrade(1, UpgradeType.conservatory), tunedConfig);
      expect(state.tiles[1].greenhouseCount, equals(4));
    });
  });
}
