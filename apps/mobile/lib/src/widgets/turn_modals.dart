import 'dart:async';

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

class DebtResolutionPanel extends StatefulWidget {
  final GameController controller;
  final int timeoutSeconds;

  const DebtResolutionPanel({
    super.key,
    required this.controller,
    this.timeoutSeconds = 45,
  });

  @override
  State<DebtResolutionPanel> createState() => _DebtResolutionPanelState();
}

class _DebtResolutionPanelState extends State<DebtResolutionPanel> {
  Timer? _countdownTimer;
  late int _secondsRemaining;
  String? _trackedDebtKey;
  bool _dialogOpen = false;

  @override
  void initState() {
    super.initState();
    _resetTimerIfNeeded(initial: true);
  }

  @override
  void didUpdateWidget(covariant DebtResolutionPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    _resetTimerIfNeeded(initial: false);
  }

  void _resetTimerIfNeeded({required bool initial}) {
    final debt = widget.controller.state.pendingDebt;
    final key = debt == null
        ? null
        : '${debt.debtorId}:${debt.amount}:${debt.reason}:${widget.controller.actionHistory.length}';
    if (key != _trackedDebtKey || initial) {
      _trackedDebtKey = key;
      _secondsRemaining = widget.timeoutSeconds;
      _startTimer();
    }
  }

  void _startTimer() {
    _countdownTimer?.cancel();
    if (widget.timeoutSeconds <= 0) return;
    if (widget.controller.isCurrentActorBot ||
        widget.controller.isWaitingForRemotePlayer) {
      return;
    }
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_dialogOpen) return;
      if (_secondsRemaining <= 1) {
        timer.cancel();
        setState(() => _secondsRemaining = 0);
        widget.controller.dispatch(const AutoResolveDebt());
      } else {
        setState(() => _secondsRemaining--);
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _openCase3Selector(BuildContext context) async {
    _dialogOpen = true;
    await showCase3PropertySaleDialog(context, widget.controller);
    _dialogOpen = false;
  }

  Future<void> _openBankruptcyConfirm(BuildContext context) async {
    _dialogOpen = true;
    await showBankruptcyConfirmationDialog(context, widget.controller);
    _dialogOpen = false;
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final debt = controller.state.pendingDebt;
    if (debt == null) return const SizedBox.shrink();
    final debtor = controller.playerById(debt.debtorId);
    final creditorName = debt.creditorId != null
        ? controller.playerById(debt.creditorId!).name
        : 'Bank';
    final canPay = debtor.money >= debt.amount;
    final canPayViaPropertySale =
        controller.canResolveByPropertySales(debtor.id, debt.amount);
    final canAvoidBankrupt =
        controller.canAvoidBankruptcy(debtor.id, debt.amount);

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

    final bankSellableCount = [
      for (var i = 0; i < controller.config.tiles.length; i++)
        if (controller.state.tiles[i].ownerId == debtor.id &&
            controller.tileBankSaleProceedsFor(i) > 0)
          i,
    ].length;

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
              if (!controller.isCurrentActorBot &&
                  !controller.isWaitingForRemotePlayer &&
                  widget.timeoutSeconds > 0)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: _secondsRemaining <= 10
                        ? AppColors.dangerRed
                        : AppColors.soilDark.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Auto in ${_secondsRemaining}s',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: _secondsRemaining <= 10
                          ? Colors.white
                          : AppColors.soilDark,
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
                'Cash on hand: \$${debtor.money} • Need: \$${debt.amount}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.soilDark,
                ),
              ),
            ],
          ),
          if (!canPay && canAvoidBankrupt) ...[
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8E1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.harvestGold),
              ),
              child: Text(
                canPayViaPropertySale
                    ? 'You can stay solvent! Raise cash or choose properties to sell to the bank (50% price) to cover \$${debt.amount}.'
                    : 'Your crops, upgrades, and properties still cover this debt. Liquidate Step 1 assets or sell properties to avoid bankruptcy.',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.soilDark,
                ),
              ),
            ),
          ],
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
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FilledButton(
                      onPressed: canPay
                          ? () => controller.dispatch(const PayDebt())
                          : null,
                      child: Text('Pay \$${debt.amount}'),
                    ),
                    if (!canPay)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          'Need \$${debt.amount - debtor.money} more to pay',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.terracotta,
                          ),
                        ),
                      ),
                  ],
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
                    onPressed: canSellUpgradeEvenly(
                      controller.state,
                      controller.config,
                      def.index,
                    )
                        ? () {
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
                          }
                        : null,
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
                if (!canPay && bankSellableCount > 0)
                  FilledButton.tonalIcon(
                    onPressed: () => _openCase3Selector(context),
                    icon: const Icon(Icons.storefront_rounded, size: 17),
                    label: Text(
                      canPayViaPropertySale
                          ? 'Choose Properties to Sell ($bankSellableCount)'
                          : 'Sell Properties to Bank ($bankSellableCount)',
                    ),
                  ),
                if (!canPay)
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.dangerRed,
                        ),
                        onPressed: canAvoidBankrupt
                            ? null
                            : () => _openBankruptcyConfirm(context),
                        child: Text(
                          controller.state.mode == GameMode.coop
                              ? 'Fail Debt (Co-op Loss)'
                              : 'Declare Bankruptcy...',
                        ),
                      ),
                      if (canAvoidBankrupt)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            canPayViaPropertySale
                                ? 'Can stay solvent by selling a property (Case 3)'
                                : 'Can raise cash from crops, upgrades, or mortgages',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.terracotta,
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Interactive Case 3 modal letting the debtor choose which properties to sell
/// to the bank (only as many as needed to cover the debt).
Future<void> showCase3PropertySaleDialog(
  BuildContext context,
  GameController controller,
) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => _Case3PropertySaleDialog(controller: controller),
  );
}

class _Case3PropertySaleDialog extends StatefulWidget {
  final GameController controller;

  const _Case3PropertySaleDialog({required this.controller});

  @override
  State<_Case3PropertySaleDialog> createState() =>
      _Case3PropertySaleDialogState();
}

class _Case3PropertySaleDialogState extends State<_Case3PropertySaleDialog> {
  final Set<int> _selected = <int>{};

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final debt = ctrl.state.pendingDebt!;
    final debtor = ctrl.playerById(debt.debtorId);

    final owned = [
      for (var i = 0; i < ctrl.config.tiles.length; i++)
        if (ctrl.state.tiles[i].ownerId == debtor.id)
          (
            def: ctrl.config.tiles[i],
            tile: ctrl.state.tiles[i],
            proceeds: ctrl.tileBankSaleProceedsFor(i),
          ),
    ]..sort((a, b) {
        final byVal = a.proceeds.compareTo(b.proceeds);
        return byVal != 0 ? byVal : a.def.index.compareTo(b.def.index);
      });

    var selectedCash = 0;
    for (final idx in _selected) {
      selectedCash += ctrl.tileBankSaleProceedsFor(idx);
    }
    final projectedCash = debtor.money + selectedCash;
    final coversDebt = projectedCash >= debt.amount;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: ParchmentGameCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.account_balance_rounded,
                      color: AppColors.woodMedium),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Sell Properties to Bank (Case 3)',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: AppColors.soilDark,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              Text(
                'Cash: \$${debtor.money} • Selected sales: +\$$selectedCash '
                '• Projected: \$$projectedCash / \$${debt.amount} owed',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12.5,
                  color: coversDebt ? AppColors.leafGreen : AppColors.dangerRed,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Select only as many properties as needed. Upgrades and planted crops on sold tiles are cleared and tiles return unowned.',
                style: TextStyle(fontSize: 11.5, color: AppColors.mutedText),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: Material(
                    type: MaterialType.transparency,
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: owned.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 6),
                      itemBuilder: (_, idx) {
                        final item = owned[idx];
                        final isSelected = _selected.contains(item.def.index);
                        final canPickMore = !coversDebt || isSelected;
                        final disabled = item.proceeds <= 0 || !canPickMore;
                        return CheckboxListTile(
                          dense: true,
                          value: isSelected,
                          onChanged: disabled
                              ? null
                              : (checked) {
                                  setState(() {
                                    if (checked == true) {
                                      _selected.add(item.def.index);
                                    } else {
                                      _selected.remove(item.def.index);
                                    }
                                  });
                                },
                          title: Text(
                            '${item.def.name} (+\$${item.proceeds})',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                          subtitle: Text(
                            item.proceeds <= 0
                                ? 'Mortgaged (\$0 net bank value)'
                                : (item.tile.upgrades.isNotEmpty
                                    ? 'Has upgrades — will be cleared on sale'
                                    : 'Bank price = 50% of \$${item.def.price ?? 0}'),
                            style: const TextStyle(fontSize: 11),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () {
                      final autoPick = autoSelectPropertiesForDebt(
                        ctrl.state,
                        ctrl.config,
                        debtor.id,
                        debt.amount,
                      );
                      setState(() {
                        _selected
                          ..clear()
                          ..addAll(autoPick);
                      });
                    },
                    child: const Text('Auto-Pick Lowest'),
                  ),
                  FilledButton(
                    onPressed: _selected.isEmpty
                        ? null
                        : () {
                            final ordered = _selected.toList()
                              ..sort((a, b) => ctrl
                                  .tileBankSaleProceedsFor(a)
                                  .compareTo(ctrl.tileBankSaleProceedsFor(b)));
                            for (final tileIdx in ordered) {
                              if (ctrl.playerById(debtor.id).money >=
                                  debt.amount) {
                                break;
                              }
                              ctrl.dispatch(SellPropertyToBank(tileIdx));
                            }
                            if (ctrl.state.phase == TurnPhase.resolvingDebt &&
                                ctrl.playerById(debtor.id).money >=
                                    debt.amount) {
                              ctrl.dispatch(const PayDebt());
                            }
                            Navigator.of(context).pop();
                          },
                    child: Text(
                      coversDebt ? 'Sell & Pay \$${debt.amount}' : 'Sell Selected',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Confirmation dialog before bankruptcy (Cases 4 & 5) listing every exact asset lost.
Future<void> showBankruptcyConfirmationDialog(
  BuildContext context,
  GameController controller,
) {
  final state = controller.state;
  final debt = state.pendingDebt!;
  final debtor = controller.playerById(debt.debtorId);
  final creditorName = debt.creditorId != null
      ? controller.playerById(debt.creditorId!).name
      : null;
  final isCoop = state.mode == GameMode.coop;

  final ownedTiles = [
    for (var i = 0; i < controller.config.tiles.length; i++)
      if (state.tiles[i].ownerId == debtor.id)
        (def: controller.config.tiles[i], tile: state.tiles[i]),
  ];

  return showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: ParchmentGameCard(
          padding: const EdgeInsets.all(16),
          fillColor: const Color(0xFFFFF2F0),
          borderColor: AppColors.dangerRed,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.gavel_rounded, color: AppColors.dangerRed),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isCoop
                          ? 'Confirm Co-op Debt Defeat'
                          : (creditorName != null
                              ? 'Confirm Bankruptcy to $creditorName (Case 4)'
                              : 'Confirm Bankruptcy to Bank (Case 5)'),
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15.5,
                        color: AppColors.dangerRed,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                isCoop
                    ? 'Failing to pay \$${debt.amount} loses the Co-op match for everyone.'
                    : (creditorName != null
                        ? '$creditorName takes all of your properties, upgrades, mortgages, cash, and Clearance Passes. Your crops return to the Bank and you become Weather.'
                        : 'All properties return to the Bank unowned (upgrades and mortgages cleared), your crops return to the Bank, and you become Weather.'),
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.soilDark,
                ),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 240),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '• Cash lost: \$${debtor.money}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        Text(
                          '• Clearance Passes lost: ${debtor.getOutCards}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '• Properties (${ownedTiles.length}):',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (ownedTiles.isEmpty)
                          const Text('  None', style: TextStyle(fontSize: 11.5))
                        else
                          for (final item in ownedTiles)
                            Text(
                              '  - ${item.def.name}'
                              '${item.tile.isMortgaged ? ' [Mortgaged]' : ''}'
                              '${item.tile.upgrades.isNotEmpty ? ' [Upgrades: ${item.tile.upgrades.map((u) => u.name).join(', ')}]' : ''}',
                              style: const TextStyle(fontSize: 11.5),
                            ),
                        const SizedBox(height: 4),
                        Text(
                          '• Stored crops to Bank (${debtor.storage.length} lots): '
                          '${debtor.storage.isEmpty ? 'None' : debtor.storage.map((l) => '${l.batches}x ${controller.config.cropsById[l.cropId]?.name ?? l.cropId}').join(', ')}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        Text(
                          '• Growing planted crops lost (${debtor.plantings.length}): '
                          '${debtor.plantings.isEmpty ? 'None' : debtor.plantings.map((p) => '${controller.config.cropsById[p.cropId]?.name ?? p.cropId} @ ${controller.config.tiles[p.tileIndex].name}').join(', ')}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                alignment: WrapAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('Go Back'),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.dangerRed,
                    ),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      controller.dispatch(const DeclareBankruptcy());
                    },
                    child: Text(
                      isCoop ? 'Confirm Co-op Loss' : 'Confirm Bankruptcy',
                    ),
                  ),
                ],
              ),
              ],
            ),
          ),
        ),
      ),
  );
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
