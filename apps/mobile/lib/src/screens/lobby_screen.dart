import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';
import 'package:simulator/simulator.dart';

import '../game_controller.dart';
import '../theme.dart';
import '../widgets/game_icons.dart';
import 'game_screen.dart';

class LobbyScreen extends StatefulWidget {
  const LobbyScreen({super.key});

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  GameMode _mode = GameMode.competitive;
  ConfigPreset _preset = ConfigPreset.tuned;
  final TextEditingController _seedController =
      TextEditingController(text: '42');
  bool _starting = false;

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

  Future<void> _startGame() async {
    if (_starting) return;
    setState(() => _starting = true);
    try {
      final seed = int.tryParse(_seedController.text.trim()) ?? 42;
      final controller = await GameController.createFromAssets(
        preset: _preset,
        seats: _seats,
        seed: seed,
        mode: _mode,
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Seasons • Farm to Market')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
            children: [
              // Rich tabletop hero banner
              Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF2D6A3E), Color(0xFF478C56)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.leafGreen.withValues(alpha: 0.22),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const GameTileIcon(
                            type: TileType.farm,
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Farm-to-Market Board Game',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Buy farms, complete 8 color sets, grow across seasons, and sell at stalls.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: const [
                        _HeroPill(icon: Icons.grid_view_rounded, text: '40 Tiles'),
                        _HeroPill(icon: Icons.palette_rounded, text: '8 Farm Sets'),
                        _HeroPill(icon: Icons.style_rounded, text: '2 Card Stacks'),
                        _HeroPill(icon: Icons.wb_sunny_rounded, text: '4 Seasons'),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Game Rules & Board',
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
                      const SizedBox(height: 12),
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
                              label: Text('Tuned (40-Tile)', maxLines: 1),
                            ),
                            ButtonSegment(
                              value: ConfigPreset.baseline,
                              label: Text('Classic Sample', maxLines: 1),
                            ),
                          ],
                          selected: {_preset},
                          onSelectionChanged: (sel) =>
                              setState(() => _preset = sel.first),
                        ),
                      ),
                      const SizedBox(height: 12),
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
                            onPressed: () => setState(() {
                              _seedController.text =
                                  Random().nextInt(99999).toString();
                            }),
                            icon: const Icon(Icons.shuffle_rounded),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Players (${_seats.length}/8)',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 14.5,
                              color: AppColors.soilDark,
                            ),
                          ),
                          const Spacer(),
                          if (_seats.length < 8)
                            FilledButton.tonalIcon(
                              onPressed: () => setState(() {
                                final idx = _seats.length + 1;
                                final used = {for (final s in _seats) s.token};
                                final nextToken = PlayerToken.values.firstWhere(
                                  (t) => !used.contains(t),
                                  orElse: () => PlayerToken.values[
                                      _seats.length % PlayerToken.values.length],
                                );
                                final pref = BotCropPreference.values[
                                    _seats.length %
                                        BotCropPreference.values.length];
                                _seats.add(
                                  SeatSetup(
                                    id: 'p$idx',
                                    name: 'Bot $idx',
                                    isBot: true,
                                    botPreference: pref,
                                    token: nextToken,
                                  ),
                                );
                              }),
                              icon: const Icon(Icons.person_add_rounded,
                                  size: 18),
                              label: const Text('Add Seat'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      for (var i = 0; i < _seats.length; i++)
                        Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.cream,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.soilDark.withValues(alpha: 0.1),
                            ),
                          ),
                          child: Row(
                            children: [
                              InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () => setState(() {
                                  final nextIdx =
                                      (_seats[i].token.index + 1) %
                                          PlayerToken.values.length;
                                  _seats[i] = _seats[i].copyWith(
                                    token: PlayerToken.values[nextIdx],
                                  );
                                }),
                                child: Tooltip(
                                  message:
                                      'Token: ${playerTokenLabel(_seats[i].token)} (tap to switch)',
                                  child: Container(
                                    width: 34,
                                    height: 34,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: AppColors.soilDark
                                            .withValues(alpha: 0.2),
                                      ),
                                    ),
                                    child: PlayerTokenIcon(
                                      token: _seats[i].token,
                                      size: 20,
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
                                      initialValue: _seats[i].name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                      ),
                                      decoration: const InputDecoration(
                                        isDense: true,
                                        contentPadding: EdgeInsets.zero,
                                        border: InputBorder.none,
                                      ),
                                      onChanged: (val) {
                                        if (val.trim().isNotEmpty) {
                                          _seats[i] = _seats[i]
                                              .copyWith(name: val.trim());
                                        }
                                      },
                                    ),
                                    Text(
                                      playerTokenLabel(_seats[i].token),
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppColors.mutedText,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              ChoiceChip(
                                label: Text(_seats[i].isBot ? 'Bot' : 'Human'),
                                selected: _seats[i].isBot,
                                onSelected: (isBot) => setState(() {
                                  _seats[i] = _seats[i].copyWith(isBot: isBot);
                                }),
                              ),
                              if (_seats.length > 2)
                                IconButton(
                                  icon: const Icon(Icons.close, size: 18),
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () =>
                                      setState(() => _seats.removeAt(i)),
                                ),
                            ],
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
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border(
              top: BorderSide(color: AppColors.soilDark.withValues(alpha: 0.1)),
            ),
          ),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: FilledButton.icon(
                onPressed: _starting ? null : _startGame,
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(
                  _starting ? 'Loading...' : 'Start Game',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  final IconData icon;
  final String text;

  const _HeroPill({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: Colors.white),
          const SizedBox(width: 4),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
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
        selected ? AppColors.leafGreen : AppColors.soilDark.withValues(alpha: 0.15);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.leafGreen.withValues(alpha: 0.1)
              : AppColors.cream,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor, width: selected ? 1.8 : 1),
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
                      fontWeight: FontWeight.w800,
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
