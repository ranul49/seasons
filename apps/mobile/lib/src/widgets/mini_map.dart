import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';

import '../game_controller.dart';
import '../theme.dart';
import 'game_icons.dart';

/// Full tabletop perimeter board displaying every tile's name directly inside
/// its space, 8 color groups exclusively on farm tiles, neutral slate on
/// buyable utilities, uncolored non-buyable tiles, player tokens, dice state,
/// and the two center card stacks (Farmer's Guild & Courier Post).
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
    const cellSize = 78.0;
    final boardW = cols * cellSize;
    final boardH = rows * cellSize;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.boardFrame,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.soilDark.withValues(alpha: 0.18),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(6),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFD5DDCF),
          borderRadius: BorderRadius.circular(12),
        ),
        padding: const EdgeInsets.all(4),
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
    final owner = tileState.ownerId != null
        ? controller.playerById(tileState.ownerId!)
        : null;

    final playersHere = [
      for (final p in state.players)
        if (p.role == PlayerRole.active && p.position == index) p,
    ];

    final bgColor = tileState.isMortgaged
        ? const Color(0xFFE5E7EB)
        : (def.isOwnable ? Colors.white : AppColors.uncoloredBg);

    final borderColor = isCurrent
        ? AppColors.harvestGold
        : (isSelected
            ? AppColors.soilDark
            : (accent?.withValues(alpha: 0.78) ?? AppColors.uncoloredBorder));

    return Positioned(
      left: col * cell + 1.2,
      top: row * cell + 1.2,
      width: cell - 2.4,
      height: cell - 2.4,
      child: GestureDetector(
        onTap: onTileTap == null ? null : () => onTileTap!(index),
        child: Container(
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: borderColor,
              width: isCurrent ? 2.8 : (isSelected ? 2.2 : 1.1),
            ),
            boxShadow: isCurrent
                ? [
                    BoxShadow(
                      color: AppColors.harvestGold.withValues(alpha: 0.45),
                      blurRadius: 6,
                    ),
                  ]
                : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Only buyable tiles carry a colored header bar:
              // - 22 Farms use their 8-group color
              // - Routes/Depots/Market Stalls use neutral slate
              // - Non-buyable tiles stay uncolored
              if (accent != null)
                Container(
                  height: isFarm ? 13 : 11,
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
                            if (tileState.upgrades
                                .contains(UpgradeType.conservatory))
                              'C'
                            else if (tileState.greenhouseCount > 0)
                              'G${tileState.greenhouseCount}',
                          ].join(''),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 7.2,
                            fontWeight: FontWeight.w900,
                          ),
                        )
                      else
                        const SizedBox.shrink(),
                      if (owner != null)
                        Container(
                          width: 11,
                          height: 11,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: PlayerTokenIcon(
                            token: owner.token,
                            size: 8.5,
                            color: AppColors.soilDark,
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
                              GameTileIcon(
                                type: def.type,
                                deckId: def.deckId,
                                size: isCorner ? 16 : 13,
                                color: AppColors.soilDark.withValues(alpha: 0.85),
                              ),
                            Text(
                              def.name,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: isCorner ? 9.2 : 8.9,
                                fontWeight: FontWeight.w900,
                                height: 1.06,
                                color: AppColors.soilDark,
                              ),
                            ),
                            if (def.price != null)
                              Text(
                                '\$${def.price}',
                                style: TextStyle(
                                  fontSize: 8.2,
                                  fontWeight: FontWeight.w800,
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
                  padding: const EdgeInsets.fromLTRB(2, 0, 2, 2.5),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 2,
                      runSpacing: 2,
                      children: [
                        for (final p in playersHere)
                          Container(
                            width: 14,
                            height: 14,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: p.id == state.currentPlayerId
                                    ? AppColors.leafGreen
                                    : AppColors.soilDark,
                                width: p.id == state.currentPlayerId ? 1.5 : 1,
                              ),
                            ),
                            child: PlayerTokenIcon(
                              token: p.token,
                              size: 10,
                              color: AppColors.soilDark,
                            ),
                          ),
                      ],
                    ),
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

  (int row, int col) _perimeterCoords(int index, int totalTiles) {
    if (totalTiles == 40) {
      if (index <= 10) return (0, index);
      if (index <= 19) return (index - 10, 10);
      if (index <= 30) return (10, 10 - (index - 20));
      return (10 - (index - 30), 0);
    }
    if (totalTiles == 42) {
      if (index <= 11) return (0, index);
      if (index <= 20) return (index - 11, 11);
      if (index <= 32) return (10, 11 - (index - 21));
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
    final lastRoll = state.lastRoll;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.boardFelt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.boardFrame.withValues(alpha: 0.25),
          width: 1.5,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Top tabletop crest + Season pill
          Column(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [AppColors.woodLight, AppColors.woodMedium],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.soilDark, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.woodLip.withValues(alpha: 0.45),
                      blurRadius: 0,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: const Text(
                  'SEASONS',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 4,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: seasonColor(state.season).withValues(alpha: 0.6),
                      ),
                    ),
                    child: Text(
                      'Year ${state.year} • ${seasonLabel(state.season)}',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: seasonColor(state.season),
                      ),
                    ),
                  ),
                  if (lastRoll != null) ...[
                    const SizedBox(width: 12),
                    _DieFace(value: lastRoll.die1),
                    const SizedBox(width: 5),
                    _DieFace(value: lastRoll.die2),
                  ],
                ],
              ),
            ],
          ),

          // Two tactile Monopoly-style card stacks in the center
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
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.soilDark.withValues(alpha: 0.14),
              ),
            ),
            child: Text(
              lastCard != null
                  ? '${controller.deckDisplayName(lastCard.deck)}: ${lastCard.name} — ${lastCard.description}'
                  : 'Tap any property for Deed Card • Pinch to zoom board',
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppColors.soilDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DieFace extends StatelessWidget {
  final int value;

  const _DieFace({required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(7),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 3,
            offset: const Offset(0, 1.5),
          ),
        ],
      ),
      child: DiceVectorIcon(
        value: value,
        size: 26,
        color: AppColors.soilDark,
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
    final tint =
        isLeftStack ? const Color(0xFF475569) : const Color(0xFF6D5A47);

    return GestureDetector(
      onTap: onTap,
      child: Transform.rotate(
        angle: isLeftStack ? -0.05 : 0.05,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 7,
              top: 7,
              child: Container(
                width: 196,
                height: 132,
                decoration: BoxDecoration(
                  color: AppColors.uncoloredHeader,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.uncoloredBorder),
                ),
              ),
            ),
            Positioned(
              left: 3.5,
              top: 3.5,
              child: Container(
                width: 196,
                height: 132,
                decoration: BoxDecoration(
                  color: AppColors.uncoloredBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.uncoloredBorder),
                ),
              ),
            ),
            Container(
              width: 196,
              height: 132,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: tint, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  width: 172,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: tint.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: CardStackIcon(
                          deckId: deckId,
                          size: 28,
                          color: tint,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: AppColors.soilDark,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.uncoloredBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$remainingCount cards left',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.mutedText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
