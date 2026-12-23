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

  group('Upgrades ladder and mortgages', () {
    test('upgrades require full region, follow soil -> irrigation -> greenhouse, and must be sold before mortgaging',
        () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 200,
      );
      // Region 0 farms are 1, 3, 6. Give p1 only 1 and 3 first.
      state = _ownTiles(state, 'p1', [1, 3]);
      expect(
        () => applyAction(
          state,
          const BuyUpgrade(1, UpgradeType.soil),
          config,
        ),
        throwsA(isA<RuleViolationException>()),
      );

      // Give p1 farm 6 too -> complete region!
      state = _ownTiles(state, 'p1', [6]);
      // Cannot skip straight to irrigation.
      expect(
        () => applyAction(
          state,
          const BuyUpgrade(1, UpgradeType.irrigation),
          config,
        ),
        throwsA(isA<RuleViolationException>()),
      );

      state = applyAction(
        state,
        const BuyUpgrade(1, UpgradeType.soil),
        config,
      );
      // Even-building rule: cannot build irrigation on tile 1 while 3 and 6 lack soil.
      expect(
        () => applyAction(
          state,
          const BuyUpgrade(1, UpgradeType.irrigation),
          config,
        ),
        throwsA(isA<RuleViolationException>()),
      );

      state = applyAction(
        state,
        const BuyUpgrade(3, UpgradeType.soil),
        config,
      );
      state = applyAction(
        state,
        const BuyUpgrade(6, UpgradeType.soil),
        config,
      );
      state = applyAction(
        state,
        const BuyUpgrade(1, UpgradeType.irrigation),
        config,
      );
      expect(state.players[0].money, 500 - 40 * 3 - 60);
      expect(
        state.tiles[1].upgrades,
        equals({UpgradeType.soil, UpgradeType.irrigation}),
      );

      // Cannot mortgage farm 1 while it still has upgrades.
      expect(
        () => applyAction(state, const MortgageTile(1), config),
        throwsA(isA<RuleViolationException>()),
      );

      // Must sell irrigation before soil on tile 1, and cannot sell soil on tile 3
      // while tile 1 still has higher-tier irrigation (even-selling rule).
      expect(
        () => applyAction(
          state,
          const SellUpgrade(1, UpgradeType.soil),
          config,
        ),
        throwsA(isA<RuleViolationException>()),
      );
      expect(
        () => applyAction(
          state,
          const SellUpgrade(3, UpgradeType.soil),
          config,
        ),
        throwsA(isA<RuleViolationException>()),
      );

      state = applyAction(
        state,
        const SellUpgrade(1, UpgradeType.irrigation),
        config,
      );
      state = applyAction(
        state,
        const SellUpgrade(1, UpgradeType.soil),
        config,
      );
      expect(state.players[0].money, 320 + 30 + 20);

      // Now sell remaining soils so tile 1 has no upgrades; test mortgaging.
      state = applyAction(state, const SellUpgrade(3, UpgradeType.soil), config);
      state = applyAction(state, const SellUpgrade(6, UpgradeType.soil), config);

      // Now mortgaging farm 1 succeeds (price 60 -> loan 30).
      state = applyAction(state, const MortgageTile(1), config);
      expect(state.tiles[1].isMortgaged, isTrue);
      expect(state.players[0].money, 410 + 30);

      // While farm 1 is mortgaged, region bonus is paused so cannot upgrade farm 3.
      expect(
        () => applyAction(
          state,
          const BuyUpgrade(3, UpgradeType.soil),
          config,
        ),
        throwsA(isA<RuleViolationException>()),
      );

      // Unmortgage farm 1: loan 30 + 10% = 33.
      state = applyAction(state, const UnmortgageTile(1), config);
      expect(state.tiles[1].isMortgaged, isFalse);
      expect(state.players[0].money, 407);
    });
  });

  group('Trading and region-break upgrade loss', () {
    test('rejects trading upgraded farm, enforces responder id, and strips upgrades on remaining farms if region breaks',
        () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 210,
      );
      // p1 owns complete region 0 farms (1, 3, 6). Upgrade 1 and 3.
      state = _ownTiles(state, 'p1', [1, 3], upgrades: {UpgradeType.soil});
      state = _ownTiles(state, 'p1', [6]);
      state = _ownTiles(state, 'p2', [10]);

      // Cannot trade upgraded tile 1 directly.
      expect(
        () => applyAction(
          state,
          const OfferTrade(
            toPlayerId: 'p2',
            offerTileIndices: [1],
            requestTileIndices: [10],
          ),
          config,
        ),
        throwsA(isA<RuleViolationException>()),
      );

      // Trade un-upgraded tile 6 (which still breaks p1's complete region 0!) for tile 10 + 25 cash.
      state = applyAction(
        state,
        const OfferTrade(
          toPlayerId: 'p2',
          offerTileIndices: [6],
          requestTileIndices: [10],
          requestMoney: 25,
        ),
        config,
      );
      expect(state.phase, TurnPhase.awaitingTradeResponse);

      // p1 cannot accept their own offer.
      expect(
        () => applyAction(state, const AcceptTrade('p1'), config),
        throwsA(isA<RuleViolationException>()),
      );

      state = applyAction(state, const AcceptTrade('p2'), config);
      expect(state.phase, TurnPhase.awaitingRoll);
      expect(state.tiles[6].ownerId, 'p2');
      expect(state.tiles[10].ownerId, 'p1');
      expect(state.players[0].money, 525);
      expect(state.players[1].money, 475);
      // Remaining farms 1 and 3 in broken region 0 lose their upgrades!
      expect(state.tiles[1].upgrades, isEmpty);
      expect(state.tiles[3].upgrades, isEmpty);
    });
  });

  group('Levy and Event Deck (including uncapped event chains)', () {
    test('levy charges per farm plus per upgrade', () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 220,
      );
      // p1 owns 2 farms (1 with 2 upgrades, 3 with 0 upgrades). Levy tile is index 8.
      // Levy = 2 * 25 + 2 * 15 = 80.
      state = _ownTiles(
        state,
        'p1',
        [1],
        upgrades: {UpgradeType.soil, UpgradeType.irrigation},
      );
      state = _ownTiles(state, 'p1', [3]);
      state = state.copyWith(
        players: [state.players[0].copyWith(position: 5), state.players[1]],
      );
      state = _primeNextRoll(state, 1, 2); // 5+3=8 (levy)
      state = applyAction(state, const RollDice(), config);

      expect(state.players[0].position, 8);
      expect(state.players[0].money, 500 - 80);
    });

    test('event chains have no cap and keepable Get Out card cycles back on use',
        () {
      // Build custom board & event cards where Event(2) -> moveRelative(+9) -> Event(11) -> moveRelative(+6) -> Event(17) -> getOutOfCustomsHold.
      final cropsJson = _readJson('packages/game_data/crops.json');
      final boardJson = Map<String, dynamic>.from(
        _readJson('packages/game_data/default_board_and_cards.json'),
      );
      boardJson['eventCards'] = [
        {
          'id': 'hop_1',
          'name': 'Hop 1',
          'description': 'Advance 9',
          'effect': {'kind': 'moveRelative', 'amount': 9},
        },
        {
          'id': 'hop_2',
          'name': 'Hop 2',
          'description': 'Advance 6',
          'effect': {'kind': 'moveRelative', 'amount': 6},
        },
        {
          'id': 'pass_card',
          'name': 'Pass',
          'description': 'Keepable pass',
          'effect': {'kind': 'getOutOfCustomsHold'},
          'keepable': true,
        },
      ];
      final chainConfig = GameConfig.fromJson(
        cropsJson: cropsJson,
        boardAndCardsJson: boardJson,
      );

      var state = createInitialState(
        config: chainConfig,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 221,
      );
      // Force deterministic eventDeck order: hop_1 -> hop_2 -> pass_card (3 cards in a row!).
      state = state.copyWith(
        eventDeck: const ['hop_1', 'hop_2', 'pass_card'],
        eventDiscard: const [],
      );

      state = _primeNextRoll(state, 1, 1); // pos 0 -> 2 (Event)
      state = applyAction(state, const RollDice(), chainConfig);

      // Chained 2 -> 11 -> 17 without cap and received Get Out card!
      expect(state.players[0].position, 17);
      expect(state.players[0].getOutCards, 1);
      expect(state.eventDeck, isEmpty);
      expect(state.eventDiscard, equals(['hop_1', 'hop_2']));
      expect(state.lastEventCardId, 'pass_card');

      // Put p1 in Customs Hold and use the pass: it returns pass_card to eventDiscard!
      state = state.copyWith(
        phase: TurnPhase.awaitingRoll,
        canRollAgain: false,
        players: [
          state.players[0].copyWith(position: 9, inCustomsHold: true),
          state.players[1],
        ],
      );
      state = applyAction(state, const UseGetOutCard(), chainConfig);
      expect(state.players[0].inCustomsHold, isFalse);
      expect(state.players[0].getOutCards, 0);
      expect(state.eventDiscard, contains('pass_card'));
    });
  });

  group('Debt resolution, emergency sales, and bankruptcy', () {
    test('EmergencySellCrop pays distress price, pushes market down, and PayDebt resolves toll:depot',
        () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 230,
      );
      // p2 owns depot 4 (fee 8). Give p1 money=2 and 2 batches of coffee (basePrice 20, sellImpact 3).
      state = _ownTiles(state, 'p2', [4]);
      state = state.copyWith(
        players: [
          state.players[0].copyWith(
            money: 2,
            position: 0,
            storage: const [CropLot(cropId: 'coffee', batches: 2)],
          ),
          state.players[1],
        ],
      );

      // Emergency sell outside resolvingDebt must fail.
      expect(
        () => applyAction(
          state,
          const EmergencySellCrop('coffee', 1),
          config,
        ),
        throwsA(isA<RuleViolationException>()),
      );

      state = _primeNextRoll(state, 1, 3); // lands on depot 4 -> owes 8, has 2
      state = applyAction(state, const RollDice(), config);
      expect(state.phase, TurnPhase.resolvingDebt);

      // Emergency sell 1 batch of coffee: distress = 20 ~/ 2 = 10, market drops 20 -> 17!
      state = applyAction(
        state,
        const EmergencySellCrop('coffee', 1),
        config,
      );
      expect(state.players[0].money, 12);
      expect(state.market.prices['coffee'], 17);
      expect(state.players[0].storage.first.batches, 1);

      // PayDebt settles the 8 depot toll and grants temp storage!
      state = applyAction(state, const PayDebt(), config);
      expect(state.phase, TurnPhase.postRoll);
      expect(state.pendingDebt, isNull);
      expect(state.players[0].money, 4);
      expect(state.players[0].tempStorageCapacity, config.rules.depotCapacity);
      expect(state.players[1].money, 508);
    });

    test('bankruptcy to creditor transfers everything, clears leftover crops, and wins 2-player game',
        () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 231,
      );
      state = _ownTiles(state, 'p1', [1]);
      state = _ownTiles(state, 'p2', [5, 14]); // route 5 toll = 20
      state = state.copyWith(
        players: [
          state.players[0].copyWith(
            money: 5,
            position: 2,
            getOutCards: 1,
            storage: const [CropLot(cropId: 'wheat', batches: 1)],
          ),
          state.players[1],
        ],
      );

      state = _primeNextRoll(state, 1, 2); // 2+3=5 (toll 20)
      state = applyAction(state, const RollDice(), config);
      expect(state.phase, TurnPhase.resolvingDebt);

      state = applyAction(state, const DeclareBankruptcy(), config);
      expect(state.phase, TurnPhase.gameOver);
      expect(state.outcome?.winnerPlayerId, 'p2');
      expect(state.tiles[1].ownerId, 'p2');
      expect(state.players[1].money, 505);
      expect(state.players[1].getOutCards, 1);
      expect(state.players[0].role, PlayerRole.weather);
      expect(state.players[0].storage, isEmpty);
    });

    test('bankruptcy to bank in 3-player game auctions returned assets sequentially',
        () {
      var state = createInitialState(
        config: config,
        players: [
          (id: 'p1', name: 'Ada'),
          (id: 'p2', name: 'Tunde'),
          (id: 'p3', name: 'Chidi'),
        ],
        seed: 232,
      );
      // p1 owns farms 1 and 3 (levy = 2*25 = 50), has money 10, lands on levy tile 8.
      state = _ownTiles(state, 'p1', [1, 3]);
      state = state.copyWith(
        players: [
          state.players[0].copyWith(money: 10, position: 5),
          state.players[1],
          state.players[2],
        ],
      );

      state = _primeNextRoll(state, 1, 2); // lands on levy 8
      state = applyAction(state, const RollDice(), config);
      expect(state.phase, TurnPhase.resolvingDebt);

      state = applyAction(state, const DeclareBankruptcy(), config);
      // Both tiles returned to bank; auction starts for tile 1, tile 3 queued!
      expect(state.phase, TurnPhase.auction);
      expect(state.auction?.tileIndex, 1);
      expect(state.pendingAuctionTiles, equals([3]));
      expect(state.tiles[1].ownerId, isNull);
      expect(state.tiles[3].ownerId, isNull);

      // p2 bids 20 on tile 1, p3 passes -> p2 wins tile 1, then auction moves to tile 3!
      state = applyAction(
        state,
        const PlaceBid(playerId: 'p2', amount: 20),
        config,
      );
      state = applyAction(state, const PassAuction('p3'), config);
      expect(state.tiles[1].ownerId, 'p2');
      expect(state.auction?.tileIndex, 3);
      expect(state.pendingAuctionTiles, isEmpty);

      // Both active players pass on tile 3 -> tile 3 stays unowned, turn advances to p2!
      state = applyAction(state, const PassAuction('p2'), config);
      state = applyAction(state, const PassAuction('p3'), config);
      expect(state.tiles[3].ownerId, isNull);
      expect(state.phase, TurnPhase.awaitingRoll);
      expect(state.currentPlayerId, 'p2');
    });
  });
}
