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
      // Group 0 farms are 1, 3. Give p1 only 1 first.
      state = _ownTiles(state, 'p1', [1]);
      expect(
        () => applyAction(
          state,
          const BuyUpgrade(1, UpgradeType.soil),
          config,
        ),
        throwsA(isA<RuleViolationException>()),
      );

      // Give p1 farm 3 too -> complete Group 0! (houseCost = 25)
      state = _ownTiles(state, 'p1', [3]);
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
<<<<<<< HEAD
      // Even-building: cannot jump farm 1 to irrigation while siblings 3 & 6 lack soil.
=======
      // Even-building rule: cannot build irrigation on tile 1 while tile 3 lacks soil.
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
      expect(
        () => applyAction(
          state,
          const BuyUpgrade(1, UpgradeType.irrigation),
          config,
        ),
        throwsA(isA<RuleViolationException>()),
      );
<<<<<<< HEAD
=======

>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
      state = applyAction(
        state,
        const BuyUpgrade(3, UpgradeType.soil),
        config,
      );
<<<<<<< HEAD
      state = applyAction(
        state,
        const BuyUpgrade(6, UpgradeType.soil),
        config,
      );

=======
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
      state = applyAction(
        state,
        const BuyUpgrade(1, UpgradeType.irrigation),
        config,
      );
<<<<<<< HEAD
      expect(state.players[0].money, 500 - 40 - 40 - 40 - 60);
=======
      expect(state.players[0].money, 500 - 25 * 3);
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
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

      // Even-selling: cannot sell soil on farm 3 while farm 1 still has irrigation.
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
<<<<<<< HEAD
      state = applyAction(
        state,
        const SellUpgrade(3, UpgradeType.soil),
        config,
      );
      state = applyAction(
        state,
        const SellUpgrade(6, UpgradeType.soil),
        config,
      );
      expect(state.players[0].money, 500 - 40 - 40 - 40 - 60 + 30 + 20 + 20 + 20);
=======
      expect(state.players[0].money, 425 + 12 + 12);

      // Sell remaining soil on 3 so tile 1 can be mortgaged cleanly.
      state = applyAction(state, const SellUpgrade(3, UpgradeType.soil), config);
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36

      // Now mortgaging farm 1 succeeds (price 60 -> loan 30).
      state = applyAction(state, const MortgageTile(1), config);
      expect(state.tiles[1].isMortgaged, isTrue);
<<<<<<< HEAD
      expect(state.players[0].money, 440);
=======
      expect(state.players[0].money, 461 + 30);
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36

      // While farm 1 is mortgaged, color group bonus is paused so cannot upgrade farm 3.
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
<<<<<<< HEAD
      expect(state.players[0].money, 407);
=======
      expect(state.players[0].money, 458);
>>>>>>> 0b18c3cd7f09e69ec5b233bf38136fb1fd2aef36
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
      // p1 owns complete Group 1 (7, 9, 10). Upgrade 7 & 9 with Soil (leave 10 un-upgraded).
      state = _ownTiles(state, 'p1', [7, 9], upgrades: {UpgradeType.soil});
      state = _ownTiles(state, 'p1', [10]);
      state = _ownTiles(state, 'p2', [12]);

      // Cannot trade upgraded tile 7 directly.
      expect(
        () => applyAction(
          state,
          const OfferTrade(
            toPlayerId: 'p2',
            offerTileIndices: [7],
            requestTileIndices: [12],
          ),
          config,
        ),
        throwsA(isA<RuleViolationException>()),
      );

      // Trade un-upgraded tile 10 (which breaks p1's complete Group 1!) for tile 12 + 25 cash.
      state = applyAction(
        state,
        const OfferTrade(
          toPlayerId: 'p2',
          offerTileIndices: [10],
          requestTileIndices: [12],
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
      expect(state.tiles[10].ownerId, 'p2');
      expect(state.tiles[12].ownerId, 'p1');
      expect(state.players[0].money, 525);
      expect(state.players[1].money, 475);
      // Remaining farms 7 and 9 in broken Group 1 lose their upgrades with no refund!
      expect(state.tiles[7].upgrades, isEmpty);
      expect(state.tiles[9].upgrades, isEmpty);
    });
  });

  group('Levy and Event Deck (including uncapped event chains)', () {
    test('levy charges per farm plus per upgrade', () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 220,
      );
      // p1 owns 2 farms (1 with 2 upgrades, 3 with 0 upgrades). Levy tile is index 4.
      // Levy = 2 * 25 + 2 * 15 = 80.
      state = _ownTiles(
        state,
        'p1',
        [1],
        upgrades: {UpgradeType.soil, UpgradeType.irrigation},
      );
      state = _ownTiles(state, 'p1', [3]);
      state = state.copyWith(
        players: [state.players[0].copyWith(position: 0), state.players[1]],
      );
      state = _primeNextRoll(state, 1, 3); // 0+4=4 (levy)
      state = applyAction(state, const RollDice(), config);

      expect(state.players[0].position, 4);
      expect(state.players[0].money, 500 - 80);
    });

    test('event chains have no cap and keepable Get Out card cycles back on use',
        () {
      // Build custom board & event cards where Event(2) -> moveRelative(+6) -> Event(8) -> moveRelative(+10) -> Event(18) -> getOutOfCustomsHold.
      final cropsJson = _readJson('packages/game_data/crops.json');
      final boardJson = Map<String, dynamic>.from(
        _readJson('packages/game_data/default_board_and_cards.json'),
      );
      boardJson['tiles'] = [
        for (final raw in boardJson['tiles'] as List<dynamic>)
          <String, dynamic>{...raw as Map<String, dynamic>}..remove('deck'),
      ];
      boardJson['eventCards'] = [
        {
          'id': 'hop_1',
          'name': 'Hop 1',
          'description': 'Advance 6',
          'effect': {'kind': 'moveRelative', 'amount': 6},
        },
        {
          'id': 'hop_2',
          'name': 'Hop 2',
          'description': 'Advance 10',
          'effect': {'kind': 'moveRelative', 'amount': 10},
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

      // Chained 2 -> 8 -> 18 without cap and received Get Out card!
      // Non-keepable hop_1 & hop_2 shuffled back under the active deck.
      expect(state.players[0].position, 18);
      expect(state.players[0].getOutCards, 1);
      expect(state.eventDeck, unorderedEquals(['hop_1', 'hop_2']));
      expect(state.eventDiscard, isEmpty);
      expect(state.lastEventCardId, 'pass_card');

      // Put p1 in Customs Hold and use the pass: it shuffles pass_card right back into eventDeck!
      state = state.copyWith(
        phase: TurnPhase.awaitingRoll,
        canRollAgain: false,
        players: [
          state.players[0].copyWith(position: 11, inCustomsHold: true),
          state.players[1],
        ],
      );
      state = applyAction(state, const UseGetOutCard(), chainConfig);
      expect(state.players[0].inCustomsHold, isFalse);
      expect(state.players[0].getOutCards, 0);
      expect(state.eventDeck, contains('pass_card'));
      expect(state.eventDeck.length, equals(3));
      expect(state.eventDiscard, isEmpty);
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
      // p2 owns depot 13 (fee 10). Give p1 money=2 and 2 batches of coffee (basePrice 20, sellImpact 3).
      state = _ownTiles(state, 'p2', [13]);
      state = state.copyWith(
        players: [
          state.players[0].copyWith(
            money: 2,
            position: 9,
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

      state = _primeNextRoll(state, 1, 3); // lands on depot 13 -> owes 10, has 2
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

      // PayDebt settles the 10 depot toll and grants temp storage!
      state = applyAction(state, const PayDebt(), config);
      expect(state.phase, TurnPhase.postRoll);
      expect(state.pendingDebt, isNull);
      expect(state.players[0].money, 2);
      expect(state.players[0].tempStorageCapacity, config.rules.depotCapacity);
      expect(state.players[1].money, 510);
    });

    test('bankruptcy to creditor transfers everything, clears leftover crops, and wins 2-player game',
        () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 231,
      );
      // Already-mortgaged tile 1 ($0 net equity) + 1 wheat ($3 distress) + $5 cash = $8 < $20 toll.
      state = _ownTiles(state, 'p1', [1]);
      state = state.copyWith(
        tiles: [
          for (final t in state.tiles)
            if (t.index == 1) t.copyWith(isMortgaged: true) else t,
        ],
      );
      state = _ownTiles(state, 'p2', [6, 16]); // route 6 toll = 20
      state = state.copyWith(
        players: [
          state.players[0].copyWith(
            money: 5,
            position: 0,
            getOutCards: 1,
            storage: const [CropLot(cropId: 'wheat', batches: 1)],
          ),
          state.players[1],
        ],
      );

      state = _primeNextRoll(state, 2, 4); // 0+6=6 (toll 20)
      state = applyAction(state, const RollDice(), config);
      expect(state.phase, TurnPhase.resolvingDebt);

      state = applyAction(state, const DeclareBankruptcy(), config);
      expect(state.phase, TurnPhase.gameOver);
      expect(state.outcome?.winnerPlayerId, 'p2');
      expect(state.tiles[1].ownerId, 'p2');
      expect(state.tiles[1].isMortgaged, isTrue);
      expect(state.players[1].money, 505);
      expect(state.players[1].getOutCards, 1);
      expect(state.players[0].role, PlayerRole.weather);
      expect(state.players[0].storage, isEmpty);
    });

    test('bankruptcy to bank in 3-player game returns assets unowned without auction',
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
      // p1 owns mortgaged farm 1 and unmortgaged farm 3 ($30 bank sale); total equity=$35 < levy $50.
      state = _ownTiles(state, 'p1', [1, 3]);
      state = state.copyWith(
        tiles: [
          for (final t in state.tiles)
            if (t.index == 1) t.copyWith(isMortgaged: true) else t,
        ],
        players: [
          state.players[0].copyWith(money: 5, position: 0),
          state.players[1],
          state.players[2],
        ],
      );

      state = _primeNextRoll(state, 1, 3); // lands on levy 4 (levy = 2*25 = 50)
      state = applyAction(state, const RollDice(), config);
      expect(state.phase, TurnPhase.resolvingDebt);

      state = applyAction(state, const DeclareBankruptcy(), config);
      // Both tiles return to bank as unowned/unmortgaged with no auction; turn advances to p2!
      expect(state.phase, TurnPhase.awaitingRoll);
      expect(state.currentPlayerId, 'p2');
      expect(state.pendingAuctionTiles, isEmpty);
      expect(state.auction, isNull);
      expect(state.tiles[1].ownerId, isNull);
      expect(state.tiles[1].isMortgaged, isFalse);
      expect(state.tiles[3].ownerId, isNull);
      expect(state.players[0].role, PlayerRole.weather);
    });
  });
}
