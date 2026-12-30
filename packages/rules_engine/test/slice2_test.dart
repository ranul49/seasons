import 'dart:convert';
import 'dart:io';

import 'package:rules_engine/rules_engine.dart';
import 'package:test/test.dart';

Map<String, dynamic> _readJson(String relativeToRepoRoot) {
  final file = File('../../$relativeToRepoRoot');
  return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
}

/// Finds a `(seed, counter)` pair whose next roll is `(wantD1, wantD2)`.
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

/// Sets `rngCounter` on [state] so the next `RollDice` rolls `(d1, d2)`.
GameState _primeNextRoll(GameState state, int d1, int d2) {
  final counter = _findCounterForRoll(state.seed, state.rngCounter, d1, d2);
  return state.copyWith(rngCounter: counter);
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

  group('Movement, doubles, and 3-doubles to Customs Hold', () {
    test('non-doubles roll moves player and allows EndTurn', () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 10,
      );
      state = _primeNextRoll(state, 3, 4); // total 7 (Market Stall, locked)

      state = applyAction(state, const RollDice(), config);

      expect(state.lastRoll?.die1, 3);
      expect(state.lastRoll?.die2, 4);
      expect(state.players[0].position, 7);
      expect(state.canRollAgain, isFalse);
      expect(state.phase, TurnPhase.postRoll);

      state = applyAction(state, const EndTurn(), config);
      expect(state.currentPlayerId, 'p2');
      expect(state.phase, TurnPhase.awaitingRoll);
    });

    test('doubles grants extra roll, blocks EndTurn, and 3rd doubles sends to Customs Hold',
        () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 11,
      );

      // 1st double: (2, 2) -> pos 4
      state = _primeNextRoll(state, 2, 2);
      state = applyAction(state, const RollDice(), config);
      expect(state.players[0].position, 4);
      expect(state.players[0].doublesStreak, 1);
      expect(state.canRollAgain, isTrue);
      expect(
        () => applyAction(state, const EndTurn(), config),
        throwsA(isA<RuleViolationException>()),
      );

      // 2nd double: (4, 4) -> pos 12
      state = _primeNextRoll(state, 4, 4);
      state = applyAction(state, const RollDice(), config);
      expect(state.players[0].position, 12);
      expect(state.players[0].doublesStreak, 2);
      expect(state.canRollAgain, isTrue);

      // 3rd double: sent straight to Customs Hold (tile 11), no Start payout
      state = _primeNextRoll(state, 6, 6);
      state = applyAction(state, const RollDice(), config);
      expect(state.players[0].position, 11);
      expect(state.players[0].inCustomsHold, isTrue);
      expect(state.players[0].doublesStreak, 0);
      expect(state.players[0].money, 500);
      expect(state.canRollAgain, isFalse);
      expect(state.phase, TurnPhase.postRoll);
    });

    test('landing on goToCustomsHold sends player to Customs Hold with no Start payout',
        () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 12,
      );
      // Tile 33 is goToCustomsHold. Place p1 at 26, roll 3+4 = 7.
      state = state.copyWith(
        players: [state.players[0].copyWith(position: 26), state.players[1]],
      );
      state = _primeNextRoll(state, 3, 4);

      state = applyAction(state, const RollDice(), config);
      expect(state.players[0].position, 11);
      expect(state.players[0].inCustomsHold, isTrue);
      expect(state.players[0].money, 500);
      expect(state.players[0].startPassCount, 0);
    });
  });

  group('Start passes, 2-lap buy lock, and season clock', () {
    test('crossing Start pays startPayout, counts pass, and leaderStartPasses advances season',
        () {
      final boardJson = Map<String, dynamic>.from(
        _readJson('packages/game_data/default_board_and_cards.json'),
      );
      boardJson['rules'] = {
        ...Map<String, dynamic>.from(boardJson['rules'] as Map),
        'seasonAdvanceRule': 'leaderStartPasses',
      };
      final leaderConfig = GameConfig.fromJson(
        cropsJson: _readJson('packages/game_data/crops.json'),
        boardAndCardsJson: boardJson,
      );

      var state = createInitialState(
        config: leaderConfig,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 20,
      );

      // Put p1 at tile 42 (1st lap nearly done), roll 5 -> lands on 3 (pass #1)
      state = state.copyWith(
        players: [state.players[0].copyWith(position: 42), state.players[1]],
      );
      state = _primeNextRoll(state, 2, 3);
      state = applyAction(state, const RollDice(), leaderConfig);

      expect(state.players[0].position, 3);
      expect(state.players[0].startPassCount, 1);
      expect(state.players[0].money, 600);
      expect(state.season, Season.planting); // only 1 pass so far
      // Still locked (< 2 passes), so landing on unowned farm tile 3 skips buy decision.
      expect(state.phase, TurnPhase.postRoll);

      state = applyAction(state, const EndTurn(), leaderConfig);

      // Put p2 at 41, roll 4 -> lands on 1 (p2 pass #1). Still Planting.
      state = state.copyWith(
        players: [state.players[0], state.players[1].copyWith(position: 41)],
      );
      state = _primeNextRoll(state, 1, 3);
      state = applyAction(state, const RollDice(), leaderConfig);
      expect(state.players[1].startPassCount, 1);
      expect(state.season, Season.planting);
      state = applyAction(state, const EndTurn(), leaderConfig);

      // Put p1 at 42 again, roll 1+2 = 3 -> lands on 1 (farm, price 60).
      // p1 now has 2 Start passes -> unlocks buying AND advances season to Growing!
      state = state.copyWith(
        players: [state.players[0].copyWith(position: 42), state.players[1]],
      );
      state = _primeNextRoll(state, 1, 2);
      state = applyAction(state, const RollDice(), leaderConfig);

      expect(state.players[0].startPassCount, 2);
      expect(state.players[0].money, 700);
      expect(state.season, Season.growing);
      expect(state.seasonPassEpoch, 1);
      expect(state.phase, TurnPhase.awaitingBuyDecision);

      // p1 buys tile 1, then ends turn.
      state = applyAction(state, const BuyTile(1), leaderConfig);
      expect(state.tiles[1].ownerId, 'p1');
      expect(state.players[0].money, 640);
      state = applyAction(state, const EndTurn(), leaderConfig);

      // When p2 also reaches 2 Start passes, season MUST NOT advance a second time.
      state = state.copyWith(
        players: [state.players[0], state.players[1].copyWith(position: 43)],
      );
      state = _primeNextRoll(state, 2, 3);
      state = applyAction(state, const RollDice(), leaderConfig);
      expect(state.players[1].startPassCount, 2);
      expect(state.season, Season.growing);
      expect(state.seasonPassEpoch, 1);
    });

    test('default everyRound advances season after each full round, while everyNRounds waits N rounds',
        () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 21,
      );
      expect(state.season, Season.planting);
      expect(state.roundNumber, 1);

      // Round 1: p1 rolls 1+2=3 (farm 3, locked) -> EndTurn; p2 rolls 1+2=3 -> EndTurn -> Round 2 (Growing!).
      state = _primeNextRoll(state, 1, 2);
      state = applyAction(state, const RollDice(), config);
      state = applyAction(state, const EndTurn(), config);
      expect(state.season, Season.planting);
      state = _primeNextRoll(state, 1, 2);
      state = applyAction(state, const RollDice(), config);
      state = applyAction(state, const EndTurn(), config);
      expect(state.roundNumber, 2);
      expect(state.season, Season.growing);

      // everyNRounds with N=2: advances only on even round boundaries (round 2 -> 3, not round 1 -> 2).
      final boardJson = Map<String, dynamic>.from(
        _readJson('packages/game_data/default_board_and_cards.json'),
      );
      boardJson['rules'] = {
        ...Map<String, dynamic>.from(boardJson['rules'] as Map),
        'seasonAdvanceRule': 'everyNRounds',
        'seasonsEveryNRounds': 2,
      };
      final nRoundsConfig = GameConfig.fromJson(
        cropsJson: _readJson('packages/game_data/crops.json'),
        boardAndCardsJson: boardJson,
      );

      var nState = createInitialState(
        config: nRoundsConfig,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 22,
      );
      for (var r = 0; r < 2; r++) {
        nState = _primeNextRoll(nState, 1, 2);
        nState = applyAction(nState, const RollDice(), nRoundsConfig);
        nState = applyAction(nState, const EndTurn(), nRoundsConfig);
        nState = _primeNextRoll(nState, 1, 2);
        nState = applyAction(nState, const RollDice(), nRoundsConfig);
        nState = applyAction(nState, const EndTurn(), nRoundsConfig);
        if (r == 0) {
          expect(nState.roundNumber, 2);
          expect(nState.season, Season.planting);
        } else {
          expect(nState.roundNumber, 3);
          expect(nState.season, Season.growing);
        }
      }
    });
  });

  group('Buying and live auctions', () {
    test('BuyTile rejects wrong tile index', () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 30,
      );
      state = state.copyWith(
        players: [
          state.players[0].copyWith(position: 43, startPassCount: 1),
          state.players[1],
        ],
      );
      // Roll 1+3 = 4 -> passes Start (passCount=2) and lands on 3 (Hillside Farm).
      state = _primeNextRoll(state, 1, 3);
      state = applyAction(state, const RollDice(), config);
      expect(state.phase, TurnPhase.awaitingBuyDecision);

      expect(
        () => applyAction(state, const BuyTile(1), config),
        throwsA(isA<RuleViolationException>()),
      );
    });

    test('DeclineBuy opens auction where a locked player can bid and win', () {
      var state = createInitialState(
        config: config,
        players: [
          (id: 'p1', name: 'Ada'),
          (id: 'p2', name: 'Tunde'),
          (id: 'p3', name: 'Chidi'),
        ],
        seed: 31,
      );
      // p1 has 2 passes (unlocked), p2 and p3 have 0 passes (still locked!).
      state = state.copyWith(
        players: [
          state.players[0].copyWith(position: 43, startPassCount: 2),
          state.players[1],
          state.players[2],
        ],
      );
      // p1 rolls doubles (2, 2) -> lands on tile 3 (Hillside Farm, price 65).
      state = _primeNextRoll(state, 2, 2);
      state = applyAction(state, const RollDice(), config);
      expect(state.phase, TurnPhase.awaitingBuyDecision);
      expect(state.canRollAgain, isTrue);

      state = applyAction(state, const DeclineBuy(), config);
      expect(state.phase, TurnPhase.auction);
      expect(state.auction?.currentBidderId, 'p2');

      // Locked player p2 bids 30.
      state = applyAction(
        state,
        const PlaceBid(playerId: 'p2', amount: 30),
        config,
      );
      expect(state.auction?.highestBid, 30);
      expect(state.auction?.currentBidderId, 'p3');

      // p3 passes, then p1 passes -> p2 wins for 30!
      state = applyAction(state, const PassAuction('p3'), config);
      expect(state.auction?.currentBidderId, 'p1');
      state = applyAction(state, const PassAuction('p1'), config);

      expect(state.auction, isNull);
      expect(state.tiles[3].ownerId, 'p2');
      expect(state.players[1].money, 470);
      // p1 rolled doubles before the auction, so p1 still has to roll again.
      expect(state.phase, TurnPhase.postRoll);
      expect(state.canRollAgain, isTrue);
      expect(
        () => applyAction(state, const EndTurn(), config),
        throwsA(isA<RuleViolationException>()),
      );
    });

    test('all players passing leaves tile unowned', () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 32,
      );
      state = state.copyWith(
        players: [
          state.players[0].copyWith(position: 0, startPassCount: 2),
          state.players[1],
        ],
      );
      state = _primeNextRoll(state, 1, 2); // lands on tile 3
      state = applyAction(state, const RollDice(), config);
      state = applyAction(state, const DeclineBuy(), config);

      state = applyAction(state, const PassAuction('p2'), config);
      state = applyAction(state, const PassAuction('p1'), config);

      expect(state.auction, isNull);
      expect(state.tiles[3].ownerId, isNull);
      expect(state.phase, TurnPhase.postRoll);
    });
  });

  group('Customs Hold exit mechanics', () {
    test('rolling doubles exits Customs Hold and moves without extra roll', () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 40,
      );
      state = state.copyWith(
        players: [
          state.players[0].copyWith(position: 11, inCustomsHold: true),
          state.players[1],
        ],
      );

      state = _primeNextRoll(state, 3, 3);
      state = applyAction(state, const RollDice(), config);

      expect(state.players[0].inCustomsHold, isFalse);
      expect(state.players[0].position, 17);
      expect(state.canRollAgain, isFalse);
      expect(state.phase, TurnPhase.postRoll);
    });

    test('3 failed attempts forces customsHoldFee payment and moves player', () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 41,
      );
      state = state.copyWith(
        players: [
          state.players[0].copyWith(
            position: 11,
            inCustomsHold: true,
            customsHoldTries: 2,
          ),
          state.players[1],
        ],
      );

      state = _primeNextRoll(state, 1, 2); // 3rd try, non-doubles
      state = applyAction(state, const RollDice(), config);

      expect(state.players[0].inCustomsHold, isFalse);
      expect(state.players[0].customsHoldTries, 0);
      expect(state.players[0].money, 500 - config.rules.customsHoldFee);
      expect(state.players[0].position, 14);
    });

    test('PayCustomsHoldFee and UseGetOutCard release player before rolling', () {
      var state = createInitialState(
        config: config,
        players: [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 42,
      );
      state = state.copyWith(
        players: [
          state.players[0].copyWith(position: 11, inCustomsHold: true),
          state.players[1].copyWith(
            position: 11,
            inCustomsHold: true,
            getOutCards: 1,
          ),
        ],
      );

      state = applyAction(state, const PayCustomsHoldFee(), config);
      expect(state.players[0].inCustomsHold, isFalse);
      expect(state.players[0].money, 450);
      expect(state.phase, TurnPhase.awaitingRoll);

      state = _primeNextRoll(state, 1, 3);
      state = applyAction(state, const RollDice(), config);
      expect(state.players[0].position, 15);
      state = applyAction(state, const EndTurn(), config);

      state = applyAction(state, const UseGetOutCard(), config);
      expect(state.players[1].inCustomsHold, isFalse);
      expect(state.players[1].getOutCards, 0);
      expect(state.phase, TurnPhase.awaitingRoll);
    });
  });
}
