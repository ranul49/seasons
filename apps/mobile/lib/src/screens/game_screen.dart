import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';

import '../game_controller.dart';
import '../theme.dart';
import '../widgets/art_assets.dart';
import '../widgets/board_track_view.dart';
import '../widgets/card_reveal.dart';
import '../widgets/cartoon_chrome.dart';
import '../widgets/game_fx_overlay.dart';
import '../widgets/game_icons.dart';
import '../widgets/match_overlays.dart';
import '../widgets/mini_map.dart';
import '../widgets/property_card.dart';
import '../widgets/supply_chain_pill.dart';
import '../widgets/turn_modals.dart';
import '../widgets/tutorial_dialog.dart';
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
  final Map<String, int> _prevMoney = {};
  final Map<String, int> _prevStorageTotals = {};
  final List<FloatingPopEvent> _floatingPops = [];
  Timer? _hopTimer;
  Timer? _cardRevealTimer;
  Timer? _seasonBannerTimer;
  int _seenCardDrawSeq = 0;
  int _lastDiceTick = 0;
  int _seenDisasterCount = 0;
  int _disasterFxTick = 0;
  int _seasonFxTick = 0;
  int _celebrationTick = 0;
  Color _celebrationColor = AppColors.brassGold;
  String? _celebrationLabel;
  int _popSeq = 0;
  int _prevOwnedTileCount = 0;
  bool _showQuickTip = true;
  Season? _seenSeason;
  int? _seenYear;
  String? _seasonBannerText;
  DrawnCardRecord? _pendingAutoReveal;
  bool _coopPrepDismissed = false;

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

  void _enqueuePop(String text, Color color, IconData icon) {
    final id = ++_popSeq;
    _floatingPops.add(
      FloatingPopEvent(id: id, text: text, color: color, icon: icon),
    );
    if (_floatingPops.length > 3) {
      _floatingPops.removeAt(0);
    }
    Timer(const Duration(milliseconds: 1250), () {
      if (!mounted) return;
      setState(() {
        _floatingPops.removeWhere((e) => e.id == id);
      });
    });
  }

  void _syncFromController({required bool initial}) {
    final ctrl = widget.controller;
    final state = ctrl.state;
    final tileCount = ctrl.config.tiles.length;

    if (initial) {
      for (final p in state.players) {
        _visualPositions[p.id] = p.position;
        _prevMoney[p.id] = p.money;
        _prevStorageTotals[p.id] =
            p.storage.fold<int>(0, (s, l) => s + l.batches);
      }
      _seenCardDrawSeq = ctrl.cardDrawSeq;
      _lastDiceTick = ctrl.rollAnimationTick;
      _seenDisasterCount = state.disasterDiscard.length;
      _seenSeason = state.season;
      _seenYear = state.year;
      _prevOwnedTileCount = state.tiles.where((t) => t.ownerId != null).length;
      return;
    }

    var harvestedTotal = 0;
    // Floating +/- cash and storage harvest popups for active deltas.
    for (final p in state.players) {
      final prevM = _prevMoney[p.id];
      if (prevM != null && p.money != prevM) {
        final d = p.money - prevM;
        if (d.abs() >= 5) {
          _enqueuePop(
            d > 0 ? '+\$$d' : '-\$${-d}',
            d > 0 ? AppColors.leafGreen : AppColors.terracotta,
            d > 0 ? Icons.attach_money_rounded : Icons.money_off_rounded,
          );
        }
      }
      _prevMoney[p.id] = p.money;

      final stored = p.storage.fold<int>(0, (s, l) => s + l.batches);
      final prevS = _prevStorageTotals[p.id];
      if (prevS != null && stored > prevS) {
        final gained = stored - prevS;
        harvestedTotal += gained;
        _enqueuePop(
          '+$gained Harvest',
          AppColors.harvestGold,
          Icons.eco_rounded,
        );
      }
      _prevStorageTotals[p.id] = stored;
    }

    final ownedNow = state.tiles.where((t) => t.ownerId != null).length;
    if (ownedNow > _prevOwnedTileCount) {
      _celebrationTick++;
      _celebrationColor = AppColors.leafGreen;
      _celebrationLabel = 'DEED CLAIMED!';
    } else if (harvestedTotal > 0) {
      _celebrationTick++;
      _celebrationColor = AppColors.harvestGold;
      _celebrationLabel = 'HARVEST IN!';
    }
    _prevOwnedTileCount = ownedNow;

    // Trigger screen shake and storm overlay whenever a disaster strikes.
    if (state.disasterDiscard.length > _seenDisasterCount) {
      _seenDisasterCount = state.disasterDiscard.length;
      _disasterFxTick++;
    }

    // Track season transitions for both full-banner & particle celebration.
    if (_seenSeason != state.season || _seenYear != state.year) {
      _seenSeason = state.season;
      _seenYear = state.year;
      _seasonFxTick++;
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
    if (diceJustRolled && (state.lastRoll?.isDoubles ?? false)) {
      _celebrationTick++;
      _celebrationColor = AppColors.brassGold;
      _celebrationLabel = 'DOUBLES!';
    }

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
          ? const Duration(milliseconds: 780)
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
                tooltip: 'Farmer Guide',
                icon: const Icon(Icons.help_outline_rounded),
                onPressed: () =>
                    showInteractiveTutorialDialog(context, config: config),
              ),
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
                tooltip: 'Settings',
                icon: const Icon(Icons.tune_rounded),
                onPressed: () => _showGameSettingsDialog(context, ctrl),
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
                child: Stack(
                  children: [
                    IndexedStack(
                      index: _tabIndex,
                      children: [
                        _buildBoardTab(context, ctrl, state, config),
                        FarmScreen(controller: ctrl),
                        MarketScreen(controller: ctrl),
                      ],
                    ),
                    WeatherDisasterOverlay(triggerTick: _disasterFxTick),
                    SeasonTransitionOverlay(
                      season: state.season,
                      year: state.year,
                      triggerTick: _seasonFxTick,
                    ),
                    CelebrationBurstOverlay(
                      triggerTick: _celebrationTick,
                      accentColor: _celebrationColor,
                      label: _celebrationLabel,
                    ),
                    if (_floatingPops.isNotEmpty)
                      Positioned(
                        top: 90,
                        left: 0,
                        right: 0,
                        child: IgnorePointer(
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (var i = 0; i < _floatingPops.length; i++)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: FloatingPopBadge(
                                      key: ValueKey(_floatingPops[i].id),
                                      event: _floatingPops[i],
                                      laneIndex: i,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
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
                  icon: TileArtIcon(
                    type: TileType.start,
                    size: 24,
                    fallbackColor: _tabIndex == 0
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
                    child: TileArtIcon(
                      type: TileType.farm,
                      size: 24,
                      fallbackColor: _tabIndex == 1
                          ? AppColors.leafGreen
                          : AppColors.soilDark,
                    ),
                  ),
                  label: 'My Farm',
                ),
                NavigationDestination(
                  icon: TileArtIcon(
                    type: TileType.marketStall,
                    size: 24,
                    fallbackColor: _tabIndex == 2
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
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
            child: SupplyChainMiniPill(controller: ctrl),
          ),
          if (state.mode == GameMode.coop) ...[
            if (state.roundNumber == 1 &&
                state.lastRoll == null &&
                !_coopPrepDismissed)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                child: CoopPrepCard(
                  controller: ctrl,
                  onDismiss: () => setState(() => _coopPrepDismissed = true),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
              child: CoopCommandPanel(controller: ctrl),
            ),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth:
                      MediaQuery.sizeOf(context).height < 720 ? 380.0 : 500.0,
                ),
                child: DisasterShakeWrapper(
                  shakeTick: _disasterFxTick,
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
          ),
          const SizedBox(height: 8),
          if (state.phase != TurnPhase.resolvingDebt &&
              state.phase != TurnPhase.gameOver &&
              ctrl.isPlayerNearInsolvency(ctrl.currentPlayer.id))
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
              child: ParchmentGameCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                fillColor: const Color(0xFFFFF4E5),
                borderColor: AppColors.harvestGold,
                child: Row(
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      size: 18,
                      color: Color(0xFFB45309),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Low cash warning: \$${ctrl.currentPlayer.money} on hand is below the highest board charge (\$${ctrl.maxLandingThreatFor(ctrl.currentPlayer.id)}). Sell crops or hold reserve!',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF78350F),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: _ActionDock(
              controller: ctrl,
              onPlayAgain: () => Navigator.of(context).pop(),
              onOpenFarm: () => setState(() => _tabIndex = 1),
              onOpenMarket: () => setState(() => _tabIndex = 2),
            ),
          ),
          if (ctrl.log.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
              child: _TurnStoryStrip(
                controller: ctrl,
                onTapLog: () => _showLogSheet(context, ctrl),
              ),
            ),
          if (_showQuickTip && state.roundNumber <= 2)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 2),
              child: ParchmentGameCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                fillColor: const Color(0xFFF3F8EE),
                borderColor: AppColors.leafGreen.withValues(alpha: 0.5),
                child: Row(
                  children: [
                    const Icon(Icons.lightbulb_outline_rounded,
                        size: 16, color: AppColors.leafGreen),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'Pass Harvest Gate ${config.rules.lapsBeforeBuy}× to buy farms (${ctrl.currentPlayer.startPassCount}/${config.rules.lapsBeforeBuy}), or win Auctions!',
                        style: const TextStyle(
                          fontSize: 11,
                          height: 1.2,
                          fontWeight: FontWeight.w700,
                          color: AppColors.soilDark,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          showInteractiveTutorialDialog(context, config: config),
                      child: const Text('Guide'),
                    ),
                    IconButton(
                      tooltip: 'Dismiss',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.close_rounded, size: 16),
                      onPressed: () => setState(() => _showQuickTip = false),
                    ),
                  ],
                ),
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
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: ParchmentGameCard(
            padding: EdgeInsets.zero,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                  decoration: const BoxDecoration(
                    color: AppColors.woodMedium,
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(15)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.soilDark,
                            width: 1.5,
                          ),
                        ),
                        child: TileArtIcon(
                          type: def.type,
                          deckId: def.deckId,
                          size: 26,
                          fallbackColor: AppColors.woodMedium,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tileTypeLabel(def.type).toUpperCase(),
                              style: const TextStyle(
                                color: AppColors.brassGold,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.0,
                              ),
                            ),
                            Text(
                              def.name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        icon: const Icon(Icons.close, color: Colors.white),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        detail,
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 1.38,
                          fontWeight: FontWeight.w700,
                          color: AppColors.soilDark,
                        ),
                      ),
                      const SizedBox(height: 14),
                      TactileGameButton(
                        label: 'Got It',
                        icon: Icons.check_rounded,
                        minHeight: 42,
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showGameSettingsDialog(BuildContext context, GameController ctrl) {
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          backgroundColor: AppColors.parchment,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: AppColors.soilDark, width: 2),
          ),
          title: const Row(
            children: [
              Icon(Icons.tune_rounded, color: AppColors.woodMedium),
              SizedBox(width: 8),
              Text(
                'Audio & Haptics',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 17,
                  color: AppColors.soilDark,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Sound Effects',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.soilDark,
                  ),
                ),
                value: ctrl.soundEnabled,
                onChanged: (val) {
                  ctrl.setSoundEnabled(val);
                  setModalState(() {});
                },
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Haptic Feedback',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.soilDark,
                  ),
                ),
                value: ctrl.hapticsEnabled,
                onChanged: (val) {
                  ctrl.setHapticsEnabled(val);
                  setModalState(() {});
                },
              ),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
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
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: sColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.soilDark.withValues(alpha: 0.35),
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SeasonArtEmblem(season: state.season, size: 20),
                            const SizedBox(width: 5),
                            Text(
                              '${seasonLabel(state.season)} • Year ${state.year}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Text(
                      'Rd ${state.roundNumber}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 11.5,
                        color: AppColors.soilDark,
                      ),
                    ),
                    if (rules.maxBankGreenhouses > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: bankGreenhousesRemaining(
                                      state, controller.config) ==
                                  0
                              ? AppColors.dangerRed.withValues(alpha: 0.14)
                              : AppColors.uncoloredHeader,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'GH ${bankGreenhousesRemaining(state, controller.config)}/${rules.maxBankGreenhouses}',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: bankGreenhousesRemaining(
                                        state, controller.config) ==
                                    0
                                ? AppColors.dangerRed
                                : AppColors.soilDark,
                          ),
                        ),
                      ),
                    if (controller.latestSeasonRecap != null)
                      InkWell(
                        onTap: () => showSeasonRecapDialog(
                          context,
                          controller.latestSeasonRecap!,
                        ),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color:
                                AppColors.harvestAmber.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: AppColors.harvestAmber
                                  .withValues(alpha: 0.6),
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
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                flex: 0,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 132),
                  child: Container(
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
                        PlayerTokenArt(
                          token: controller.currentPlayer.token,
                          size: 15,
                          color: AppColors.soilDark,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            controller.currentPlayer.name,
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
                  ),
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
      final seatColor = AppColors.playerColor(i);
      final isCurrent = p.id == state.currentPlayerId;
      final isEliminated = p.role == PlayerRole.weather;
      final deedCount = state.tiles.where((t) => t.ownerId == p.id).length;

      return AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: isCurrent ? seatColor : const Color(0xFFD6C7AC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isCurrent
                ? seatColor
                : AppColors.soilDark.withValues(alpha: 0.45),
            width: isCurrent ? 1.8 : 1.3,
          ),
          boxShadow: isCurrent
              ? [
                  BoxShadow(
                    color: seatColor.withValues(alpha: 0.25),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        padding: const EdgeInsets.only(bottom: 2.5),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: isCurrent
                ? Color.alphaBlend(
                    seatColor.withValues(alpha: 0.08),
                    Colors.white,
                  )
                : AppColors.parchment,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: isEliminated
                          ? Colors.grey.shade200
                          : Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isEliminated ? AppColors.mutedText : seatColor,
                        width: 1.8,
                      ),
                    ),
                    child: PlayerTokenArt(
                      token: p.token,
                      size: 16,
                      color: isEliminated ? AppColors.mutedText : seatColor,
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
                  if (controller.isPlayerNearInsolvency(p.id))
                    const Tooltip(
                      message: 'Close to insolvency',
                      child: Icon(
                        Icons.warning_amber_rounded,
                        size: 14,
                        color: AppColors.dangerRed,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: Text(
                      p.role == PlayerRole.weather ? 'Weather' : '\$${p.money}',
                      key: ValueKey('money_${p.id}_${p.money}_${p.role.name}'),
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                        color: p.role == PlayerRole.weather
                            ? AppColors.mutedText
                            : AppColors.soilDark,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (p.role == PlayerRole.active)
                    Text(
                      p.inCustomsHold
                          ? 'Hold'
                          : (deedCount > 0
                              ? '${p.startPassCount}/$lapsRequired • ${deedCount}d'
                              : '${p.startPassCount}/$lapsRequired'),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: p.inCustomsHold
                            ? AppColors.dangerRed
                            : (p.startPassCount >= lapsRequired
                                ? AppColors.leafGreen
                                : AppColors.mutedText),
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
      height: 68,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: state.players.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, i) => SizedBox(
          width: 132,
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
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 46),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.cream,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.harvestGold,
                        width: 1.5,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const DiceVectorIcon(
                            size: 18, color: AppColors.soilDark),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            player.inCustomsHold
                                ? 'Customs Hold (${player.customsHoldTries}/3) — Tap dice on board'
                                : 'Tap dice on the board to roll',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.soilDark,
                            ),
                          ),
                        ),
                      ],
                    ),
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
          else if (state.phase == TurnPhase.awaitingBuyDecision) ...[
            TactileGameButton(
              label: 'Buy ${landedDef.name} (\$${landedDef.price ?? 0})',
              icon: Icons.shopping_bag_rounded,
              minHeight: 46,
              onPressed: player.money >= (landedDef.price ?? 0)
                  ? () => controller.dispatch(BuyTile(player.position))
                  : null,
            ),
            if (player.money < (landedDef.price ?? 0))
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Need \$${(landedDef.price ?? 0) - player.money} more (\$${player.money}/\$${landedDef.price ?? 0})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.terracotta,
                  ),
                ),
              ),
          ] else if (state.phase == TurnPhase.postRoll) ...[
            if (landedDef.isOwnable &&
                state.tiles[player.position].ownerId == null &&
                player.startPassCount < config.rules.lapsBeforeBuy) ...[
              TactileGameButton(
                label: 'Buy ${landedDef.name} (\$${landedDef.price ?? 0})',
                icon: Icons.lock_outline_rounded,
                minHeight: 42,
                onPressed: null,
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 6),
                child: Text(
                  () {
                    final rem =
                        config.rules.lapsBeforeBuy - player.startPassCount;
                    return 'Pass Start $rem more ${rem == 1 ? 'time' : 'times'}';
                  }(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.terracotta,
                  ),
                ),
              ),
            ],
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: state.canRollAgain
                      ? Container(
                          constraints: const BoxConstraints(minHeight: 46),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: AppColors.harvestGold.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppColors.harvestGold,
                              width: 1.5,
                            ),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              DiceVectorIcon(
                                  size: 18, color: AppColors.soilDark),
                              SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'Doubles! Tap dice to roll again',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.soilDark,
                                  ),
                                ),
                              ),
                            ],
                          ),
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
          ],
          if (state.lastRoll != null &&
              (state.phase == TurnPhase.awaitingBuyDecision ||
                  state.phase == TurnPhase.postRoll)) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: state.lastRoll!.isDoubles
                        ? AppColors.harvestGold.withValues(alpha: 0.2)
                        : AppColors.cream,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: state.lastRoll!.isDoubles
                          ? AppColors.harvestGold
                          : AppColors.parchmentBorder,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const DiceVectorIcon(size: 14, color: AppColors.soilDark),
                      const SizedBox(width: 5),
                      Text(
                        'Rolled ${state.lastRoll!.die1}+${state.lastRoll!.die2} = ${state.lastRoll!.total}'
                        '${state.lastRoll!.isDoubles ? ' • Doubles!' : ''}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w900,
                          color: AppColors.soilDark,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'At ${landedDef.name}',
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: AppColors.mutedText,
                    ),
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
          if (state.phase == TurnPhase.postRoll &&
              landedDef.isOwnable &&
              state.tiles[player.position].ownerId == null &&
              player.startPassCount < config.rules.lapsBeforeBuy)
            ClarityHintBanner(
              icon: Icons.lock_clock_rounded,
              color: AppColors.harvestGold,
              text:
                  'Buy locked (${player.startPassCount}/${config.rules.lapsBeforeBuy} Start passes) — cross Harvest Gate ${config.rules.lapsBeforeBuy - player.startPassCount} more time(s) to buy directly.',
            ),
          if (state.phase == TurnPhase.awaitingBuyDecision &&
              player.money < (landedDef.price ?? 0))
            ClarityHintBanner(
              icon: Icons.account_balance_wallet_outlined,
              color: AppColors.terracotta,
              text:
                  'Need \$${(landedDef.price ?? 0) - player.money} more to buy directly — tap Decline → Auction!',
            ),
          if ((state.phase == TurnPhase.awaitingRoll ||
                  state.phase == TurnPhase.postRoll) &&
              harvestCount == 0 &&
              player.plantings.any((p) =>
                  p.seasonsGrown >=
                  (config.cropsById[p.cropId]?.growSeasons ?? 99)))
            ClarityHintBanner(
              icon: Icons.inventory_2_outlined,
              color: AppColors.terracotta,
              text:
                  'Harvest blocked: Depot space (${controller.usedStorage(player)}/${controller.totalCapacity(player)}) cannot fit ripe crops — buy or land on a Depot!',
            ),
          if (state.phase == TurnPhase.postRoll &&
              player.storage.isNotEmpty &&
              landedDef.type != TileType.marketStall)
            ClarityHintBanner(
              icon: Icons.storefront_rounded,
              color: AppColors.skyBlue,
              text:
                  'Holding ${controller.usedStorage(player)} crop batch(es) — land on any Market Stall to sell.',
            ),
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
