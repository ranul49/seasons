import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';

import '../game_controller.dart';
import '../theme.dart';
import '../widgets/animated_dice.dart';
import '../widgets/board_track_view.dart';
import '../widgets/cartoon_chrome.dart';
import '../widgets/game_icons.dart';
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
            destinations: [
              NavigationDestination(
                icon: GameTileIcon(
                  type: TileType.start,
                  size: 22,
                  color: _tabIndex == 0
                      ? AppColors.leafGreen
                      : AppColors.soilDark,
                ),
                label: 'Board',
              ),
              NavigationDestination(
                icon: GameTileIcon(
                  type: TileType.farm,
                  size: 22,
                  color: _tabIndex == 1
                      ? AppColors.leafGreen
                      : AppColors.soilDark,
                ),
                label: 'My Farm',
              ),
              NavigationDestination(
                icon: GameTileIcon(
                  type: TileType.marketStall,
                  size: 22,
                  color: _tabIndex == 2
                      ? AppColors.leafGreen
                      : AppColors.soilDark,
                ),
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

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
            child: _PlayerStrip(controller: ctrl),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: BoardMiniMap(
                  controller: ctrl,
                  selectedTileIndex: inspectedIdx,
                  onTileTap: (idx) => _handleTileTap(context, ctrl, idx),
                  onDeckTap: (deckId) => _showDeckDialog(context, ctrl, deckId),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: _ActionDock(
              controller: ctrl,
              onPlayAgain: () => Navigator.of(context).pop(),
              onOpenMarket: () => setState(() => _tabIndex = 2),
            ),
          ),
          if (state.lastDisasterCardId != null || state.lastEventCardId != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
              child: _LatestCardReveal(controller: ctrl),
            ),
          const SizedBox(height: 8),
          BoardTrackView(
            controller: ctrl,
            selectedTileIndex: inspectedIdx,
            onTileTap: (idx) => _handleTileTap(context, ctrl, idx),
          ),
        ],
      ),
    );
  }

  void _handleTileTap(
    BuildContext context,
    GameController ctrl,
    int index,
  ) {
    setState(() => _inspectedTile = index);
    final def = ctrl.config.tiles[index];
    if (def.isOwnable) {
      showPropertyDeedDialog(context, ctrl, index);
      return;
    }

    final rules = ctrl.config.rules;
    final detail = switch (def.type) {
      TileType.start =>
        'Pass or land here to collect \$${rules.startPayout}. Buying unlocks after ${rules.lapsBeforeBuy} passes.',
      TileType.event =>
        'Draw the top card from the ${ctrl.deckDisplayName(def.deckId ?? 'default')} stack.',
      TileType.levy =>
        'Pay \$${rules.levyPerFarm} per owned farm plus \$${rules.levyPerUpgrade} per farm upgrade.',
      TileType.customsHold =>
        'Held players can exit by paying \$${rules.customsHoldFee}, using a pass, or rolling doubles (up to 3 tries).',
      TileType.goToCustomsHold =>
        'Move directly to Customs Hold without collecting Start payout.',
      TileType.fallow => 'Safe rest tile. No toll or fee.',
      _ => tileTypeLabel(def.type),
    };

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(tileIcon(def.type), color: AppColors.soilDark),
            const SizedBox(width: 8),
            Expanded(child: Text(def.name)),
          ],
        ),
        content: Text(detail),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showDeckDialog(
    BuildContext context,
    GameController ctrl,
    String deckId,
  ) {
    final title = ctrl.deckDisplayName(deckId);
    final remaining = ctrl.deckRemainingCount(deckId);
    final discardCount = (ctrl.state.eventDiscards[deckId] ?? const []).length;
    final cards = ctrl.config.eventCardsById.values
        .where((c) => c.deck == deckId)
        .toList();

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$title Card Stack'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$remaining in stack • $discardCount in discard',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.mutedText,
                ),
              ),
              const SizedBox(height: 10),
              for (final card in cards)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('• ${card.name}: ${card.description}'),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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

    Widget buildCard(int i) {
      final p = state.players[i];
      final isCurrent = p.id == state.currentPlayerId;
      final isEliminated = p.role == PlayerRole.weather;
      return Container(
        decoration: BoxDecoration(
          color: isCurrent
              ? const Color(0xFF2B6733)
              : const Color(0xFFD6C7AC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isCurrent
                ? AppColors.leafGreen
                : AppColors.soilDark.withValues(alpha: 0.45),
            width: isCurrent ? 1.8 : 1.3,
          ),
        ),
        padding: const EdgeInsets.only(bottom: 2.5),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: isCurrent ? const Color(0xFFEAF7EB) : AppColors.parchment,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      color: isEliminated
                          ? Colors.grey.shade200
                          : Colors.white,
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(
                        color: isCurrent
                            ? AppColors.leafGreen
                            : AppColors.soilDark.withValues(alpha: 0.3),
                      ),
                    ),
                    child: PlayerTokenIcon(
                      token: p.token,
                      size: 13,
                      color: isEliminated
                          ? AppColors.mutedText
                          : AppColors.soilDark,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 11.5,
                        color: AppColors.soilDark,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  Text(
                    p.role == PlayerRole.weather ? 'Weather' : '\$${p.money}',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                      color: p.role == PlayerRole.weather
                          ? AppColors.mutedText
                          : AppColors.soilDark,
                    ),
                  ),
                  const Spacer(),
                  if (p.role == PlayerRole.active)
                    Text(
                      p.inCustomsHold
                          ? 'Hold'
                          : '${p.startPassCount}/$lapsRequired',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: p.inCustomsHold
                            ? AppColors.dangerRed
                            : AppColors.mutedText,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    if (state.players.length <= 3) {
      return Row(
        children: [
          for (var i = 0; i < state.players.length; i++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(
                  right: i == state.players.length - 1 ? 0 : 6,
                ),
                child: buildCard(i),
              ),
            ),
        ],
      );
    }

    return SizedBox(
      height: 64,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: state.players.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, i) => SizedBox(
          width: 126,
          child: buildCard(i),
        ),
      ),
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

    return ParchmentGameCard(
      padding: const EdgeInsets.all(11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (state.phase == TurnPhase.weatherTurn)
            TactileGameButton.amber(
              label: 'Draw Weather Disaster',
              icon: Icons.thunderstorm_rounded,
              minHeight: 46,
              onPressed: () =>
                  controller.dispatch(const TriggerWeatherDisaster()),
            )
          else if (state.phase == TurnPhase.awaitingRoll)
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TactileGameButton(
                    label: player.inCustomsHold
                        ? 'Roll Doubles (${player.customsHoldTries}/3)'
                        : 'Roll 2d6',
                    customIcon:
                        const DiceVectorIcon(size: 18, color: Colors.white),
                    minHeight: 46,
                    onPressed: () => controller.dispatch(const RollDice()),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TactileGameButton.wood(
                    label: 'Trade',
                    icon: Icons.swap_horiz_rounded,
                    minHeight: 46,
                    onPressed: () =>
                        showTradeBuilderDialog(context, controller),
                  ),
                ),
              ],
            )
          else if (state.phase == TurnPhase.awaitingBuyDecision)
            TactileGameButton(
              label: 'Buy ${landedDef.name} (\$${landedDef.price ?? 0})',
              icon: Icons.shopping_bag_rounded,
              minHeight: 46,
              onPressed: player.money >= (landedDef.price ?? 0)
                  ? () => controller.dispatch(BuyTile(player.position))
                  : null,
            )
          else if (state.phase == TurnPhase.postRoll)
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: state.canRollAgain
                      ? TactileGameButton(
                          label: 'Roll Doubles Again',
                          customIcon: const DiceVectorIcon(
                              size: 18, color: Colors.white),
                          minHeight: 46,
                          onPressed: () =>
                              controller.dispatch(const RollDice()),
                        )
                      : TactileGameButton.amber(
                          label: 'End Turn',
                          icon: Icons.skip_next_rounded,
                          minHeight: 46,
                          onPressed: () =>
                              controller.dispatch(const EndTurn()),
                        ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TactileGameButton.wood(
                    label: 'Trade',
                    icon: Icons.swap_horiz_rounded,
                    minHeight: 46,
                    onPressed: () =>
                        showTradeBuilderDialog(context, controller),
                  ),
                ),
              ],
            ),
          if (state.lastRoll != null &&
              (state.phase == TurnPhase.awaitingBuyDecision ||
                  state.phase == TurnPhase.postRoll)) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                AnimatedDicePair(
                  die1: state.lastRoll!.die1,
                  die2: state.lastRoll!.die2,
                  rollTick: controller.rollAnimationTick,
                  dieSize: 26,
                  showOutcomeBadge: true,
                ),
                const Spacer(),
                Text(
                  'At ${landedDef.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.mutedText,
                  ),
                ),
              ],
            ),
          ],
          if ((state.phase == TurnPhase.awaitingRoll && player.inCustomsHold) ||
              state.phase == TurnPhase.awaitingBuyDecision ||
              (state.phase == TurnPhase.postRoll &&
                  landedDef.type == TileType.marketStall &&
                  player.storage.isNotEmpty)) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (state.phase == TurnPhase.awaitingRoll &&
                    player.inCustomsHold)
                  OutlinedButton(
                    onPressed: player.money >= config.rules.customsHoldFee
                        ? () => controller.dispatch(const PayCustomsHoldFee())
                        : null,
                    child: Text('Pay Fee (\$${config.rules.customsHoldFee})'),
                  ),
                if (state.phase == TurnPhase.awaitingRoll &&
                    player.inCustomsHold &&
                    player.getOutCards > 0)
                  OutlinedButton(
                    onPressed: () => controller.dispatch(const UseGetOutCard()),
                    child: Text('Use Pass (${player.getOutCards})'),
                  ),
                if (state.phase == TurnPhase.awaitingBuyDecision) ...[
                  OutlinedButton(
                    onPressed: () => controller.dispatch(const DeclineBuy()),
                    child: const Text('Decline → Auction'),
                  ),
                  TextButton.icon(
                    onPressed: () => showPropertyDeedDialog(
                        context, controller, player.position),
                    icon: const Icon(Icons.badge_rounded, size: 18),
                    label: const Text('Deed Card'),
                  ),
                ],
                if (state.phase == TurnPhase.postRoll &&
                    landedDef.type == TileType.marketStall &&
                    player.storage.isNotEmpty)
                  FilledButton.tonalIcon(
                    onPressed: onOpenMarket,
                    icon: const GameTileIcon(
                      type: TileType.marketStall,
                      size: 18,
                      color: AppColors.soilDark,
                    ),
                    label: const Text('Sell Crops Here'),
                  ),
              ],
            ),
          ],
        ],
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
                '${controller.deckDisplayName(eventCard.deck)}: ${eventCard.name}',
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
