import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';
import 'package:simulator/simulator.dart';

import '../game_controller.dart';
import '../theme.dart';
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
    const SeatSetup(id: 'p1', name: 'Farmer Ada', isBot: false),
    const SeatSetup(
      id: 'p2',
      name: 'Bot Tunde',
      isBot: true,
      botPreference: BotCropPreference.balanced,
    ),
    const SeatSetup(
      id: 'p3',
      name: 'Bot Chidi',
      isBot: true,
      botPreference: BotCropPreference.preferCashCrops,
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
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: const Color(0xFFF0F7EE),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text(
                    'Farm-to-Market Supply Chain',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      color: AppColors.soilDark,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Pass Start twice to unlock land, grow crops across four seasons, store harvests in depots, and sell at market stalls.',
                    style: TextStyle(fontSize: 13, color: AppColors.mutedText),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Game Mode',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<GameMode>(
                    segments: const [
                      ButtonSegment(
                        value: GameMode.competitive,
                        label: Text('Competitive'),
                        icon: Icon(Icons.emoji_events_rounded),
                      ),
                      ButtonSegment(
                        value: GameMode.coop,
                        label: Text('Co-op'),
                        icon: Icon(Icons.handshake_rounded),
                      ),
                    ],
                    selected: {_mode},
                    onSelectionChanged: (sel) =>
                        setState(() => _mode = sel.first),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Economy Preset',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<ConfigPreset>(
                    segments: const [
                      ButtonSegment(
                        value: ConfigPreset.tuned,
                        label: Text('Tuned (Hard Co-op)'),
                      ),
                      ButtonSegment(
                        value: ConfigPreset.baseline,
                        label: Text('Classic Sample'),
                      ),
                    ],
                    selected: {_preset},
                    onSelectionChanged: (sel) =>
                        setState(() => _preset = sel.first),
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
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Players (${_seats.length}/4)',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const Spacer(),
                      if (_seats.length < 4)
                        TextButton.icon(
                          onPressed: () => setState(() {
                            final idx = _seats.length + 1;
                            _seats.add(
                              SeatSetup(
                                id: 'p$idx',
                                name: 'Bot $idx',
                                isBot: true,
                              ),
                            );
                          }),
                          icon: const Icon(Icons.person_add_rounded),
                          label: const Text('Add Seat'),
                        ),
                    ],
                  ),
                  for (var i = 0; i < _seats.length; i++)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        radius: 14,
                        backgroundColor: AppColors.playerColor(i),
                        child: Text(
                          '${i + 1}',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 12),
                        ),
                      ),
                      title: TextFormField(
                        initialValue: _seats[i].name,
                        decoration: const InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                        ),
                        onChanged: (val) {
                          if (val.trim().isNotEmpty) {
                            _seats[i] = _seats[i].copyWith(name: val.trim());
                          }
                        },
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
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
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: _starting ? null : _startGame,
            icon: const Icon(Icons.play_arrow_rounded),
            label: Text(_starting ? 'Loading...' : 'Start Game'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
          ),
        ),
      ),
    );
  }
}
