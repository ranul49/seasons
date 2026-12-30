import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:rules_engine/rules_engine.dart';
import 'package:simulator/simulator.dart';

/// G.0c Step 1 & 2 measurement script:
/// Runs 1,000 competitive games (seeds 1000..1999) and measures:
/// 1. Real landing frequency per tile (landings per player per round) & per color group.
/// 2. Real levy cost per upgrade per round.
/// 3. Real extra rent each upgrade level (1..7) earns per round.
/// 4. Upgrade levels built per game by level, full groups maxed, and round stats.
void main(List<String> args) {
  final games = args.isNotEmpty ? (int.tryParse(args[0]) ?? 1000) : 1000;
  final cropsFile = args.length > 1 ? args[1] : '../game_data/tuned_crops.json';
  final boardFile =
      args.length > 2 ? args[2] : '../game_data/tuned_board_and_cards.json';

  final cropsJson =
      jsonDecode(File(cropsFile).readAsStringSync()) as Map<String, dynamic>;
  final boardJson =
      jsonDecode(File(boardFile).readAsStringSync()) as Map<String, dynamic>;
  final config = GameConfig.fromJson(
    cropsJson: cropsJson,
    boardAndCardsJson: boardJson,
  );

  final seats = const [
    (
      id: 'p1',
      name: 'Seat1',
      bot: HeuristicBot(cropPreference: BotCropPreference.balanced),
    ),
    (
      id: 'p2',
      name: 'Seat2',
      bot: HeuristicBot(cropPreference: BotCropPreference.balanced),
    ),
    (
      id: 'p3',
      name: 'Seat3',
      bot: HeuristicBot(cropPreference: BotCropPreference.balanced),
    ),
    (
      id: 'p4',
      name: 'Seat4',
      bot: HeuristicBot(cropPreference: BotCropPreference.balanced),
    ),
  ];

  final tileCount = config.tiles.length;
  final tileLandings = List<int>.filled(tileCount, 0);
  var totalActivePlayerRounds = 0;

  // Levy tracking
  var totalUpgradePlayerRounds = 0;
  var totalLevyPaidOnUpgrades = 0;
  var totalLevyPaidOnFarms = 0;

  // Rent & upgrade level tracking (levels 0..7)
  // 0 = fullSet un-upgraded, 1 = soil, 2 = irrigation, 3..6 = GH1..GH4, 7 = conservatory
  final farmRoundsAtLevel = List<int>.filled(8, 0);
  final rentAtLevel = List<int>.filled(8, 0);
  final incrementalRentAtLevel = List<int>.filled(8, 0);
  final extraRentOverBaseAtLevel = List<int>.filled(8, 0);
  final upgradesBuiltByLevel = List<int>.filled(8, 0);

  var completedGames = 0;
  var bankruptcyEnds = 0;
  var roundCounts = <int>[];
  var maxedGroupsTotal = 0;

  for (var g = 0; g < games; g++) {
    final seed = 1000 + g;
    var state = createInitialState(
      config: config,
      players: [for (final s in seats) (id: s.id, name: s.name)],
      seed: seed,
      mode: GameMode.competitive,
    );
    final botsById = {for (final s in seats) s.id: s.bot};
    var actions = 0;
    var lastRoundSampled = 0;

    while (state.phase != TurnPhase.gameOver && actions < 6000) {
      // Sample once per round at the start of each new round
      if (state.roundNumber > lastRoundSampled) {
        lastRoundSampled = state.roundNumber;
        final activeIds = {
          for (final p in state.players)
            if (p.role == PlayerRole.active) p.id,
        };
        totalActivePlayerRounds += activeIds.length;

        // Count upgrades & farm levels in completed unmortgaged groups
        for (var i = 0; i < tileCount; i++) {
          final def = config.tiles[i];
          final ts = state.tiles[i];
          if (def.type != TileType.farm || ts.ownerId == null) continue;
          if (!activeIds.contains(ts.ownerId)) continue;

          final rank = upgradeTierRank(ts, config);
          totalUpgradePlayerRounds += rank;

          // Check if owner holds complete unmortgaged group
          final gid = def.effectiveColorGroup;
          if (gid != null) {
            var fullGroup = true;
            for (var j = 0; j < tileCount; j++) {
              final d2 = config.tiles[j];
              if (d2.type == TileType.farm && d2.effectiveColorGroup == gid) {
                if (state.tiles[j].ownerId != ts.ownerId ||
                    state.tiles[j].isMortgaged) {
                  fullGroup = false;
                  break;
                }
              }
            }
            if (fullGroup) {
              farmRoundsAtLevel[rank]++;
            }
          }
        }
      }

      final actorId = _actingPlayerId(state);
      final bot = botsById[actorId]!;
      final action = bot.chooseAction(state, config);
      final prevState = state;
      state = applyAction(prevState, action, config);
      actions++;

      if (action is BuyUpgrade) {
        final newRank = upgradeTierRank(state.tiles[action.tileIndex], config);
        if (newRank >= 1 && newRank <= 7) {
          upgradesBuiltByLevel[newRank]++;
        }
      }

      final prevActor = prevState.players.firstWhere((p) => p.id == actorId);
      final nextActor = state.players.firstWhere((p) => p.id == actorId);
      final moved = (action is RollDice ||
              (action is EndTurn &&
                  prevActor.inCustomsHold &&
                  !nextActor.inCustomsHold)) &&
          !nextActor.inCustomsHold &&
          (!prevActor.inCustomsHold || nextActor.position != prevActor.position);

      if (moved) {
        final pos = nextActor.position;
        tileLandings[pos]++;
        final landedDef = config.tiles[pos];

        if (landedDef.type == TileType.levy) {
          var farms = 0;
          var ups = 0;
          for (var i = 0; i < tileCount; i++) {
            final ts = prevState.tiles[i];
            if (ts.ownerId == actorId && config.tiles[i].type == TileType.farm) {
              farms++;
              ups += upgradeTierRank(ts, config);
            }
          }
          totalLevyPaidOnFarms += farms * config.rules.levyPerFarm;
          totalLevyPaidOnUpgrades += ups * config.rules.levyPerUpgrade;
        } else if (landedDef.type == TileType.farm) {
          final ts = prevState.tiles[pos];
          final ownerId = ts.ownerId;
          if (ownerId != null && ownerId != actorId && !ts.isMortgaged) {
            final rank = upgradeTierRank(ts, config);
            final schedule = config.farmRentSchedule(pos);
            if (schedule != null) {
              // Check full group
              final gid = landedDef.effectiveColorGroup;
              var fullGroup = gid != null;
              if (fullGroup) {
                for (var j = 0; j < tileCount; j++) {
                  final d2 = config.tiles[j];
                  if (d2.type == TileType.farm &&
                      d2.effectiveColorGroup == gid) {
                    if (prevState.tiles[j].ownerId != ownerId ||
                        prevState.tiles[j].isMortgaged) {
                      fullGroup = false;
                      break;
                    }
                  }
                }
              }
              if (fullGroup) {
                final rentsByRank = [
                  schedule.fullSet,
                  schedule.soil,
                  schedule.irrigation,
                  schedule.greenhouses[0],
                  schedule.greenhouses[1],
                  schedule.greenhouses[2],
                  schedule.greenhouses[3],
                  schedule.conservatory ?? schedule.greenhouses[3],
                ];
                final actualRent = rentsByRank[rank];
                rentAtLevel[rank] += actualRent;
                if (rank >= 1) {
                  incrementalRentAtLevel[rank] +=
                      actualRent - rentsByRank[rank - 1];
                  extraRentOverBaseAtLevel[rank] += actualRent - rentsByRank[0];
                }
              }
            }
          }
        }
      }
    }

    if (state.phase == TurnPhase.gameOver) {
      completedGames++;
      if (state.outcome?.reason == 'lastPlayerSolvent') {
        bankruptcyEnds++;
      }
    }
    roundCounts.add(state.roundNumber);

    // Count maxed color groups (all farms at level 7 conservatory)
    for (final grp in config.colorGroups) {
      final groupFarms = [
        for (var i = 0; i < tileCount; i++)
          if (config.tiles[i].type == TileType.farm &&
              config.tiles[i].effectiveColorGroup == grp.id)
            i,
      ];
      if (groupFarms.isNotEmpty &&
          groupFarms.every((i) => upgradeTierRank(state.tiles[i], config) == 7)) {
        maxedGroupsTotal++;
      }
    }
  }

  final avgRounds = roundCounts.reduce((a, b) => a + b) / games;
  final variance = roundCounts
          .map((r) => (r - avgRounds) * (r - avgRounds))
          .reduce((a, b) => a + b) /
      (games - 1);
  final sdRounds = math.sqrt(variance);
  final ci95 = 1.96 * sdRounds / math.sqrt(games);

  print('=== G.0c MEASUREMENT ($games competitive games, 4 seats) ===');
  print('Completed: $completedGames/$games (${(completedGames * 100 / games).toStringAsFixed(1)}%), '
      'Bankruptcy ends: $bankruptcyEnds/${games} (${(bankruptcyEnds * 100 / games).toStringAsFixed(1)}%)');
  print('Rounds: mean=${avgRounds.toStringAsFixed(2)}, SD=${sdRounds.toStringAsFixed(2)}, '
      '95% CI=[${(avgRounds - ci95).toStringAsFixed(2)}, ${(avgRounds + ci95).toStringAsFixed(2)}]');
  print('Total active player-rounds: $totalActivePlayerRounds');
  print('Maxed color groups (all level 7): $maxedGroupsTotal (${(maxedGroupsTotal / games).toStringAsFixed(3)}/game)');
  print('');
  print('--- STEP 1: LANDING FREQUENCY PER TILE (landings per player per round) ---');
  for (var i = 0; i < tileCount; i++) {
    final def = config.tiles[i];
    final freq = tileLandings[i] / totalActivePlayerRounds;
    final grpStr = def.effectiveColorGroup != null ? 'G${def.effectiveColorGroup}' : '-';
    print('  Tile ${i.toString().padLeft(2)}: ${def.name.padRight(22)} (${def.type.name.padRight(15)}, $grpStr) '
        'landings=${tileLandings[i].toString().padLeft(6)}, '
        'freq=${freq.toStringAsFixed(5)} /player/round '
        '(3opp=${(freq * 3).toStringAsFixed(5)} /round)');
  }
  print('');
  print('--- LANDING FREQUENCY PER COLOUR GROUP ---');
  for (final grp in config.colorGroups) {
    final indices = [
      for (var i = 0; i < tileCount; i++)
        if (config.tiles[i].type == TileType.farm &&
            config.tiles[i].effectiveColorGroup == grp.id)
          i,
    ];
    final sumLandings = indices.fold<int>(0, (s, i) => s + tileLandings[i]);
    final avgFreq = (sumLandings / indices.length) / totalActivePlayerRounds;
    final totalFreq = sumLandings / totalActivePlayerRounds;
    print('  Group ${grp.id} (${grp.name.padRight(16)}, houseCost=\$${grp.houseCost}): '
        'avgPerFarm=${avgFreq.toStringAsFixed(5)} /player/round '
        '(3opp=${(avgFreq * 3).toStringAsFixed(5)} /round), '
        'groupTotal=${totalFreq.toStringAsFixed(5)} /player/round');
  }

  print('');
  print('--- STEP 2: LEVY COST & EXTRA RENT PER UPGRADE LEVEL ---');
  final levyPerUpgradeRound = totalUpgradePlayerRounds > 0
      ? totalLevyPaidOnUpgrades / totalUpgradePlayerRounds
      : 0.0;
  print('Total upgrade-rounds: $totalUpgradePlayerRounds, '
      'Total levy on upgrades: \$$totalLevyPaidOnUpgrades, '
      'Total levy on farms: \$$totalLevyPaidOnFarms');
  print('Measured levy cost per upgrade per round: \$${levyPerUpgradeRound.toStringAsFixed(4)}');
  print('');
  const levelNames = [
    '0: FullSet',
    '1: Soil',
    '2: Irrigation',
    '3: GH 1',
    '4: GH 2',
    '5: GH 3',
    '6: GH 4',
    '7: Conservatory',
  ];
  for (var k = 0; k <= 7; k++) {
    final fr = farmRoundsAtLevel[k];
    final rentPerRound = fr > 0 ? rentAtLevel[k] / fr : 0.0;
    final incPerRound = fr > 0 ? incrementalRentAtLevel[k] / fr : 0.0;
    final extraOver0PerRound = fr > 0 ? extraRentOverBaseAtLevel[k] / fr : 0.0;
    final builtPerGame = upgradesBuiltByLevel[k] / games;
    print('  ${levelNames[k].padRight(16)}: '
        'built/game=${builtPerGame.toStringAsFixed(2).padLeft(5)}, '
        'farmRounds=${fr.toString().padLeft(7)}, '
        'rent/farm-rd=\$${rentPerRound.toStringAsFixed(2).padLeft(6)}, '
        'incRent/farm-rd=\$${incPerRound.toStringAsFixed(2).padLeft(6)}, '
        'extraOver0/farm-rd=\$${extraOver0PerRound.toStringAsFixed(2).padLeft(6)}');
  }
}

String _actingPlayerId(GameState state) {
  if (state.phase == TurnPhase.auction && state.auction != null) {
    return state.auction!.currentBidderId;
  }
  if (state.phase == TurnPhase.awaitingTradeResponse &&
      state.pendingTrade != null) {
    return state.pendingTrade!.toPlayerId;
  }
  if (state.phase == TurnPhase.resolvingDebt && state.pendingDebt != null) {
    return state.pendingDebt!.debtorId;
  }
  return state.currentPlayerId;
}
