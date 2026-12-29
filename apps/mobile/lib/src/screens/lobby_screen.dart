import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';
import 'package:simulator/simulator.dart';

import '../game_controller.dart';
import '../theme.dart';
import '../widgets/art_assets.dart';
import '../widgets/cartoon_chrome.dart';
import '../widgets/game_icons.dart';
import '../widgets/online_and_replay_dialogs.dart';
import 'game_screen.dart';

class LobbyScreen extends StatefulWidget {
  const LobbyScreen({super.key});

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  ConfigPreset _preset = ConfigPreset.tuned;
  final TextEditingController _seedController =
      TextEditingController(text: '42');
  bool _quickStarting = false;

  final List<SeatSetup> _seats = [
    const SeatSetup(
      id: 'p1',
      name: 'Farmer Ada',
      isBot: false,
      token: PlayerToken.tractor,
    ),
    const SeatSetup(
      id: 'p2',
      name: 'Bot Tunde',
      isBot: true,
      botPreference: BotCropPreference.balanced,
      token: PlayerToken.sickle,
    ),
    const SeatSetup(
      id: 'p3',
      name: 'Bot Chidi',
      isBot: true,
      botPreference: BotCropPreference.preferCashCrops,
      token: PlayerToken.shovel,
    ),
  ];

  @override
  void dispose() {
    _seedController.dispose();
    super.dispose();
  }

  Future<void> _quickStartCompetitive() async {
    if (_quickStarting) return;
    setState(() => _quickStarting = true);
    try {
      final seed = int.tryParse(_seedController.text.trim()) ?? 42;
      final controller = await GameController.createFromAssets(
        preset: _preset,
        seats: _seats,
        seed: seed,
        mode: GameMode.competitive,
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => GameScreen(controller: controller),
        ),
      );
    } finally {
      if (mounted) setState(() => _quickStarting = false);
    }
  }

  Future<void> _openMatchSetup(GameMode initialMode) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _MatchSetupScreen(
          initialMode: initialMode,
          initialPreset: _preset,
          seedController: _seedController,
          seats: _seats,
          onPresetChanged: (p) => setState(() => _preset = p),
          onSeatsChanged: () => setState(() {}),
        ),
      ),
    );
  }

  void _showAdvancedSettings() {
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
                'Board & Seed Settings',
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Board & Economy Preset',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  color: AppColors.soilDark,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<ConfigPreset>(
                  segments: const [
                    ButtonSegment(
                      value: ConfigPreset.tuned,
                      label: Text('Tuned (44-Tile)', maxLines: 1),
                    ),
                    ButtonSegment(
                      value: ConfigPreset.baseline,
                      label: Text('Classic Sample', maxLines: 1),
                    ),
                  ],
                  selected: {_preset},
                  onSelectionChanged: (sel) {
                    setState(() => _preset = sel.first);
                    setModalState(() {});
                  },
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _seedController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Deterministic Seed',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    tooltip: 'Random Seed',
                    onPressed: () {
                      setState(() {
                        _seedController.text =
                            Random().nextInt(99999).toString();
                      });
                      setModalState(() {});
                    },
                    icon: const Icon(Icons.shuffle_rounded),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.leafGreen,
              ),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }

  void _showHowToPlay() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.parchment,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.soilDark, width: 2),
        ),
        title: const Row(
          children: [
            Icon(Icons.menu_book_rounded, color: AppColors.leafGreen),
            SizedBox(width: 8),
            Text(
              'How to Play Seasons',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 17,
                color: AppColors.soilDark,
              ),
            ),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _GuideStep(
              num: '1',
              title: 'Travel the 44-Tile Board',
              desc:
                  'Pass Harvest Gate twice to unlock farm buying. Unbought tiles go to live auction.',
            ),
            SizedBox(height: 10),
            _GuideStep(
              num: '2',
              title: 'Plant, Store & Sell',
              desc:
                  'Plant during Planting, store harvests in Depots, and sell at Market Stalls as prices shift.',
            ),
            SizedBox(height: 10),
            _GuideStep(
              num: '3',
              title: 'Complete 8 Color Sets',
              desc:
                  'Own a full set to upgrade Soil, Irrigation, Greenhouses, and Export Conservatories.',
            ),
            SizedBox(height: 10),
            _GuideStep(
              num: '4',
              title: 'Win or Weather the Storm',
              desc:
                  'Outlast rivals in Competitive mode (eliminated players drive storms) or reach the shared target in Co-op.',
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.leafGreen,
            ),
            child: const Text('Got It'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CozyFarmBackdrop(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
                child: Column(
                  children: [
                    // Clean corner top bar (no dev form clutter)
                    Row(
                      children: [
                        _TopCornerChip(
                          icon: Icons.menu_book_rounded,
                          label: 'How to Play',
                          onTap: _showHowToPlay,
                        ),
                        const Spacer(),
                        _TopCornerChip(
                          icon: Icons.tune_rounded,
                          label: 'Settings',
                          onTap: _showAdvancedSettings,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Illustrated countryside hero + farm token showcase
                    Flexible(
                      fit: FlexFit.loose,
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            // Wooden illustrated Crest Logo
                            WoodenSignboard(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 22, vertical: 10),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const TileArtIcon(
                                        type: TileType.farm,
                                        fallbackColor: AppColors.brassGold,
                                        size: 32,
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        'SEASONS',
                                        style: TextStyle(
                                          fontSize: 28,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 2.2,
                                          color: Colors.white,
                                          shadows: [
                                            Shadow(
                                              color: Colors.black
                                                  .withValues(alpha: 0.45),
                                              offset: const Offset(0, 2.5),
                                              blurRadius: 0,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: AppColors.woodLip,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: AppColors.brassGold
                                            .withValues(alpha: 0.7),
                                      ),
                                    ),
                                    child: const Text(
                                      'FARM TO MARKET',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 1.8,
                                        color: AppColors.brassGold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),

                            // Framed countryside illustration banner
                            Container(
                              decoration: BoxDecoration(
                                color: AppColors.parchment,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: AppColors.boardFrame,
                                  width: 2.2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.soilDark
                                        .withValues(alpha: 0.16),
                                    offset: const Offset(0, 4),
                                    blurRadius: 0,
                                  ),
                                ],
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  SizedBox(
                                    height: 126,
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        Image.asset(
                                          GameArtPaths.heroFarmstead,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, _, _) => Container(
                                            color: AppColors.boardFelt,
                                          ),
                                        ),
                                        Positioned(
                                          left: 0,
                                          right: 0,
                                          bottom: 0,
                                          child: Container(
                                            padding: const EdgeInsets.fromLTRB(
                                                12, 16, 12, 8),
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                begin: Alignment.topCenter,
                                                end: Alignment.bottomCenter,
                                                colors: [
                                                  Colors.transparent,
                                                  Colors.black
                                                      .withValues(alpha: 0.62),
                                                ],
                                              ),
                                            ),
                                            child: const Text(
                                              'Buy farms, grow crops across 4 seasons, and rule the harvest market.',
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                fontSize: 12,
                                                height: 1.25,
                                                fontWeight: FontWeight.w800,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 8),
                                    child: Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      alignment: WrapAlignment.center,
                                      children: [
                                        for (final token in PlayerToken.values)
                                          Tooltip(
                                            message: playerTokenLabel(token),
                                            child: Container(
                                              width: 34,
                                              height: 34,
                                              padding: const EdgeInsets.all(4),
                                              alignment: Alignment.center,
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                shape: BoxShape.circle,
                                                border: Border.all(
                                                  color: AppColors.soilDark,
                                                  width: 1.5,
                                                ),
                                                boxShadow: [
                                                  BoxShadow(
                                                    color: AppColors.soilDark
                                                        .withValues(
                                                            alpha: 0.14),
                                                    offset: const Offset(0, 2),
                                                    blurRadius: 0,
                                                  ),
                                                ],
                                              ),
                                              child: PlayerTokenIcon(
                                                token: token,
                                                size: 24,
                                                color: AppColors.soilDark,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Tactile Monopoly-style Play Actions
                    TactileGameButton(
                      label: 'PLAY COMPETITIVE',
                      subtitle: '2–8 Farmers • Last Solvent Wins',
                      icon: Icons.emoji_events_rounded,
                      minHeight: 60,
                      onPressed: () => _openMatchSetup(GameMode.competitive),
                    ),
                    const SizedBox(height: 10),
                    TactileGameButton.amber(
                      label: 'CO-OP HARVEST',
                      subtitle: 'Shared Wealth Target vs Storms',
                      icon: Icons.handshake_rounded,
                      minHeight: 56,
                      onPressed: () => _openMatchSetup(GameMode.coop),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TactileGameButton.wood(
                            label: _quickStarting
                                ? 'Loading...'
                                : 'Quick Play (${_seats.length} Farmers)',
                            icon: Icons.play_arrow_rounded,
                            minHeight: 46,
                            onPressed:
                                _quickStarting ? null : _quickStartCompetitive,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              backgroundColor:
                                  AppColors.parchment.withValues(alpha: 0.94),
                              foregroundColor: AppColors.soilDark,
                              side: const BorderSide(
                                color: AppColors.soilDark,
                                width: 1.5,
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                            onPressed: () {
                              final seed =
                                  int.tryParse(_seedController.text.trim()) ??
                                      42;
                              showOnlineRoomDialog(
                                context,
                                preset: _preset,
                                seed: seed,
                              );
                            },
                            icon: const Icon(Icons.wifi_tethering_rounded,
                                size: 17),
                            label: const Text(
                              'Online Room',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              backgroundColor:
                                  AppColors.parchment.withValues(alpha: 0.94),
                              foregroundColor: AppColors.soilDark,
                              side: const BorderSide(
                                color: AppColors.soilDark,
                                width: 1.5,
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                            onPressed: () => showLoadReplayDialog(context),
                            icon: const Icon(Icons.replay_rounded, size: 17),
                            label: const Text(
                              'Load Replay',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TopCornerChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _TopCornerChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.parchment.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.soilDark, width: 1.6),
          boxShadow: [
            BoxShadow(
              color: AppColors.soilDark.withValues(alpha: 0.16),
              offset: const Offset(0, 2),
              blurRadius: 0,
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: AppColors.soilDark),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.soilDark,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GuideStep extends StatelessWidget {
  final String num;
  final String title;
  final String desc;

  const _GuideStep({
    required this.num,
    required this.title,
    required this.desc,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.leafGreen,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.soilDark, width: 1.4),
          ),
          child: Text(
            num,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 13.5,
                  color: AppColors.soilDark,
                ),
              ),
              Text(
                desc,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.mutedText,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MatchSetupScreen extends StatefulWidget {
  final GameMode initialMode;
  final ConfigPreset initialPreset;
  final TextEditingController seedController;
  final List<SeatSetup> seats;
  final ValueChanged<ConfigPreset> onPresetChanged;
  final VoidCallback onSeatsChanged;

  const _MatchSetupScreen({
    required this.initialMode,
    required this.initialPreset,
    required this.seedController,
    required this.seats,
    required this.onPresetChanged,
    required this.onSeatsChanged,
  });

  @override
  State<_MatchSetupScreen> createState() => _MatchSetupScreenState();
}

class _MatchSetupScreenState extends State<_MatchSetupScreen> {
  late GameMode _mode = widget.initialMode;
  late ConfigPreset _preset = widget.initialPreset;
  bool _passAndPlayHandoff = true;
  bool _starting = false;

  Future<void> _startGame() async {
    if (_starting) return;
    setState(() => _starting = true);
    try {
      final seed = int.tryParse(widget.seedController.text.trim()) ?? 42;
      final controller = await GameController.createFromAssets(
        preset: _preset,
        seats: widget.seats,
        seed: seed,
        mode: _mode,
        passAndPlayHandoff: _passAndPlayHandoff,
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => GameScreen(controller: controller),
        ),
      );
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  void _pickToken(int seatIndex) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.parchment,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.soilDark, width: 2),
        ),
        title: Text(
          'Choose Token • ${widget.seats[seatIndex].name}',
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 16,
            color: AppColors.soilDark,
          ),
        ),
        content: SizedBox(
          width: 320,
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              for (final token in PlayerToken.values)
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    setState(() {
                      widget.seats[seatIndex] =
                          widget.seats[seatIndex].copyWith(token: token);
                    });
                    widget.onSeatsChanged();
                    Navigator.of(ctx).pop();
                  },
                  child: Container(
                    width: 88,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                    decoration: BoxDecoration(
                      color: widget.seats[seatIndex].token == token
                          ? AppColors.leafGreen.withValues(alpha: 0.14)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: widget.seats[seatIndex].token == token
                            ? AppColors.leafGreen
                            : AppColors.soilDark.withValues(alpha: 0.28),
                        width: widget.seats[seatIndex].token == token ? 2 : 1.2,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PlayerTokenIcon(
                          token: token,
                          size: 26,
                          color: AppColors.soilDark,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          playerTokenLabel(token),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppColors.soilDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _openAdvancedModal() {
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          backgroundColor: AppColors.parchment,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: AppColors.soilDark, width: 2),
          ),
          title: const Text(
            'Rules & Seed',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 17,
              color: AppColors.soilDark,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<ConfigPreset>(
                  segments: const [
                    ButtonSegment(
                      value: ConfigPreset.tuned,
                      label: Text('Tuned (44-Tile)', maxLines: 1),
                    ),
                    ButtonSegment(
                      value: ConfigPreset.baseline,
                      label: Text('Classic Sample', maxLines: 1),
                    ),
                  ],
                  selected: {_preset},
                  onSelectionChanged: (sel) {
                    setState(() => _preset = sel.first);
                    widget.onPresetChanged(sel.first);
                    setModalState(() {});
                  },
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: widget.seedController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Deterministic Seed',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    tooltip: 'Random Seed',
                    onPressed: () {
                      widget.seedController.text =
                          Random().nextInt(99999).toString();
                      setModalState(() {});
                    },
                    icon: const Icon(Icons.shuffle_rounded),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.leafGreen,
              ),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Match Setup'),
        actions: [
          IconButton(
            tooltip: 'Rules & Seed',
            icon: const Icon(Icons.tune_rounded),
            onPressed: _openAdvancedModal,
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
            children: [
              ParchmentGameCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Game Mode',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 14.5,
                        color: AppColors.soilDark,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _ModeChoiceTile(
                            title: 'Competitive',
                            subtitle: 'Last solvent wins',
                            icon: Icons.emoji_events_rounded,
                            selected: _mode == GameMode.competitive,
                            onTap: () =>
                                setState(() => _mode = GameMode.competitive),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _ModeChoiceTile(
                            title: 'Co-op',
                            subtitle: 'Shared target',
                            icon: Icons.handshake_rounded,
                            selected: _mode == GameMode.coop,
                            onTap: () => setState(() => _mode = GameMode.coop),
                          ),
                        ),
                      ],
                    ),
                    if (widget.seats.where((s) => !s.isBot).length >= 2) ...[
                      const SizedBox(height: 8),
                      SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Pass-and-Play Handoff Screen',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.soilDark,
                          ),
                        ),
                        subtitle: const Text(
                          'Pause briefly when passing device between local farmers',
                          style: TextStyle(fontSize: 11),
                        ),
                        value: _passAndPlayHandoff,
                        onChanged: (v) =>
                            setState(() => _passAndPlayHandoff = v),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ParchmentGameCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Players (${widget.seats.length}/8)',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 14.5,
                            color: AppColors.soilDark,
                          ),
                        ),
                        const Spacer(),
                        if (widget.seats.length < 8)
                          FilledButton.tonalIcon(
                            onPressed: () {
                              setState(() {
                                final idx = widget.seats.length + 1;
                                final used = {
                                  for (final s in widget.seats) s.token
                                };
                                final nextToken = PlayerToken.values.firstWhere(
                                  (t) => !used.contains(t),
                                  orElse: () => PlayerToken.values[
                                      widget.seats.length %
                                          PlayerToken.values.length],
                                );
                                final pref = BotCropPreference.values[
                                    widget.seats.length %
                                        BotCropPreference.values.length];
                                widget.seats.add(
                                  SeatSetup(
                                    id: 'p$idx',
                                    name: 'Bot $idx',
                                    isBot: true,
                                    botPreference: pref,
                                    token: nextToken,
                                  ),
                                );
                              });
                              widget.onSeatsChanged();
                            },
                            icon: const Icon(Icons.person_add_rounded, size: 18),
                            label: const Text('Add Seat'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    for (var i = 0; i < widget.seats.length; i++)
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.soilDark.withValues(alpha: 0.22),
                            width: 1.3,
                          ),
                        ),
                        child: Row(
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => _pickToken(i),
                              child: Tooltip(
                                message:
                                    'Token: ${playerTokenLabel(widget.seats[i].token)} (tap to pick)',
                                child: Container(
                                  width: 40,
                                  height: 40,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: AppColors.cream,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: AppColors.soilDark,
                                      width: 1.4,
                                    ),
                                  ),
                                  child: PlayerTokenIcon(
                                    token: widget.seats[i].token,
                                    size: 22,
                                    color: AppColors.soilDark,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TextFormField(
                                    initialValue: widget.seats[i].name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14,
                                      color: AppColors.soilDark,
                                    ),
                                    decoration: const InputDecoration(
                                      isDense: true,
                                      contentPadding: EdgeInsets.zero,
                                      border: InputBorder.none,
                                    ),
                                    onChanged: (val) {
                                      if (val.trim().isNotEmpty) {
                                        widget.seats[i] = widget.seats[i]
                                            .copyWith(name: val.trim());
                                      }
                                    },
                                  ),
                                  Text(
                                    playerTokenLabel(widget.seats[i].token),
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.mutedText,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            ChoiceChip(
                              label: Text(
                                widget.seats[i].isBot ? 'Bot' : 'Human',
                              ),
                              selected: widget.seats[i].isBot,
                              onSelected: (isBot) {
                                setState(() {
                                  widget.seats[i] =
                                      widget.seats[i].copyWith(isBot: isBot);
                                });
                                widget.onSeatsChanged();
                              },
                            ),
                            if (widget.seats.length > 2)
                              IconButton(
                                icon: const Icon(Icons.close, size: 18),
                                visualDensity: VisualDensity.compact,
                                onPressed: () {
                                  setState(() => widget.seats.removeAt(i));
                                  widget.onSeatsChanged();
                                },
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(
            color: AppColors.parchment,
            border: Border(
              top: BorderSide(
                color: AppColors.soilDark.withValues(alpha: 0.22),
                width: 1.5,
              ),
            ),
          ),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: TactileGameButton(
                label: _starting ? 'Loading...' : 'Start Game',
                icon: Icons.play_arrow_rounded,
                minHeight: 50,
                onPressed: _starting ? null : _startGame,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ModeChoiceTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ModeChoiceTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor =
        selected ? AppColors.leafGreen : AppColors.soilDark.withValues(alpha: 0.22);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.leafGreen.withValues(alpha: 0.12)
              : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor, width: selected ? 2 : 1.2),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 20,
              color: selected ? AppColors.leafGreen : AppColors.mutedText,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 13.5,
                      color: selected ? AppColors.leafGreen : AppColors.soilDark,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.mutedText,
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
