import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';

import '../game_controller.dart';
import '../theme.dart';
import '../widgets/game_icons.dart';

class MarketScreen extends StatefulWidget {
  final GameController controller;

  const MarketScreen({super.key, required this.controller});

  @override
  State<MarketScreen> createState() => _MarketScreenState();
}

class _MarketScreenState extends State<MarketScreen> {
  final Map<String, int> _sellCounts = {};

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final state = controller.state;
    final config = controller.config;
    final player = controller.currentPlayer;
    final landedDef = config.tiles[player.position];
    final landedState = state.tiles[player.position];
    final canSellHere = !controller.isCurrentActorBot &&
        state.phase == TurnPhase.postRoll &&
        landedDef.type == TileType.marketStall;
    final ownStallBonus =
        (landedState.ownerId == player.id && !landedState.isMortgaged)
            ? config.rules.marketSellBonus
            : 0;

    final heldTotals = <String, int>{};
    for (final lot in player.storage) {
      heldTotals[lot.cropId] = (heldTotals[lot.cropId] ?? 0) + lot.batches;
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const GameTileIcon(
                      type: TileType.marketStall,
                      color: AppColors.harvestGold,
                      size: 24,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        canSellHere
                            ? 'Selling at ${landedDef.name}${ownStallBonus > 0 ? ' (+\$$ownStallBonus/batch bonus)' : ''}'
                            : 'Market Stall Selling',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: AppColors.soilDark,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (!canSellHere)
                  const Text(
                    'Land on Grand Market Stall after rolling to sell stored crops (oldest batches sell first; each batch reduces price by its batch impact).',
                    style: TextStyle(fontSize: 12.5, color: AppColors.mutedText),
                  )
                else if (heldTotals.isEmpty)
                  const Text(
                    'You have no harvested crops in storage to sell.',
                    style: TextStyle(fontSize: 12.5, color: AppColors.mutedText),
                  )
                else
                  Column(
                    children: [
                      for (final entry in heldTotals.entries)
                        _buildSellRow(
                          crop: config.cropsById[entry.key]!,
                          available: entry.value,
                          marketPrice: state.market.prices[entry.key] ??
                              config.cropsById[entry.key]!.basePrice,
                          ownBonus: ownStallBonus,
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Text(
            'Live Crop Prices',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 15,
              color: AppColors.soilDark,
            ),
          ),
        ),
        for (final crop in config.cropsById.values)
          _CropPriceTile(
            crop: crop,
            currentPrice: state.market.prices[crop.id] ?? crop.basePrice,
            heldBatches: heldTotals[crop.id] ?? 0,
          ),
      ],
    );
  }

  Widget _buildSellRow({
    required CropDef crop,
    required int available,
    required int marketPrice,
    required int ownBonus,
  }) {
    final currentCount = (_sellCounts[crop.id] ?? 1).clamp(1, available);
    var projected = 0;
    var p = marketPrice;
    for (var i = 0; i < currentCount; i++) {
      final unit = p + ownBonus;
      projected += unit < 1 ? 1 : unit;
      p = (p - crop.sellImpact) < 1 ? 1 : (p - crop.sellImpact);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${crop.name} ($available held)',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.soilDark,
                  ),
                ),
                Text(
                  'Est. \$$projected total (price \$$marketPrice → \$$p)',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.mutedText,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: currentCount > 1
                ? () => setState(() => _sellCounts[crop.id] = currentCount - 1)
                : null,
            icon: const Icon(Icons.remove_circle_outline),
            visualDensity: VisualDensity.compact,
          ),
          Text(
            '$currentCount',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          IconButton(
            onPressed: currentCount < available
                ? () => setState(() => _sellCounts[crop.id] = currentCount + 1)
                : null,
            icon: const Icon(Icons.add_circle_outline),
            visualDensity: VisualDensity.compact,
          ),
          FilledButton(
            onPressed: () {
              widget.controller.dispatch(SellCrop(crop.id, currentCount));
              setState(() => _sellCounts.remove(crop.id));
            },
            child: const Text('Sell'),
          ),
        ],
      ),
    );
  }
}

class _CropPriceTile extends StatelessWidget {
  final CropDef crop;
  final int currentPrice;
  final int heldBatches;

  const _CropPriceTile({
    required this.crop,
    required this.currentPrice,
    required this.heldBatches,
  });

  @override
  Widget build(BuildContext context) {
    final delta = currentPrice - crop.basePrice;
    final deltaColor = delta > 0
        ? AppColors.leafGreen
        : (delta < 0 ? AppColors.terracotta : AppColors.mutedText);
    final catColor = cropCategoryColor(crop.type);
    final catLabel = cropCategoryLabel(crop.type);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: catColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: catColor.withValues(alpha: 0.35)),
              ),
              child: Text(
                '\$$currentPrice',
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                  color: AppColors.soilDark,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        crop.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14.5,
                          color: AppColors.soilDark,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: catColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          catLabel,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: catColor,
                          ),
                        ),
                      ),
                      if (heldBatches > 0) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.leafGreen.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'Held: $heldBatches',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.leafGreen,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Seed \$${crop.plantCost} • Grow ${crop.growSeasons}s • Shelf ${crop.shelfLifeSeasons}s • -\$${crop.sellImpact}/batch',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.mutedText,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Icon(
                  delta > 0
                      ? Icons.trending_up_rounded
                      : (delta < 0
                          ? Icons.trending_down_rounded
                          : Icons.horizontal_rule_rounded),
                  size: 16,
                  color: deltaColor,
                ),
                Text(
                  delta == 0
                      ? 'Base'
                      : (delta > 0 ? '+\$$delta' : '-\$${-delta}'),
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                    color: deltaColor,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
