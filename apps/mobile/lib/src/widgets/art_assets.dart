import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';

import '../theme.dart';
import 'game_icons.dart';

/// Central catalog of bundled storybook-cartoon illustrations and sprites.
class GameArtPaths {
  const GameArtPaths._();

  static const heroFarmstead = 'assets/images/hero_farmstead.jpg';
  static const boardMeadow = 'assets/images/board_meadow.jpg';
  static const cardFarmersGuild = 'assets/images/card_farmers_guild.jpg';
  static const cardCourierPost = 'assets/images/card_courier_post.jpg';
  static const cardWeatherDisaster = 'assets/images/card_weather_disaster.jpg';

  static String? tileAsset(TileType type, {bool hasConservatory = false}) {
    if (type == TileType.farm && hasConservatory) {
      return 'assets/images/tiles/conservatory.png';
    }
    switch (type) {
      case TileType.farm:
        return 'assets/images/tiles/farm.png';
      case TileType.marketStall:
        return 'assets/images/tiles/market_stall.png';
      case TileType.depot:
        return 'assets/images/tiles/depot.png';
      case TileType.route:
        return 'assets/images/tiles/route.png';
      case TileType.start:
        return 'assets/images/tiles/start.png';
      case TileType.customsHold:
      case TileType.goToCustomsHold:
        return 'assets/images/tiles/customs_hold.png';
      case TileType.levy:
        return 'assets/images/tiles/levy.png';
      case TileType.event:
      case TileType.fallow:
        return null;
    }
  }

  static String cropAsset(String cropId) => 'assets/images/crops/$cropId.png';

  static String seasonAsset(Season season) =>
      'assets/images/seasons/${season.name}.png';

  static String tokenAsset(PlayerToken token) =>
      'assets/images/tokens/${token.name}.png';
}

/// Renders bespoke cartoon tile artwork when available, falling back cleanly
/// to vector icons for abstract tiles (Event / Fallow).
class TileArtIcon extends StatelessWidget {
  final TileType type;
  final double size;
  final Color fallbackColor;
  final String? deckId;
  final bool hasConservatory;

  const TileArtIcon({
    super.key,
    required this.type,
    this.size = 28,
    this.fallbackColor = AppColors.soilDark,
    this.deckId,
    this.hasConservatory = false,
  });

  @override
  Widget build(BuildContext context) {
    if (type == TileType.event) {
      final cardImg = (deckId == 'farmersGuild' || deckId == 'landGrant')
          ? GameArtPaths.cardFarmersGuild
          : GameArtPaths.cardCourierPost;
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.2),
          border: Border.all(color: AppColors.soilDark, width: 1.2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.16),
              offset: const Offset(0, 1.5),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Image.asset(
          cardImg,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => GameTileIcon(
            type: type,
            size: size,
            color: fallbackColor,
            deckId: deckId,
          ),
        ),
      );
    }

    final asset = GameArtPaths.tileAsset(
      type,
      hasConservatory: hasConservatory,
    );
    if (asset == null) {
      return GameTileIcon(
        type: type,
        size: size,
        color: fallbackColor,
        deckId: deckId,
      );
    }
    return Image.asset(
      asset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) => GameTileIcon(
        type: type,
        size: size,
        color: fallbackColor,
        deckId: deckId,
      ),
    );
  }
}

/// Renders bespoke crop illustration PNG for any of the 9 crops.
class CropArtIcon extends StatelessWidget {
  final String cropId;
  final double size;

  const CropArtIcon({
    super.key,
    required this.cropId,
    this.size = 32,
  });

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      GameArtPaths.cropAsset(cropId),
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) => Icon(
        Icons.eco_rounded,
        size: size * 0.8,
        color: AppColors.leafGreen,
      ),
    );
  }
}

/// Renders the circular seasonal emblem illustration.
class SeasonArtEmblem extends StatelessWidget {
  final Season season;
  final double size;

  const SeasonArtEmblem({
    super.key,
    required this.season,
    this.size = 36,
  });

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      GameArtPaths.seasonAsset(season),
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) => Icon(
        Icons.wb_sunny_rounded,
        size: size * 0.8,
        color: AppColors.harvestGold,
      ),
    );
  }
}

/// Renders a crisp player farm-object illustration inside a player-colored token badge.
class PlayerTokenArt extends StatelessWidget {
  final PlayerToken token;
  final double size;
  final Color color;

  const PlayerTokenArt({
    super.key,
    required this.token,
    this.size = 24,
    this.color = AppColors.soilDark,
  });

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      GameArtPaths.tokenAsset(token),
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) => PlayerTokenIcon(
        token: token,
        size: size,
        color: color,
      ),
    );
  }
}
