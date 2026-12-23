/// Seasons in a game year (abstract, not tied to a real climate).
enum Season { planting, growing, harvest, offSeason }

/// Crop categories.
enum CropType { staple, cashCrop, perishable }

/// Board tile types (v2 brief section 3).
enum TileType {
  farm,
  marketStall,
  depot,
  route,
  event,
  start,
  fallow,
  levy,
  customsHold,
  goToCustomsHold,
}

/// Ordered ladder of farm upgrades.
enum UpgradeType { soil, irrigation, greenhouse, conservatory }

/// Farm objects representing up to 8 players on the board.
enum PlayerToken {
  tractor,
  sickle,
  shovel,
  pitchfork,
  wheelbarrow,
  wateringCan,
  strawHat,
  windmill,
}

/// Supported game modes.
enum GameMode { competitive, coop }

/// In competitive mode an eliminated player becomes weather.
enum PlayerRole { active, weather }

/// Turn lifecycle phases so actions are validated cleanly.
enum TurnPhase {
  awaitingRoll,
  awaitingBuyDecision,
  awaitingTradeResponse,
  postRoll,
  auction,
  resolvingDebt,
  weatherTurn,
  gameOver,
}

/// Open decision A (brief section 7): configurable season clock options.
enum SeasonAdvanceRule { everyRound, everyNRounds, firstPlayerStartPasses }

/// Disaster card effect kinds.
enum DisasterEffectKind { destroyGrowingCrops, reduceYield, damageStorage }

/// Event card effect kinds.
enum EventEffectKind {
  getOutOfCustomsHold,
  changeMoney,
  moveToTile,
  moveRelative,
  moveToNearestRouteDoubleToll,
  moveToNearestUtilityDoubleToll,
  perUpgradeAssessment,
  collectFromEachPlayer,
  changeMarketPrice,
  addCrop,
  removeCrop,
  modifyNextHarvestYield,
  modifyNextPlantCost,
  sendToCustomsHold,
  triggerDisaster,
}
