import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';

import '../game_controller.dart';
import '../theme.dart';
import '../widgets/animated_dice.dart';
import '../widgets/board_track_view.dart';
import '../widgets/card_reveal.dart';
import '../widgets/cartoon_chrome.dart';
import '../widgets/game_icons.dart';
import '../widgets/match_overlays.dart';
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
  final Map<String, int> _visualPositions = {};
  Timer? _hopTimer;
  Timer? _cardRevealTimer;
  Timer? _seasonBannerTimer;
  int _seenCardDrawSeq = 0;
  int _lastDiceTick = 0;
  Season? _seenSeason;
  int? _seenYear;
  String? _seasonBannerText;
  DrawnCardRecord? _pendingAutoReveal;

  @override
  void initState() {
    super.initState();
    _syncFromController(initial: true);
    widget.controller.addListener(_onControllerChanged);
    widget.controller.startBotsIfNeeded();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _hopTimer?.cancel();
    _cardRevealTimer?.cancel();
    _seasonBannerTimer?.cancel();
    if (widget.ownsController) {
      widget.controller.dispose();
    }
    super.dispose();
  }

  void _onControllerChanged() {
    if (!mounted) return;
    _syncFromController(initial: false);
  }

  void _syncFromController({required bool initial}) {
    final ctrl = widget.controller;
    final state = ctrl.state;
    final tileCount = ctrl.config.tiles.length;

    if (initial) {
      for (final p in state.players) {
        _visualPositions[p.id] = p.position;
      }
      _seenCardDrawSeq = ctrl.cardDrawSeq;
      _lastDiceTick = ctrl.rollAnimationTick;
      _seenSeason = state.season;
      _seenYear = state.year;
      return;
    }

    // Track season transitions for a celebratory HUD pill.
    if (_seenSeason != state.season || _seenYear != state.year) {
      _seenSeason = state.season;
      _seenYear = state.year;
      _seasonBannerTimer?.cancel();
      _seasonBannerText =
          'New Season: ${seasonLabel(state.season)} (Yr ${state.year}) • Tap for Recap';
      _seasonBannerTimer = Timer(const Duration(milliseconds: 2200), () {
        if (!mounted) return;
        setState(() => _seasonBannerText = null);
      });
    }

    // Queue step-by-step forward token hopping on normal moves.
    var needsHop = false;
    for (final p in state.players) {
      final vis = _visualPositions[p.id];
      if (vis == null || p.role != PlayerRole.active) {
        _visualPositions[p.id] = p.position;
        continue;
      }
      if (vis != p.position) {
        final forward = (p.position - vis + tileCount) % tileCount;
        if (forward > 0 && forward <= 14) {
          needsHop = true;
        } else {
          _visualPositions[p.id] = p.position;
        }
      }
    }

    final diceJustRolled = ctrl.rollAnimationTick != _lastDiceTick;
    _lastDiceTick = ctrl.rollAnimationTick;

    // Queue automatic 3D card reveal for human card draws (non-blocking banner
    // handles bot draws so dialogs don't pile up).
    if (ctrl.cardDrawSeq != _seenCardDrawSeq) {
      _seenCardDrawSeq = ctrl.cardDrawSeq;
      final drawn = ctrl.latestDrawnCard;
      if (drawn != null && !drawn.drawnByBot) {
        _pendingAutoReveal = drawn;
        if (!needsHop && _hopTimer == null) {
          _scheduleCardReveal(const Duration(milliseconds: 220));
        }
      }
    }

    if (needsHop && _hopTimer == null) {
      final initialDelay = diceJustRolled
          ? const Duration(milliseconds: 240)
          : const Duration(milliseconds: 60);
      _scheduleNextHop(initialDelay);
    }
  }

  void _scheduleNextHop(Duration delay) {
    _hopTimer?.cancel();
    _hopTimer = Timer(delay, () {
      if (!mounted) return;
      final ctrl = widget.controller;
      final tileCount = ctrl.config.tiles.length;
      var movedAny = false;
      var moreLeft = false;

      for (final p in ctrl.state.players) {
        if (p.role != PlayerRole.active) {
          _visualPositions[p.id] = p.position;
          continue;
        }
        final vis = _visualPositions[p.id] ?? p.position;
        if (vis != p.position) {
          final forward = (p.position - vis + tileCount) % tileCount;
          if (forward > 0 && forward <= 14) {
            final nextPos = (vis + 1) % tileCount;
            _visualPositions[p.id] = nextPos;
            movedAny = true;
            if (nextPos != p.position) {
              moreLeft = true;
            }
          } else {
            _visualPositions[p.id] = p.position;
          }
        }
      }

      if (movedAny) {
        setState(() {});
      }

      if (moreLeft) {
        _scheduleNextHop(const Duration(milliseconds: 85));
      } else {
        _hopTimer = null;
        if (_pendingAutoReveal != null) {
          _scheduleCardReveal(const Duration(milliseconds: 140));
        }
      }
    });
  }

  void _scheduleCardReveal(Duration delay) {
    _cardRevealTimer?.cancel();
    _cardRevealTimer = Timer(delay, () {
      if (!mounted) return;
      final card = _pendingAutoReveal;
      _pendingAutoReveal = null;
      if (card == null) return;
      showCardDrawDialog(context, card);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final state = ctrl.state;
        final config = ctrl.config;
        final farmBadge = ctrl.pendingFarmActionCount;

        return Scaffold(
          backgroundColor: const Color(0xFFF6EFDE),
          appBar: AppBar(
            backgroundColor: AppColors.soilDark,
            foregroundColor: Colors.white,
            elevation: 0,
            titleSpacing: 8,
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: AppColors.leafGreen,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: const Color(0xFFDDEEC9),
                      width: 1.5,
                    ),
                  ),
                  child: const GameTileIcon(
                    type: TileType.farm,
                    size: 16,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Seasons',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 17,
                          letterSpacing: 0.2,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        ctrl.isOnline
                            ? 'Room ${ctrl.remoteRoomCode ?? ''} • ${state.mode == GameMode.coop ? 'Co-op' : 'Competitive'}'
                            : (state.mode == GameMode.coop
                                ? 'Co-op Harvest Mode'
                                : 'Competitive Farm Market'),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFE7D9BE),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Save & Replay',
                icon: const Icon(Icons.save_rounded),
                onPressed: () => showSaveReplayDialog(context, ctrl),
              ),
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
              _SeasonBanner(
                controller: ctrl,
                seasonAlert: _seasonBannerText,
              ),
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
          bottomNavigationBar: Container(
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: AppColors.parchmentBorder, width: 1.5),
              ),
            ),
            child: NavigationBar(
              backgroundColor: AppColors.parchment,
              indicatorColor: AppColors.leafGreen.withValues(alpha: 0.18),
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
                  icon: Badge.count(
                    count: farmBadge,
                    isLabelVisible: farmBadge > 0,
                    backgroundColor: AppColors.terracotta,
                    child: GameTileIcon(
                      type: TileType.farm,
                      size: 22,
                      color: _tabIndex == 1
                          ? AppColors.leafGreen
                          : AppColors.soilDark,
                    ),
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
          if (state.mode == GameMode.coop)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
              child: CoopCommandPanel(controller: ctrl),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: BoardMiniMap(
                  controller: ctrl,
                  selectedTileIndex: inspectedIdx,
                  displayPositions: _visualPositions,
                  onTileTap: (idx) => _handleTileTap(context, ctrl, idx),
                  onDeckTap: (deckId) =>
                      showDeckInspectorDialog(context, ctrl, deckId),
                ),
              ),
            ),
          ),
          if (ctrl.log.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
              child: _TurnStoryStrip(
                controller: ctrl,
                onTapLog: () => _showLogSheet(context, ctrl),
              ),
            ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: _ActionDock(
              controller: ctrl,
              onPlayAgain: () => Navigator.of(context).pop(),
              onOpenFarm: () => setState(() => _tabIndex = 1),
              onOpenMarket: () => setState(() => _tabIndex = 2),
            ),
          ),
          if (ctrl.latestDrawnCard != null ||
              state.lastDisasterCardId != null ||
              state.lastEventCardId != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
              child: _LatestCardSection(controller: ctrl),
            ),
          const SizedBox(height: 8),
          BoardTrackView(
            controller: ctrl,
            selectedTileIndex: inspectedIdx,
            displayPositions: _visualPositions,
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

  void _showLogSheet(BuildContext context, GameController ctrl) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.parchment,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              color: AppColors.soilDark,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Row(
              children: [
                const Icon(Icons.history_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Farm Almanac & Log',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(14),
              itemCount: ctrl.log.length,
              separatorBuilder: (_, _) => const Divider(height: 10),
              itemBuilder: (_, i) => Text(
                ctrl.log[i],
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: i == 0 ? FontWeight.w800 : FontWeight.w600,
                  color: AppColors.soilDark,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SeasonBanner extends StatelessWidget {
  final GameController controller;
  final String? seasonAlert;

  const _SeasonBanner({
    required this.controller,
    this.seasonAlert,
  });

  IconData _seasonIcon(Season s) => switch (s) {
    Season.planting => Icons.eco_rounded,
    Season.growing => Icons.wb_sunny_rounded,
    Season.harvest => Icons.agriculture_rounded,
    Season.offSeason => Icons.ac_unit_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final rules = controller.config.rules;
    final sColor = seasonColor(state.season);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.parchment,
        border: Border(
          bottom: BorderSide(color: sColor.withValues(alpha: 0.45), width: 1.5),
        ),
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
                  border: Border.all(
                    color: AppColors.soilDark.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_seasonIcon(state.season),
                        size: 14, color: Colors.white),
                    const SizedBox(width: 5),
                    Text(
                      '${seasonLabel(state.season)} • Year ${state.year}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'Rd ${state.roundNumber}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  color: AppColors.soilDark,
                ),
              ),
              if (rules.maxBankGreenhouses > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: bankGreenhousesRemaining(state, controller.config) == 0
                        ? AppColors.dangerRed.withValues(alpha: 0.14)
                        : AppColors.uncoloredHeader,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'GH ${bankGreenhousesRemaining(state, controller.config)}/${rules.maxBankGreenhouses}',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color:
                          bankGreenhousesRemaining(state, controller.config) == 0
                              ? AppColors.dangerRed
                              : AppColors.soilDark,
                    ),
                  ),
                ),
              ],
              const Spacer(),
              if (controller.latestSeasonRecap != null)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InkWell(
                    onTap: () => showSeasonRecapDialog(
                      context,
                      controller.latestSeasonRecap!,
                    ),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.harvestAmber.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppColors.harvestAmber.withValues(alpha: 0.6),
                        ),
                      ),
                      child: const Text(
                        'Recap',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                          color: AppColors.soilDark,
                        ),
                      ),
                    ),
                  ),
                ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.parchmentBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PlayerTokenIcon(
                      token: controller.currentPlayer.token,
                      size: 13,
                      color: AppColors.soilDark,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      controller.currentPlayer.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        color: AppColors.soilDark,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (seasonAlert != null) ...[
            const SizedBox(height: 5),
            GestureDetector(
              onTap: controller.latestSeasonRecap == null
                  ? null
                  : () => showSeasonRecapDialog(
                        context,
                        controller.latestSeasonRecap!,
                      ),
              child: Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.harvestAmber.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.harvestAmber),
                ),
                child: Text(
                  seasonAlert!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w900,
                    color: AppColors.soilDark,
                  ),
                ),
              ),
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
  final VoidCallback onOpenFarm;
  final VoidCallback onOpenMarket;

  const _ActionDock({
    required this.controller,
    required this.onPlayAgain,
    required this.onOpenFarm,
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
    if (controller.pendingHandoffPlayerId != null &&
        controller.pendingHandoffPlayerId == state.currentPlayerId &&
        !controller.isCurrentActorBot) {
      return PassDeviceHandoffCard(
        nextPlayer: player,
        onReady: controller.acknowledgeHandoff,
      );
    }
    if (controller.isCurrentActorBot) {
      final bot = controller.playerById(controller.actingPlayerId);
      return ParchmentGameCard(
        padding: const EdgeInsets.all(12),
        fillColor: const Color(0xFFFFFBF2),
        child: Row(
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 10),
            PlayerTokenIcon(
              token: bot.token,
              size: 16,
              color: AppColors.soilDark,
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                '${bot.name} (Bot) is thinking...',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.soilDark,
                ),
              ),
            ),
          ],
        ),
      );
    }
    if (controller.isWaitingForRemotePlayer) {
      final actor = controller.playerById(controller.actingPlayerId);
      return ParchmentGameCard(
        padding: const EdgeInsets.all(12),
        fillColor: const Color(0xFFF3F8FF),
        borderColor: AppColors.skyBlue,
        child: Row(
          children: [
            const Icon(Icons.cloud_sync_rounded,
                color: AppColors.skyBlue, size: 18),
            const SizedBox(width: 8),
            PlayerTokenIcon(
              token: actor.token,
              size: 16,
              color: AppColors.soilDark,
            ),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                'Waiting for ${actor.name} online...',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.soilDark,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final landedDef = config.tiles[player.position];
    final plantCount = controller.plantableFarmsCount(player.id);
    final harvestCount = controller.harvestableFarmsCount(player.id);
    final farmActionsReady = (state.phase == TurnPhase.awaitingRoll ||
            state.phase == TurnPhase.postRoll) &&
        (plantCount + harvestCount) > 0;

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
          if (farmActionsReady ||
              (state.phase == TurnPhase.awaitingRoll && player.inCustomsHold) ||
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
                if (farmActionsReady)
                  FilledButton.tonalIcon(
                    onPressed: onOpenFarm,
                    icon: const GameTileIcon(
                      type: TileType.farm,
                      size: 17,
                      color: AppColors.leafGreen,
                    ),
                    label: Text(
                      harvestCount > 0 && plantCount > 0
                          ? 'Harvest ($harvestCount) & Plant ($plantCount)'
                          : (harvestCount > 0
                              ? 'Harvest $harvestCount Ripe'
                              : 'Plant $plantCount Plots'),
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

class _TurnStoryStrip extends StatelessWidget {
  final GameController controller;
  final VoidCallback onTapLog;

  const _TurnStoryStrip({
    required this.controller,
    required this.onTapLog,
  });

  @override
  Widget build(BuildContext context) {
    final latestLine = controller.log.first;
    final actor = controller.currentPlayer;

    return GestureDetector(
      onTap: onTapLog,
      child: ParchmentGameCard(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        fillColor: const Color(0xFFFFFBF2),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: AppColors.leafGreen.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: AppColors.leafGreen.withValues(alpha: 0.4),
                ),
              ),
              child: PlayerTokenIcon(
                token: actor.token,
                size: 16,
                color: AppColors.soilDark,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                latestLine,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: AppColors.soilDark,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.soilDark.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.history_rounded,
                      size: 13, color: AppColors.soilDark),
                  SizedBox(width: 3),
                  Text(
                    'Log',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.soilDark,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LatestCardSection extends StatelessWidget {
  final GameController controller;

  const _LatestCardSection({required this.controller});

  @override
  Widget build(BuildContext context) {
    final latest = controller.latestDrawnCard;
    if (latest != null) {
      return LatestCardBanner(
        card: latest,
        onTap: () => showCardDrawDialog(context, latest),
      );
    }

    final state = controller.state;
    final config = controller.config;
    final eventCard = state.lastEventCardId != null
        ? config.eventCardsById[state.lastEventCardId!]
        : null;
    final disasterCard = state.lastDisasterCardId != null
        ? config.disasterCardsById[state.lastDisasterCardId!]
        : null;

    final actor = controller.currentPlayer;
    final records = <DrawnCardRecord>[];
    if (eventCard != null) {
      records.add(
        DrawnCardRecord(
          seq: 0,
          isDisaster: false,
          actorId: actor.id,
          actorName: actor.name,
          actorToken: actor.token,
          drawnByBot: controller.botsById.containsKey(actor.id),
          deckId: eventCard.deck,
          deckTitle: controller.deckDisplayName(eventCard.deck),
          cardId: eventCard.id,
          title: eventCard.name,
          description: eventCard.description,
          effectBadge: 'Event Card',
          eventEffectKind: eventCard.effectKind,
        ),
      );
    }
    if (disasterCard != null) {
      records.add(
        DrawnCardRecord(
          seq: 0,
          isDisaster: true,
          actorId: actor.id,
          actorName: actor.name,
          actorToken: actor.token,
          drawnByBot: controller.botsById.containsKey(actor.id),
          deckId: 'disaster',
          deckTitle: 'Weather Disaster',
          cardId: disasterCard.id,
          title: disasterCard.name,
          description:
              '${disasterCard.effectKind.name} • Base severity ${disasterCard.severity}',
          effectBadge: 'Severity ${disasterCard.severity}',
          disasterEffectKind: disasterCard.effectKind,
        ),
      );
    }

    return Column(
      children: [
        for (final r in records) ...[
          LatestCardBanner(
            card: r,
            onTap: () => showCardDrawDialog(context, r),
          ),
          const SizedBox(height: 6),
        ],
      ],
    );
  }
}
