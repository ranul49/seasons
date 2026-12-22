import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';

import '../game_controller.dart';
import '../theme.dart';

/// Full perimeter board view showing every tile's name directly on the tile,
/// 8 color groups exclusively on farm tiles, neutral slate on buyable
/// utilities, uncolored non-buyable tiles, player tokens, and the two center
/// card stacks (Trade Winds & Village Granary).
class BoardMiniMap extends StatelessWidget {
  final GameController controller;
  final int? selectedTileIndex;
  final ValueChanged<int>? onTileTap;
  final ValueChanged<String>? onDeckTap;

  const BoardMiniMap({
    super.key,
    required this.controller,
    this.selectedTileIndex,
    this.onTileTap,
    this.onDeckTap,
  });

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final config = controller.config;
    final tiles = config.tiles;
    final currentTile = controller.currentPlayer.position;

    final is40 = tiles.length == 40;
    final is42 = tiles.length == 42;
    final cols = is42 ? 12 : (is40 ? 11 : 10);
    final rows = (is42 || is40) ? 11 : 10;
    const cellSize = 74.0;
    final boardW = cols * cellSize;
    final boardH = rows * cellSize;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: AspectRatio(
          aspectRatio: cols / rows,
          child: InteractiveViewer(
            minScale: 1.0,
            maxScale: 3.0,
            child: FittedBox(
              fit: BoxFit.contain,
              child: SizedBox(
                width: boardW,
                height: boardH,
                child: Stack(
                  children: [
                    // Inner board field with center card stacks
                    Positioned(
                      left: cellSize + 4,
                      top: cellSize + 4,
                      right: cellSize + 4,
                      bottom: cellSize + 4,
                      child: _BoardCenterField(
                        controller: controller,
                        onDeckTap: onDeckTap,
                      ),
                    ),
                    for (var i = 0; i < tiles.length; i++)
                      _buildCell(
                        i,
                        tiles.length,
                        cellSize,
                        tiles[i],
                        state.tiles[i],
                        currentTile == i,
                        selectedTileIndex == i,
                        state,
                        config,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCell(
    int index,
    int totalTiles,
    double cell,
    TileDef def,
    TileState tileState,
    bool isCurrent,
    bool isSelected,
    GameState state,
    GameConfig config,
  ) {
    final (row, col) = _perimeterCoords(index, totalTiles);
    final accent = tileAccentColor(def, config);
    final isFarm = def.type == TileType.farm;
    final isCorner = _isCorner(index, totalTiles);
    final ownerColor = tileState.ownerId != null
        ? AppColors.playerColor(controller.playerIndex(tileState.ownerId!))
        : null;

    final playersHere = [
      for (var pIdx = 0; pIdx < state.players.length; pIdx++)
        if (state.players[pIdx].role == PlayerRole.active &&
            state.players[pIdx].position == index)
          pIdx,
    ];

    final bgColor = tileState.isMortgaged
        ? const Color(0xFFE5E7EB)
        : (def.isOwnable ? Colors.white : AppColors.uncoloredBg);

    final borderColor = isCurrent
        ? AppColors.harvestGold
        : (isSelected
            ? AppColors.soilDark
            : (accent?.withValues(alpha: 0.7) ?? AppColors.uncoloredBorder));

    return Positioned(
      left: col * cell + 1,
      top: row * cell + 1,
      width: cell - 2,
      height: cell - 2,
      child: GestureDetector(
        onTap: onTileTap == null ? null : () => onTileTap!(index),
        child: Container(
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(
              color: borderColor,
              width: isCurrent ? 2.4 : (isSelected ? 2.0 : 1.0),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Only buyable tiles carry a top band:
              // - Farms use their 8-group color
              // - Utilities (Route/Depot/Market Stall) use neutral slate
              // - Non-buyable tiles have NO color band
              if (accent != null)
                Container(
                  height: isFarm ? 10 : 7,
                  color: accent,
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (tileState.greenhouseCount > 0 ||
                          tileState.upgrades.isNotEmpty)
                        Text(
                          [
                            if (tileState.upgrades.contains(UpgradeType.soil))
                              'S',
                            if (tileState.upgrades
                                .contains(UpgradeType.irrigation))
                              'I',
                            if (tileState.greenhouseCount > 0)
                              'G${tileState.greenhouseCount}',
                          ].join(''),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 6.5,
                            fontWeight: FontWeight.w900,
                          ),
                        )
                      else
                        const SizedBox.shrink(),
                      if (ownerColor != null)
                        Container(
                          width: 6.5,
                          height: 6.5,
                          decoration: BoxDecoration(
                            color: ownerColor,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 0.8),
                          ),
                        ),
                    ],
                  ),
                ),
              Expanded(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                        width: cell - 10,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (!def.isOwnable || isCorner)
                              Icon(
                                tileIcon(def.type),
                                size: isCorner ? 14 : 12,
                                color: AppColors.soilDark.withValues(alpha: 0.82),
                              ),
                            Text(
                              def.name,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: isCorner ? 8.2 : 8.0,
                                fontWeight: FontWeight.w800,
                                height: 1.08,
                                color: AppColors.soilDark,
                              ),
                            ),
                            if (def.price != null)
                              Text(
                                '\$${def.price}',
                                style: TextStyle(
                                  fontSize: 7.5,
                                  fontWeight: FontWeight.w700,
                                  color: tileState.isMortgaged
                                      ? AppColors.dangerRed
                                      : AppColors.mutedText,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (playersHere.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final pIdx in playersHere)
                        Container(
                          width: 9,
                          height: 9,
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          decoration: BoxDecoration(
                            color: AppColors.playerColor(pIdx),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1.0),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  bool _isCorner(int index, int totalTiles) {
    if (totalTiles == 40) {
      return index == 0 || index == 10 || index == 20 || index == 30;
    }
    if (totalTiles == 42) {
      return index == 0 || index == 11 || index == 21 || index == 32;
    }
    final i = index % 36;
    return i == 0 || i == 9 || i == 18 || i == 27;
  }

  /// Maps 40 tiles clockwise around an 11x11 square perimeter (corners 0, 10, 20, 30),
  /// 42 tiles around a 12x11 perimeter, or 36 tiles around a 10x10 perimeter.
  (int row, int col) _perimeterCoords(int index, int totalTiles) {
    if (totalTiles == 40) {
      if (index <= 10) return (0, index); // Top: left -> right (0..10)
      if (index <= 19) return (index - 10, 10); // Right: top -> bottom (11..19)
      if (index <= 30) {
        return (10, 10 - (index - 20)); // Bottom: right -> left (20..30)
      }
      return (10 - (index - 30), 0); // Left: bottom -> top (31..39)
    }
    if (totalTiles == 42) {
      if (index <= 11) return (0, index);
      if (index <= 20) return (index - 11, 11);
      if (index <= 32) {
        return (10, 11 - (index - 21));
      }
      return (10 - (index - 32), 0);
    }
    final i = index % 36;
    if (i < 9) return (0, i);
    if (i < 18) return (i - 9, 9);
    if (i < 27) return (9, 9 - (i - 18));
    return (9 - (i - 27), 0);
  }
}

class _BoardCenterField extends StatelessWidget {
  final GameController controller;
  final ValueChanged<String>? onDeckTap;

  const _BoardCenterField({
    required this.controller,
    this.onDeckTap,
  });

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final decks = controller.deckIds;
    final lastCard = state.lastEventCardId != null
        ? controller.config.eventCardsById[state.lastEventCardId]
        : null;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.cream.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.soilDark.withValues(alpha: 0.14),
        ),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            children: [
              const Text(
                'SEASONS',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 3,
                  color: AppColors.soilDark,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: seasonColor(state.season).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: seasonColor(state.season).withValues(alpha: 0.45),
                  ),
                ),
                child: Text(
                  'Year ${state.year} • ${seasonLabel(state.season)}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: seasonColor(state.season),
                  ),
                ),
              ),
            ],
          ),

          // Two Monopoly-style card stacks placed inside the board center
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final deckId in decks)
                _CardStackWidget(
                  deckId: deckId,
                  title: controller.deckDisplayName(deckId),
                  remainingCount: controller.deckRemainingCount(deckId),
                  onTap: onDeckTap == null ? null : () => onDeckTap!(deckId),
                ),
            ],
          ),

          // Status / Last drawn card footer inside center
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: AppColors.soilDark.withValues(alpha: 0.1),
              ),
            ),
            child: Text(
              lastCard != null
                  ? '${controller.deckDisplayName(lastCard.deck)}: ${lastCard.name}'
                  : 'Pinch to zoom • Tap any tile on the board for details',
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppColors.mutedText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CardStackWidget extends StatelessWidget {
  final String deckId;
  final String title;
  final int remainingCount;
  final VoidCallback? onTap;

  const _CardStackWidget({
    required this.deckId,
    required this.title,
    required this.remainingCount,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isLeftStack = deckId == 'courierPost' || deckId == 'tradeWinds';
    final icon = isLeftStack
        ? Icons.local_post_office_rounded
        : Icons.inventory_2_rounded;
    final tint =
        isLeftStack ? const Color(0xFF475569) : const Color(0xFF6D5A47);

    return GestureDetector(
      onTap: onTap,
      child: Transform.rotate(
        angle: isLeftStack ? -0.05 : 0.05,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Bottom stacked card shadows
            Positioned(
              left: 5,
              top: 5,
              child: Container(
                width: 170,
                height: 112,
                decoration: BoxDecoration(
                  color: AppColors.uncoloredHeader,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.uncoloredBorder),
                ),
              ),
            ),
            Positioned(
              left: 2.5,
              top: 2.5,
              child: Container(
                width: 170,
                height: 112,
                decoration: BoxDecoration(
                  color: AppColors.uncoloredBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.uncoloredBorder),
                ),
              ),
            ),
            // Top card of stack (neutral/parchment deck style)
            Container(
              width: 170,
              height: 112,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: tint, width: 1.6),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 6,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 28, color: tint),
                  const SizedBox(height: 6),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      color: AppColors.soilDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$remainingCount cards left',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.mutedText,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
