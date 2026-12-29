import 'dart:convert';
import 'dart:io';

import 'package:rules_engine/rules_engine.dart';
import 'package:test/test.dart';

GameConfig _loadTunedConfig() {
  final crops = jsonDecode(
    File('../game_data/tuned_crops.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final board = jsonDecode(
    File('../game_data/tuned_board_and_cards.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  return GameConfig.fromJson(cropsJson: crops, boardAndCardsJson: board);
}

void main() {
  group('Serialization & Replay', () {
    test('round-trips every GameAction subclass cleanly through JSON', () {
      const actions = <GameAction>[
        RollDice(),
        BuyTile(3),
        DeclineBuy(),
        PlaceBid(playerId: 'p1', amount: 140),
        PassAuction('p2'),
        PlantCrop(1, 'wheat'),
        HarvestCrop(1),
        SellCrop('wheat', 2),
        EmergencySellCrop('corn', 1),
        BuyUpgrade(1, UpgradeType.greenhouse),
        SellUpgrade(1, UpgradeType.soil),
        MortgageTile(5),
        UnmortgageTile(5),
        PayDebt(),
        DeclareBankruptcy(),
        SellPropertyToBank(5),
        AutoResolveDebt(),
        OfferTrade(
          toPlayerId: 'p2',
          offerTileIndices: [1],
          requestTileIndices: [3],
          offerMoney: 50,
          requestMoney: 0,
          offerGetOutCards: 1,
          requestGetOutCards: 0,
        ),
        AcceptTrade('p2'),
        RejectTrade('p3'),
        PayCustomsHoldFee(),
        UseGetOutCard(),
        TriggerWeatherDisaster(),
        EndTurn(),
      ];

      for (final a in actions) {
        final decoded = actionFromJson(
          jsonDecode(jsonEncode(actionToJson(a))) as Map<String, dynamic>,
        );
        expect(decoded.runtimeType, a.runtimeType);
        expect(actionToJson(decoded), actionToJson(a));
      }
    });

    test('round-trips GameState and MatchReplayRecord identically', () {
      final config = _loadTunedConfig();
      const seats = [
        (id: 'p1', name: 'Ada', token: PlayerToken.tractor, isBot: false),
        (id: 'p2', name: 'Tunde', token: PlayerToken.sickle, isBot: true),
        (id: 'p3', name: 'Chidi', token: PlayerToken.shovel, isBot: true),
      ];

      var state = createInitialState(
        config: config,
        players: [for (final s in seats) (id: s.id, name: s.name)],
        playerTokens: [for (final s in seats) s.token],
        seed: 2026,
      );

      final recorded = <GameAction>[];
      for (var i = 0; i < 6; i++) {
        late GameAction next;
        if (state.phase == TurnPhase.awaitingRoll) {
          next = const RollDice();
        } else if (state.phase == TurnPhase.awaitingBuyDecision) {
          next = const DeclineBuy();
        } else if (state.phase == TurnPhase.auction) {
          next = PassAuction(state.auction!.currentBidderId);
        } else if (state.phase == TurnPhase.resolvingDebt) {
          next = const PayDebt();
        } else if (state.phase == TurnPhase.postRoll) {
          next = state.canRollAgain ? const RollDice() : const EndTurn();
        } else {
          break;
        }
        state = applyAction(state, next, config);
        recorded.add(next);
      }

      final modifiedState = state.copyWith(
        players: [
          state.players[0].copyWith(
            nextHarvestYieldDelta: 2,
            nextPlantCostDelta: -6,
          ),
          ...state.players.skip(1),
        ],
      );
      final stateRoundTrip = stateFromJson(
        jsonDecode(jsonEncode(stateToJson(modifiedState)))
            as Map<String, dynamic>,
      );
      expect(stateToJson(stateRoundTrip), stateToJson(modifiedState));
      expect(stateRoundTrip.players[0].nextHarvestYieldDelta, 2);
      expect(stateRoundTrip.players[0].nextPlantCostDelta, -6);

      final bundle = MatchReplayRecord(
        presetId: 'tuned',
        mode: GameMode.competitive,
        seed: 2026,
        seats: seats,
        actions: recorded,
      );
      final bundleJson = bundle.toJson();
      expect(bundleJson['version'], 2);
      final parsedBundle =
          MatchReplayRecord.fromJsonString(bundle.toJsonString());
      final replayed = parsedBundle.replayState(config);
      expect(stateToJson(replayed), stateToJson(state));

      // Backwards-compatible load of version 1 bundles and rejection of unsupported versions.
      final v1Bundle = Map<String, dynamic>.from(bundleJson)..['version'] = 1;
      expect(
        MatchReplayRecord.fromJson(v1Bundle).actions.length,
        recorded.length,
      );
      expect(
        () => MatchReplayRecord.fromJson(
          Map<String, dynamic>.from(bundleJson)..['version'] = 99,
        ),
        throwsFormatException,
      );

      // Partial step replay (stepCount: 1) reconstructs earlier point cleanly.
      final step1 = parsedBundle.replayState(config, stepCount: 1);
      expect(step1.lastRoll, isNotNull);
    });
  });
}
