import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';

import '../game_controller.dart';
import '../theme.dart';
import '../widgets/art_assets.dart';
import '../widgets/cartoon_chrome.dart';
import '../widgets/game_icons.dart';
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
        ParchmentGameCard(
          padding: const EdgeInsets.all(14),
          fillColor: AppColors.parchment,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: AppColors.skyBlue.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.skyBlue.withValues(alpha: 0.4),
                      ),
                    ),
                    child: const TileArtIcon(
                      type: TileType.depot,
                      fallbackColor: AppColors.skyBlue,
                      size: 32,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Row(
                      children: [
                        PlayerTokenIcon(
                          token: player.token,
                          size: 20,
                          color: AppColors.soilDark,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${player.name}\'s Depot Storage: $used / $totalCap',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                              color: AppColors.soilDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (player.tempStorageCapacity > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.skyBlue.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '+${player.tempStorageCapacity} temp',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppColors.skyBlue,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  minHeight: 8,
                  value:
                      totalCap == 0 ? 0 : (used / totalCap).clamp(0.0, 1.0),
                  backgroundColor: Colors.white,
                  color: AppColors.skyBlue,
                ),
              ),
              const SizedBox(height: 8),
              if (player.storage.isEmpty)
                Text(
                  totalCap == 0
                      ? 'No storage yet. Buy a Depot or pay a Depot toll to store harvests.'
                      : 'Storage is empty. Harvest ripe crops to fill your depot.',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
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
                        avatar: CropArtIcon(cropId: lot.cropId, size: 22),
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: AppColors.parchmentBorder),
                        label: Text(
                          '${config.cropsById[lot.cropId]!.name} ×${lot.batches} (age ${lot.ageInSeasons}/${config.cropsById[lot.cropId]!.shelfLifeSeasons})',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.soilDark,
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (config.colorGroups.isNotEmpty) ...[
          _ColorSetProgressCard(controller: controller, playerId: player.id),
          const SizedBox(height: 10),
        ],
        Wrap(
          spacing: 6,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            const Text(
              'Owned Properties & Farms',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 15,
                color: AppColors.soilDark,
              ),
            ),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (config.rules.maxBankGreenhouses > 0)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: bankGreenhousesRemaining(state, config) == 0
                          ? AppColors.dangerRed.withValues(alpha: 0.12)
                          : AppColors.uncoloredHeader,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'Bank GH ${bankGreenhousesRemaining(state, config)}/${config.rules.maxBankGreenhouses}'
                      '${config.rules.maxBankConservatories > 0 ? ' • EC ${bankConservatoriesRemaining(state, config)}/${config.rules.maxBankConservatories}' : ''}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: bankGreenhousesRemaining(state, config) == 0
                            ? AppColors.dangerRed
                            : AppColors.soilDark,
                      ),
                    ),
                  ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: player.startPassCount >= config.rules.lapsBeforeBuy
                        ? AppColors.leafGreen.withValues(alpha: 0.14)
                        : AppColors.uncoloredHeader,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Passes: ${player.startPassCount}/${config.rules.lapsBeforeBuy}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: player.startPassCount >= config.rules.lapsBeforeBuy
                          ? AppColors.leafGreen
                          : AppColors.soilDark,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (ownedTiles.isEmpty)
          ParchmentGameCard(
            padding: const EdgeInsets.all(16),
            fillColor: const Color(0xFFFFFBF2),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No properties owned yet',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                    color: AppColors.soilDark,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Pass Start twice to unlock land purchases, or win any unowned property in a live auction.',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.mutedText,
                  ),
                ),
              ],
            ),
          )
        else
          for (final (def, tileState) in ownedTiles)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _OwnedTileCard(
                controller: controller,
                def: def,
                tileState: tileState,
                player: player,
                canAct: canAct,
              ),
            ),
      ],
    );
  }
}

class _ColorSetProgressCard extends StatelessWidget {
  final GameController controller;
  final String playerId;

  const _ColorSetProgressCard({
    required this.controller,
    required this.playerId,
  });

  @override
  Widget build(BuildContext context) {
    final config = controller.config;
    final state = controller.state;

    return ParchmentGameCard(
      padding: const EdgeInsets.all(14),
      fillColor: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '8 Color Set Progress (Complete a set to unlock upgrades)',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 13,
              color: AppColors.soilDark,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final group in config.colorGroups)
                Builder(
                  builder: (context) {
                    var total = 0;
                    var owned = 0;
                    for (var i = 0; i < config.tiles.length; i++) {
                      final def = config.tiles[i];
                      if (def.type == TileType.farm &&
                          def.effectiveColorGroup == group.id) {
                        total++;
                        if (state.tiles[i].ownerId == playerId) {
                          owned++;
                        }
                      }
                    }
                    final complete =
                        controller.ownsFullColorGroup(playerId, group.id);
                    final color = AppColors.parseHex(group.colorHex);
                    return Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 5),
                      decoration: BoxDecoration(
                        color: complete
                            ? color.withValues(alpha: 0.14)
                            : AppColors.cream,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: complete
                              ? color
                              : color.withValues(alpha: 0.45),
                          width: complete ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '${group.name} $owned/$total',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: complete
                                  ? FontWeight.w900
                                  : FontWeight.w700,
                              color: AppColors.soilDark,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
            ],
          ),
        ],
      ),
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
    final groupLabel = controller.tileGroupLabel(def);
    final accent = tileAccentColor(def, config) ?? AppColors.neutralUtility;
    final fullGroup = controller.ownsFullColorGroup(
      player.id,
      def.effectiveColorGroup,
    );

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

    return ParchmentGameCard(
      padding: const EdgeInsets.all(12),
      fillColor: Colors.white,
      borderColor: accent.withValues(alpha: 0.7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: accent.withValues(alpha: 0.4)),
                ),
                child: TileArtIcon(
                  type: def.type,
                  deckId: def.deckId,
                  fallbackColor: accent,
                  hasConservatory:
                      tileState.upgrades.contains(UpgradeType.conservatory),
                  size: 28,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${def.name} ($groupLabel)',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 14.5,
                    color: AppColors.soilDark,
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
                if (def.type == TileType.farm && fullGroup)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Color Set +1',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: accent,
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
              if (planted != null && plantedCrop != null) ...[
                Row(
                  children: [
                    CropArtIcon(cropId: planted.cropId, size: 28),
                    const SizedBox(width: 8),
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
                      Builder(
                        builder: (context) {
                          final yieldBatches = controller.expectedHarvestBatches(
                            def.index,
                            player.id,
                          );
                          final freeSpace = controller.totalCapacity(player) -
                              controller.usedStorage(player);
                          final hasSpace = freeSpace >= yieldBatches;
                          return FilledButton.icon(
                            onPressed: hasSpace
                                ? () => controller
                                    .dispatch(HarvestCrop(def.index))
                                : null,
                            icon: const Icon(Icons.agriculture, size: 16),
                            label: Text('Harvest (+$yieldBatches)'),
                          );
                        },
                      ),
                  ],
                ),
                if (isRipe &&
                    !tileState.isMortgaged &&
                    (controller.totalCapacity(player) -
                            controller.usedStorage(player)) <
                        controller.expectedHarvestBatches(def.index, player.id))
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Why can\'t I harvest? Need ${controller.expectedHarvestBatches(def.index, player.id)} free Depot space (currently ${(controller.totalCapacity(player) - controller.usedStorage(player)).clamp(0, 999)} free). Buy or land on a Depot, or sell stored crops.',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.terracotta,
                      ),
                    ),
                  ),
              ] else if (!tileState.isMortgaged &&
                  state.season == Season.planting &&
                  canAct)
                _PlantCropPicker(
                  config: config,
                  player: player,
                  onSelect: (cropId) =>
                      controller.dispatch(PlantCrop(def.index, cropId)),
                )
              else
                Text(
                  tileState.isMortgaged
                      ? 'Mortgaged farms cannot plant or harvest.'
                      : 'Empty plot (${state.season == Season.planting ? 'ready to plant' : 'why locked: planting is only allowed during Planting season'}).',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.mutedText,
                  ),
                ),
              const SizedBox(height: 8),
              if (!fullGroup)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    'Own all farms in $groupLabel to unlock Soil, Irrigation, and Greenhouses (must be built evenly).',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.mutedText,
                    ),
                  ),
                ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _upgradeChip(
                    tier: UpgradeType.soil,
                    label: 'Soil',
                    built: tileState.upgrades.contains(UpgradeType.soil),
                    canBuy: canAct &&
                        fullGroup &&
                        !tileState.upgrades.contains(UpgradeType.soil) &&
                        canBuildUpgradeEvenly(state, config, def.index),
                    canSell: canAct &&
                        tileState.upgrades.contains(UpgradeType.soil) &&
                        !tileState.upgrades.contains(UpgradeType.irrigation) &&
                        canSellUpgradeEvenly(state, config, def.index),
                    cost: config.upgradeCostFor(def.index, UpgradeType.soil),
                    onBuy: () => controller
                        .dispatch(BuyUpgrade(def.index, UpgradeType.soil)),
                    onSell: () => controller
                        .dispatch(SellUpgrade(def.index, UpgradeType.soil)),
                  ),
                  _upgradeChip(
                    tier: UpgradeType.irrigation,
                    label: 'Irrigation',
                    built: tileState.upgrades.contains(UpgradeType.irrigation),
                    canBuy: canAct &&
                        fullGroup &&
                        tileState.upgrades.contains(UpgradeType.soil) &&
                        !tileState.upgrades.contains(UpgradeType.irrigation) &&
                        canBuildUpgradeEvenly(state, config, def.index),
                    canSell: canAct &&
                        tileState.upgrades.contains(UpgradeType.irrigation) &&
                        greenhouses == 0 &&
                        !tileState.upgrades.contains(UpgradeType.conservatory) &&
                        canSellUpgradeEvenly(state, config, def.index),
                    cost: config.upgradeCostFor(
                        def.index, UpgradeType.irrigation),
                    onBuy: () => controller.dispatch(
                        BuyUpgrade(def.index, UpgradeType.irrigation)),
                    onSell: () => controller.dispatch(
                        SellUpgrade(def.index, UpgradeType.irrigation)),
                  ),
                  _upgradeChip(
                    tier: UpgradeType.greenhouse,
                    label:
                        'Greenhouse ($greenhouses/${config.rules.maxGreenhousesPerFarm})',
                    built: greenhouses > 0 ||
                        tileState.upgrades.contains(UpgradeType.conservatory),
                    canBuy: canAct &&
                        fullGroup &&
                        tileState.upgrades.contains(UpgradeType.irrigation) &&
                        !tileState.upgrades.contains(UpgradeType.conservatory) &&
                        greenhouses < config.rules.maxGreenhousesPerFarm &&
                        bankGreenhousesRemaining(state, config) > 0 &&
                        canBuildUpgradeEvenly(state, config, def.index),
                    canSell: canAct &&
                        greenhouses > 0 &&
                        !tileState.upgrades.contains(UpgradeType.conservatory) &&
                        canSellUpgradeEvenly(state, config, def.index),
                    cost: config.upgradeCostFor(
                        def.index, UpgradeType.greenhouse),
                    onBuy: () => controller.dispatch(
                        BuyUpgrade(def.index, UpgradeType.greenhouse)),
                    onSell: () => controller.dispatch(
                        SellUpgrade(def.index, UpgradeType.greenhouse)),
                  ),
                  if (config.rules.conservatoryEnabled)
                    _upgradeChip(
                      tier: UpgradeType.conservatory,
                      label: 'Conservatory',
                      built: tileState.upgrades
                          .contains(UpgradeType.conservatory),
                      canBuy: canAct &&
                          fullGroup &&
                          greenhouses >= config.rules.maxGreenhousesPerFarm &&
                          !tileState.upgrades
                              .contains(UpgradeType.conservatory) &&
                          bankConservatoriesRemaining(state, config) > 0 &&
                          canBuildUpgradeEvenly(state, config, def.index),
                      canSell: canAct &&
                          tileState.upgrades
                              .contains(UpgradeType.conservatory) &&
                          canSellUpgradeEvenly(state, config, def.index),
                      cost: config.upgradeCostFor(
                          def.index, UpgradeType.conservatory),
                      onBuy: () => controller.dispatch(
                          BuyUpgrade(def.index, UpgradeType.conservatory)),
                      onSell: () => controller.dispatch(
                          SellUpgrade(def.index, UpgradeType.conservatory)),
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
    );
  }

  Widget _upgradeChip({
    required UpgradeType tier,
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
          UpgradeTierIcon(
            tier: tier,
            size: 14,
            color: built ? AppColors.leafGreen : AppColors.soilDark,
          ),
          const SizedBox(width: 5),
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
  final Player player;
  final ValueChanged<String> onSelect;

  const _PlantCropPicker({
    required this.config,
    required this.player,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final crop in config.cropsById.values)
          Builder(
            builder: (context) {
              final cost = effectivePlantCost(crop, player);
              return ActionChip(
                avatar: CropArtIcon(cropId: crop.id, size: 22),
                label: Text('${crop.name} (\$$cost)'),
                onPressed:
                    player.money >= cost ? () => onSelect(crop.id) : null,
              );
            },
          ),
      ],
    );
  }
}
