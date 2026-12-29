import 'enums.dart';

/// Player or system intent validated and executed by [applyAction].
sealed class GameAction {
  const GameAction();
}

class RollDice extends GameAction {
  const RollDice();
}

class BuyTile extends GameAction {
  final int tileIndex;
  const BuyTile(this.tileIndex);
}

class DeclineBuy extends GameAction {
  const DeclineBuy();
}

class PlaceBid extends GameAction {
  final String playerId;
  final int amount;
  const PlaceBid({required this.playerId, required this.amount});
}

class PassAuction extends GameAction {
  final String playerId;
  const PassAuction(this.playerId);
}

class PlantCrop extends GameAction {
  final int tileIndex;
  final String cropId;
  const PlantCrop(this.tileIndex, this.cropId);
}

class HarvestCrop extends GameAction {
  final int tileIndex;
  const HarvestCrop(this.tileIndex);
}

class SellCrop extends GameAction {
  final String cropId;
  final int batches;
  const SellCrop(this.cropId, this.batches);
}

class EmergencySellCrop extends GameAction {
  final String cropId;
  final int batches;
  const EmergencySellCrop(this.cropId, this.batches);
}

class BuyUpgrade extends GameAction {
  final int tileIndex;
  final UpgradeType upgrade;
  const BuyUpgrade(this.tileIndex, this.upgrade);
}

class SellUpgrade extends GameAction {
  final int tileIndex;
  final UpgradeType upgrade;
  const SellUpgrade(this.tileIndex, this.upgrade);
}

class MortgageTile extends GameAction {
  final int tileIndex;
  const MortgageTile(this.tileIndex);
}

class UnmortgageTile extends GameAction {
  final int tileIndex;
  const UnmortgageTile(this.tileIndex);
}

class PayDebt extends GameAction {
  const PayDebt();
}

class DeclareBankruptcy extends GameAction {
  const DeclareBankruptcy();
}

class SellPropertyToBank extends GameAction {
  final int tileIndex;
  const SellPropertyToBank(this.tileIndex);
}

class AutoResolveDebt extends GameAction {
  const AutoResolveDebt();
}

class OfferTrade extends GameAction {
  final String toPlayerId;
  final List<int> offerTileIndices;
  final List<int> requestTileIndices;
  final int offerMoney;
  final int requestMoney;
  final int offerGetOutCards;
  final int requestGetOutCards;

  const OfferTrade({
    required this.toPlayerId,
    this.offerTileIndices = const [],
    this.requestTileIndices = const [],
    this.offerMoney = 0,
    this.requestMoney = 0,
    this.offerGetOutCards = 0,
    this.requestGetOutCards = 0,
  });
}

class AcceptTrade extends GameAction {
  final String playerId;
  const AcceptTrade(this.playerId);
}

class RejectTrade extends GameAction {
  final String playerId;
  const RejectTrade(this.playerId);
}

class PayCustomsHoldFee extends GameAction {
  const PayCustomsHoldFee();
}

class UseGetOutCard extends GameAction {
  const UseGetOutCard();
}

class TriggerWeatherDisaster extends GameAction {
  const TriggerWeatherDisaster();
}

class EndTurn extends GameAction {
  const EndTurn();
}
