import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';

import '../game_controller.dart';
import '../theme.dart';

/// Compact 4-stage supply-chain pill (Plant -> Grow -> Store -> Market Stall)
/// displaying the batch counts at each stage for the active player.
class SupplyChainMiniPill extends StatelessWidget {
  final GameController controller;

  const SupplyChainMiniPill({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final config = controller.config;
    final player = controller.currentPlayer;

    final plantBatches = _plantableBatches(state, config, player);
    final growBatches = player.plantings.fold<int>(
      0,
      (sum, p) => sum + expectedHarvestYield(state, config, p.tileIndex, player),
    );
    final storeBatches = player.storage.fold<int>(
      0,
      (sum, lot) => sum + lot.batches,
    );
    final onStall = config.tiles[player.position].type == TileType.marketStall;
    final marketBatches =
        (onStall && state.phase == TurnPhase.postRoll) ? storeBatches : 0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.parchment,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.parchmentBorder, width: 1.4),
      ),
      child: Row(
        children: [
          _stageItem(
            icon: Icons.eco_rounded,
            label: 'Plant',
            batches: plantBatches,
            color: AppColors.leafGreen,
            active: state.season == Season.planting && plantBatches > 0,
          ),
          _arrow(),
          _stageItem(
            icon: Icons.wb_sunny_rounded,
            label: 'Grow',
            batches: growBatches,
            color: AppColors.harvestGold,
            active: growBatches > 0,
          ),
          _arrow(),
          _stageItem(
            icon: Icons.warehouse_rounded,
            label: 'Store',
            batches: storeBatches,
            color: AppColors.skyBlue,
            active: storeBatches > 0,
          ),
          _arrow(),
          _stageItem(
            icon: Icons.storefront_rounded,
            label: 'Market Stall',
            batches: marketBatches,
            color: AppColors.terracotta,
            active: marketBatches > 0,
          ),
        ],
      ),
    );
  }

  int _plantableBatches(GameState state, GameConfig config, Player player) {
    if (state.season != Season.planting) return 0;
    final plantedTiles = {for (final p in player.plantings) p.tileIndex};
    var count = 0;
    for (var i = 0; i < config.tiles.length; i++) {
      final def = config.tiles[i];
      final ts = state.tiles[i];
      if (def.type == TileType.farm &&
          ts.ownerId == player.id &&
          !ts.isMortgaged &&
          !plantedTiles.contains(i)) {
        count += expectedHarvestYield(state, config, i, player);
      }
    }
    return count;
  }

  Widget _arrow() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 2),
      child: Icon(
        Icons.chevron_right_rounded,
        size: 14,
        color: AppColors.mutedText,
      ),
    );
  }

  Widget _stageItem({
    required IconData icon,
    required String label,
    required int batches,
    required Color color,
    required bool active,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        decoration: BoxDecoration(
          color: active ? color.withValues(alpha: 0.14) : Colors.white70,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: active
                ? color.withValues(alpha: 0.65)
                : AppColors.parchmentBorder,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 12, color: color),
                const SizedBox(width: 3),
                Text(
                  '$batches',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    color: active ? color : AppColors.soilDark,
                  ),
                ),
              ],
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: AppColors.mutedText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
