import 'dart:convert';
import 'dart:io';

import 'package:rules_engine/rules_engine.dart';

/// Computes and prints the G.0c recalibrated rent table per color group and level
/// using the measured 1,000-game traffic and levy cost.
void main() {
  final boardJson = jsonDecode(
    File('../game_data/tuned_board_and_cards.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final cropsJson = jsonDecode(
    File('../game_data/tuned_crops.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final config = GameConfig.fromJson(
    cropsJson: cropsJson,
    boardAndCardsJson: boardJson,
  );

  // Measured from 1,000-game baseline (seeds 1000..1999):
  const levyPerUpgradeRound = 1.3864;
  const oppTrafficByGroup = <int, double>{
    0: 0.06803, // Loam Brown
    1: 0.07559, // Sky Pasture
    2: 0.07952, // Orchard Rose
    3: 0.09008, // Harvest Amber (high traffic)
    4: 0.09199, // Redclay Crimson (high traffic)
    5: 0.08153, // Wheat Gold
    6: 0.08410, // Valley Emerald
    7: 0.07871, // Royal Indigo
  };

  // Starting payback targets (L1 -> L7)
  const l1PaybackByGroup = <int, double>{
    0: 28.0, // early cheap
    1: 28.0, // early cheap
    2: 22.0, // middle
    3: 22.0, // middle (high traffic)
    4: 25.0, // later (high traffic)
    5: 25.0, // later
    6: 25.0, // later
    7: 20.0, // most expensive
  };
  const l7Payback = 14.0;
  // +8% rent bonus for highest-traffic groups (G3 & G4)
  const trafficBonusByGroup = <int, double>{
    0: 1.00,
    1: 1.00,
    2: 1.00,
    3: 1.08,
    4: 1.08,
    5: 1.00,
    6: 1.00,
    7: 1.00,
  };

  const levelNames = [
    'L1 Soil',
    'L2 Irrig',
    'L3 GH1',
    'L4 GH2',
    'L5 GH3',
    'L6 GH4',
    'L7 Cons',
  ];

  print('Formula: inc(k) = (cost / payback(k) + levy) / oppTraffic * trafficBonus');
  print('Measured levy/upgrade/round = \$${levyPerUpgradeRound.toStringAsFixed(4)}');
  print('');

  for (final grp in config.colorGroups) {
    final gid = grp.id;
    final cost = (grp.houseCost ?? 50).toDouble();
    final traffic = oppTrafficByGroup[gid]!;
    final p1 = l1PaybackByGroup[gid]!;
    final bonus = trafficBonusByGroup[gid]!;

    final farms = [
      for (final t in config.tiles)
        if (t.type == TileType.farm && t.effectiveColorGroup == gid) t,
    ];
    final repFarm = farms.last; // representative (highest in group)
    final fullSet = (repFarm.baseRent ?? 2) * 2;

    print('=== Group $gid: ${grp.name} (houseCost=\$${cost.toInt()}, 3oppTraffic=${traffic.toStringAsFixed(5)}, L1_target=${p1.toInt()}rd, bonus=${((bonus - 1) * 100).toStringAsFixed(0)}%) ===');
    print('  Level      | Cost | RentInc | NewRent(${repFarm.name}) | NetRet/rd | Payback(rd)');

    var prevRent = fullSet;
    final rawIncs = <int>[];
    for (var k = 1; k <= 7; k++) {
      final paybackTarget = p1 - (p1 - l7Payback) * ((k - 1) / 6.0);
      final rawInc = ((cost / paybackTarget + levyPerUpgradeRound) / traffic) * bonus;
      // Round to nearest $5
      final inc = ((rawInc / 5.0).round() * 5).clamp(5, 9999);
      rawIncs.add(inc);
    }

    // Because farmRentSchedule derives Soil & Irrig as 1/3 and 2/3 of (h1 - fullSet),
    // compute h1 = fullSet + inc1 + inc2 + inc3 so L1..L3 match their sum.
    final h1 = fullSet + rawIncs[0] + rawIncs[1] + rawIncs[2];
    final gap = h1 - fullSet;
    final soil = fullSet + gap ~/ 3;
    final irrig = fullSet + (gap * 2) ~/ 3;
    final h2 = h1 + rawIncs[3];
    final h3 = h2 + rawIncs[4];
    final h4 = h3 + rawIncs[5];
    final con = h4 + rawIncs[6];
    final rents = [fullSet, soil, irrig, h1, h2, h3, h4, con];

    for (var k = 1; k <= 7; k++) {
      final inc = rents[k] - prevRent;
      final netRetPerRd = inc * traffic - levyPerUpgradeRound;
      final actualPayback = netRetPerRd > 0 ? cost / netRetPerRd : 999.9;
      print(
        '  ${levelNames[k - 1].padRight(10)} | '
        '\$${cost.toInt().toString().padLeft(3)} | '
        '+\$${inc.toString().padLeft(5)} | '
        '\$${rents[k].toString().padLeft(4)}                   | '
        '\$${netRetPerRd.toStringAsFixed(2).padLeft(7)}  | '
        '${actualPayback.toStringAsFixed(1).padLeft(6)}',
      );
      prevRent = rents[k];
    }
    print('  -> houseRents: [${rents[3]}, ${rents[4]}, ${rents[5]}, ${rents[6]}, ${rents[7]}]');
    print('');
  }
}
