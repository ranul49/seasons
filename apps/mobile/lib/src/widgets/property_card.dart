import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';

import '../game_controller.dart';
import '../theme.dart';
import '../widgets/art_assets.dart';
import 'game_icons.dart';

/// Shows a Monopoly-style Property Deed Card dialog for any purchasable tile
/// (`farm`, `depot`, `marketStall`, `route`), displaying price, upgrade/house
/// costs, return schedule, and mortgage/unmortgage values.
Future<void> showPropertyDeedDialog(
  BuildContext context,
  GameController controller,
  int tileIndex,
) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: PropertyDeedCard(
          controller: controller,
          tileIndex: tileIndex,
          onClose: () => Navigator.of(ctx).pop(),
        ),
      ),
    ),
  );
}

class PropertyDeedCard extends StatelessWidget {
  final GameController controller;
  final int tileIndex;
  final VoidCallback? onClose;

  const PropertyDeedCard({
    super.key,
    required this.controller,
    required this.tileIndex,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final config = controller.config;
    final state = controller.state;
    final def = config.tiles[tileIndex];
    final tileState = state.tiles[tileIndex];
    final rules = config.rules;
    final groupLabel = controller.tileGroupLabel(def);
    final headerColor = tileAccentColor(def, config) ?? AppColors.neutralUtility;

    final price = def.price ?? 0;
    final mortgageValue = price ~/ 2;
    final unmortgageCost = (mortgageValue * 11 + 9) ~/ 10;

    final owner = tileState.ownerId != null
        ? controller.playerById(tileState.ownerId!)
        : null;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.soilDark, width: 2),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Colored Deed Header (color group for farms, neutral slate for utilities)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
              decoration: BoxDecoration(
                color: headerColor,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(15)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppColors.parchment,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.soilDark, width: 1.5),
                    ),
                    child: TileArtIcon(
                      type: def.type,
                      deckId: def.deckId,
                      fallbackColor: headerColor,
                      hasConservatory:
                          tileState.upgrades.contains(UpgradeType.conservatory),
                      size: 32,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          def.type == TileType.farm
                              ? '${groupLabel.toUpperCase()} • FARM'
                              : tileTypeLabel(def.type).toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                        Text(
                          def.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (onClose != null)
                    IconButton(
                      onPressed: onClose,
                      icon: const Icon(Icons.close, color: Colors.white),
                    ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Purchase Price & Owner Status
                  Row(
                    children: [
                      _statPill('Purchase Price', '\$$price', AppColors.soilDark),
                      const SizedBox(width: 8),
                      _statPill(
                        'Owner',
                        owner != null
                            ? '${owner.name}${tileState.isMortgaged ? ' (Mort.)' : ''}'
                            : 'Bank (Unowned)',
                        owner != null
                            ? AppColors.soilDark
                            : AppColors.mutedText,
                        token: owner?.token,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Returns & Income Schedule (varies by tile type)
                  if (def.type == TileType.farm) ...[
                    FarmStageBanner(
                      tileState: tileState,
                      maxGreenhouses: rules.maxGreenhousesPerFarm,
                    ),
                    const SizedBox(height: 12),
                  ],
                  _sectionTitle('Return & Toll Schedule'),
                  const SizedBox(height: 6),
                  if (def.type == TileType.farm)
                    _buildFarmReturns(config, def, rules, tileState)
                  else if (def.type == TileType.route)
                    _buildRouteReturns(def, rules)
                  else if (def.type == TileType.depot)
                    _buildDepotReturns(def, rules)
                  else if (def.type == TileType.marketStall)
                    _buildMarketStallReturns(def, rules),

                  if (def.type == TileType.farm) ...[
                    const SizedBox(height: 12),
                    _sectionTitle(
                        'Upgrade & House Costs (Full $groupLabel Set)'),
                    const SizedBox(height: 6),
                    _cardRow(
                      'Soil (Level 1)',
                      '\$${config.upgradeCostFor(def.index, UpgradeType.soil)} (sell +\$${config.upgradeCostFor(def.index, UpgradeType.soil) ~/ 2})',
                    ),
                    _cardRow(
                      'Irrigation (Level 2)',
                      '\$${config.upgradeCostFor(def.index, UpgradeType.irrigation)} (sell +\$${config.upgradeCostFor(def.index, UpgradeType.irrigation) ~/ 2})',
                    ),
                    _cardRow(
                      'Greenhouse (1..${rules.maxGreenhousesPerFarm})',
                      '\$${config.upgradeCostFor(def.index, UpgradeType.greenhouse, level: 3)}–\$${config.upgradeCostFor(def.index, UpgradeType.greenhouse, level: 2 + rules.maxGreenhousesPerFarm)}',
                    ),
                    if (rules.conservatoryEnabled)
                      _cardRow(
                        'Export Conservatory (4 GH trade-in)',
                        '\$${config.upgradeCostFor(def.index, UpgradeType.conservatory)} (sell +\$${config.upgradeCostFor(def.index, UpgradeType.conservatory) ~/ 2})',
                      ),
                  ],

                  const Divider(height: 20),
                  _sectionTitle('Mortgage & Tax'),
                  const SizedBox(height: 6),
                  _cardRow('Mortgage Return', '+\$$mortgageValue'),
                  _cardRow('Lift Mortgage (+10%)', '-\$$unmortgageCost'),
                  if (def.type == TileType.farm)
                    _cardRow(
                      'Land Levy',
                      '\$${rules.levyPerFarm}/farm + \$${rules.levyPerUpgrade}/upgrade',
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFarmReturns(
    GameConfig config,
    TileDef def,
    RuleSettings rules,
    TileState tileState,
  ) {
    final schedule = config.farmRentSchedule(def.index);
    final ghBatches = rules.greenhouseHarvestBonusBatches;
    final ghCash = rules.greenhouseHarvestCashBonus;
    String houseLine(int count) {
      final batches =
          1 + 1 + 1 + count * ghBatches; // base + color set + soil + GH
      final cash = count * ghCash;
      final pct = (count * rules.greenhouseMitigationPercent).clamp(0, 100);
      final cashStr = cash > 0 ? ' + \$$cash' : '';
      final rentStr =
          (schedule != null && count - 1 < schedule.greenhouses.length)
              ? '\$${schedule.greenhouses[count - 1]} rent • '
              : '';
      return '$rentStr$batches batches$cashStr • -$pct% dmg';
    }

    final conservatoryLevel = rules.maxGreenhousesPerFarm + 1;
    final conservatoryBatches = 1 + 1 + 1 + conservatoryLevel * ghBatches;
    final conservatoryCash = conservatoryLevel * ghCash;
    final conservatoryCashStr =
        conservatoryCash > 0 ? ' + \$$conservatoryCash' : '';
    final conservatoryRentStr =
        schedule?.conservatory != null ? '\$${schedule!.conservatory} rent • ' : '';

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          _cardRow(
            'Site Rent (Unowned Set)',
            schedule != null ? '\$${schedule.base}' : '\$0 (no toll)',
          ),
          _cardRow(
            'Full Color Set Owned',
            schedule != null ? '\$${schedule.fullSet} (2x) • 2 batches' : '2 batches',
          ),
          _cardRow(
            'With Full Color Set + Soil',
            schedule != null ? '\$${schedule.soil} rent • 3 batches' : '3 batches',
            highlight: tileState.upgrades.contains(UpgradeType.soil) &&
                !tileState.upgrades.contains(UpgradeType.irrigation) &&
                tileState.greenhouseCount == 0 &&
                !tileState.upgrades.contains(UpgradeType.conservatory),
          ),
          _cardRow(
            'With Irrigation (-1 disaster)',
            schedule != null
                ? '\$${schedule.irrigation} rent • -1 dmg'
                : '-1 disaster level',
            highlight: tileState.upgrades.contains(UpgradeType.irrigation) &&
                tileState.greenhouseCount == 0 &&
                !tileState.upgrades.contains(UpgradeType.conservatory),
          ),
          const Divider(height: 12),
          for (var h = 1; h <= rules.maxGreenhousesPerFarm; h++)
            _cardRow(
              'With $h ${h == 1 ? 'Greenhouse' : 'Greenhouses'}',
              houseLine(h),
              highlight: tileState.greenhouseCount == h &&
                  !tileState.upgrades.contains(UpgradeType.conservatory),
            ),
          if (rules.conservatoryEnabled)
            _cardRow(
              'With Export Conservatory',
              '$conservatoryRentStr$conservatoryBatches batches$conservatoryCashStr • -100% dmg',
              highlight: tileState.upgrades.contains(UpgradeType.conservatory),
            ),
        ],
      ),
    );
  }

  Widget _buildRouteReturns(TileDef def, RuleSettings rules) {
    final baseFee = def.fee ?? 0;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          for (var n = 1; n <= 4; n++)
            _cardRow(
              'If $n ${n == 1 ? 'Route' : 'Routes'} Owned',
              '\$${rules.exponentialRouteTolls ? baseFee * (1 << (n - 1)) : baseFee * n} toll',
            ),
        ],
      ),
    );
  }

  Widget _buildDepotReturns(TileDef def, RuleSettings rules) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          _cardRow('Visitor Toll', '\$${def.fee ?? 0} (+${rules.depotCapacity} temp storage)'),
          _cardRow('Owner Storage Capacity', '+${rules.depotCapacity} permanent batches'),
        ],
      ),
    );
  }

  Widget _buildMarketStallReturns(TileDef def, RuleSettings rules) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          _cardRow('Visitor Toll', '\$${def.fee ?? 0}'),
          _cardRow('Owner Sell Bonus', '+\$${rules.marketSellBonus} per batch sold'),
        ],
      ),
    );
  }

  Widget _statPill(
    String label,
    String value,
    Color color, {
    PlayerToken? token,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: AppColors.mutedText,
              ),
            ),
            Row(
              children: [
                if (token != null) ...[
                  PlayerTokenIcon(
                    token: token,
                    size: 14,
                    color: color,
                  ),
                  const SizedBox(width: 5),
                ],
                Expanded(
                  child: Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w900,
        color: AppColors.soilDark,
      ),
    );
  }

  Widget _cardRow(String left, String right, {bool highlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            flex: 5,
            child: Text(
              left,
              style: TextStyle(
                fontSize: 12,
                fontWeight: highlight ? FontWeight.w800 : FontWeight.w500,
                color: highlight ? AppColors.leafGreen : AppColors.soilDark,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            flex: 6,
            child: Text(
              right,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: highlight ? AppColors.leafGreen : AppColors.soilDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
