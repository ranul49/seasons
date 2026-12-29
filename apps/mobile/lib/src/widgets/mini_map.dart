import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';

import '../game_controller.dart';
import '../theme.dart';
import 'animated_dice.dart';
import 'art_assets.dart';
import 'game_icons.dart';

/// Full tabletop Farm-to-Market board displaying true Monopoly-proportioned
/// corners and property edges, 8 color groups exclusively on farm tiles,
/// mini greenhouse/conservatory pips, farm object player tokens, illustrated
/// countryside supply-chain centerpiece, animated 2d6 dice, and two card stacks.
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
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.soilDark, width: 2),
        boxShadow: [
          BoxShadow(
            color: AppColors.soilDark.withValues(alpha: 0.24),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.only(bottom: 4),
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.woodLight, AppColors.boardFrame],
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        padding: const EdgeInsets.all(5),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFFCEDEC4),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.soilDark, width: 1.5),
          ),
          padding: const EdgeInsets.all(3),
          child: AspectRatio(
            aspectRatio: geom.boardW / geom.boardH,
            child: InteractiveViewer(
              minScale: 1.0,
              maxScale: 3.2,
              child: FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  width: geom.boardW,
                  height: geom.boardH,
                  child: Stack(
                    children: [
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
    final accent = tileAccentColor(def, config);
    final isFarm = def.type == TileType.farm;
    final isCorner = geom.isCorner(index);
    final owner = tileState.ownerId != null
        ? controller.playerById(tileState.ownerId!)
        : null;

    final playersHere = [
      for (final p in state.players)
        if (p.role == PlayerRole.active &&
            (displayPositions?[p.id] ?? p.position) == index)
          p,
    ];

    final Color bgColor;
    if (tileState.isMortgaged) {
      bgColor = const Color(0xFFE5E7EB);
    } else if (isCorner) {
      bgColor = switch (def.type) {
        TileType.start => const Color(0xFFFFF3CC),
        TileType.customsHold => const Color(0xFFFCE7E1),
        TileType.fallow => const Color(0xFFE6F4E2),
        TileType.goToCustomsHold => const Color(0xFFFEF0D8),
        _ => AppColors.uncoloredBg,
      };
    } else {
      bgColor = def.isOwnable ? Colors.white : AppColors.uncoloredBg;
    }

    final borderColor = isCurrent
        ? AppColors.harvestGold
        : (isSelected
            ? AppColors.soilDark
            : (accent ?? AppColors.soilDark.withValues(alpha: 0.42)));

    final hasConservatory =
        tileState.upgrades.contains(UpgradeType.conservatory);
    final houses = tileState.greenhouseCount > 0
        ? tileState.greenhouseCount
        : (tileState.upgrades.contains(UpgradeType.greenhouse) ? 1 : 0);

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
            borderRadius: BorderRadius.circular(isCorner ? 9 : 5),
            border: Border.all(
              color: borderColor,
              width: isCurrent ? 3.2 : (isSelected ? 2.4 : 1.25),
            ),
            boxShadow: isCurrent
                ? [
                    BoxShadow(
                      color: AppColors.harvestGold.withValues(alpha: 0.55),
                      blurRadius: 8,
                    ),
                  ]
                : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (accent != null)
                Container(
                  height: isFarm ? 16 : 12,
                  color: accent,
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (hasConservatory)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 3, vertical: 0.5),
                          decoration: BoxDecoration(
                            color: AppColors.brassGold,
                            borderRadius: BorderRadius.circular(4),
                            border:
                                Border.all(color: AppColors.soilDark, width: 0.7),
                          ),
                          child: const Text(
                            '★',
                            style: TextStyle(
                              fontSize: 8.5,
                              height: 1.0,
                              fontWeight: FontWeight.w900,
                              color: AppColors.soilDark,
                            ),
                          ),
                        )
                      else if (houses > 0)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var h = 0; h < houses.clamp(0, 4); h++)
                              Container(
                                width: 6.5,
                                height: 6.5,
                                margin: const EdgeInsets.only(right: 1.5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFA7F3D0),
                                  borderRadius: BorderRadius.circular(1.5),
                                  border: Border.all(
                                    color: AppColors.soilDark,
                                    width: 0.7,
                                  ),
                                ),
                              ),
                          ],
                        )
                      else if (tileState.upgrades.contains(UpgradeType.soil) ||
                          tileState.upgrades.contains(UpgradeType.irrigation))
                        Text(
                          [
                            if (tileState.upgrades.contains(UpgradeType.soil))
                              'S',
                            if (tileState.upgrades
                                .contains(UpgradeType.irrigation))
                              'I',
                          ].join(''),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 8,
                            fontWeight: FontWeight.w900,
                          ),
                        )
                      else
                        const SizedBox.shrink(),
                      if (owner != null)
                        Container(
                          width: 12,
                          height: 12,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.soilDark,
                              width: 0.7,
                            ),
                          ),
                          child: PlayerTokenIcon(
                            token: owner.token,
                            size: 9,
                            color: AppColors.soilDark,
                          ),
                        ),
                    ],
                  ),
                ),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: isCorner ? 5 : 3,
                    vertical: isCorner ? 4 : 2,
                  ),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                        width: rect.width - (isCorner ? 14 : 8),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Builder(
                              builder: (_) {
                                final planted = owner?.plantings
                                    .where((p) => p.tileIndex == index)
                                    .firstOrNull;
                                if (planted != null) {
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 1.5),
                                    child: CropArtIcon(
                                      cropId: planted.cropId,
                                      size: 16,
                                    ),
                                  );
                                }
                                if (!isFarm || isCorner || owner != null) {
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 1.5),
                                    child: TileArtIcon(
                                      type: def.type,
                                      deckId: def.deckId,
                                      size: isCorner ? 26 : 16,
                                      fallbackColor: AppColors.soilDark,
                                      hasConservatory: hasConservatory,
                                    ),
                                  );
                                }
                                return const SizedBox.shrink();
                              },
                            ),
                            Text(
                              def.name,
                              textAlign: TextAlign.center,
                              maxLines: isCorner ? 2 : 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: isCorner ? 11.2 : 9.4,
                                fontWeight: FontWeight.w900,
                                height: 1.05,
                                color: AppColors.soilDark,
                              ),
                            ),
                            if (def.type == TileType.start)
                              Container(
                                margin: const EdgeInsets.only(top: 2),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 5, vertical: 1),
                                decoration: BoxDecoration(
                                  color: AppColors.leafGreen,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '+\$${config.rules.startPayout}',
                                  style: const TextStyle(
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                  ),
                                ),
                              )
                            else if (def.price != null)
                              Text(
                                '\$${def.price}',
                                style: TextStyle(
                                  fontSize: 9.0,
                                  fontWeight: FontWeight.w900,
                                  color: tileState.isMortgaged
                                      ? AppColors.dangerRed
                                      : AppColors.mutedText,
                                ),
                              )
                            else if (def.type == TileType.event)
                              const Text(
                                'Draw Card',
                                style: TextStyle(
                                  fontSize: 7.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.mutedText,
                                ),
                              )
                            else if (def.type == TileType.levy)
                              const Text(
                                'Farm Levy',
                                style: TextStyle(
                                  fontSize: 7.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.dangerRed,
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
                            width: isCorner ? 19 : 17,
                            height: isCorner ? 19 : 17,
                            padding: const EdgeInsets.all(1.5),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: p.id == state.currentPlayerId
                                  ? const Color(0xFFFFF8D6)
                                  : Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: p.id == state.currentPlayerId
                                    ? AppColors.leafGreen
                                    : AppColors.soilDark,
                                width: p.id == state.currentPlayerId ? 2.0 : 1.1,
                              ),
                              boxShadow: [
                                if (p.id == state.currentPlayerId)
                                  BoxShadow(
                                    color: AppColors.harvestGold
                                        .withValues(alpha: 0.65),
                                    blurRadius: 4,
                                    spreadRadius: 1,
                                  ),
                                BoxShadow(
                                  color:
                                      AppColors.soilDark.withValues(alpha: 0.2),
                                  offset: const Offset(0, 1),
                                  blurRadius: 0,
                                ),
                              ],
                            ),
                            child: PlayerTokenIcon(
                              token: p.token,
                              size: isCorner ? 14 : 12,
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
}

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
      const corner = 102.0;
      const edge = 60.0;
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
      const corner = 104.0;
      const edge = 66.0;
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
      const corner = 108.0;
      const edge = 68.0;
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
    const corner = 104.0;
    const edge = 70.0;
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

  bool isCorner(int index) {
    final c1 = topMid + 1;
    final c2 = c1 + sideMid + 1;
    final c3 = c2 + topMid + 1;
    return index == 0 || index == c1 || index == c2 || index == c3;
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
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.soilDark.withValues(alpha: 0.25),
          width: 1.5,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              GameArtPaths.boardMeadow,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => CustomPaint(
                painter: _BoardTerrainPainter(season: state.season),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: switch (state.season) {
                  Season.planting =>
                    const Color(0xFFD6ECCB).withValues(alpha: 0.22),
                  Season.growing =>
                    const Color(0xFFBFE6B0).withValues(alpha: 0.20),
                  Season.harvest =>
                    const Color(0xFFF6D99C).withValues(alpha: 0.28),
                  Season.offSeason =>
                    const Color(0xFFCDE1EF).withValues(alpha: 0.28),
                },
              ),
            ),
          ),

          // Corner supply-chain story pills describing the loop
          const Positioned(
            top: 8,
            left: 8,
            child: _SupplyStagePill(
              step: '1',
              label: 'Buy & Plant',
              color: AppColors.leafGreen,
            ),
          ),
          const Positioned(
            top: 8,
            right: 8,
            child: _SupplyStagePill(
              step: '2',
              label: 'Store & Grow',
              color: AppColors.skyBlue,
            ),
          ),
          const Positioned(
            bottom: 58,
            right: 8,
            child: _SupplyStagePill(
              step: '3',
              label: 'Sell at Stalls',
              color: AppColors.harvestGold,
            ),
          ),
          const Positioned(
            bottom: 58,
            left: 8,
            child: _SupplyStagePill(
              step: '4',
              label: 'Build & Defend',
              color: AppColors.terracotta,
            ),
          ),

          // Edge district captions along center sides
          const Positioned(
            top: 10,
            left: 0,
            right: 0,
            child: Center(
              child: _DistrictTag(text: 'PLANTING MEADOW →'),
            ),
          ),
          const Positioned(
            bottom: 60,
            left: 0,
            right: 0,
            child: Center(
              child: _DistrictTag(text: '← HARVEST MARKET'),
            ),
          ),

          // Center Crest, Animated Dice Arena, Card Stacks & Status
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 42, 22, 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Wooden Crest + Active Season badge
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
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.parchment.withValues(alpha: 0.94),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: seasonColor(state.season),
                          width: 1.6,
                        ),
                      ),
                      child: Text(
                        'Year ${state.year} • ${seasonLabel(state.season)}',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                          color: seasonColor(state.season),
                        ),
                      ),
                    ),
                  ],
                ),

                // Prominent Animated Dice Tray right in the center of the board
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.parchment.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.soilDark, width: 1.8),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.soilDark.withValues(alpha: 0.16),
                        offset: const Offset(0, 3),
                        blurRadius: 0,
                      ),
                    ],
                  ),
                  child: AnimatedDicePair(
                    die1: lastRoll?.die1,
                    die2: lastRoll?.die2,
                    rollTick: controller.rollAnimationTick,
                    dieSize: 44,
                    showOutcomeBadge: true,
                  ),
                ),

                // Two tactile card stacks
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

                // Status / Last drawn card footer inside center
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: AppColors.parchment.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.soilDark.withValues(alpha: 0.35),
                      width: 1.4,
                    ),
                  ),
                  child: Text(
                    lastCard != null
                        ? '${controller.deckDisplayName(lastCard.deck)}: ${lastCard.name}'
                        : 'Tap any farm for Deed Card • Tap stacks to inspect',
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

/// Illustrated bird's-eye countryside terrain inside the board center:
/// seasonal meadow tones, plowed farm plots, winding irrigation stream,
/// clockwise supply-chain lane, and small corner barn/silo/stall silhouettes.
class _BoardTerrainPainter extends CustomPainter {
  final Season season;

  const _BoardTerrainPainter({required this.season});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final (bgTop, bgBottom, fieldTint) = switch (season) {
      Season.planting => (
          const Color(0xFFDDF0D3),
          const Color(0xFFCDE5C0),
          const Color(0xFFB5D89F),
        ),
      Season.growing => (
          const Color(0xFFD3ECDA),
          const Color(0xFFBEE0C8),
          const Color(0xFF9ACFA8),
        ),
      Season.harvest => (
          const Color(0xFFF3EBC8),
          const Color(0xFFE7DAAC),
          const Color(0xFFDCC378),
        ),
      Season.offSeason => (
          const Color(0xFFECE6D8),
          const Color(0xFFDDD5C4),
          const Color(0xFFC7B9A0),
        ),
    };

    // 1. Seasonal base countryside wash
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [bgTop, bgBottom],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    // 2. Patchwork plowed farm plots in top-left & bottom-right corners
    final plotPaint = Paint()..color = fieldTint.withValues(alpha: 0.48);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.04, h * 0.08, w * 0.28, h * 0.19),
        const Radius.circular(18),
      ),
      plotPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.67, h * 0.64, w * 0.28, h * 0.20),
        const Radius.circular(18),
      ),
      plotPaint,
    );

    final furrowPaint = Paint()
      ..color = AppColors.soilDark.withValues(alpha: 0.10)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 4; i++) {
      final y1 = h * (0.11 + i * 0.036);
      canvas.drawLine(Offset(w * 0.07, y1), Offset(w * 0.29, y1), furrowPaint);
      final y2 = h * (0.67 + i * 0.036);
      canvas.drawLine(Offset(w * 0.70, y2), Offset(w * 0.92, y2), furrowPaint);
    }

    // 3. Winding irrigation stream from top-right to bottom-left
    final stream = Path()
      ..moveTo(w * 0.94, h * 0.12)
      ..cubicTo(w * 0.75, h * 0.24, w * 0.88, h * 0.42, w * 0.76, h * 0.56)
      ..cubicTo(w * 0.66, h * 0.68, w * 0.24, h * 0.66, w * 0.06, h * 0.84);
    canvas.drawPath(
      stream,
      Paint()
        ..color = const Color(0xFF93C5FD).withValues(alpha: 0.42)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 18
        ..strokeCap = StrokeCap.round,
    );

    // 4. Clockwise dashed farm-to-market supply loop ring
    final loopRect = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.48),
      width: w * 0.78,
      height: h * 0.72,
    );
    final ringPath = Path()
      ..addRRect(RRect.fromRectAndRadius(loopRect, const Radius.circular(64)));
    final dashPaint = Paint()
      ..color = AppColors.soilDark.withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4;
    for (final metric in ringPath.computeMetrics()) {
      var dist = 0.0;
      while (dist < metric.length) {
        final end = math.min(dist + 12.0, metric.length);
        canvas.drawPath(metric.extractPath(dist, end), dashPaint);
        dist += 22.0;
      }
    }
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
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.parchment.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 16,
            height: 16,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Text(
              step,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 9.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w900,
              color: AppColors.soilDark,
            ),
          ),
        ],
      ),
    );
  }
}

class _DistrictTag extends StatelessWidget {
  final String text;

  const _DistrictTag({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.soilDark.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.1,
          color: AppColors.soilDark.withValues(alpha: 0.65),
        ),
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
                width: 192,
                height: 122,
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
                width: 192,
                height: 122,
                decoration: BoxDecoration(
                  color: AppColors.uncoloredBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.uncoloredBorder),
                ),
              ),
            ),
            Container(
              width: 192,
              height: 122,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: tint, width: 2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  width: 172,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 52,
                        height: 70,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: tint, width: 1.5),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.14),
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Image.asset(
                          isLeftStack
                              ? GameArtPaths.cardCourierPost
                              : GameArtPaths.cardFarmersGuild,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            color: tint.withValues(alpha: 0.12),
                            alignment: Alignment.center,
                            child: CardStackIcon(
                              deckId: deckId,
                              size: 26,
                              color: tint,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13.5,
                                height: 1.15,
                                fontWeight: FontWeight.w900,
                                color: AppColors.soilDark,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.uncoloredBg,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: AppColors.parchmentBorder,
                                ),
                              ),
                              child: Text(
                                '$remainingCount left',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.mutedText,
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
            ),
          ],
        ),
      ),
    );
  }
}
