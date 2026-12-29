import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';

import '../game_controller.dart';
import '../theme.dart';
import '../widgets/art_assets.dart';
import '../widgets/cartoon_chrome.dart';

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
        ParchmentGameCard(
          padding: const EdgeInsets.all(13),
          fillColor: canSellHere ? const Color(0xFFFFF8E6) : AppColors.parchment,
          borderColor:
              canSellHere ? AppColors.harvestAmber : AppColors.parchmentBorder,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: AppColors.harvestAmber.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: AppColors.harvestAmber.withValues(alpha: 0.5),
                      ),
                    ),
                    child: const TileArtIcon(
                      type: TileType.marketStall,
                      fallbackColor: AppColors.harvestGold,
                      size: 32,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          canSellHere
                              ? 'Selling at ${landedDef.name}'
                              : 'Market Stall Selling',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                            color: AppColors.soilDark,
                          ),
                        ),
                        if (canSellHere && ownStallBonus > 0)
                          Text(
                            'Owner Bonus: +\$$ownStallBonus / batch',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.leafGreen,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppColors.parchmentBorder),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PlayerTokenArt(
                          token: player.token,
                          size: 16,
                          color: AppColors.soilDark,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '\$${player.money}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                            color: AppColors.soilDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (!canSellHere)
                Text(
                  'Why can\'t I sell yet? Land on any Market Stall (${config.tiles.where((t) => t.type == TileType.marketStall).map((t) => t.name).join(", ")}) after rolling to sell stored crops (oldest batches sell first).',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.mutedText,
                  ),
                )
              else if (heldTotals.isEmpty)
                const Text(
                  'You have no harvested crops in storage to sell.',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.mutedText,
                  ),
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
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Row(
            children: [
              const Icon(Icons.storefront_rounded,
                  size: 18, color: AppColors.soilDark),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Live Crop Prices',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                    color: AppColors.soilDark,
                  ),
                ),
              ),
              Text(
                seasonLabel(state.season),
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  color: seasonColor(state.season),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        for (final crop in config.cropsById.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _CropPriceTile(
              crop: crop,
              currentPrice: state.market.prices[crop.id] ?? crop.basePrice,
              heldBatches: heldTotals[crop.id] ?? 0,
            ),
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

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.parchmentBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${crop.name} ($available held)',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: AppColors.soilDark,
                  ),
                ),
                Text(
                  'Est. \$$projected total (\$$marketPrice → \$$p)',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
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
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: AppColors.soilDark,
            ),
          ),
          IconButton(
            onPressed: currentCount < available
                ? () => setState(() => _sellCounts[crop.id] = currentCount + 1)
                : null,
            icon: const Icon(Icons.add_circle_outline),
            visualDensity: VisualDensity.compact,
          ),
          const SizedBox(width: 4),
          TactileGameButton(
            label: 'Sell',
            minHeight: 36,
            onPressed: () {
              widget.controller.dispatch(SellCrop(crop.id, currentCount));
              setState(() => _sellCounts.remove(crop.id));
            },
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
    final lowBound = (crop.basePrice * 0.5).floor().clamp(1, crop.basePrice);
    final highBound = (crop.basePrice * 1.6).ceil();
    final gaugeRatio = ((currentPrice - lowBound) /
            (highBound - lowBound).clamp(1, 999))
        .clamp(0.06, 1.0);

    return ParchmentGameCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      fillColor: Colors.white,
      borderColor: AppColors.parchmentBorder,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: catColor.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: catColor.withValues(alpha: 0.45),
                width: 1.5,
              ),
            ),
            child: CropArtIcon(cropId: crop.id, size: 38),
          ),
          const SizedBox(width: 10),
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
                    const SizedBox(width: 7),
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
                          fontSize: 10,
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
                          color: AppColors.leafGreen.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Held: $heldBatches',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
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
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.mutedText,
                  ),
                ),
                const SizedBox(height: 5),
                // Market price gauge relative to base & peak
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          minHeight: 5.5,
                          value: gaugeRatio,
                          backgroundColor: AppColors.uncoloredHeader,
                          color: delta < 0
                              ? AppColors.terracotta
                              : (delta > 0 ? AppColors.leafGreen : catColor),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Base \$${crop.basePrice}',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: AppColors.mutedText,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 64,
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
            decoration: BoxDecoration(
              color: deltaColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: deltaColor.withValues(alpha: 0.4), width: 1.4),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  '\$$currentPrice',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15.5,
                    color: AppColors.soilDark,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        delta > 0
                            ? Icons.trending_up_rounded
                            : (delta < 0
                                ? Icons.trending_down_rounded
                                : Icons.horizontal_rule_rounded),
                        size: 13,
                        color: deltaColor,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        delta == 0
                            ? 'Base'
                            : (delta > 0 ? '+\$$delta' : '-\$${-delta}'),
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 10.5,
                          color: deltaColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
