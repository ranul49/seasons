import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';

import '../game_controller.dart';
import '../theme.dart';
import 'game_icons.dart';

/// Mobile-first scrollable track view displaying previous, current, and upcoming
/// tiles as illustrated cards around the active player's position.
class BoardTrackView extends StatefulWidget {
  final GameController controller;
  final int? selectedTileIndex;
  final ValueChanged<int>? onTileTap;

  const BoardTrackView({
    super.key,
    required this.controller,
    this.selectedTileIndex,
    this.onTileTap,
  });

  @override
  State<BoardTrackView> createState() => _BoardTrackViewState();
}

class _BoardTrackViewState extends State<BoardTrackView> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.controller.state;
    final totalTiles = widget.controller.config.tiles.length;
    final centerPos = widget.controller.currentPlayer.position;

    // Show 2 tiles behind, the current tile, and 9 tiles ahead in a horizontal track.
    final offsets = [for (var d = -2; d <= 9; d++) d];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              const Icon(Icons.explore_rounded,
                  size: 16, color: AppColors.mutedText),
              const SizedBox(width: 6),
              Text(
                'Track around ${widget.controller.currentPlayer.name}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.mutedText,
                ),
              ),
              const Spacer(),
              if (state.lastRoll != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.harvestGold.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Last roll: ${state.lastRoll!.die1} + ${state.lastRoll!.die2} = ${state.lastRoll!.total}${state.lastRoll!.isDoubles ? ' (Doubles!)' : ''}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.soilDark,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 156,
          child: ListView.separated(
            controller: _scrollController,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: offsets.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, idx) {
              final offset = offsets[idx];
              final tileIndex =
                  ((centerPos + offset) % totalTiles + totalTiles) % totalTiles;
              return _TileTrackCard(
                controller: widget.controller,
                tileIndex: tileIndex,
                offsetFromCurrent: offset,
                isSelected: widget.selectedTileIndex == tileIndex,
                onTap: widget.onTileTap == null
                    ? null
                    : () => widget.onTileTap!(tileIndex),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _TileTrackCard extends StatelessWidget {
  final GameController controller;
  final int tileIndex;
  final int offsetFromCurrent;
  final bool isSelected;
  final VoidCallback? onTap;

  const _TileTrackCard({
    required this.controller,
    required this.tileIndex,
    required this.offsetFromCurrent,
    required this.isSelected,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final config = controller.config;
    final state = controller.state;
    final def = config.tiles[tileIndex];
    final tileState = state.tiles[tileIndex];
    final accent = tileAccentColor(def, config);
    final headerBg = accent ?? AppColors.uncoloredHeader;
    final headerFg = accent != null ? Colors.white : AppColors.soilDark;
    final subHeaderFg = accent != null ? Colors.white70 : AppColors.mutedText;
    final headerLabel = controller.tileGroupLabel(def);
    final isCurrent = offsetFromCurrent == 0;

    final owner = tileState.ownerId != null
        ? controller.playerById(tileState.ownerId!)
        : null;
    final ownerColor = owner != null
        ? AppColors.playerColor(controller.playerIndex(owner.id))
        : null;

    final playersHere = [
      for (var i = 0; i < state.players.length; i++)
        if (state.players[i].role == PlayerRole.active &&
            state.players[i].position == tileIndex)
          (i, state.players[i]),
    ];

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: isCurrent ? 156 : 138,
        decoration: BoxDecoration(
          color: tileState.isMortgaged
              ? Colors.grey.shade200
              : (def.isOwnable ? AppColors.cardBg : AppColors.uncoloredBg),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isCurrent
                ? AppColors.harvestGold
                : (isSelected
                    ? AppColors.soilDark
                    : (accent?.withValues(alpha: 0.45) ??
                        AppColors.uncoloredBorder)),
            width: isCurrent ? 2.5 : (isSelected ? 2 : 1),
          ),
          boxShadow: isCurrent
              ? [
                  BoxShadow(
                    color: AppColors.harvestGold.withValues(alpha: 0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: headerBg,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(14)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '#${def.index} $headerLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: headerFg,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (offsetFromCurrent == 0)
                    Text(
                      'HERE',
                      style: TextStyle(
                        color: headerFg,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                      ),
                    )
                  else if (offsetFromCurrent > 0)
                    Text(
                      '+$offsetFromCurrent',
                      style: TextStyle(
                        color: subHeaderFg,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        GameTileIcon(
                          type: def.type,
                          deckId: def.deckId,
                          size: 20,
                          color: accent ?? AppColors.soilDark,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            def.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.soilDark,
                              height: 1.15,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      tileTypeLabel(def.type) +
                          (def.price != null ? ' • \$${def.price}' : '') +
                          (def.fee != null ? ' • Fee \$${def.fee}' : ''),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: AppColors.mutedText,
                      ),
                    ),
                    const Spacer(),
                    if (owner != null)
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: ownerColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              tileState.isMortgaged
                                  ? '${owner.name} (Mort.)'
                                  : owner.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: ownerColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    if (tileState.upgrades.isNotEmpty ||
                        tileState.greenhouseCount > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          [
                            if (tileState.upgrades.contains(UpgradeType.soil))
                              'Soil',
                            if (tileState.upgrades
                                .contains(UpgradeType.irrigation))
                              'Irrig',
                            if (tileState.greenhouseCount > 0)
                              'GH×${tileState.greenhouseCount}',
                          ].join(' • '),
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: AppColors.leafGreen,
                          ),
                        ),
                      ),
                    if (playersHere.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Wrap(
                          spacing: 4,
                          runSpacing: 2,
                          children: [
                            for (final (pIdx, p) in playersHere)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 5, vertical: 1),
                                decoration: BoxDecoration(
                                  color: AppColors.playerColor(pIdx),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  p.name,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
