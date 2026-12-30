import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';

import '../game_controller.dart';
import '../theme.dart';
import 'animated_dice.dart';
import 'art_assets.dart';
import 'game_icons.dart';

/// Full tabletop Farm-to-Market board displaying true Monopoly-proportioned
/// corners and inward-facing property edges, 8 color groups exclusively on
/// farm tiles, horizontal side tiles for crisp legibility, smooth gliding &
/// hopping farm-object tokens with seat colors, lush countryside centerpiece,
/// walnut dice arena, and tactile illustrated card stacks.
class BoardMiniMap extends StatelessWidget {
  final GameController controller;
  final int? selectedTileIndex;
  final Map<String, int>? displayPositions;
  final ValueChanged<int>? onTileTap;
  final ValueChanged<String>? onDeckTap;

  const BoardMiniMap({
    super.key,
    required this.controller,
    this.selectedTileIndex,
    this.displayPositions,
    this.onTileTap,
    this.onDeckTap,
  });

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final config = controller.config;
    final tiles = config.tiles;
    final currentTile =
        displayPositions?[controller.currentPlayer.id] ??
        controller.currentPlayer.position;

    final geom = _BoardGeometry.forTileCount(tiles.length);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.woodLip,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.soilDark, width: 2.2),
        boxShadow: [
          BoxShadow(
            color: AppColors.soilDark.withValues(alpha: 0.28),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.only(bottom: 5),
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.woodLight,
              AppColors.woodMedium,
              AppColors.boardFrame,
            ],
          ),
          borderRadius: BorderRadius.circular(18),
        ),
        padding: const EdgeInsets.all(5.5),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFFBBD3AD),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: AppColors.soilDark, width: 1.6),
          ),
          padding: const EdgeInsets.all(3),
          child: AspectRatio(
            aspectRatio: geom.boardW / geom.boardH,
            child: InteractiveViewer(
              minScale: 1.0,
              maxScale: 3.4,
              child: FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  width: geom.boardW,
                  height: geom.boardH,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // Inner countryside meadow centerpiece
                      Positioned(
                        left: geom.corner + 3,
                        top: geom.corner + 3,
                        right: geom.corner + 3,
                        bottom: geom.corner + 3,
                        child: _BoardCenterField(
                          controller: controller,
                          onDeckTap: onDeckTap,
                        ),
                      ),
                      // 44 perimeter board cells with inward Monopoly orientation
                      for (var i = 0; i < tiles.length; i++)
                        _buildCell(
                          i,
                          geom,
                          tiles[i],
                          state.tiles[i],
                          currentTile == i,
                          selectedTileIndex == i,
                          state,
                          config,
                        ),
                      // Floating animated player tokens that hop & glide tile-by-tile
                      ..._buildGlidingTokens(geom, state),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildGlidingTokens(_BoardGeometry geom, GameState state) {
    final byTile = <int, List<(int seatIndex, Player player)>>{};
    for (var i = 0; i < state.players.length; i++) {
      final p = state.players[i];
      if (p.role != PlayerRole.active) continue;
      final pos = displayPositions?[p.id] ?? p.position;
      byTile.putIfAbsent(pos, () => []).add((i, p));
    }

    final widgets = <Widget>[];
    for (var i = 0; i < state.players.length; i++) {
      final p = state.players[i];
      if (p.role != PlayerRole.active) continue;
      final pos = displayPositions?[p.id] ?? p.position;
      final group = byTile[pos] ?? const [];
      final slotIdx = group.indexWhere((e) => e.$2.id == p.id);
      final count = group.length;
      final rect = geom.tileRect(pos);
      final isCurrent = p.id == state.currentPlayerId;
      final side = geom.sideFor(pos);
      final tokenSize = isCurrent ? 30.0 : 24.0;

      final offset = _tokenSlotOffset(
        slotIdx < 0 ? 0 : slotIdx,
        count,
        side,
        rect,
      );
      final cx = rect.center.dx + offset.dx;
      final cy = rect.center.dy + offset.dy;
      final seatColor = AppColors.playerColor(i);

      widgets.add(
        AnimatedPositioned(
          key: ValueKey('board_token_${p.id}'),
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOutCubic,
          left: cx - tokenSize / 2,
          top: cy - tokenSize / 2,
          width: tokenSize,
          height: tokenSize,
          child: IgnorePointer(
            child: TweenAnimationBuilder<double>(
              key: ValueKey('hop_${p.id}_$pos'),
              tween: Tween<double>(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              builder: (context, v, child) {
                final arc = math.sin(v * math.pi);
                final liftY = -arc * 12.0;
                final scale = 1.0 + arc * 0.22;
                return Transform.translate(
                  offset: Offset(0, liftY),
                  child: Transform.scale(
                    scale: scale,
                    child: child,
                  ),
                );
              },
              child: Container(
                padding: EdgeInsets.all(isCurrent ? 2.5 : 2.0),
                decoration: BoxDecoration(
                  color: isCurrent ? const Color(0xFFFFFCE6) : Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: seatColor,
                    width: isCurrent ? 2.8 : 2.0,
                  ),
                  boxShadow: [
                    if (isCurrent)
                      BoxShadow(
                        color: AppColors.brassGold.withValues(alpha: 0.85),
                        blurRadius: 8,
                        spreadRadius: 1.5,
                      ),
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.34),
                      offset: const Offset(0, 2.5),
                      blurRadius: 3,
                    ),
                  ],
                ),
                child: PlayerTokenArt(
                  token: p.token,
                  size: tokenSize - 6,
                  color: seatColor,
                ),
              ),
            ),
          ),
        ),
      );
    }
    return widgets;
  }

  Offset _tokenSlotOffset(
    int slotIdx,
    int count,
    _BoardSide side,
    Rect rect,
  ) {
    final inwardShift = switch (side) {
      _BoardSide.top => const Offset(0, 12),
      _BoardSide.bottom => const Offset(0, -12),
      _BoardSide.left => const Offset(10, 0),
      _BoardSide.right => const Offset(-10, 0),
      _BoardSide.corner => const Offset(0, 14),
    };
    if (count <= 1) return inwardShift;

    final cols = count <= 2 ? 2 : (count <= 4 ? 2 : 3);
    final row = slotIdx ~/ cols;
    final col = slotIdx % cols;
    final rows = (count + cols - 1) ~/ cols;
    final step = count <= 2 ? 22.0 : 16.0;
    final dx = (col - (cols - 1) / 2.0) * step;
    final dy = (row - (rows - 1) / 2.0) * step;
    return inwardShift + Offset(dx, dy);
  }

  Widget _buildCell(
    int index,
    _BoardGeometry geom,
    TileDef def,
    TileState tileState,
    bool isCurrent,
    bool isSelected,
    GameState state,
    GameConfig config,
  ) {
    final rect = geom.tileRect(index);
    final side = geom.sideFor(index);
    final accent = tileAccentColor(def, config);
    final isFarm = def.type == TileType.farm;
    final isCorner = side == _BoardSide.corner;
    final ownerIndex = tileState.ownerId != null
        ? state.players.indexWhere((p) => p.id == tileState.ownerId)
        : -1;
    final owner = ownerIndex >= 0 ? state.players[ownerIndex] : null;
    final ownerColor =
        ownerIndex >= 0 ? AppColors.playerColor(ownerIndex) : null;

    final Color bgColor;
    if (tileState.isMortgaged) {
      bgColor = const Color(0xFFE5E7EB);
    } else if (isCorner) {
      bgColor = switch (def.type) {
        TileType.start => const Color(0xFFFFF3CC),
        TileType.customsHold => const Color(0xFFFDE8E2),
        TileType.fallow => const Color(0xFFE4F4DF),
        TileType.goToCustomsHold => const Color(0xFFFEF0D4),
        _ => AppColors.uncoloredBg,
      };
    } else if (ownerColor != null) {
      bgColor = Color.alphaBlend(
        ownerColor.withValues(alpha: 0.11),
        Colors.white,
      );
    } else {
      bgColor = def.isOwnable ? Colors.white : AppColors.uncoloredBg;
    }

    final borderColor = isCurrent
        ? AppColors.brassGold
        : (isSelected
            ? AppColors.soilDark
            : (accent ?? AppColors.soilDark.withValues(alpha: 0.45)));

    final hasConservatory =
        tileState.upgrades.contains(UpgradeType.conservatory);
    final houses = tileState.greenhouseCount > 0
        ? tileState.greenhouseCount
        : (tileState.upgrades.contains(UpgradeType.greenhouse) ? 1 : 0);

    final planted = owner?.plantings
        .where((p) => p.tileIndex == index)
        .firstOrNull;

    final band = accent != null
        ? _buildColorBand(
            accent: accent,
            isFarm: isFarm,
            vertical: side == _BoardSide.left || side == _BoardSide.right,
            hasConservatory: hasConservatory,
            houses: houses,
            tileState: tileState,
            owner: owner,
            ownerColor: ownerColor,
          )
        : null;

    Widget buildBody() {
      if (isCorner) {
        return _buildCornerBody(def, hasConservatory, config);
      }
      if (side == _BoardSide.left || side == _BoardSide.right) {
        return _buildHorizontalSideBody(
          def: def,
          tileState: tileState,
          planted: planted,
          hasConservatory: hasConservatory,
          flipArtRight: side == _BoardSide.left,
        );
      }
      return _buildVerticalSideBody(
        def: def,
        tileState: tileState,
        planted: planted,
        hasConservatory: hasConservatory,
      );
    }

    return Positioned(
      left: rect.left + 1.0,
      top: rect.top + 1.0,
      width: rect.width - 2.0,
      height: rect.height - 2.0,
      child: GestureDetector(
        onTap: onTileTap == null ? null : () => onTileTap!(index),
        child: Container(
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(isCorner ? 10 : 6),
            border: Border.all(
              color: borderColor,
              width: isCurrent ? 3.4 : (isSelected ? 2.5 : 1.35),
            ),
            boxShadow: isCurrent
                ? [
                    BoxShadow(
                      color: AppColors.brassGold.withValues(alpha: 0.7),
                      blurRadius: 10,
                      spreadRadius: 1,
                    ),
                  ]
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      offset: const Offset(0, 1),
                      blurRadius: 1,
                    ),
                  ],
          ),
          clipBehavior: Clip.antiAlias,
          child: switch (side) {
            _BoardSide.top => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: buildBody()),
                  ?band,
                ],
              ),
            _BoardSide.bottom => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ?band,
                  Expanded(child: buildBody()),
                ],
              ),
            _BoardSide.left => Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: buildBody()),
                  ?band,
                ],
              ),
            _BoardSide.right => Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ?band,
                  Expanded(child: buildBody()),
                ],
              ),
            _BoardSide.corner => buildBody(),
          },
        ),
      ),
    );
  }

  Widget _buildColorBand({
    required Color accent,
    required bool isFarm,
    required bool vertical,
    required bool hasConservatory,
    required int houses,
    required TileState tileState,
    required Player? owner,
    required Color? ownerColor,
  }) {
    final children = <Widget>[
      MiniMapBuildingSilhouettes(
        tileState: tileState,
        hasConservatory: hasConservatory,
        houses: houses,
      ),
      if (owner != null)
        Container(
          width: 13,
          height: 13,
          padding: const EdgeInsets.all(1.5),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(
              color: ownerColor ?? AppColors.soilDark,
              width: 1.4,
            ),
          ),
          child: PlayerTokenArt(
            token: owner.token,
            size: 9,
            color: ownerColor ?? AppColors.soilDark,
          ),
        ),
    ];

    if (vertical) {
      return Container(
        width: isFarm ? 16 : 13,
        color: accent,
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: children,
        ),
      );
    }
    return Container(
      height: isFarm ? 16 : 13,
      color: accent,
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: children,
      ),
    );
  }

  Widget _buildCornerBody(
    TileDef def,
    bool hasConservatory,
    GameConfig config,
  ) {
    final badgeColor = switch (def.type) {
      TileType.start => AppColors.leafGreen,
      TileType.customsHold => AppColors.terracotta,
      TileType.fallow => AppColors.leafGreen,
      TileType.goToCustomsHold => AppColors.harvestGold,
      _ => AppColors.soilDark,
    };

    return Padding(
      padding: const EdgeInsets.all(5),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: 96,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.92),
                    shape: BoxShape.circle,
                    border: Border.all(color: badgeColor, width: 2.0),
                    boxShadow: [
                      BoxShadow(
                        color: badgeColor.withValues(alpha: 0.2),
                        blurRadius: 5,
                      ),
                    ],
                  ),
                  child: TileArtIcon(
                    type: def.type,
                    deckId: def.deckId,
                    size: 28,
                    fallbackColor: badgeColor,
                    hasConservatory: hasConservatory,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  def.name,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.0,
                    fontWeight: FontWeight.w900,
                    height: 1.06,
                    color: AppColors.soilDark,
                  ),
                ),
                if (def.type == TileType.start) ...[
                  const SizedBox(height: 3),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: AppColors.leafGreen,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '+\$${config.rules.startPayout}',
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVerticalSideBody({
    required TileDef def,
    required TileState tileState,
    required PlantedCrop? planted,
    required bool hasConservatory,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 3),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (planted != null)
            CropArtIcon(cropId: planted.cropId, size: 19)
          else
            Opacity(
              opacity: def.type == TileType.farm && tileState.ownerId == null
                  ? 0.85
                  : 1.0,
              child: TileArtIcon(
                type: def.type,
                deckId: def.deckId,
                size: 20,
                fallbackColor: AppColors.soilDark,
                hasConservatory: hasConservatory,
              ),
            ),
          const SizedBox(height: 2),
          Expanded(
            child: Center(
              child: Text(
                def.name,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 9.2,
                  fontWeight: FontWeight.w900,
                  height: 1.05,
                  color: AppColors.soilDark,
                ),
              ),
            ),
          ),
          _cellFooterLabel(def, tileState),
        ],
      ),
    );
  }

  Widget _buildHorizontalSideBody({
    required TileDef def,
    required TileState tileState,
    required PlantedCrop? planted,
    required bool hasConservatory,
    required bool flipArtRight,
  }) {
    final art = planted != null
        ? CropArtIcon(cropId: planted.cropId, size: 22)
        : Opacity(
            opacity: def.type == TileType.farm && tileState.ownerId == null
                ? 0.85
                : 1.0,
            child: TileArtIcon(
              type: def.type,
              deckId: def.deckId,
              size: 22,
              fallbackColor: AppColors.soilDark,
              hasConservatory: hasConservatory,
            ),
          );

    final textCol = Expanded(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment:
            flipArtRight ? CrossAxisAlignment.start : CrossAxisAlignment.end,
        children: [
          Text(
            def.name,
            textAlign: flipArtRight ? TextAlign.left : TextAlign.right,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 9.6,
              fontWeight: FontWeight.w900,
              height: 1.06,
              color: AppColors.soilDark,
            ),
          ),
          const SizedBox(height: 2),
          _cellFooterLabel(def, tileState),
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      child: Row(
        children: flipArtRight
            ? [textCol, const SizedBox(width: 4), art]
            : [art, const SizedBox(width: 4), textCol],
      ),
    );
  }

  Widget _cellFooterLabel(TileDef def, TileState tileState) {
    if (def.price != null) {
      return Text(
        tileState.isMortgaged ? 'MORT' : '\$${def.price}',
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w900,
          color: tileState.isMortgaged
              ? AppColors.dangerRed
              : AppColors.mutedText,
        ),
      );
    }
    if (def.type == TileType.event) {
      return const Text(
        'Card',
        style: TextStyle(
          fontSize: 8.0,
          fontWeight: FontWeight.w800,
          color: AppColors.mutedText,
        ),
      );
    }
    if (def.type == TileType.levy) {
      return const Text(
        'Levy',
        style: TextStyle(
          fontSize: 8.0,
          fontWeight: FontWeight.w900,
          color: AppColors.dangerRed,
        ),
      );
    }
    return const SizedBox.shrink();
  }
}

enum _BoardSide { corner, top, right, bottom, left }

class _BoardGeometry {
  final int totalTiles;
  final int topMid;
  final int sideMid;
  final double corner;
  final double edge;
  final double boardW;
  final double boardH;

  const _BoardGeometry({
    required this.totalTiles,
    required this.topMid,
    required this.sideMid,
    required this.corner,
    required this.edge,
    required this.boardW,
    required this.boardH,
  });

  factory _BoardGeometry.forTileCount(int count) {
    if (count == 44) {
      const corner = 110.0;
      const edge = 64.0;
      return const _BoardGeometry(
        totalTiles: 44,
        topMid: 10,
        sideMid: 10,
        corner: corner,
        edge: edge,
        boardW: 2 * corner + 10 * edge,
        boardH: 2 * corner + 10 * edge,
      );
    }
    if (count == 42) {
      const corner = 108.0;
      const edge = 68.0;
      return const _BoardGeometry(
        totalTiles: 42,
        topMid: 10,
        sideMid: 9,
        corner: corner,
        edge: edge,
        boardW: 2 * corner + 10 * edge,
        boardH: 2 * corner + 9 * edge,
      );
    }
    if (count == 40) {
      const corner = 110.0;
      const edge = 70.0;
      return const _BoardGeometry(
        totalTiles: 40,
        topMid: 9,
        sideMid: 9,
        corner: corner,
        edge: edge,
        boardW: 2 * corner + 9 * edge,
        boardH: 2 * corner + 9 * edge,
      );
    }
    const corner = 108.0;
    const edge = 72.0;
    return const _BoardGeometry(
      totalTiles: 36,
      topMid: 8,
      sideMid: 8,
      corner: corner,
      edge: edge,
      boardW: 2 * corner + 8 * edge,
      boardH: 2 * corner + 8 * edge,
    );
  }

  _BoardSide sideFor(int index) {
    final c1 = topMid + 1;
    final c2 = c1 + sideMid + 1;
    final c3 = c2 + topMid + 1;
    if (index == 0 || index == c1 || index == c2 || index == c3) {
      return _BoardSide.corner;
    }
    if (index < c1) return _BoardSide.top;
    if (index < c2) return _BoardSide.right;
    if (index < c3) return _BoardSide.bottom;
    return _BoardSide.left;
  }

  Rect tileRect(int index) {
    final c1 = topMid + 1;
    final c2 = c1 + sideMid + 1;
    final c3 = c2 + topMid + 1;
    final rightX = corner + topMid * edge;
    final bottomY = corner + sideMid * edge;

    if (index == 0) return Rect.fromLTWH(0, 0, corner, corner);
    if (index < c1) {
      return Rect.fromLTWH(corner + (index - 1) * edge, 0, edge, corner);
    }
    if (index == c1) return Rect.fromLTWH(rightX, 0, corner, corner);
    if (index < c2) {
      return Rect.fromLTWH(
        rightX,
        corner + (index - c1 - 1) * edge,
        corner,
        edge,
      );
    }
    if (index == c2) return Rect.fromLTWH(rightX, bottomY, corner, corner);
    if (index < c3) {
      final fromRight = index - c2 - 1;
      return Rect.fromLTWH(
        corner + (topMid - 1 - fromRight) * edge,
        bottomY,
        edge,
        corner,
      );
    }
    if (index == c3) return Rect.fromLTWH(0, bottomY, corner, corner);
    final fromBottom = index - c3 - 1;
    return Rect.fromLTWH(
      0,
      corner + (sideMid - 1 - fromBottom) * edge,
      corner,
      edge,
    );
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
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.soilDark.withValues(alpha: 0.35),
          width: 1.8,
        ),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12.2),
              child: Transform.scale(
                scale: 1.26,
                child: Image.asset(
                  GameArtPaths.boardMeadow,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => CustomPaint(
                    painter: _BoardTerrainPainter(season: state.season),
                  ),
                ),
              ),
            ),
          ),
          // Soft seasonal light glaze
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.white.withValues(alpha: 0.14),
                  switch (state.season) {
                    Season.planting =>
                      const Color(0xFF86EFAC).withValues(alpha: 0.16),
                    Season.growing =>
                      const Color(0xFF4ADE80).withValues(alpha: 0.14),
                    Season.harvest =>
                      const Color(0xFFF59E0B).withValues(alpha: 0.22),
                    Season.offSeason =>
                      const Color(0xFF93C5FD).withValues(alpha: 0.24),
                  },
                ],
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Top: Sculpted Wooden Crest + Season Dial + Clean Cycle Ribbon
                Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 8),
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
                      child: const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'SEASONS',
                            style: TextStyle(
                              fontSize: 25,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 4,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            'FARM-TO-MARKET SUPPLY LOOP',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.4,
                              color: AppColors.brassGold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.parchment.withValues(alpha: 0.94),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: seasonColor(state.season),
                              width: 1.8,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.12),
                                offset: const Offset(0, 2),
                                blurRadius: 4,
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SeasonArtEmblem(season: state.season, size: 22),
                              const SizedBox(width: 6),
                              Text(
                                'Year ${state.year} • ${seasonLabel(state.season)}',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w900,
                                  color: seasonColor(state.season),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            _SupplyStagePill(
                              step: '1',
                              label: 'Buy & Plant',
                              color: AppColors.leafGreen,
                            ),
                            SizedBox(width: 8),
                            _SupplyStagePill(
                              step: '2',
                              label: 'Store',
                              color: AppColors.skyBlue,
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            _SupplyStagePill(
                              step: '3',
                              label: 'Sell at Stalls',
                              color: AppColors.harvestGold,
                            ),
                            SizedBox(width: 8),
                            _SupplyStagePill(
                              step: '4',
                              label: 'Build & Defend',
                              color: AppColors.terracotta,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),

                // Center: Unconfined Dice on the Board — tap directly to roll
                AnimatedDicePair(
                  die1: lastRoll?.die1,
                  die2: lastRoll?.die2,
                  rollTick: controller.rollAnimationTick,
                  dieSize: 52,
                  showOutcomeBadge: true,
                  roamBoard: true,
                  canRoll: !controller.isCurrentActorBot &&
                      !controller.isWaitingForRemotePlayer &&
                      (state.phase == TurnPhase.awaitingRoll ||
                          (state.phase == TurnPhase.postRoll &&
                              state.canRollAgain)),
                  rollPrompt: controller.currentPlayer.inCustomsHold
                      ? 'Tap dice (${controller.currentPlayer.customsHoldTries}/3)'
                      : (state.canRollAgain
                          ? 'Tap dice for Doubles!'
                          : 'Tap dice to roll'),
                  onTap: () => controller.dispatch(const RollDice()),
                ),

                // Bottom-Mid: Physical Tactile Illustrated Card Stacks
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final deckId in decks)
                      _CardStackWidget(
                        deckId: deckId,
                        title: controller.deckDisplayName(deckId),
                        remainingCount: controller.deckRemainingCount(deckId),
                        onTap:
                            onDeckTap == null ? null : () => onDeckTap!(deckId),
                      ),
                  ],
                ),

                // Footer Status Ribbon
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: AppColors.parchment.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.soilDark.withValues(alpha: 0.4),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.12),
                        offset: const Offset(0, 2),
                        blurRadius: 4,
                      ),
                    ],
                  ),
                  child: Text(
                    lastCard != null
                        ? '${controller.deckDisplayName(lastCard.deck)}: ${lastCard.name}'
                        : 'Tap any tile for Deed Card • Tap stacks to inspect • Pinch to zoom',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppColors.soilDark,
                    ),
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

class _BoardTerrainPainter extends CustomPainter {
  final Season season;

  const _BoardTerrainPainter({required this.season});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final bg = switch (season) {
      Season.planting => const Color(0xFFDDF0D3),
      Season.growing => const Color(0xFFD3ECDA),
      Season.harvest => const Color(0xFFF3EBC8),
      Season.offSeason => const Color(0xFFECE6D8),
    };
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = bg);
  }

  @override
  bool shouldRepaint(covariant _BoardTerrainPainter oldDelegate) =>
      oldDelegate.season != season;
}

class _SupplyStagePill extends StatelessWidget {
  final String step;
  final String label;
  final Color color;

  const _SupplyStagePill({
    required this.step,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: AppColors.parchment.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 15,
            height: 15,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Text(
              step,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 9,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w900,
              color: AppColors.soilDark,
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
    final tint =
        isLeftStack ? const Color(0xFF334155) : const Color(0xFF6B4423);

    return GestureDetector(
      onTap: onTap,
      child: Transform.rotate(
        angle: isLeftStack ? -0.06 : 0.06,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 6,
              top: 6,
              child: Container(
                width: 140,
                height: 124,
                decoration: BoxDecoration(
                  color: const Color(0xFFD6C7AC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.soilDark, width: 1.2),
                ),
              ),
            ),
            Positioned(
              left: 3,
              top: 3,
              child: Container(
                width: 140,
                height: 124,
                decoration: BoxDecoration(
                  color: const Color(0xFFEDE2CC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.soilDark, width: 1.2),
                ),
              ),
            ),
            Container(
              width: 140,
              height: 124,
              decoration: BoxDecoration(
                color: tint,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.soilDark, width: 2.0),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.28),
                    blurRadius: 10,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    isLeftStack
                        ? GameArtPaths.cardCourierPost
                        : GameArtPaths.cardFarmersGuild,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      color: tint,
                      alignment: Alignment.center,
                      child: CardStackIcon(
                        deckId: deckId,
                        size: 40,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  // Gold inner foil trim
                  Container(
                    margin: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.brassGold.withValues(alpha: 0.8),
                        width: 1.4,
                      ),
                    ),
                  ),
                  // Count badge top-right
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.soilDark.withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: AppColors.brassGold, width: 1),
                      ),
                      child: Text(
                        '$remainingCount',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                          color: AppColors.brassGold,
                        ),
                      ),
                    ),
                  ),
                  // Title nameplate along bottom
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(8, 12, 8, 7),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.85),
                          ],
                        ),
                      ),
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: 0.3,
                        ),
                      ),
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

/// Shape-distinct miniature building silhouettes for mini-map tiles:
/// Soil furrow patch, Irrigation pump, 1–4 pitched Greenhouses, or 1 large Conservatory.
class MiniMapBuildingSilhouettes extends StatelessWidget {
  final TileState tileState;
  final bool hasConservatory;
  final int houses;

  const MiniMapBuildingSilhouettes({
    super.key,
    required this.tileState,
    required this.hasConservatory,
    required this.houses,
  });

  @override
  Widget build(BuildContext context) {
    if (hasConservatory) {
      return Semantics(
        label: 'Export Conservatory',
        child: Container(
          padding: const EdgeInsets.all(1.5),
          decoration: BoxDecoration(
            color: const Color(0xFFFEF3C7),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: AppColors.soilDark, width: 0.9),
          ),
          child: const UpgradeTierIcon(
            tier: UpgradeType.conservatory,
            size: 12,
            color: AppColors.soilDark,
          ),
        ),
      );
    }

    if (houses > 0) {
      return Semantics(
        label: '$houses Greenhouses',
        child: Wrap(
          spacing: 1.2,
          runSpacing: 1.2,
          children: [
            for (var h = 0; h < houses.clamp(0, 4); h++)
              Container(
                padding: const EdgeInsets.all(0.8),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(2.5),
                  border: Border.all(color: AppColors.soilDark, width: 0.75),
                ),
                child: const UpgradeTierIcon(
                  tier: UpgradeType.greenhouse,
                  size: 8.5,
                  color: AppColors.soilDark,
                ),
              ),
          ],
        ),
      );
    }

    final hasSoil = tileState.upgrades.contains(UpgradeType.soil);
    final hasIrrig = tileState.upgrades.contains(UpgradeType.irrigation);
    if (hasSoil || hasIrrig) {
      return Wrap(
        spacing: 1.5,
        runSpacing: 1.5,
        children: [
          if (hasSoil)
            Semantics(
              label: 'Tilled Soil Patch',
              child: Container(
                padding: const EdgeInsets.all(1),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3E8DC),
                  borderRadius: BorderRadius.circular(2.5),
                  border: Border.all(color: AppColors.soilDark, width: 0.75),
                ),
                child: const UpgradeTierIcon(
                  tier: UpgradeType.soil,
                  size: 8.5,
                  color: AppColors.soilDark,
                ),
              ),
            ),
          if (hasIrrig)
            Semantics(
              label: 'Irrigation Pump',
              child: Container(
                padding: const EdgeInsets.all(1),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0F2FE),
                  borderRadius: BorderRadius.circular(2.5),
                  border: Border.all(color: AppColors.soilDark, width: 0.75),
                ),
                child: const UpgradeTierIcon(
                  tier: UpgradeType.irrigation,
                  size: 8.5,
                  color: AppColors.soilDark,
                ),
              ),
            ),
        ],
      );
    }

    return const SizedBox.shrink();
  }
}
