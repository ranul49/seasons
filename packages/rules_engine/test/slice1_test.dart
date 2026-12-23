import 'dart:convert';
import 'dart:io';

import 'package:rules_engine/rules_engine.dart';
import 'package:test/test.dart';

Map<String, dynamic> _readJson(String relativeToRepoRoot) {
  final file = File('../../$relativeToRepoRoot');
  return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
}

void main() {
  group('GameConfig JSON loading and validation', () {
    test('loads crops.json and default_board_and_cards.json cleanly', () {
      final cropsJson = _readJson('packages/game_data/crops.json');
      final boardJson =
          _readJson('packages/game_data/default_board_and_cards.json');

      final config = GameConfig.fromJson(
        cropsJson: cropsJson,
        boardAndCardsJson: boardJson,
      );

      expect(config.cropsById.length, 9);
      expect(config.regions.length, 4);
      expect(config.tiles.length, 44);
      expect(config.eventCardsById.length, 32);
      expect(config.disasterCardsById.length, 4);
      expect(config.tiles.first.type, TileType.start);
      expect(config.cropsById['tomatoes']!.sellImpact, 2);
      expect(config.cropsById['coffee']!.plantCost, 7);
      expect(config.rules.lapsBeforeBuy, 2);
      expect(
        config.rules.seasonAdvanceRule,
        SeasonAdvanceRule.everyRound,
      );
      expect(config.rules.startPassesPerSeason, 2);
      expect(config.rules.expectedBoardTiles, 44);
    });

    test('rejects wrong board size when expectedBoardTiles is 44', () {
      final cropsJson = _readJson('packages/game_data/crops.json');
      final boardJson =
          _readJson('packages/game_data/default_board_and_cards.json');
      final tiles = (boardJson['tiles'] as List<dynamic>).take(40).toList();
      final truncated = <String, dynamic>{
        ...boardJson,
        'tiles': tiles,
      };

      expect(
        () => GameConfig.fromJson(
          cropsJson: cropsJson,
          boardAndCardsJson: truncated,
        ),
        throwsA(isA<ConfigValidationException>()),
      );
    });

    test('rejects non-contiguous tile indices in board_and_cards_sample.json',
        () {
      final cropsJson = _readJson('packages/game_data/crops.json');
      final sampleJson =
          _readJson('packages/game_data/board_and_cards_sample.json');

      expect(
        () => GameConfig.fromJson(
          cropsJson: cropsJson,
          boardAndCardsJson: sampleJson,
        ),
        throwsA(isA<ConfigValidationException>()),
      );
    });

    test('rejects goToCustomsHold without a customsHold tile', () {
      final cropsJson = _readJson('packages/game_data/crops.json');
      final boardJson = <String, dynamic>{
        'rules': {'expectedBoardTiles': 2},
        'regions': [
          {'id': 0, 'name': 'North'},
        ],
        'tiles': [
          {'index': 0, 'type': 'start', 'name': 'Start', 'region': 0},
          {
            'index': 1,
            'type': 'goToCustomsHold',
            'name': 'Border',
            'region': 0,
          },
        ],
        'disasterCards': [
          {
            'id': 'flood',
            'name': 'Flood',
            'targets': {'tiles': [0]},
            'effect': {'kind': 'destroyGrowingCrops', 'severity': 1},
          },
        ],
      };

      expect(
        () => GameConfig.fromJson(
          cropsJson: cropsJson,
          boardAndCardsJson: boardJson,
        ),
        throwsA(isA<ConfigValidationException>()),
      );
    });

    test('rejects disaster card targeting out-of-range tile', () {
      final cropsJson = _readJson('packages/game_data/crops.json');
      final boardJson = <String, dynamic>{
        'rules': {'expectedBoardTiles': 1},
        'regions': [
          {'id': 0, 'name': 'North'},
        ],
        'tiles': [
          {'index': 0, 'type': 'start', 'name': 'Start', 'region': 0},
        ],
        'disasterCards': [
          {
            'id': 'flood',
            'name': 'Flood',
            'targets': {'tiles': [99]},
            'effect': {'kind': 'destroyGrowingCrops', 'severity': 1},
          },
        ],
      };

      expect(
        () => GameConfig.fromJson(
          cropsJson: cropsJson,
          boardAndCardsJson: boardJson,
        ),
        throwsA(isA<ConfigValidationException>()),
      );
    });
  });

  group('SeededRng determinism', () {
    test('produces identical sequences for identical (seed, counter)', () {
      final seqA = <int>[];
      final seqB = <int>[];
      var cA = 0;
      var cB = 0;
      for (var i = 0; i < 20; i++) {
        final (vA, nA) = SeededRng.nextInt(42, cA, 6);
        final (vB, nB) = SeededRng.nextInt(42, cB, 6);
        seqA.add(vA + 1);
        seqB.add(vB + 1);
        cA = nA;
        cB = nB;
      }

      expect(seqA, equals(seqB));
      expect(cA, 20);
      expect(seqA.every((d) => d >= 1 && d <= 6), isTrue);
    });

    test('different seeds produce different sequences', () {
      final (a, _) = SeededRng.nextUint32(1, 0);
      final (b, _) = SeededRng.nextUint32(2, 0);
      expect(a, isNot(equals(b)));
    });
  });

  group('createInitialState', () {
    late GameConfig config;

    setUp(() {
      config = GameConfig.fromJson(
        cropsJson: _readJson('packages/game_data/crops.json'),
        boardAndCardsJson:
            _readJson('packages/game_data/default_board_and_cards.json'),
      );
    });

    test('is deterministic for a given seed and initializes players/market',
        () {
      final players = [
        (id: 'p1', name: 'Ada'),
        (id: 'p2', name: 'Tunde'),
      ];

      final s1 = createInitialState(config: config, players: players, seed: 77);
      final s2 = createInitialState(config: config, players: players, seed: 77);
      final s3 = createInitialState(config: config, players: players, seed: 78);

      expect(s1.eventDeck, equals(s2.eventDeck));
      expect(s1.eventDecks, equals(s2.eventDecks));
      expect(s1.disasterDeck, equals(s2.disasterDeck));
      expect(s1.rngCounter, equals(s2.rngCounter));
      expect(
        s1.eventDecks['courierPost'],
        isNot(equals(s3.eventDecks['courierPost'])),
      );

      expect(s1.currentPlayerId, 'p1');
      expect(s1.season, Season.planting);
      expect(s1.phase, TurnPhase.awaitingRoll);
      expect(s1.players.map((p) => p.money), everyElement(500));
      expect(s1.players.map((p) => p.startPassCount), everyElement(0));
      expect(s1.tiles.length, 44);
      expect(s1.tiles.every((t) => t.ownerId == null), isTrue);
      expect(
        s1.market.prices['coffee'],
        config.cropsById['coffee']!.basePrice,
      );
    });

    test('rejects fewer than 2 players or duplicate IDs', () {
      expect(
        () => createInitialState(
          config: config,
          players: [(id: 'p1', name: 'Ada')],
          seed: 1,
        ),
        throwsArgumentError,
      );
      expect(
        () => createInitialState(
          config: config,
          players: [(id: 'p1', name: 'Ada'), (id: 'p1', name: 'Bola')],
          seed: 1,
        ),
        throwsArgumentError,
      );
    });
  });

  group('Immutable copyWith helpers', () {
    test('TileState.copyWith can clear ownerId back to null', () {
      const owned = TileState(index: 1, ownerId: 'p1');
      final cleared = owned.copyWith(clearOwner: true);
      expect(cleared.ownerId, isNull);
    });

    test('rules_engine lib/ has no Flutter or dart:io imports', () {
      final libDir = Directory('lib');
      final dartFiles = libDir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));

      for (final file in dartFiles) {
        final content = file.readAsStringSync();
        expect(content, isNot(contains("import 'dart:io'")));
        expect(content, isNot(contains('package:flutter')));
      }
    });
  });
}
