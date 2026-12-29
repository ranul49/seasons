import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';

import '../game_controller.dart';
import '../theme.dart';
import 'art_assets.dart';
import 'game_icons.dart';

/// Mobile-first scrollable track view displaying previous, current, and upcoming
/// tiles as illustrated cards around the active player's position.
class BoardTrackView extends StatefulWidget {
  final GameController controller;
  final int? selectedTileIndex;
  final Map<String, int>? displayPositions;
  final ValueChanged<int>? onTileTap;

  const BoardTrackView({
    super.key,
    required this.controller,
    this.selectedTileIndex,
    this.displayPositions,
    this.onTileTap,
  });

  @override
  State<BoardTrackView> createState() => _BoardTrackViewState();
}

class _BoardTrackViewState extends State<BoardTrackView> {
  final ScrollController _scrollController = ScrollController();
  int? _lastCenteredPos;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _centerCurrentTile());
  }

  @override
  void didUpdateWidget(covariant BoardTrackView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final pos = widget.displayPositions?[widget.controller.currentPlayer.id] ??
        widget.controller.currentPlayer.position;
    if (pos != _lastCenteredPos) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _centerCurrentTile());
    }
  }

  void _centerCurrentTile() {
    if (!mounted || !_scrollController.hasClients) return;
    final pos = widget.displayPositions?[widget.controller.currentPlayer.id] ??
        widget.controller.currentPlayer.position;
    _lastCenteredPos = pos;
    // Offset 0 is at index 2 (after 2 previous cards of width 138 + 10 gap).
    final viewportWidth = _scrollController.position.viewportDimension;
    const tileStart = 2 * 148.0 + 12.0;
    const currentWidth = 156.0;
    final desired = (tileStart + currentWidth / 2 - viewportWidth / 2)
        .clamp(0.0, _scrollController.position.maxScrollExtent);
    if ((_scrollController.offset - desired).abs() > 8) {
      _scrollController.jumpTo(desired);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.controller.state;
    final totalTiles = widget.controller.config.tiles.length;
    final centerPos =
        widget.displayPositions?[widget.controller.currentPlayer.id] ??
        widget.controller.currentPlayer.position;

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
              Expanded(
                child: Text(
                  'Track around ${widget.controller.currentPlayer.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.mutedText,
                  ),
                ),
              ),
              if (state.lastRoll != null) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.harvestGold.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Last roll: ${state.lastRoll!.die1} + ${state.lastRoll!.die2} = ${state.lastRoll!.total}${state.lastRoll!.isDoubles ? ' (Doubles!)' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.soilDark,
                      ),
                    ),
                  ),
                ),
              ],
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
                displayPositions: widget.displayPositions,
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
  final Map<String, int>? displayPositions;
  final bool isSelected;
  final VoidCallback? onTap;

  const _TileTrackCard({
    required this.controller,
    required this.tileIndex,
    required this.offsetFromCurrent,
    this.displayPositions,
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

    final playersHere = [
      for (var i = 0; i < state.players.length; i++)
        if (state.players[i].role == PlayerRole.active &&
            (displayPositions?[state.players[i].id] ??
                    state.players[i].position) ==
                tileIndex)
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
                        TileArtIcon(
                          type: def.type,
                          deckId: def.deckId,
                          size: 28,
                          fallbackColor: accent ?? AppColors.soilDark,
                          hasConservatory: tileState.upgrades
                              .contains(UpgradeType.conservatory),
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
                    Row(
                      children: [
                        Expanded(
                          child: Text(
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
                        ),
                        if (owner != null) ...[
                          for (final planted in owner.plantings)
                            if (planted.tileIndex == tileIndex)
                              Padding(
                                padding: const EdgeInsets.only(left: 4),
                                child: CropArtIcon(
                                  cropId: planted.cropId,
                                  size: 16,
                                ),
                              ),
                        ],
                      ],
                    ),
                    const Spacer(),
                    if (owner != null)
                      Row(
                        children: [
                          PlayerTokenIcon(
                            token: owner.token,
                            size: 13,
                            color: AppColors.soilDark,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              tileState.isMortgaged
                                  ? '${owner.name} (Mort.)'
                                  : owner.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.soilDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                    if (tileState.upgrades.isNotEmpty ||
                        tileState.greenhouseCount > 0 ||
                        tileState.upgrades.contains(UpgradeType.conservatory))
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          [
                            if (tileState.upgrades.contains(UpgradeType.soil))
                              'Soil',
                            if (tileState.upgrades
                                .contains(UpgradeType.irrigation))
                              'Irrig',
                            if (tileState.upgrades
                                .contains(UpgradeType.conservatory))
                              'Conservatory'
                            else if (tileState.greenhouseCount > 0)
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
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (var idx = 0;
                                  idx < playersHere.length;
                                  idx++) ...[
                                if (idx > 0) const SizedBox(width: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 5, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AppColors.cream,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: AppColors.soilDark
                                          .withValues(alpha: 0.3),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      PlayerTokenIcon(
                                        token: playersHere[idx].$2.token,
                                        size: 10.5,
                                        color: AppColors.soilDark,
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        playersHere[idx].$2.name,
                                        style: const TextStyle(
                                          color: AppColors.soilDark,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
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
