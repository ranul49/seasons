import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';

import '../game_controller.dart';
import '../theme.dart';
import 'cartoon_chrome.dart';
import 'game_icons.dart';
import 'property_card.dart';

class AuctionPanel extends StatefulWidget {
  final GameController controller;

  const AuctionPanel({super.key, required this.controller});

  @override
  State<AuctionPanel> createState() => _AuctionPanelState();
}

class _AuctionPanelState extends State<AuctionPanel> {
  double? _sliderBid;

  bool _completesGroupFor(
    GameController ctrl,
    String playerId,
    TileDef tileDef,
  ) {
    final gid = tileDef.effectiveColorGroup;
    if (tileDef.type != TileType.farm || gid == null) return false;
    var total = 0;
    var owned = 0;
    for (var i = 0; i < ctrl.config.tiles.length; i++) {
      final d = ctrl.config.tiles[i];
      if (d.type == TileType.farm && d.effectiveColorGroup == gid) {
        total++;
        if (i == tileDef.index || ctrl.state.tiles[i].ownerId == playerId) {
          owned++;
        }
      }
    }
    return total > 0 && owned == total;
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final auction = controller.state.auction!;
    final tileDef = controller.config.tiles[auction.tileIndex];
    final bidder = controller.playerById(auction.currentBidderId);
    final highestBidderName = auction.highestBidderId != null
        ? controller.playerById(auction.highestBidderId!).name
        : 'None';

    final minBid = auction.highestBid == 0 ? 1 : auction.highestBid + 1;
    final bid5 = auction.highestBid + 5;
    final bid15 = auction.highestBid + 15;
    final maxBid = bidder.money;
    final customVal = (_sliderBid ?? minBid.toDouble())
        .clamp(minBid.toDouble(), maxBid >= minBid ? maxBid.toDouble() : minBid.toDouble())
        .round();

    final completesSelf = _completesGroupFor(controller, bidder.id, tileDef);
    final blocksRival = !completesSelf &&
        controller.state.players.any(
          (p) =>
              p.id != bidder.id &&
              p.role == PlayerRole.active &&
              _completesGroupFor(controller, p.id, tileDef),
        );

    return ParchmentGameCard(
      padding: const EdgeInsets.all(12),
      fillColor: const Color(0xFFFFF8E5),
      borderColor: AppColors.harvestAmber,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.harvestAmber,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.gavel_rounded,
                  color: Colors.white,
                  size: 16,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Live Auction: ${tileDef.name} (List \$${tileDef.price ?? 0})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                    color: AppColors.soilDark,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => showPropertyDeedDialog(
                    context, controller, auction.tileIndex),
                child: const Text('Deed Card'),
              ),
            ],
          ),
          if (completesSelf || blocksRival) ...[
            const SizedBox(height: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: (completesSelf
                        ? AppColors.leafGreen
                        : AppColors.terracotta)
                    .withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                completesSelf
                    ? '★ Completes your Color Set!'
                    : '★ Blocks a rival Color Set!',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  color: completesSelf
                      ? AppColors.leafGreen
                      : AppColors.terracotta,
                ),
              ),
            ),
          ],
          const SizedBox(height: 6),
          Row(
            children: [
              PlayerTokenIcon(
                token: bidder.token,
                size: 15,
                color: AppColors.soilDark,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Highest bid: \$${auction.highestBid} ($highestBidderName) • Turn: ${bidder.name} (\$${bidder.money})',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.soilDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (controller.isCurrentActorBot)
            const Text(
              'Bot is deciding its bid...',
              style: TextStyle(
                color: AppColors.mutedText,
                fontWeight: FontWeight.w700,
              ),
            )
          else if (controller.isWaitingForRemotePlayer)
            Text(
              'Waiting for ${bidder.name} to bid online...',
              style: const TextStyle(
                color: AppColors.mutedText,
                fontWeight: FontWeight.w700,
              ),
            )
          else ...[
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                FilledButton(
                  onPressed: bidder.money >= minBid
                      ? () {
                          _sliderBid = null;
                          controller.dispatch(
                            PlaceBid(playerId: bidder.id, amount: minBid),
                          );
                        }
                      : null,
                  child: Text('Bid \$$minBid'),
                ),
                FilledButton.tonal(
                  onPressed: bidder.money >= bid5
                      ? () {
                          _sliderBid = null;
                          controller.dispatch(
                            PlaceBid(playerId: bidder.id, amount: bid5),
                          );
                        }
                      : null,
                  child: Text('Bid \$$bid5'),
                ),
                FilledButton.tonal(
                  onPressed: bidder.money >= bid15
                      ? () {
                          _sliderBid = null;
                          controller.dispatch(
                            PlaceBid(playerId: bidder.id, amount: bid15),
                          );
                        }
                      : null,
                  child: Text('Bid \$$bid15'),
                ),
                OutlinedButton(
                  onPressed: () {
                    _sliderBid = null;
                    controller.dispatch(PassAuction(bidder.id));
                  },
                  child: const Text('Pass'),
                ),
              ],
            ),
            if (maxBid > minBid) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Slider(
                      value: customVal.toDouble(),
                      min: minBid.toDouble(),
                      max: maxBid.toDouble(),
                      onChanged: (v) => setState(() => _sliderBid = v),
                    ),
                  ),
                  FilledButton.tonal(
                    onPressed: () {
                      final amount = customVal;
                      setState(() => _sliderBid = null);
                      controller.dispatch(
                        PlaceBid(playerId: bidder.id, amount: amount),
                      );
                    },
                    child: Text('Bid \$$customVal'),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class DebtResolutionPanel extends StatelessWidget {
  final GameController controller;

  const DebtResolutionPanel({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final debt = controller.state.pendingDebt!;
    final debtor = controller.playerById(debt.debtorId);
    final creditorName = debt.creditorId != null
        ? controller.playerById(debt.creditorId!).name
        : 'Bank';
    final canPay = debtor.money >= debt.amount;

    final mortgagedCandidates = [
      for (var i = 0; i < controller.config.tiles.length; i++)
        if (controller.state.tiles[i].ownerId == debtor.id &&
            !controller.state.tiles[i].isMortgaged &&
            controller.state.tiles[i].upgrades.isEmpty)
          (controller.config.tiles[i], controller.state.tiles[i]),
    ];

    final upgradeCandidates = [
      for (var i = 0; i < controller.config.tiles.length; i++)
        if (controller.state.tiles[i].ownerId == debtor.id &&
            controller.state.tiles[i].upgrades.isNotEmpty &&
            canSellUpgradeEvenly(controller.state, controller.config, i))
          (controller.config.tiles[i], controller.state.tiles[i]),
    ];

    return ParchmentGameCard(
      padding: const EdgeInsets.all(12),
      fillColor: const Color(0xFFFFECE9),
      borderColor: AppColors.dangerRed,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded,
                  color: AppColors.dangerRed),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${debtor.name} owes \$${debt.amount} to $creditorName (${debt.reason})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: AppColors.dangerRed,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              PlayerTokenIcon(
                token: debtor.token,
                size: 14,
                color: AppColors.soilDark,
              ),
              const SizedBox(width: 6),
              Text(
                'Cash on hand: \$${debtor.money}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.soilDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (controller.isCurrentActorBot)
            const Text(
              'Bot is resolving debt...',
              style: TextStyle(
                color: AppColors.mutedText,
                fontWeight: FontWeight.w700,
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                FilledButton(
                  onPressed: canPay
                      ? () => controller.dispatch(const PayDebt())
                      : null,
                  child: Text('Pay \$${debt.amount}'),
                ),
                  for (final lot in debtor.storage)
                    OutlinedButton(
                      onPressed: () => controller.dispatch(
                        EmergencySellCrop(lot.cropId, 1),
                      ),
                      child: Text(
                        'Distress Sell 1 ${controller.config.cropsById[lot.cropId]!.name}',
                      ),
                    ),
                  for (final (def, tileState) in upgradeCandidates)
                    OutlinedButton(
                      onPressed: () {
                        final upgrade = tileState.upgrades
                                .contains(UpgradeType.conservatory)
                            ? UpgradeType.conservatory
                            : (tileState.upgrades
                                    .contains(UpgradeType.greenhouse)
                                ? UpgradeType.greenhouse
                                : (tileState.upgrades
                                        .contains(UpgradeType.irrigation)
                                    ? UpgradeType.irrigation
                                    : UpgradeType.soil));
                        controller.dispatch(SellUpgrade(def.index, upgrade));
                      },
                      child: Text('Sell upgrade on ${def.name}'),
                    ),
                  for (final (def, _) in mortgagedCandidates)
                    OutlinedButton(
                      onPressed: () =>
                          controller.dispatch(MortgageTile(def.index)),
                      child: Text(
                        'Mortgage ${def.name} (+\$${(def.price ?? 0) ~/ 2})',
                      ),
                    ),
                  if (!canPay)
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.dangerRed,
                      ),
                      onPressed: () =>
                          controller.dispatch(const DeclareBankruptcy()),
                      child: const Text('Declare Bankruptcy'),
                    ),
                ],
              ),
        ],
      ),
    );
  }
}

class TradeOfferPanel extends StatelessWidget {
  final GameController controller;

  const TradeOfferPanel({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final trade = controller.state.pendingTrade!;
    final from = controller.playerById(trade.fromPlayerId);
    final to = controller.playerById(trade.toPlayerId);

    String describeTiles(List<int> indices) => indices.isEmpty
        ? 'none'
        : indices.map((i) => controller.config.tiles[i].name).join(', ');

    return ParchmentGameCard(
      padding: const EdgeInsets.all(12),
      fillColor: const Color(0xFFEAF4FC),
      borderColor: AppColors.skyBlue,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PlayerTokenIcon(
                token: from.token,
                size: 16,
                color: AppColors.soilDark,
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 5),
                child: Icon(Icons.swap_horiz_rounded,
                    size: 16, color: AppColors.skyBlue),
              ),
              PlayerTokenIcon(
                token: to.token,
                size: 16,
                color: AppColors.soilDark,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'Trade Offer: ${from.name} → ${to.name}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: AppColors.soilDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${from.name} offers: \$${trade.offerMoney}, cards: ${trade.offerGetOutCards}, tiles: ${describeTiles(trade.offerTileIndices)}',
            style: const TextStyle(fontSize: 12.5, color: AppColors.soilDark),
          ),
          Text(
            '${from.name} wants: \$${trade.requestMoney}, cards: ${trade.requestGetOutCards}, tiles: ${describeTiles(trade.requestTileIndices)}',
            style: const TextStyle(fontSize: 12.5, color: AppColors.soilDark),
          ),
          const SizedBox(height: 8),
          if (controller.isCurrentActorBot)
            const Text(
              'Bot is reviewing the offer...',
              style: TextStyle(
                color: AppColors.mutedText,
                fontWeight: FontWeight.w700,
              ),
            )
          else
            Row(
              children: [
                FilledButton(
                  onPressed: () => controller.dispatch(AcceptTrade(to.id)),
                  child: const Text('Accept'),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () => controller.dispatch(RejectTrade(to.id)),
                  child: const Text('Reject'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class GameOverCard extends StatelessWidget {
  final GameController controller;
  final VoidCallback onPlayAgain;

  const GameOverCard({
    super.key,
    required this.controller,
    required this.onPlayAgain,
  });

  @override
  Widget build(BuildContext context) {
    final outcome = controller.state.outcome!;
    final winner = outcome.winnerPlayerId != null
        ? controller.playerById(outcome.winnerPlayerId!)
        : null;
    final isWin = outcome.coopWon || winner != null;
    final title = outcome.coopWon
        ? 'Co-op Victory!'
        : (winner != null ? '${winner.name} Wins!' : 'Co-op Defeat');

    return ParchmentGameCard(
      padding: const EdgeInsets.all(14),
      fillColor: isWin ? const Color(0xFFE9F7EC) : const Color(0xFFFFECE9),
      borderColor: isWin ? AppColors.leafGreen : AppColors.dangerRed,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (winner != null)
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: AppColors.leafGreen.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.leafGreen),
                  ),
                  child: PlayerTokenIcon(
                    token: winner.token,
                    size: 24,
                    color: AppColors.soilDark,
                  ),
                )
              else
                Icon(
                  isWin
                      ? Icons.emoji_events_rounded
                      : Icons.thunderstorm_rounded,
                  color: isWin ? AppColors.harvestGold : AppColors.dangerRed,
                  size: 28,
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                    color: AppColors.soilDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Reason: ${outcome.reason} • Year ${controller.state.year}, Round ${controller.state.roundNumber} • Seed ${controller.state.seed}',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.soilDark,
            ),
          ),
          const SizedBox(height: 12),
          TactileGameButton(
            label: 'Back to Lobby',
            icon: Icons.replay_rounded,
            onPressed: onPlayAgain,
          ),
        ],
      ),
    );
  }
}

Future<void> showTradeBuilderDialog(
  BuildContext context,
  GameController controller,
) async {
  final from = controller.currentPlayer;
  final others = controller.state.players
      .where((p) => p.id != from.id && p.role == PlayerRole.active)
      .toList();
  if (others.isEmpty) return;

  var targetId = others.first.id;
  final selectedOffer = <int>{};
  final selectedRequest = <int>{};
  var offerCash = 0;
  var requestCash = 0;

  await showDialog<void>(
    context: context,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setLocal) {
          final target = controller.playerById(targetId);
          final myTradeable = [
            for (var i = 0; i < controller.config.tiles.length; i++)
              if (controller.state.tiles[i].ownerId == from.id &&
                  controller.state.tiles[i].upgrades.isEmpty)
                controller.config.tiles[i],
          ];
          final theirTradeable = [
            for (var i = 0; i < controller.config.tiles.length; i++)
              if (controller.state.tiles[i].ownerId == target.id &&
                  controller.state.tiles[i].upgrades.isEmpty)
                controller.config.tiles[i],
          ];

          return AlertDialog(
            backgroundColor: AppColors.parchment,
            title: const Text(
              'Propose Trade',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                color: AppColors.soilDark,
              ),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: targetId,
                    decoration: const InputDecoration(labelText: 'Trade with'),
                    items: [
                      for (final o in others)
                        DropdownMenuItem(
                          value: o.id,
                          child: Row(
                            children: [
                              PlayerTokenIcon(
                                token: o.token,
                                size: 15,
                                color: AppColors.soilDark,
                              ),
                              const SizedBox(width: 7),
                              Text('${o.name} (\$${o.money})'),
                            ],
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) {
                        setLocal(() {
                          targetId = v;
                          selectedRequest.clear();
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  Text('You offer cash: \$$offerCash'),
                  Slider(
                    value: offerCash.toDouble(),
                    max: from.money.toDouble(),
                    divisions: from.money > 0 ? 10 : 1,
                    onChanged: (v) => setLocal(() => offerCash = v.round()),
                  ),
                  if (myTradeable.isNotEmpty) ...[
                    const Text('Your un-upgraded tiles:'),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final t in myTradeable)
                          FilterChip(
                            label: Text(t.name),
                            selected: selectedOffer.contains(t.index),
                            onSelected: (sel) => setLocal(() {
                              if (sel) {
                                selectedOffer.add(t.index);
                              } else {
                                selectedOffer.remove(t.index);
                              }
                            }),
                          ),
                      ],
                    ),
                  ],
                  const Divider(),
                  Text('${target.name} gives cash: \$$requestCash'),
                  Slider(
                    value: requestCash.toDouble(),
                    max: target.money.toDouble(),
                    divisions: target.money > 0 ? 10 : 1,
                    onChanged: (v) => setLocal(() => requestCash = v.round()),
                  ),
                  if (theirTradeable.isNotEmpty) ...[
                    Text('${target.name}\'s un-upgraded tiles:'),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final t in theirTradeable)
                          FilterChip(
                            label: Text(t.name),
                            selected: selectedRequest.contains(t.index),
                            onSelected: (sel) => setLocal(() {
                              if (sel) {
                                selectedRequest.add(t.index);
                              } else {
                                selectedRequest.remove(t.index);
                              }
                            }),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  controller.dispatch(
                    OfferTrade(
                      toPlayerId: targetId,
                      offerTileIndices: selectedOffer.toList(),
                      requestTileIndices: selectedRequest.toList(),
                      offerMoney: offerCash,
                      requestMoney: requestCash,
                    ),
                  );
                },
                child: const Text('Send Offer'),
              ),
            ],
          );
        },
      );
    },
  );
}
