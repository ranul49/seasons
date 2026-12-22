import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';

import '../game_controller.dart';
import '../theme.dart';
import '../widgets/property_card.dart';

class FarmScreen extends StatelessWidget {
  final GameController controller;

  const FarmScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final config = controller.config;
    final player = controller.currentPlayer;
    final canAct = !controller.isCurrentActorBot &&
        (state.phase == TurnPhase.awaitingRoll ||
            state.phase == TurnPhase.postRoll);

    final totalCap = controller.totalCapacity(player);
    final used = controller.usedStorage(player);
    final ownedTiles = [
      for (var i = 0; i < config.tiles.length; i++)
        if (state.tiles[i].ownerId == player.id) (config.tiles[i], state.tiles[i]),
    ];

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
                    const Icon(Icons.warehouse_rounded,
                        color: AppColors.skyBlue),
                    const SizedBox(width: 8),
                    Text(
                      '${player.name}\'s Depot Storage: $used / $totalCap',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    const Spacer(),
                    if (player.tempStorageCapacity > 0)
                      Text(
                        '+${player.tempStorageCapacity} temp',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.skyBlue,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: totalCap == 0 ? 0 : (used / totalCap).clamp(0.0, 1.0),
                  backgroundColor: Colors.grey.shade200,
                  color: AppColors.skyBlue,
                ),
                const SizedBox(height: 8),
                if (player.storage.isEmpty)
                  Text(
                    totalCap == 0
                        ? 'No storage yet. Buy a Depot or pay a Depot toll to store harvests.'
                        : 'Storage is empty.',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.mutedText,
                    ),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final lot in player.storage)
                        Chip(
                          label: Text(
                            '${config.cropsById[lot.cropId]!.name} ×${lot.batches} (age ${lot.ageInSeasons}/${config.cropsById[lot.cropId]!.shelfLifeSeasons})',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            const Text(
              'Owned Properties & Farms',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 15,
                color: AppColors.soilDark,
              ),
            ),
            const Spacer(),
            Text(
              'Passes: ${player.startPassCount}/${config.rules.lapsBeforeBuy}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.mutedText,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (ownedTiles.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'No properties owned yet. Pass Start twice to unlock buying (or win an auction!).',
                style: TextStyle(color: AppColors.mutedText),
              ),
            ),
          )
        else
          for (final (def, tileState) in ownedTiles)
            _OwnedTileCard(
              controller: controller,
              def: def,
              tileState: tileState,
              player: player,
              canAct: canAct,
            ),
      ],
    );
  }
}

class _OwnedTileCard extends StatelessWidget {
  final GameController controller;
  final TileDef def;
  final TileState tileState;
  final Player player;
  final bool canAct;

  const _OwnedTileCard({
    required this.controller,
    required this.def,
    required this.tileState,
    required this.player,
    required this.canAct,
  });

  @override
  Widget build(BuildContext context) {
    final config = controller.config;
    final state = controller.state;
    final region = config.regions.firstWhere((r) => r.id == def.region);
    final regionColor = AppColors.regionColor(def.region);
    final fullRegion = controller.ownsFullRegion(player.id, def.region);

    final planted = player.plantings
        .where((p) => p.tileIndex == def.index)
        .firstOrNull;
    final plantedCrop =
        planted != null ? config.cropsById[planted.cropId] : null;
    final isRipe = planted != null &&
        plantedCrop != null &&
        planted.seasonsGrown >= plantedCrop.growSeasons;

    final greenhouses = tileState.greenhouseCount > 0
        ? tileState.greenhouseCount
        : (tileState.upgrades.contains(UpgradeType.greenhouse) ? 1 : 0);

    final loan = (def.price ?? 0) ~/ 2;
    final unmortgageCost = (loan * 11 + 9) ~/ 10;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(tileIcon(def.type), color: regionColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${def.name} (${region.name})',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Deed Card',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.badge_rounded, size: 18),
                  onPressed: () =>
                      showPropertyDeedDialog(context, controller, def.index),
                ),
                if (def.type == TileType.farm && fullRegion)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.leafGreen.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'Region +1',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.leafGreen,
                      ),
                    ),
                  ),
                if (tileState.isMortgaged) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'Mortgaged',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ],
            ),
            if (def.type == TileType.farm) ...[
              const SizedBox(height: 8),
              if (planted != null && plantedCrop != null)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Growing: ${plantedCrop.name} (${planted.seasonsGrown}/${plantedCrop.growSeasons} seasons)${isRipe ? ' — RIPE!' : ''}',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: isRipe
                              ? AppColors.leafGreen
                              : AppColors.soilDark,
                        ),
                      ),
                    ),
                    if (isRipe && canAct && !tileState.isMortgaged)
                      FilledButton.icon(
                        onPressed: () =>
                            controller.dispatch(HarvestCrop(def.index)),
                        icon: const Icon(Icons.agriculture, size: 16),
                        label: Text(
                          'Harvest (+${controller.expectedHarvestBatches(def.index, player.id)})',
                        ),
                      ),
                  ],
                )
              else if (!tileState.isMortgaged &&
                  state.season == Season.planting &&
                  canAct)
                _PlantCropPicker(
                  config: config,
                  playerMoney: player.money,
                  onSelect: (cropId) =>
                      controller.dispatch(PlantCrop(def.index, cropId)),
                )
              else
                Text(
                  tileState.isMortgaged
                      ? 'Mortgaged farms cannot plant or harvest.'
                      : 'Empty plot (${state.season == Season.planting ? 'ready to plant' : 'plant during Planting season'}).',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.mutedText,
                  ),
                ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _upgradeChip(
                    label: 'Soil',
                    built: tileState.upgrades.contains(UpgradeType.soil),
                    canBuy: canAct &&
                        fullRegion &&
                        !tileState.upgrades.contains(UpgradeType.soil),
                    canSell: canAct &&
                        tileState.upgrades.contains(UpgradeType.soil) &&
                        !tileState.upgrades.contains(UpgradeType.irrigation),
                    cost: config.rules.upgradeCosts[UpgradeType.soil]!,
                    onBuy: () => controller
                        .dispatch(BuyUpgrade(def.index, UpgradeType.soil)),
                    onSell: () => controller
                        .dispatch(SellUpgrade(def.index, UpgradeType.soil)),
                  ),
                  _upgradeChip(
                    label: 'Irrigation',
                    built: tileState.upgrades.contains(UpgradeType.irrigation),
                    canBuy: canAct &&
                        fullRegion &&
                        tileState.upgrades.contains(UpgradeType.soil) &&
                        !tileState.upgrades.contains(UpgradeType.irrigation),
                    canSell: canAct &&
                        tileState.upgrades.contains(UpgradeType.irrigation) &&
                        greenhouses == 0,
                    cost: config.rules.upgradeCosts[UpgradeType.irrigation]!,
                    onBuy: () => controller.dispatch(
                        BuyUpgrade(def.index, UpgradeType.irrigation)),
                    onSell: () => controller.dispatch(
                        SellUpgrade(def.index, UpgradeType.irrigation)),
                  ),
                  _upgradeChip(
                    label:
                        'Greenhouse ($greenhouses/${config.rules.maxGreenhousesPerFarm})',
                    built: greenhouses > 0,
                    canBuy: canAct &&
                        fullRegion &&
                        tileState.upgrades.contains(UpgradeType.irrigation) &&
                        greenhouses < config.rules.maxGreenhousesPerFarm,
                    canSell: canAct && greenhouses > 0,
                    cost: config.rules.upgradeCosts[UpgradeType.greenhouse]!,
                    onBuy: () => controller.dispatch(
                        BuyUpgrade(def.index, UpgradeType.greenhouse)),
                    onSell: () => controller.dispatch(
                        SellUpgrade(def.index, UpgradeType.greenhouse)),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (!tileState.isMortgaged &&
                    canAct &&
                    tileState.upgrades.isEmpty)
                  OutlinedButton(
                    onPressed: () =>
                        controller.dispatch(MortgageTile(def.index)),
                    child: Text('Mortgage (+\$$loan)'),
                  )
                else if (tileState.isMortgaged && canAct)
                  OutlinedButton(
                    onPressed: () =>
                        controller.dispatch(UnmortgageTile(def.index)),
                    child: Text('Unmortgage (-\$$unmortgageCost)'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _upgradeChip({
    required String label,
    required bool built,
    required bool canBuy,
    required bool canSell,
    required int cost,
    required VoidCallback onBuy,
    required VoidCallback onSell,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: built
            ? AppColors.leafGreen.withValues(alpha: 0.12)
            : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: built ? AppColors.leafGreen : Colors.grey.shade300,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: built ? AppColors.leafGreen : AppColors.soilDark,
            ),
          ),
          if (canBuy) ...[
            const SizedBox(width: 6),
            InkWell(
              onTap: onBuy,
              child: Text(
                '+\$$cost',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: AppColors.skyBlue,
                ),
              ),
            ),
          ],
          if (canSell) ...[
            const SizedBox(width: 6),
            InkWell(
              onTap: onSell,
              child: Text(
                'Sell +\$${cost ~/ 2}',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.terracotta,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PlantCropPicker extends StatelessWidget {
  final GameConfig config;
  final int playerMoney;
  final ValueChanged<String> onSelect;

  const _PlantCropPicker({
    required this.config,
    required this.playerMoney,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final crop in config.cropsById.values)
          ActionChip(
            label: Text('${crop.name} (\$${crop.plantCost})'),
            onPressed: playerMoney >= crop.plantCost
                ? () => onSelect(crop.id)
                : null,
          ),
      ],
    );
  }
}
