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

  group('42-tile 8-color-group board & 2 event card stacks', () {
    test('board has 42 tiles, 8 farm color groups (6x3 + 2x2), and 6 split event tiles',
        () {
      expect(tunedConfig.tiles.length, equals(42));
      expect(tunedConfig.colorGroups.length, equals(8));

      final farmsByGroup = <int, int>{};
      var routeCount = 0;
      var depotCount = 0;
      var stallCount = 0;
      var tradeWindsTiles = 0;
      var villageGranaryTiles = 0;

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
        if (tile.type == TileType.event) {
          if (tile.deckId == 'tradeWinds') tradeWindsTiles++;
          if (tile.deckId == 'villageGranary') villageGranaryTiles++;
        }
      }

      final sizes = farmsByGroup.values.toList()..sort();
      expect(sizes, equals([2, 2, 3, 3, 3, 3, 3, 3]));
      expect(routeCount, equals(4));
      expect(depotCount, equals(2));
      expect(stallCount, equals(2));
      expect(tradeWindsTiles, equals(3));
      expect(villageGranaryTiles, equals(3));
    });

    test('createInitialState creates separate shuffled decks and drawing draws only from matching deck',
        () {
      var state = createInitialState(
        config: tunedConfig,
        players: const [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 7,
      );

      final initialTw = List<String>.from(state.eventDecks['tradeWinds']!);
      final initialVg = List<String>.from(state.eventDecks['villageGranary']!);
      expect(initialTw, hasLength(6));
      expect(initialVg, hasLength(6));

      // Place p1 at tile 0 and roll 1+1=2 to land on tile 2 (Village Granary).
      // Ensure top card of villageGranary is vg_bumper_grant so p1 stays on tile 2.
      state = state.copyWith(
        eventDecks: {
          'tradeWinds': initialTw,
          'villageGranary': ['vg_bumper_grant', 'vg_equipment_repair'],
        },
        eventDiscards: const {
          'tradeWinds': [],
          'villageGranary': [],
        },
      );
      final c1 = _findCounterForRoll(state.seed, state.rngCounter, 1, 1);
      state = applyAction(
        state.copyWith(rngCounter: c1),
        const RollDice(),
        tunedConfig,
      );

      expect(state.lastEventCardId, equals('vg_bumper_grant'));
      expect(state.eventDecks['villageGranary'], equals(['vg_equipment_repair']));
      expect(state.eventDiscards['villageGranary'], equals(['vg_bumper_grant']));
      expect(state.eventDecks['tradeWinds'], equals(initialTw));
      expect(state.eventDiscards['tradeWinds'], isEmpty);

      // Now move p1 onto tile 7 (Trade Winds) by rolling 2+3=5 from tile 2.
      state = state.copyWith(
        eventDecks: {
          'tradeWinds': ['tw_coffee_shortage'],
          'villageGranary': state.eventDecks['villageGranary']!,
        },
      );
      final c2 = _findCounterForRoll(state.seed, state.rngCounter, 2, 3);
      state = applyAction(
        state.copyWith(rngCounter: c2),
        const RollDice(),
        tunedConfig,
      );

      expect(state.lastEventCardId, equals('tw_coffee_shortage'));
      expect(state.eventDecks['tradeWinds'], isEmpty);
      expect(state.eventDiscards['tradeWinds'], equals(['tw_coffee_shortage']));
      expect(state.eventDecks['villageGranary'], equals(['vg_equipment_repair']));
    });

    test('farm upgrade and harvest bonus follow 8 color groups rather than 4 geographic regions',
        () {
      var state = createInitialState(
        config: tunedConfig,
        players: const [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 19,
      );

      // Region 0 contains Color Group 0 (tiles 1, 3) AND Color Group 1 (tiles 6, 8, 9).
      // Owning tiles 1 & 3 (plus depot 10 for storage) gives complete Group 0 without needing 6, 8, 9.
      final tiles = [
        for (final t in state.tiles)
          if (t.index == 1 || t.index == 3 || t.index == 6 || t.index == 10)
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

      // Upgrading tile 6 (Color Group 1, missing 8 & 9) fails.
      expect(
        () => applyAction(
          state,
          const BuyUpgrade(6, UpgradeType.soil),
          tunedConfig,
        ),
        throwsA(isA<RuleViolationException>()),
      );
    });

    test('using a kept Get Out card returns it to its originating deck discard', () {
      var state = createInitialState(
        config: tunedConfig,
        players: const [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
        seed: 31,
      );

      final twWithoutPass = state.eventDecks['tradeWinds']!
          .where((id) => id != 'tw_customs_pass')
          .toList();
      final p1 = state.players[0].copyWith(
        getOutCards: 1,
        inCustomsHold: true,
        customsHoldTries: 1,
      );
      state = state.copyWith(
        players: [p1, state.players[1]],
        eventDecks: {
          'tradeWinds': twWithoutPass,
          'villageGranary': state.eventDecks['villageGranary']!,
        },
        eventDiscards: const {
          'tradeWinds': [],
          'villageGranary': [],
        },
      );

      state = applyAction(state, const UseGetOutCard(), tunedConfig);
      expect(state.players[0].inCustomsHold, isFalse);
      expect(state.eventDiscards['tradeWinds'], contains('tw_customs_pass'));
      expect(state.eventDiscards['villageGranary'], isEmpty);
    });
  });
}
