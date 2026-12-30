import 'enums.dart';

/// Thrown when game_data JSON fails schema or structural validation.
class ConfigValidationException implements Exception {
  final String message;
  const ConfigValidationException(this.message);

  @override
  String toString() => 'ConfigValidationException: $message';
}

/// Static crop definition loaded from `crops.json`.
class CropDef {
  final String id;
  final String name;
  final CropType type;
  final int growSeasons;
  final int shelfLifeSeasons;
  final int basePrice;
  final int volatility;
  final int sellImpact;
  final int plantCost;

  const CropDef({
    required this.id,
    required this.name,
    required this.type,
    required this.growSeasons,
    required this.shelfLifeSeasons,
    required this.basePrice,
    required this.volatility,
    required this.sellImpact,
    required this.plantCost,
  });

  factory CropDef.fromJson(Map<String, dynamic> j) {
    return CropDef(
      id: _reqString(j, 'id'),
      name: _reqString(j, 'name'),
      type: _parseEnum(CropType.values, _reqString(j, 'type'), 'crop.type'),
      growSeasons: _reqInt(j, 'growSeasons'),
      shelfLifeSeasons: _reqInt(j, 'shelfLifeSeasons'),
      basePrice: _reqInt(j, 'basePrice'),
      volatility: _reqInt(j, 'volatility'),
      sellImpact: _reqInt(j, 'sellImpact'),
      plantCost: _reqInt(j, 'plantCost'),
    );
  }
}

/// Static board region definition (board sides used by regional disasters).
class RegionDef {
  final int id;
  final String name;

  const RegionDef({required this.id, required this.name});

  factory RegionDef.fromJson(Map<String, dynamic> j) {
    return RegionDef(
      id: _reqInt(j, 'id'),
      name: _reqString(j, 'name'),
    );
  }
}

/// Static color group definition for farm monopoly sets (8 color groups).
class ColorGroupDef {
  final int id;
  final String name;
  final String colorHex;
  final int? houseCost;
  final int? l1PaybackRounds;
  final int? l7PaybackRounds;
  final int? trafficBonusPercent;

  const ColorGroupDef({
    required this.id,
    required this.name,
    required this.colorHex,
    this.houseCost,
    this.l1PaybackRounds,
    this.l7PaybackRounds,
    this.trafficBonusPercent,
  });

  factory ColorGroupDef.fromJson(Map<String, dynamic> j) {
    return ColorGroupDef(
      id: _reqInt(j, 'id'),
      name: _reqString(j, 'name'),
      colorHex: _reqString(j, 'colorHex'),
      houseCost: _optInt(j, 'houseCost'),
      l1PaybackRounds: _optInt(j, 'l1PaybackRounds'),
      l7PaybackRounds: _optInt(j, 'l7PaybackRounds'),
      trafficBonusPercent: _optInt(j, 'trafficBonusPercent'),
    );
  }
}

/// Static board tile definition loaded from JSON.
class TileDef {
  final int index;
  final TileType type;
  final String name;
  final int region;
  final int? colorGroup;
  final String? deckId;
  final int? price;
  final int? fee;
  final int? baseRent;
  final List<int> houseRents;
  final int? houseCost;

  const TileDef({
    required this.index,
    required this.type,
    required this.name,
    required this.region,
    this.colorGroup,
    this.deckId,
    this.price,
    this.fee,
    this.baseRent,
    this.houseRents = const [],
    this.houseCost,
  });

  bool get isOwnable =>
      type == TileType.farm ||
      type == TileType.marketStall ||
      type == TileType.depot ||
      type == TileType.route;

  /// Only farm tiles belong to a color group. Falls back to [region] for
  /// legacy configs that omit `colorGroup`.
  int? get effectiveColorGroup =>
      type == TileType.farm ? (colorGroup ?? region) : null;

  factory TileDef.fromJson(Map<String, dynamic> j) {
    final type =
        _parseEnum(TileType.values, _reqString(j, 'type'), 'tile.type');
    return TileDef(
      index: _reqInt(j, 'index'),
      type: type,
      name: _reqString(j, 'name'),
      region: _reqInt(j, 'region'),
      colorGroup: _optInt(j, 'colorGroup'),
      deckId: _optString(j, 'deck'),
      price: _optInt(j, 'price'),
      fee: _optInt(j, 'fee'),
      baseRent: _optInt(j, 'baseRent'),
      houseRents: _optIntList(j, 'houseRents'),
      houseCost: _optInt(j, 'houseCost'),
    );
  }
}

/// A disaster card names single tiles, whole regions, or both.
class DisasterCard {
  final String id;
  final String name;
  final List<int> targetTiles;
  final List<int> targetRegions;
  final DisasterEffectKind effectKind;
  final int severity;

  const DisasterCard({
    required this.id,
    required this.name,
    this.targetTiles = const [],
    this.targetRegions = const [],
    required this.effectKind,
    required this.severity,
  });

  factory DisasterCard.fromJson(Map<String, dynamic> j) {
    final targets = _reqMap(j, 'targets');
    final effect = _reqMap(j, 'effect');
    return DisasterCard(
      id: _reqString(j, 'id'),
      name: _reqString(j, 'name'),
      targetTiles: _optIntList(targets, 'tiles'),
      targetRegions: _optIntList(targets, 'regions'),
      effectKind: _parseEnum(
        DisasterEffectKind.values,
        _reqString(effect, 'kind'),
        'disasterCard.effect.kind',
      ),
      severity: _reqInt(effect, 'severity'),
    );
  }
}

/// An event card drawn on Event tiles (supports multiple named card stacks).
class EventCard {
  final String id;
  final String name;
  final String description;
  final String deck;
  final EventEffectKind effectKind;
  final int? amount;
  final int? conservatoryAmount;
  final int? targetTileIndex;
  final String? cropId;
  final bool keepable;

  const EventCard({
    required this.id,
    required this.name,
    required this.description,
    this.deck = 'default',
    required this.effectKind,
    this.amount,
    this.conservatoryAmount,
    this.targetTileIndex,
    this.cropId,
    this.keepable = false,
  });

  factory EventCard.fromJson(Map<String, dynamic> j) {
    final effect = _reqMap(j, 'effect');
    return EventCard(
      id: _reqString(j, 'id'),
      name: _reqString(j, 'name'),
      description: _reqString(j, 'description'),
      deck: _optString(j, 'deck') ?? 'default',
      effectKind: _parseEnum(
        EventEffectKind.values,
        _reqString(effect, 'kind'),
        'eventCard.effect.kind',
      ),
      amount: _optInt(effect, 'amount'),
      conservatoryAmount: _optInt(effect, 'conservatoryAmount'),
      targetTileIndex: _optInt(effect, 'targetTileIndex'),
      cropId: _optString(effect, 'cropId'),
      keepable: (j['keepable'] as bool?) ?? false,
    );
  }
}

/// Tunable rule parameters. All values are placeholders until section 7 decisions
/// are locked and tuned by simulation.
class RuleSettings {
  final int startingMoney;
  final int startPayout;
  final int lapsBeforeBuy;
  final int customsHoldFee;
  final int levyPerFarm;
  final int levyPerUpgrade;
  final int baseStorageCapacity;
  final int depotCapacity;
  final Map<UpgradeType, int> upgradeCosts;
  final double upgradeCostScale;
  final double upgradeLevelCostGrowth;
  final int marketSellBonus;
  final int marketRecoveryPerSeason;
  final int emergencySaleMultiplierNumerator;
  final int emergencySaleMultiplierDenominator;
  final int bankSaleMultiplierNumerator;
  final int bankSaleMultiplierDenominator;
  final SeasonAdvanceRule seasonAdvanceRule;
  final int seasonsEveryNRounds;
  final int startPassesPerSeason;
  final int coopWealthTarget;
  final int coopDisasterEscalationPerYear;
  final int coopAutoDisasterEveryNRounds;
  final bool coopDisasterOnSeasonChange;
  final int maxGreenhousesPerFarm;
  final int greenhouseMitigationPercent;
  final int greenhouseHarvestBonusBatches;
  final int greenhouseHarvestCashBonus;
  final int maxEventChainDepth;
  final bool exponentialRouteTolls;
  final bool conservatoryEnabled;
  final int maxBankGreenhouses;
  final int maxBankConservatories;
  final int expectedBoardTiles;

  const RuleSettings({
    this.startingMoney = 500,
    this.startPayout = 100,
    this.lapsBeforeBuy = 2,
    this.customsHoldFee = 50,
    this.levyPerFarm = 25,
    this.levyPerUpgrade = 15,
    this.baseStorageCapacity = 0,
    this.depotCapacity = 4,
    this.upgradeCosts = const {
      UpgradeType.soil: 40,
      UpgradeType.irrigation: 60,
      UpgradeType.greenhouse: 90,
      UpgradeType.conservatory: 90,
    },
    this.upgradeCostScale = 1.0,
    this.upgradeLevelCostGrowth = 0.0,
    this.marketSellBonus = 2,
    this.marketRecoveryPerSeason = 1,
    this.emergencySaleMultiplierNumerator = 1,
    this.emergencySaleMultiplierDenominator = 2,
    this.bankSaleMultiplierNumerator = 1,
    this.bankSaleMultiplierDenominator = 2,
    this.seasonAdvanceRule = SeasonAdvanceRule.everyRound,
    this.seasonsEveryNRounds = 1,
    this.startPassesPerSeason = 2,
    this.coopWealthTarget = 4000,
    this.coopDisasterEscalationPerYear = 1,
    this.coopAutoDisasterEveryNRounds = 0,
    this.coopDisasterOnSeasonChange = true,
    this.maxGreenhousesPerFarm = 4,
    this.greenhouseMitigationPercent = 25,
    this.greenhouseHarvestBonusBatches = 1,
    this.greenhouseHarvestCashBonus = 0,
    this.maxEventChainDepth = 2,
    this.exponentialRouteTolls = false,
    this.conservatoryEnabled = false,
    this.maxBankGreenhouses = 0,
    this.maxBankConservatories = 0,
    this.expectedBoardTiles = 44,
  });

  factory RuleSettings.fromJson(Map<String, dynamic> j) {
    final rawCosts = j['upgradeCosts'] as Map<String, dynamic>?;
    final upgradeCosts = <UpgradeType, int>{
      UpgradeType.soil: 40,
      UpgradeType.irrigation: 60,
      UpgradeType.greenhouse: 90,
      UpgradeType.conservatory: 90,
    };
    if (rawCosts != null) {
      for (final entry in rawCosts.entries) {
        final key = _parseEnum(
          UpgradeType.values,
          entry.key,
          'rules.upgradeCosts',
        );
        if (entry.value is! int) {
          throw ConfigValidationException(
            'rules.upgradeCosts.${entry.key} must be an int.',
          );
        }
        upgradeCosts[key] = entry.value as int;
      }
    }

    final rawSeasonRule = j['seasonAdvanceRule'];
    final seasonAdvanceRule = switch (rawSeasonRule) {
      'firstPlayerStartPasses' => SeasonAdvanceRule.leaderStartPasses,
      String s => _parseEnum(
          SeasonAdvanceRule.values,
          s,
          'rules.seasonAdvanceRule',
        ),
      _ => SeasonAdvanceRule.everyRound,
    };

    return RuleSettings(
      startingMoney: _optInt(j, 'startingMoney') ?? 500,
      startPayout: _optInt(j, 'startPayout') ?? 100,
      lapsBeforeBuy: _optInt(j, 'lapsBeforeBuy') ?? 2,
      customsHoldFee: _optInt(j, 'customsHoldFee') ?? 50,
      levyPerFarm: _optInt(j, 'levyPerFarm') ?? 25,
      levyPerUpgrade: _optInt(j, 'levyPerUpgrade') ?? 15,
      baseStorageCapacity: _optInt(j, 'baseStorageCapacity') ?? 0,
      depotCapacity: _optInt(j, 'depotCapacity') ?? 4,
      upgradeCosts: Map.unmodifiable(upgradeCosts),
      upgradeCostScale: _optDouble(j, 'upgradeCostScale') ?? 1.0,
      upgradeLevelCostGrowth: _optDouble(j, 'upgradeLevelCostGrowth') ?? 0.0,
      marketSellBonus: _optInt(j, 'marketSellBonus') ?? 2,
      marketRecoveryPerSeason: _optInt(j, 'marketRecoveryPerSeason') ?? 1,
      emergencySaleMultiplierNumerator:
          _optInt(j, 'emergencySaleMultiplierNumerator') ?? 1,
      emergencySaleMultiplierDenominator:
          _optInt(j, 'emergencySaleMultiplierDenominator') ?? 2,
      bankSaleMultiplierNumerator:
          _optInt(j, 'bankSaleMultiplierNumerator') ?? 1,
      bankSaleMultiplierDenominator:
          _optInt(j, 'bankSaleMultiplierDenominator') ?? 2,
      seasonAdvanceRule: seasonAdvanceRule,
      seasonsEveryNRounds: _optInt(j, 'seasonsEveryNRounds') ?? 1,
      startPassesPerSeason: _optInt(j, 'startPassesPerSeason') ?? 2,
      coopWealthTarget: _optInt(j, 'coopWealthTarget') ?? 4000,
      coopDisasterEscalationPerYear:
          _optInt(j, 'coopDisasterEscalationPerYear') ?? 1,
      coopAutoDisasterEveryNRounds:
          _optInt(j, 'coopAutoDisasterEveryNRounds') ?? 0,
      coopDisasterOnSeasonChange:
          (j['coopDisasterOnSeasonChange'] as bool?) ?? true,
      maxGreenhousesPerFarm: _optInt(j, 'maxGreenhousesPerFarm') ?? 4,
      greenhouseMitigationPercent:
          _optInt(j, 'greenhouseMitigationPercent') ?? 25,
      greenhouseHarvestBonusBatches:
          _optInt(j, 'greenhouseHarvestBonusBatches') ?? 1,
      greenhouseHarvestCashBonus:
          _optInt(j, 'greenhouseHarvestCashBonus') ?? 0,
      maxEventChainDepth: _optInt(j, 'maxEventChainDepth') ?? 2,
      exponentialRouteTolls:
          (j['exponentialRouteTolls'] as bool?) ?? false,
      conservatoryEnabled:
          (j['conservatoryEnabled'] as bool?) ?? false,
      maxBankGreenhouses: _optInt(j, 'maxBankGreenhouses') ?? 0,
      maxBankConservatories: _optInt(j, 'maxBankConservatories') ?? 0,
      expectedBoardTiles: _optInt(j, 'expectedBoardTiles') ?? 44,
    );
  }
}

/// Complete validated static game configuration loaded from JSON.
class GameConfig {
  final Map<String, CropDef> cropsById;
  final List<RegionDef> regions;
  final List<ColorGroupDef> colorGroups;
  final List<TileDef> tiles;
  final Map<String, EventCard> eventCardsById;
  final Map<String, DisasterCard> disasterCardsById;
  final RuleSettings rules;

  GameConfig({
    required Map<String, CropDef> cropsById,
    required List<RegionDef> regions,
    this.colorGroups = const [],
    required List<TileDef> tiles,
    required Map<String, EventCard> eventCardsById,
    required Map<String, DisasterCard> disasterCardsById,
    this.rules = const RuleSettings(),
  })  : cropsById = Map.unmodifiable(cropsById),
        regions = List.unmodifiable(regions),
        tiles = List.unmodifiable(tiles),
        eventCardsById = Map.unmodifiable(eventCardsById),
        disasterCardsById = Map.unmodifiable(disasterCardsById);

  ColorGroupDef? colorGroupById(int? id) {
    if (id == null) return null;
    for (final g in colorGroups) {
      if (g.id == id) return g;
    }
    return null;
  }

  /// Returns the build cost of [upgrade] on [tileIndex], preferring tile-level
  /// [TileDef.houseCost], then color-group [ColorGroupDef.houseCost], and
  /// falling back to [RuleSettings.upgradeCosts], then scaling by
  /// [RuleSettings.upgradeCostScale] and [RuleSettings.upgradeLevelCostGrowth].
  int upgradeCostFor(int tileIndex, UpgradeType upgrade, {int? level}) {
    final tile = tiles[tileIndex];
    final group = colorGroupById(tile.effectiveColorGroup);
    final base = tile.houseCost ??
        group?.houseCost ??
        rules.upgradeCosts[upgrade] ??
        rules.upgradeCosts[UpgradeType.greenhouse]!;
    final effectiveLevel = level ??
        switch (upgrade) {
          UpgradeType.soil => 1,
          UpgradeType.irrigation => 2,
          UpgradeType.greenhouse => 3,
          UpgradeType.conservatory => 3 + rules.maxGreenhousesPerFarm,
        };
    final scaled = base *
        rules.upgradeCostScale *
        (1.0 + rules.upgradeLevelCostGrowth * (effectiveLevel - 1));
    return scaled.round();
  }

  /// Returns the landing rent schedule for a farm tile, or `null` when the tile
  /// has no configured [TileDef.baseRent].
  ({
    int base,
    int fullSet,
    int soil,
    int irrigation,
    List<int> greenhouses,
    int? conservatory,
  })? farmRentSchedule(int tileIndex) {
    final tile = tiles[tileIndex];
    final base = tile.baseRent;
    if (tile.type != TileType.farm || base == null || base <= 0) {
      return null;
    }
    final fullSet = base * 2;
    if (tile.houseRents.length >= 7) {
      return (
        base: base,
        fullSet: fullSet,
        soil: tile.houseRents[0],
        irrigation: tile.houseRents[1],
        greenhouses: [
          tile.houseRents[2],
          tile.houseRents[3],
          tile.houseRents[4],
          tile.houseRents[5],
        ],
        conservatory: rules.conservatoryEnabled ? tile.houseRents[6] : null,
      );
    }
    final h1 = tile.houseRents.isNotEmpty ? tile.houseRents[0] : fullSet * 3;
    final h2 = tile.houseRents.length > 1 ? tile.houseRents[1] : h1 * 3;
    final h3 = tile.houseRents.length > 2 ? tile.houseRents[2] : h2 * 2;
    final h4 =
        tile.houseRents.length > 3 ? tile.houseRents[3] : (h3 * 5) ~/ 4;
    final int? conservatory = tile.houseRents.length > 4
        ? tile.houseRents[4]
        : (rules.conservatoryEnabled ? (h4 * 5) ~/ 4 : null);
    final gap = h1 - fullSet;
    final soil = gap > 0 ? fullSet + gap ~/ 3 : fullSet;
    final irrigation = gap > 0 ? fullSet + (gap * 2) ~/ 3 : fullSet;
    return (
      base: base,
      fullSet: fullSet,
      soil: soil,
      irrigation: irrigation,
      greenhouses: [h1, h2, h3, h4],
      conservatory: conservatory,
    );
  }

  factory GameConfig.fromJson({
    required Map<String, dynamic> cropsJson,
    required Map<String, dynamic> boardAndCardsJson,
  }) {
    final rulesJson = boardAndCardsJson['rules'] as Map<String, dynamic>?;
    final rules =
        rulesJson != null ? RuleSettings.fromJson(rulesJson) : const RuleSettings();
    if (rules.seasonsEveryNRounds <= 0) {
      throw const ConfigValidationException('rules.seasonsEveryNRounds must be > 0.');
    }
    if (rules.startPassesPerSeason <= 0) {
      throw const ConfigValidationException('rules.startPassesPerSeason must be > 0.');
    }
    if (rules.emergencySaleMultiplierDenominator <= 0) {
      throw const ConfigValidationException(
        'rules.emergencySaleMultiplierDenominator must be > 0.',
      );
    }
    if (rules.expectedBoardTiles <= 0) {
      throw const ConfigValidationException(
        'rules.expectedBoardTiles must be > 0.',
      );
    }

    final cropsRaw = _reqList(cropsJson, 'crops');
    final cropsById = <String, CropDef>{};
    for (final item in cropsRaw) {
      if (item is! Map<String, dynamic>) {
        throw const ConfigValidationException('Each crop must be a JSON object.');
      }
      final crop = CropDef.fromJson(item);
      if (cropsById.containsKey(crop.id)) {
        throw ConfigValidationException('Duplicate crop id "${crop.id}".');
      }
      if (crop.growSeasons <= 0 ||
          crop.shelfLifeSeasons <= 0 ||
          crop.basePrice <= 0 ||
          crop.volatility <= 0 ||
          crop.sellImpact < 0 ||
          crop.plantCost < 0) {
        throw ConfigValidationException(
          'Invalid numeric values for crop "${crop.id}".',
        );
      }
      cropsById[crop.id] = crop;
    }
    if (cropsById.isEmpty) {
      throw const ConfigValidationException('At least one crop is required.');
    }

    final regionsRaw = _reqList(boardAndCardsJson, 'regions');
    final regions = <RegionDef>[];
    final regionIds = <int>{};
    for (final item in regionsRaw) {
      if (item is! Map<String, dynamic>) {
        throw const ConfigValidationException('Each region must be a JSON object.');
      }
      final region = RegionDef.fromJson(item);
      if (!regionIds.add(region.id)) {
        throw ConfigValidationException('Duplicate region id ${region.id}.');
      }
      regions.add(region);
    }
    if (regions.isEmpty) {
      throw const ConfigValidationException('At least one region is required.');
    }

    final colorGroupsRaw =
        (boardAndCardsJson['colorGroups'] as List<dynamic>?) ?? const [];
    final colorGroups = <ColorGroupDef>[];
    final colorGroupIds = <int>{};
    for (final item in colorGroupsRaw) {
      if (item is! Map<String, dynamic>) {
        throw const ConfigValidationException(
            'Each colorGroup must be a JSON object.');
      }
      final group = ColorGroupDef.fromJson(item);
      if (!colorGroupIds.add(group.id)) {
        throw ConfigValidationException('Duplicate colorGroup id ${group.id}.');
      }
      colorGroups.add(group);
    }

    final tilesRaw = _reqList(boardAndCardsJson, 'tiles');
    if (tilesRaw.length != rules.expectedBoardTiles) {
      throw ConfigValidationException(
        'Board must contain exactly ${rules.expectedBoardTiles} tiles with contiguous indexes 0..${rules.expectedBoardTiles - 1} (found ${tilesRaw.length}).',
      );
    }
    final tiles = <TileDef>[];
    var startCount = 0;
    var hasCustomsHold = false;
    var hasGoToCustomsHold = false;
    for (var i = 0; i < tilesRaw.length; i++) {
      final item = tilesRaw[i];
      if (item is! Map<String, dynamic>) {
        throw const ConfigValidationException('Each tile must be a JSON object.');
      }
      final tile = TileDef.fromJson(item);
      if (tile.index != i) {
        throw ConfigValidationException(
          'Tile at list position $i must have contiguous index $i (found ${tile.index}).',
        );
      }
      if (!regionIds.contains(tile.region)) {
        throw ConfigValidationException(
          'Tile ${tile.index} ("${tile.name}") references unknown region ${tile.region}.',
        );
      }
      if (colorGroupIds.isNotEmpty &&
          tile.colorGroup != null &&
          !colorGroupIds.contains(tile.colorGroup)) {
        throw ConfigValidationException(
          'Tile ${tile.index} ("${tile.name}") references unknown colorGroup ${tile.colorGroup}.',
        );
      }
      if (tile.isOwnable && (tile.price == null || tile.price! <= 0)) {
        throw ConfigValidationException(
          'Ownable tile ${tile.index} ("${tile.name}") must define a positive price.',
        );
      }
      if ((tile.type == TileType.depot ||
              tile.type == TileType.marketStall ||
              tile.type == TileType.route) &&
          (tile.fee == null || tile.fee! < 0)) {
        throw ConfigValidationException(
          'Toll tile ${tile.index} ("${tile.name}") must define a non-negative fee.',
        );
      }
      if (tile.type == TileType.start) startCount++;
      if (tile.type == TileType.customsHold) hasCustomsHold = true;
      if (tile.type == TileType.goToCustomsHold) hasGoToCustomsHold = true;
      tiles.add(tile);
    }
    if (startCount != 1) {
      throw ConfigValidationException(
        'Board must contain exactly 1 start tile (found $startCount).',
      );
    }
    if (hasGoToCustomsHold && !hasCustomsHold) {
      throw const ConfigValidationException(
        'Board with goToCustomsHold must also contain a customsHold tile.',
      );
    }

    final eventsRaw = (boardAndCardsJson['eventCards'] as List<dynamic>?) ?? const [];
    final eventCardsById = <String, EventCard>{};
    for (final item in eventsRaw) {
      if (item is! Map<String, dynamic>) {
        throw const ConfigValidationException('Each event card must be a JSON object.');
      }
      final card = EventCard.fromJson(item);
      if (eventCardsById.containsKey(card.id)) {
        throw ConfigValidationException('Duplicate event card id "${card.id}".');
      }
      if (card.targetTileIndex != null &&
          (card.targetTileIndex! < 0 || card.targetTileIndex! >= tiles.length)) {
        throw ConfigValidationException(
          'Event card "${card.id}" targets out-of-range tile ${card.targetTileIndex}.',
        );
      }
      if (card.cropId != null && !cropsById.containsKey(card.cropId)) {
        throw ConfigValidationException(
          'Event card "${card.id}" references unknown crop "${card.cropId}".',
        );
      }
      eventCardsById[card.id] = card;
    }

    final disastersRaw = _reqList(boardAndCardsJson, 'disasterCards');
    final disasterCardsById = <String, DisasterCard>{};
    for (final item in disastersRaw) {
      if (item is! Map<String, dynamic>) {
        throw const ConfigValidationException('Each disaster card must be a JSON object.');
      }
      final card = DisasterCard.fromJson(item);
      if (disasterCardsById.containsKey(card.id)) {
        throw ConfigValidationException('Duplicate disaster card id "${card.id}".');
      }
      if (card.targetTiles.isEmpty && card.targetRegions.isEmpty) {
        throw ConfigValidationException(
          'Disaster card "${card.id}" must target at least one tile or region.',
        );
      }
      for (final t in card.targetTiles) {
        if (t < 0 || t >= tiles.length) {
          throw ConfigValidationException(
            'Disaster card "${card.id}" targets out-of-range tile $t.',
          );
        }
      }
      for (final r in card.targetRegions) {
        if (!regionIds.contains(r)) {
          throw ConfigValidationException(
            'Disaster card "${card.id}" targets unknown region $r.',
          );
        }
      }
      if (card.severity <= 0) {
        throw ConfigValidationException(
          'Disaster card "${card.id}" severity must be > 0.',
        );
      }
      disasterCardsById[card.id] = card;
    }

    return GameConfig(
      cropsById: cropsById,
      regions: regions,
      colorGroups: List.unmodifiable(colorGroups),
      tiles: tiles,
      eventCardsById: eventCardsById,
      disasterCardsById: disasterCardsById,
      rules: rules,
    );
  }
}

String _reqString(Map<String, dynamic> j, String key) {
  final v = j[key];
  if (v is! String || v.isEmpty) {
    throw ConfigValidationException('Expected non-empty string for "$key".');
  }
  return v;
}

String? _optString(Map<String, dynamic> j, String key) {
  final v = j[key];
  if (v == null) return null;
  if (v is! String || v.isEmpty) {
    throw ConfigValidationException('Expected non-empty string for "$key".');
  }
  return v;
}

int _reqInt(Map<String, dynamic> j, String key) {
  final v = j[key];
  if (v is! int) {
    throw ConfigValidationException('Expected int for "$key".');
  }
  return v;
}

int? _optInt(Map<String, dynamic> j, String key) {
  final v = j[key];
  if (v == null) return null;
  if (v is! int) {
    throw ConfigValidationException('Expected int for "$key".');
  }
  return v;
}

double? _optDouble(Map<String, dynamic> j, String key) {
  final v = j[key];
  if (v == null) return null;
  if (v is num) return v.toDouble();
  throw ConfigValidationException('Expected number for "$key".');
}

List<dynamic> _reqList(Map<String, dynamic> j, String key) {
  final v = j[key];
  if (v is! List<dynamic>) {
    throw ConfigValidationException('Expected list for "$key".');
  }
  return v;
}

Map<String, dynamic> _reqMap(Map<String, dynamic> j, String key) {
  final v = j[key];
  if (v is! Map<String, dynamic>) {
    throw ConfigValidationException('Expected object for "$key".');
  }
  return v;
}

List<int> _optIntList(Map<String, dynamic> j, String key) {
  final v = j[key];
  if (v == null) return const [];
  if (v is! List<dynamic> || v.any((e) => e is! int)) {
    throw ConfigValidationException('Expected int list for "$key".');
  }
  return List<int>.unmodifiable(v.cast<int>());
}

T _parseEnum<T extends Enum>(List<T> values, String raw, String context) {
  for (final v in values) {
    if (v.name == raw) return v;
  }
  throw ConfigValidationException('Invalid $context value "$raw".');
}
