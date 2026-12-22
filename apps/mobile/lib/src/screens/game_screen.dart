import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';

import '../game_controller.dart';
import '../theme.dart';
import '../widgets/board_track_view.dart';
import '../widgets/mini_map.dart';
import '../widgets/property_card.dart';
import '../widgets/turn_modals.dart';
import 'farm_screen.dart';
import 'market_screen.dart';

class GameScreen extends StatefulWidget {
  final GameController controller;
  final bool ownsController;

  const GameScreen({
    super.key,
    required this.controller,
    this.ownsController = true,
  });

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  int _tabIndex = 0;
  int? _inspectedTile;

  @override
  void initState() {
    super.initState();
    widget.controller.startBotsIfNeeded();
  }

  @override
  void dispose() {
    if (widget.ownsController) {
      widget.controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final state = ctrl.state;
        final config = ctrl.config;

        return Scaffold(
          appBar: AppBar(
            title: Text(
              state.mode == GameMode.coop
                  ? 'Seasons • Co-op'
                  : 'Seasons • Competitive',
            ),
            actions: [
              IconButton(
                tooltip: 'Activity Log',
                icon: const Icon(Icons.history_rounded),
                onPressed: () => _showLogSheet(context, ctrl),
              ),
              IconButton(
                tooltip: 'Lobby',
                icon: const Icon(Icons.exit_to_app_rounded),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          body: Column(
            children: [
              _SeasonBanner(controller: ctrl),
              if (ctrl.lastError != null)
                MaterialBanner(
                  backgroundColor: const Color(0xFFFFECE9),
                  content: Text(
                    ctrl.lastError!,
                    style: const TextStyle(color: AppColors.dangerRed),
                  ),
                  actions: [
                    TextButton(
                      onPressed: ctrl.clearError,
                      child: const Text('Dismiss'),
                    ),
                  ],
                ),
              Expanded(
                child: IndexedStack(
                  index: _tabIndex,
                  children: [
                    _buildBoardTab(context, ctrl, state, config),
                    FarmScreen(controller: ctrl),
                    MarketScreen(controller: ctrl),
                  ],
                ),
              ),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tabIndex,
            onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.map_rounded),
                label: 'Board',
              ),
              NavigationDestination(
                icon: Icon(Icons.agriculture_rounded),
                label: 'My Farm',
              ),
              NavigationDestination(
                icon: Icon(Icons.storefront_rounded),
                label: 'Market',
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBoardTab(
    BuildContext context,
    GameController ctrl,
    GameState state,
    GameConfig config,
  ) {
    final inspectedIdx = _inspectedTile ?? ctrl.currentPlayer.position;
    final inspectedDef = config.tiles[inspectedIdx];
    final inspectedState = state.tiles[inspectedIdx];

    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _PlayerStrip(controller: ctrl),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 132,
                child: BoardMiniMap(
                  controller: ctrl,
                  selectedTileIndex: inspectedIdx,
                  onTileTap: (idx) => setState(() => _inspectedTile = idx),
                ),
              ),
            ],
          ),
        ),
        BoardTrackView(
          controller: ctrl,
          selectedTileIndex: inspectedIdx,
          onTileTap: (idx) => setState(() => _inspectedTile = idx),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: _ActionDock(
            controller: ctrl,
            onPlayAgain: () => Navigator.of(context).pop(),
            onOpenMarket: () => setState(() => _tabIndex = 2),
          ),
        ),
        if (state.lastDisasterCardId != null || state.lastEventCardId != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: _LatestCardReveal(controller: ctrl),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Card(
            child: ListTile(
              dense: true,
              leading: Icon(
                tileIcon(inspectedDef.type),
                color: AppColors.regionColor(inspectedDef.region),
              ),
              title: Text(
                '#${inspectedDef.index} ${inspectedDef.name} (${tileTypeLabel(inspectedDef.type)})',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                [
                  if (inspectedDef.price != null) 'Price \$${inspectedDef.price}',
                  if (inspectedDef.fee != null) 'Toll \$${inspectedDef.fee}',
                  if (inspectedState.ownerId != null)
                    'Owner: ${ctrl.playerById(inspectedState.ownerId!).name}'
                  else if (inspectedDef.isOwnable)
                    'Unowned',
                ].join(' • '),
              ),
              trailing: inspectedDef.isOwnable
                  ? OutlinedButton(
                      onPressed: () =>
                          showPropertyDeedDialog(context, ctrl, inspectedDef.index),
                      child: const Text('Deed Card'),
                    )
                  : null,
            ),
          ),
        ),
      ],
    );
  }

  void _showLogSheet(BuildContext context, GameController ctrl) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: ctrl.log.length,
        itemBuilder: (_, i) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(
            ctrl.log[i],
            style: const TextStyle(fontSize: 13),
          ),
        ),
      ),
    );
  }
}

class _SeasonBanner extends StatelessWidget {
  final GameController controller;

  const _SeasonBanner({required this.controller});

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final rules = controller.config.rules;
    final sColor = seasonColor(state.season);
    final combinedCash =
        state.players.fold<int>(0, (sum, p) => sum + p.money);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: sColor.withValues(alpha: 0.14),
        border: Border(bottom: BorderSide(color: sColor.withValues(alpha: 0.35))),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: sColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${seasonLabel(state.season)} • Year ${state.year}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Round ${state.roundNumber}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                  color: AppColors.soilDark,
                ),
              ),
              const Spacer(),
              Text(
                'Turn: ${controller.currentPlayer.name}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12.5,
                  color: AppColors.soilDark,
                ),
              ),
            ],
          ),
          if (state.mode == GameMode.coop) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  'Co-op Wealth: \$$combinedCash / \$${rules.coopWealthTarget}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: LinearProgressIndicator(
                    value: (combinedCash / rules.coopWealthTarget)
                        .clamp(0.0, 1.0),
                    color: AppColors.leafGreen,
                    backgroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PlayerStrip extends StatelessWidget {
  final GameController controller;

  const _PlayerStrip({required this.controller});

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final lapsRequired = controller.config.rules.lapsBeforeBuy;

    return Column(
      children: [
        for (var i = 0; i < state.players.length; i++)
          Builder(
            builder: (context) {
              final p = state.players[i];
              final isCurrent = p.id == state.currentPlayerId;
              final pColor = AppColors.playerColor(i);
              return Container(
                margin: const EdgeInsets.only(bottom: 5),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: isCurrent
                      ? pColor.withValues(alpha: 0.14)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isCurrent ? pColor : Colors.grey.shade300,
                    width: isCurrent ? 1.6 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 6,
                      backgroundColor: p.role == PlayerRole.weather
                          ? Colors.grey
                          : pColor,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        p.role == PlayerRole.weather
                            ? '${p.name} (Weather)'
                            : '${p.name}${p.inCustomsHold ? ' [Hold]' : ''}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    if (p.role == PlayerRole.active) ...[
                      Text(
                        'Laps ${p.startPassCount}/$lapsRequired',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.mutedText,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '\$${p.money}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 13,
                          color: AppColors.soilDark,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}

class _ActionDock extends StatelessWidget {
  final GameController controller;
  final VoidCallback onPlayAgain;
  final VoidCallback onOpenMarket;

  const _ActionDock({
    required this.controller,
    required this.onPlayAgain,
    required this.onOpenMarket,
  });

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final config = controller.config;
    final player = controller.currentPlayer;

    if (state.phase == TurnPhase.gameOver && state.outcome != null) {
      return GameOverCard(controller: controller, onPlayAgain: onPlayAgain);
    }
    if (state.phase == TurnPhase.auction && state.auction != null) {
      return AuctionPanel(controller: controller);
    }
    if (state.phase == TurnPhase.resolvingDebt && state.pendingDebt != null) {
      return DebtResolutionPanel(controller: controller);
    }
    if (state.phase == TurnPhase.awaitingTradeResponse &&
        state.pendingTrade != null) {
      return TradeOfferPanel(controller: controller);
    }
    if (controller.isCurrentActorBot) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 10),
              Text('${controller.playerById(controller.actingPlayerId).name} (Bot) is thinking...'),
            ],
          ),
        ),
      );
    }

    final landedDef = config.tiles[player.position];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (state.phase == TurnPhase.weatherTurn)
              FilledButton.icon(
                onPressed: () =>
                    controller.dispatch(const TriggerWeatherDisaster()),
                icon: const Icon(Icons.thunderstorm_rounded),
                label: const Text('Draw Weather Disaster'),
              ),
            if (state.phase == TurnPhase.awaitingRoll) ...[
              FilledButton.icon(
                onPressed: () => controller.dispatch(const RollDice()),
                icon: const Icon(Icons.casino_rounded),
                label: Text(
                  player.inCustomsHold
                      ? 'Roll for Doubles (${player.customsHoldTries}/3)'
                      : 'Roll 2d6',
                ),
              ),
              if (player.inCustomsHold)
                OutlinedButton(
                  onPressed: player.money >= config.rules.customsHoldFee
                      ? () => controller.dispatch(const PayCustomsHoldFee())
                      : null,
                  child: Text('Pay Fee (\$${config.rules.customsHoldFee})'),
                ),
              if (player.inCustomsHold && player.getOutCards > 0)
                OutlinedButton(
                  onPressed: () => controller.dispatch(const UseGetOutCard()),
                  child: Text('Use Pass (${player.getOutCards})'),
                ),
            ],
            if (state.phase == TurnPhase.awaitingBuyDecision) ...[
              FilledButton.icon(
                onPressed: player.money >= (landedDef.price ?? 0)
                    ? () => controller.dispatch(BuyTile(player.position))
                    : null,
                icon: const Icon(Icons.shopping_bag_rounded),
                label: Text('Buy ${landedDef.name} (\$${landedDef.price ?? 0})'),
              ),
              OutlinedButton(
                onPressed: () => controller.dispatch(const DeclineBuy()),
                child: const Text('Decline → Auction'),
              ),
              TextButton.icon(
                onPressed: () =>
                    showPropertyDeedDialog(context, controller, player.position),
                icon: const Icon(Icons.badge_rounded, size: 18),
                label: const Text('Deed Card'),
              ),
            ],
            if (state.phase == TurnPhase.postRoll) ...[
              if (state.canRollAgain)
                FilledButton.icon(
                  onPressed: () => controller.dispatch(const RollDice()),
                  icon: const Icon(Icons.casino_rounded),
                  label: const Text('Roll Doubles Again'),
                )
              else
                FilledButton.icon(
                  onPressed: () => controller.dispatch(const EndTurn()),
                  icon: const Icon(Icons.skip_next_rounded),
                  label: const Text('End Turn'),
                ),
              if (landedDef.type == TileType.marketStall &&
                  player.storage.isNotEmpty)
                FilledButton.tonalIcon(
                  onPressed: onOpenMarket,
                  icon: const Icon(Icons.storefront_rounded),
                  label: const Text('Sell Crops Here'),
                ),
            ],
            if (state.phase == TurnPhase.awaitingRoll ||
                state.phase == TurnPhase.postRoll)
              OutlinedButton.icon(
                onPressed: () => showTradeBuilderDialog(context, controller),
                icon: const Icon(Icons.swap_horiz_rounded),
                label: const Text('Trade'),
              ),
          ],
        ),
      ),
    );
  }
}

class _LatestCardReveal extends StatelessWidget {
  final GameController controller;

  const _LatestCardReveal({required this.controller});

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final config = controller.config;
    final eventCard = state.lastEventCardId != null
        ? config.eventCardsById[state.lastEventCardId!]
        : null;
    final disasterCard = state.lastDisasterCardId != null
        ? config.disasterCardsById[state.lastDisasterCardId!]
        : null;

    return Column(
      children: [
        if (eventCard != null)
          Card(
            color: const Color(0xFFF3F8FF),
            child: ListTile(
              dense: true,
              leading: const Icon(Icons.style_rounded, color: AppColors.skyBlue),
              title: Text(
                'Latest Event: ${eventCard.name}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(eventCard.description),
            ),
          ),
        if (disasterCard != null)
          Card(
            color: const Color(0xFFFFF3EE),
            child: ListTile(
              dense: true,
              leading: const Icon(Icons.thunderstorm_rounded,
                  color: AppColors.terracotta),
              title: Text(
                'Latest Disaster: ${disasterCard.name}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                '${disasterCard.effectKind.name} • Base severity ${disasterCard.severity}',
              ),
            ),
          ),
      ],
    );
  }
}
