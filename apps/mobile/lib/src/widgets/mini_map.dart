import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';

import '../game_controller.dart';
import '../theme.dart';

/// Compact perimeter mini-map of the 36-tile board loop showing regions,
/// ownership, mortgaged tiles, and active player tokens.
class BoardMiniMap extends StatelessWidget {
  final GameController controller;
  final int? selectedTileIndex;
  final ValueChanged<int>? onTileTap;

  const BoardMiniMap({
    super.key,
    required this.controller,
    this.selectedTileIndex,
    this.onTileTap,
  });

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final tiles = controller.config.tiles;
    final currentTile = controller.currentPlayer.position;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: AspectRatio(
          aspectRatio: 1,
          child: LayoutBuilder(
            builder: (context, constraints) {
              const grid = 10;
              final cell = constraints.maxWidth / grid;
              return Stack(
                children: [
                  Positioned.fill(
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.all(cell * 1.4),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Y${state.year}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                                color: AppColors.soilDark,
                              ),
                            ),
                            Text(
                              seasonLabel(state.season),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: seasonColor(state.season),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  for (var i = 0; i < tiles.length; i++)
                    _buildCell(
                      i,
                      cell,
                      tiles[i],
                      state.tiles[i],
                      currentTile == i,
                      selectedTileIndex == i,
                      state,
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildCell(
    int index,
    double cell,
    TileDef def,
    TileState tileState,
    bool isCurrent,
    bool isSelected,
    GameState state,
  ) {
    final (row, col) = _perimeterCoords(index);
    final regionColor = AppColors.regionColor(def.region);
    final ownerColor = tileState.ownerId != null
        ? AppColors.playerColor(controller.playerIndex(tileState.ownerId!))
        : null;

    final playersHere = [
      for (var pIdx = 0; pIdx < state.players.length; pIdx++)
        if (state.players[pIdx].role == PlayerRole.active &&
            state.players[pIdx].position == index)
          pIdx,
    ];

    return Positioned(
      left: col * cell,
      top: row * cell,
      width: cell - 1.5,
      height: cell - 1.5,
      child: GestureDetector(
        onTap: onTileTap == null ? null : () => onTileTap!(index),
        child: Container(
          decoration: BoxDecoration(
            color: tileState.isMortgaged
                ? Colors.grey.shade300
                : (ownerColor?.withValues(alpha: 0.25) ??
                    regionColor.withValues(alpha: 0.12)),
            borderRadius: BorderRadius.circular(3),
            border: Border.all(
              color: isSelected
                  ? AppColors.soilDark
                  : (isCurrent
                      ? AppColors.harvestGold
                      : regionColor.withValues(alpha: 0.55)),
              width: (isSelected || isCurrent) ? 1.8 : 0.8,
            ),
          ),
          child: Stack(
            children: [
              if (ownerColor != null)
                Align(
                  alignment: Alignment.topRight,
                  child: Container(
                    width: cell * 0.34,
                    height: cell * 0.34,
                    decoration: BoxDecoration(
                      color: ownerColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              if (playersHere.isNotEmpty)
                Center(
                  child: Wrap(
                    spacing: 1,
                    runSpacing: 1,
                    children: [
                      for (final pIdx in playersHere)
                        Container(
                          width: cell * 0.36,
                          height: cell * 0.36,
                          decoration: BoxDecoration(
                            color: AppColors.playerColor(pIdx),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 0.8),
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

  /// Maps 0..35 clockwise around a 10x10 perimeter (9 tiles per side).
  (int row, int col) _perimeterCoords(int index) {
    final i = index % 36;
    if (i < 9) return (0, i); // Top: left -> right (0..8)
    if (i < 18) return (i - 9, 9); // Right: top -> bottom (9..17)
    if (i < 27) return (9, 9 - (i - 18)); // Bottom: right -> left (18..26)
    return (9 - (i - 27), 0); // Left: bottom -> top (27..35)
  }
}
