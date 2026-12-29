import 'dart:convert';
import 'dart:io';

import 'package:rules_engine/rules_engine.dart';
import 'package:test/test.dart';

Map<String, dynamic> _readJson(String relativeToRepoRoot) {
  final file = File('../../$relativeToRepoRoot');
  return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
}

GameState _ownTiles(
  GameState state,
  String ownerId,
  List<int> tileIndices, {
  Set<UpgradeType> upgrades = const {},
  int greenhouseCount = 0,
  bool isMortgaged = false,
}) {
  final updated = [
    for (final t in state.tiles)
      if (tileIndices.contains(t.index))
        t.copyWith(
          ownerId: ownerId,
          upgrades: upgrades,
          greenhouseCount: greenhouseCount,
          isMortgaged: isMortgaged,
        )
      else
        t,
  ];
  return state.copyWith(tiles: List<TileState>.unmodifiable(updated));
}

void main() {
  late GameConfig config;

  setUp(() {
    config = GameConfig.fromJson(
      cropsJson: _readJson('packages/game_data/tuned_crops.json'),
      boardAndCardsJson:
          _readJson('packages/game_data/tuned_board_and_cards.json'),
    );
  });

  group('F.2 Debt resolution order, Case 3 property bank sales, and Cases 4 & 5',
      () {
    test('Case 1+2: mortgages, upgrades, and emergency crops settle debt without losing ownership',
        () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 901,
      );
      // Brown group = farms 1 ($60) and 3 ($60) with soil upgrades ($50 each -> $25 sellback).
      state = _ownTiles(state, 'p1', [1, 3], upgrades: {UpgradeType.soil});
      state = state.copyWith(
        phase: TurnPhase.resolvingDebt,
        pendingDebt: const PendingDebt(
          debtorId: 'p1',
          creditorId: 'p2',
          amount: 75,
          reason: 'toll:farm',
        ),
        players: [
          state.players[0].copyWith(
            money: 10,
            storage: const [CropLot(cropId: 'coffee', batches: 1)], // distress ~10
          ),
          state.players[1].copyWith(money: 400),
        ],
      );

      // Step 1: sell upgrade on 1 (+25 -> $35), sell upgrade on 3 (+25 -> $60),
      // distress sell 1 coffee (+10 -> $70), mortgage tile 1 (+30 -> $100).
      state = applyAction(state, const SellUpgrade(1, UpgradeType.soil), config);
      state = applyAction(state, const SellUpgrade(3, UpgradeType.soil), config);
      state = applyAction(state, const EmergencySellCrop('coffee', 1), config);
      state = applyAction(state, const MortgageTile(1), config);
      expect(state.players[0].money, greaterThanOrEqualTo(75));

      state = applyAction(state, const PayDebt(), config);
      expect(state.phase, TurnPhase.postRoll);
      expect(state.pendingDebt, isNull);
      expect(state.tiles[1].ownerId, 'p1');
      expect(state.tiles[1].isMortgaged, isTrue);
      expect(state.tiles[3].ownerId, 'p1');
    });

    test('Case 3: human chooses property to sell to bank, clears upgrades/plantings, pays debt, and keeps other tiles',
        () {
      var state = createInitialState(
        config: config,
        players: [
          (id: 'p1', name: 'Ada'),
          (id: 'p2', name: 'Tunde'),
          (id: 'p3', name: 'Chidi'),
        ],
        seed: 902,
      );
      // Brown group = farms 1 ($60 -> bank sale $30), 3 ($60 -> $30), both upgraded with soil.
      // Plus route 5 ($200 -> bank sale $100). Debt = $55.
      state = _ownTiles(state, 'p1', [1, 3], upgrades: {UpgradeType.soil});
      state = _ownTiles(state, 'p1', [5]);
      state = state.copyWith(
        phase: TurnPhase.resolvingDebt,
        pendingDebt: const PendingDebt(
          debtorId: 'p1',
          creditorId: 'p2',
          amount: 55,
          reason: 'toll:farm',
        ),
        players: [
          state.players[0].copyWith(
            money: 30,
            plantings: const [PlantedCrop(tileIndex: 1, cropId: 'wheat')],
          ),
          state.players[1].copyWith(money: 500),
          state.players[2],
        ],
      );

      // DeclareBankruptcy must be rejected because property bank sales cover the debt!
      expect(
        () => applyAction(state, const DeclareBankruptcy(), config),
        throwsA(isA<RuleViolationException>()),
      );
      expect(
        canAvoidBankruptcyBySellingProperties(state, config, 'p1', 55),
        isTrue,
      );

      // Player chooses tile 1 ($30 bank sale): cash becomes $60 >= $55, upgrades on 1 cleared,
      // planting on 1 removed, and broken group strips upgrades from remaining farm 3.
      state = applyAction(state, const SellPropertyToBank(1), config);
      expect(state.players[0].money, 60);
      expect(state.tiles[1].ownerId, isNull);
      expect(state.tiles[1].upgrades, isEmpty);
      expect(state.tiles[1].isMortgaged, isFalse);
      expect(state.tiles[3].ownerId, 'p1');
      expect(state.tiles[3].upgrades, isEmpty);
      expect(state.tiles[5].ownerId, 'p1');
      expect(state.players[0].plantings, isEmpty);

      // Cannot sell more properties once cash already covers the debt ("sell only as many as needed").
      expect(
        () => applyAction(state, const SellPropertyToBank(3), config),
        throwsA(isA<RuleViolationException>()),
      );

      state = applyAction(state, const PayDebt(), config);
      expect(state.phase, TurnPhase.postRoll);
      expect(state.players[0].role, PlayerRole.active);
      expect(state.players[0].money, 5);
      expect(state.players[1].money, 555);
    });

    test('Case 3 boundary: exact assets == debt succeeds via AutoResolveDebt (lowest bank price first)',
        () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 903,
      );
      // Tile 1 ($60 -> bank sale $30), tile 7 ($100 -> bank sale $50), tile 6 ($200 -> $100).
      // Cash 10 + $30 + $50 = $90 == debt $90 exact boundary!
      state = _ownTiles(state, 'p1', [1, 7, 6]);
      state = state.copyWith(
        phase: TurnPhase.resolvingDebt,
        pendingDebt: const PendingDebt(
          debtorId: 'p1',
          creditorId: 'p2',
          amount: 90,
          reason: 'toll:farm',
        ),
        players: [
          state.players[0].copyWith(money: 10),
          state.players[1].copyWith(money: 400),
        ],
      );

      expect(
        autoSelectPropertiesForDebt(state, config, 'p1', 90),
        equals([1, 7]),
      );

      state = applyAction(state, const AutoResolveDebt(), config);
      expect(state.phase, TurnPhase.postRoll);
      expect(state.pendingDebt, isNull);
      expect(state.players[0].money, 0);
      expect(state.players[0].role, PlayerRole.active);
      expect(state.players[1].money, 490);
      // Lowest bank price properties (1, 7) returned unowned; high-value tile 6 kept!
      expect(state.tiles[1].ownerId, isNull);
      expect(state.tiles[7].ownerId, isNull);
      expect(state.tiles[6].ownerId, 'p1');
    });

    test(r'Case 3 mortgaged property yields bankPrice - loan ($0 at 50%, positive if bankSale > 50%)',
        () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 904,
      );
      state = _ownTiles(state, 'p1', [6], isMortgaged: true); // price 200, loan 100
      expect(tileBankSaleValue(state, config, 6), 0);

      state = state.copyWith(
        phase: TurnPhase.resolvingDebt,
        pendingDebt: const PendingDebt(
          debtorId: 'p1',
          creditorId: 'p2',
          amount: 40,
          reason: 'toll:farm',
        ),
        players: [
          state.players[0].copyWith(money: 10),
          state.players[1].copyWith(money: 400),
        ],
      );
      // With 50% bank sale, $10 + ($100 - $100) = $10 < $40 -> unpayable, SellPropertyToBank rejected.
      expect(canAvoidBankruptcyBySellingProperties(state, config, 'p1', 40), isFalse);
      expect(
        () => applyAction(state, const SellPropertyToBank(6), config),
        throwsA(isA<RuleViolationException>()),
      );

      // With custom 75% bank sale multiplier, net value is $150 - $100 = $50 -> covers debt!
      final customConfig = GameConfig(
        cropsById: config.cropsById,
        regions: config.regions,
        colorGroups: config.colorGroups,
        tiles: config.tiles,
        eventCardsById: config.eventCardsById,
        disasterCardsById: config.disasterCardsById,
        rules: const RuleSettings(
          bankSaleMultiplierNumerator: 3,
          bankSaleMultiplierDenominator: 4,
        ),
      );
      expect(tileBankSaleValue(state, customConfig, 6), 50);
      expect(
        canAvoidBankruptcyBySellingProperties(state, customConfig, 'p1', 40),
        isTrue,
      );
      final solved = applyAction(state, const AutoResolveDebt(), customConfig);
      expect(solved.phase, TurnPhase.postRoll);
      expect(solved.tiles[6].ownerId, isNull);
      expect(solved.tiles[6].isMortgaged, isFalse);
      expect(solved.players[0].money, 20); // 10 + 50 - 40
    });

    test('Case 4: unpayable debt to player transfers properties/upgrades/mortgages/cash, clears crops, becomes weather',
        () {
      var state = createInitialState(
        config: config,
        players: [
          (id: 'p1', name: 'Ada'),
          (id: 'p2', name: 'Tunde'),
          (id: 'p3', name: 'Chidi'),
        ],
        seed: 905,
      );
      state = _ownTiles(state, 'p1', [1], isMortgaged: true);
      state = _ownTiles(state, 'p1', [3], upgrades: {UpgradeType.soil});
      // Max assets = $15 cash + $25 soil + $30 tile 3 = $70 < debt $120.
      state = state.copyWith(
        phase: TurnPhase.resolvingDebt,
        pendingDebt: const PendingDebt(
          debtorId: 'p1',
          creditorId: 'p2',
          amount: 120,
          reason: 'toll:farm',
        ),
        players: [
          state.players[0].copyWith(
            money: 15,
            getOutCards: 1,
            storage: const [CropLot(cropId: 'wheat', batches: 2)],
          ),
          state.players[1].copyWith(money: 300),
          state.players[2],
        ],
      );

      state = applyAction(state, const DeclareBankruptcy(), config);
      expect(state.players[0].role, PlayerRole.weather);
      expect(state.players[0].storage, isEmpty);
      expect(state.players[0].money, 0);
      expect(state.tiles[1].ownerId, 'p2');
      expect(state.tiles[1].isMortgaged, isTrue);
      expect(state.tiles[3].ownerId, 'p2');
      expect(state.tiles[3].upgrades, contains(UpgradeType.soil));
      expect(state.players[1].money, 315);
      expect(state.players[1].getOutCards, 1);
      expect(state.phase, TurnPhase.awaitingRoll);
      expect(state.currentPlayerId, 'p2');
    });

    test('Case 5: unpayable bank debt returns properties unowned (no auction) and allows normal purchase later',
        () {
      var state = createInitialState(
        config: config,
        players: [
          (id: 'p1', name: 'Ada'),
          (id: 'p2', name: 'Tunde'),
          (id: 'p3', name: 'Chidi'),
        ],
        seed: 906,
      );
      state = _ownTiles(state, 'p1', [1], isMortgaged: true);
      state = _ownTiles(state, 'p1', [3], upgrades: {UpgradeType.soil});
      state = state.copyWith(
        phase: TurnPhase.resolvingDebt,
        pendingDebt: const PendingDebt(
          debtorId: 'p1',
          creditorId: null,
          amount: 120,
          reason: 'levy',
        ),
        players: [
          state.players[0].copyWith(
            money: 10,
            storage: const [CropLot(cropId: 'corn', batches: 2)],
          ),
          state.players[1].copyWith(position: 1, startPassCount: 2, money: 500),
          state.players[2],
        ],
      );

      // Timeout/auto-resolve when unpayable must also fall through cleanly to Case 5 bankruptcy.
      state = applyAction(state, const AutoResolveDebt(), config);
      expect(state.phase, TurnPhase.awaitingRoll);
      expect(state.currentPlayerId, 'p2');
      expect(state.auction, isNull);
      expect(state.pendingAuctionTiles, isEmpty);
      expect(state.players[0].role, PlayerRole.weather);
      expect(state.players[0].storage, isEmpty);
      expect(state.tiles[1].ownerId, isNull);
      expect(state.tiles[1].isMortgaged, isFalse);
      expect(state.tiles[3].ownerId, isNull);
      expect(state.tiles[3].upgrades, isEmpty);

      // Next player landing on returned tile 3 buys it normally at list price ($60)!
      state = state.copyWith(
        phase: TurnPhase.awaitingBuyDecision,
        players: [
          state.players[0],
          state.players[1].copyWith(position: 3),
          state.players[2],
        ],
      );
      state = applyAction(state, const BuyTile(3), config);
      expect(state.tiles[3].ownerId, 'p2');
      expect(state.players[1].money, 500 - config.tiles[3].price!);
    });

    test('Co-op unpaid debt via AutoResolveDebt still loses the game for everyone',
        () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 907,
        mode: GameMode.coop,
      );
      state = state.copyWith(
        phase: TurnPhase.resolvingDebt,
        pendingDebt: const PendingDebt(
          debtorId: 'p1',
          creditorId: null,
          amount: 100,
          reason: 'levy',
        ),
        players: [
          state.players[0].copyWith(money: 10),
          state.players[1].copyWith(money: 1000),
        ],
      );
      state = applyAction(state, const AutoResolveDebt(), config);
      expect(state.phase, TurnPhase.gameOver);
      expect(state.outcome?.coopWon, isFalse);
      expect(state.outcome?.reason, 'coopDebtFailed');
    });

    test('isNearInsolvency triggers when cash falls below max opponent threat or levy',
        () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 908,
      );
      // Fresh board with no threats -> not near insolvency.
      expect(isNearInsolvency(state, config, 'p1'), isFalse);

      // p2 owns brown group [1, 3] with irrigation (rent higher than cash).
      state = _ownTiles(
        state,
        'p2',
        [1, 3],
        upgrades: {UpgradeType.soil, UpgradeType.irrigation},
      );
      state = state.copyWith(
        players: [
          state.players[0].copyWith(money: 25),
          state.players[1],
        ],
      );
      expect(isNearInsolvency(state, config, 'p1'), isTrue);

      state = state.copyWith(
        players: [
          state.players[0].copyWith(money: 1500),
          state.players[1],
        ],
      );
      expect(isNearInsolvency(state, config, 'p1'), isFalse);
    });
  });
}
