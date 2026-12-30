import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';

class AppColors {
  const AppColors._();

  static const cream = Color(0xFFF6EED9);
  static const parchment = Color(0xFFFFFBF0);
  static const parchmentBorder = Color(0xFFD6C7AC);
  static const cardBg = Color(0xFFFFFBF0);
  static const soilDark = Color(0xFF3E2C1C);
  static const mutedText = Color(0xFF6B5B4B);
  static const leafGreen = Color(0xFF3A8644);
  static const harvestGold = Color(0xFFD99824);
  static const harvestAmber = harvestGold;
  static const terracotta = Color(0xFFC55738);
  static const skyBlue = Color(0xFF337AB7);
  static const dangerRed = Color(0xFFC0392B);
  static const neutralUtility = Color(0xFF5C6B73);
  static const uncoloredBg = Color(0xFFF7F4EE);
  static const uncoloredHeader = Color(0xFFE7E1D6);
  static const uncoloredBorder = Color(0xFFC8BFB0);
  static const boardFelt = Color(0xFFD6ECCB);
  static const boardFrame = Color(0xFF5B3A1E);
  static const woodLight = Color(0xFF9E663A);
  static const woodMedium = Color(0xFF774924);
  static const woodLip = Color(0xFF4B2B12);
  static const brassGold = Color(0xFFF4C542);

  static const List<Color> regionColors = [
    leafGreen,
    harvestGold,
    terracotta,
    skyBlue,
  ];

  static const List<Color> tileGroupPalette = [
    Color(0xFF8D5524),
    Color(0xFF0EA5E9),
    Color(0xFFEC4899),
    Color(0xFFF97316),
    Color(0xFFEF4444),
    Color(0xFFEAB308),
    Color(0xFF10B981),
    Color(0xFF1D4ED8),
  ];

  static const List<Color> playerColors = [
    Color(0xFF2E7D32), // Tractor Green
    Color(0xFFD84315), // Terracotta Orange
    Color(0xFF1565C0), // River Blue
    Color(0xFF8E24AA), // Plum Purple
    Color(0xFF00838F), // Meadow Teal
    Color(0xFFC62828), // Barn Crimson
    Color(0xFFCA8A04), // Harvest Gold
    Color(0xFF3949AB), // Indigo Sky
  ];

  static Color regionColor(int regionId) =>
      regionColors[regionId % regionColors.length];

  static Color playerColor(int index) =>
      playerColors[index % playerColors.length];

  static Color parseHex(String hex, {Color fallback = leafGreen}) {
    final cleaned = hex.replaceFirst('#', '').trim();
    if (cleaned.length == 6) {
      final value = int.tryParse('FF$cleaned', radix: 16);
      if (value != null) return Color(value);
    } else if (cleaned.length == 8) {
      final value = int.tryParse(cleaned, radix: 16);
      if (value != null) return Color(value);
    }
    return fallback;
  }
}

/// Returns the Monopoly-style header color for [def]:
/// - Farm tiles get their color group's color (8 distinct groups).
/// - Ownable non-farm tiles (route, depot, marketStall) get a neutral slate.
/// - Non-buyable tiles return null (no color).
Color? tileAccentColor(TileDef def, GameConfig config) {
  if (def.type == TileType.farm) {
    final groupId = def.effectiveColorGroup;
    final groupDef = config.colorGroupById(groupId);
    if (groupDef != null) {
      return AppColors.parseHex(groupDef.colorHex);
    }
    if (groupId != null) {
      return AppColors
          .tileGroupPalette[groupId % AppColors.tileGroupPalette.length];
    }
    return AppColors.leafGreen;
  }
  if (def.isOwnable) {
    return AppColors.neutralUtility;
  }
  return null;
}

ThemeData buildAppTheme() {
  return ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.cream,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.leafGreen,
      surface: AppColors.parchment,
    ),
    cardTheme: CardThemeData(
      color: AppColors.parchment,
      elevation: 2,
      shadowColor: AppColors.soilDark.withValues(alpha: 0.12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: AppColors.soilDark.withValues(alpha: 0.32),
          width: 1.5,
        ),
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.woodMedium,
      foregroundColor: Colors.white,
      centerTitle: false,
      elevation: 0,
      titleTextStyle: TextStyle(
        color: Colors.white,
        fontSize: 18,
        fontWeight: FontWeight.w900,
        letterSpacing: 0.2,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.parchment,
      indicatorColor: AppColors.leafGreen.withValues(alpha: 0.18),
      elevation: 4,
      height: 66,
    ),
  );
}

IconData tileIcon(TileType type) {
  return switch (type) {
    TileType.start => Icons.flag_rounded,
    TileType.farm => Icons.agriculture_rounded,
    TileType.marketStall => Icons.storefront_rounded,
    TileType.depot => Icons.warehouse_rounded,
    TileType.route => Icons.alt_route_rounded,
    TileType.event => Icons.style_rounded,
    TileType.fallow => Icons.spa_rounded,
    TileType.levy => Icons.account_balance_rounded,
    TileType.customsHold => Icons.gavel_rounded,
    TileType.goToCustomsHold => Icons.local_police_rounded,
  };
}

String tileTypeLabel(TileType type) {
  return switch (type) {
    TileType.start => 'Start',
    TileType.farm => 'Farm',
    TileType.marketStall => 'Market Stall',
    TileType.depot => 'Depot',
    TileType.route => 'Route',
    TileType.event => 'Card Draw',
    TileType.fallow => 'Fallow Rest',
    TileType.levy => 'Levy',
    TileType.customsHold => 'Customs Hold',
    TileType.goToCustomsHold => 'Border Check',
  };
}

String seasonLabel(Season s) {
  return switch (s) {
    Season.planting => 'Planting',
    Season.growing => 'Growing',
    Season.harvest => 'Harvest',
    Season.offSeason => 'Off-season',
  };
}

Color seasonColor(Season s) {
  return switch (s) {
    Season.planting => AppColors.leafGreen,
    Season.growing => AppColors.skyBlue,
    Season.harvest => AppColors.harvestGold,
    Season.offSeason => AppColors.terracotta,
  };
}

String cropCategoryLabel(CropType type) {
  return switch (type) {
    CropType.staple => 'Staple',
    CropType.cashCrop => 'Cash Crop',
    CropType.perishable => 'Perishable',
  };
}

Color cropCategoryColor(CropType type) {
  return switch (type) {
    CropType.staple => AppColors.harvestGold,
    CropType.cashCrop => AppColors.leafGreen,
    CropType.perishable => AppColors.terracotta,
  };
}

String playerTokenLabel(PlayerToken token) {
  return switch (token) {
    PlayerToken.tractor => 'Tractor',
    PlayerToken.sickle => 'Sickle',
    PlayerToken.shovel => 'Shovel',
    PlayerToken.pitchfork => 'Pitchfork',
    PlayerToken.wheelbarrow => 'Wheelbarrow',
    PlayerToken.wateringCan => 'Watering Can',
    PlayerToken.strawHat => 'Straw Hat',
    PlayerToken.windmill => 'Windmill',
  };
}
