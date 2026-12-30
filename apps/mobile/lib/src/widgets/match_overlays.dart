import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';

import '../game_controller.dart';
import '../theme.dart';
import 'cartoon_chrome.dart';
import 'game_icons.dart';
import 'mini_map.dart';

/// Pre-Turn-1 Co-op briefing card displaying the next storm countdown and the
/// team's cash gap to [RuleSettings.coopWealthTarget], both read from config.
class CoopPrepCard extends StatelessWidget {
  final GameController controller;
  final VoidCallback? onDismiss;

  const CoopPrepCard({
    super.key,
    required this.controller,
    this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final rules = controller.config.rules;
    final combinedCash = state.players.fold<int>(0, (s, p) => s + p.money);
    final target = rules.coopWealthTarget;
    final cashGap = (target - combinedCash).clamp(0, target);

    final String stormHeadline;
    final String stormSub;
    if (rules.coopAutoDisasterEveryNRounds > 0) {
      final every = rules.coopAutoDisasterEveryNRounds;
      final rem = every - ((state.roundNumber - 1) % every);
      stormHeadline = 'Next Storm in $rem ${rem == 1 ? 'round' : 'rounds'}';
      stormSub =
          'Every $every rounds (+${rules.coopDisasterEscalationPerYear}/yr)';
    } else if (rules.coopDisasterOnSeasonChange) {
      final rem = rules.seasonsEveryNRounds;
      stormHeadline =
          'Next Storm in $rem ${rem == 1 ? 'round' : 'rounds'}';
      stormSub = 'Triggers on season change';
    } else {
      stormHeadline = 'Event-driven storms';
      stormSub = 'Triggered by Farmer\'s Guild cards';
    }

    return ParchmentGameCard(
      padding: const EdgeInsets.all(12),
      fillColor: const Color(0xFFFFF8EC),
      borderColor: AppColors.harvestGold,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.flag_rounded,
                  size: 18, color: AppColors.harvestGold),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Co-op Prep — Before Turn 1',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13.5,
                    color: AppColors.soilDark,
                  ),
                ),
              ),
              if (onDismiss != null)
                TextButton(
                  onPressed: onDismiss,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: const Text(
                    'Ready',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.terracotta.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.terracotta.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        stormHeadline,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: AppColors.terracotta,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        stormSub,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.mutedText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.leafGreen.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.leafGreen.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Team Cash Gap: \$$cashGap',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: AppColors.leafGreen,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '\$$combinedCash / \$$target target',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.mutedText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Dedicated Co-op HUD showing shared wealth target, collective depot stock,
/// escalating Year storm hazard, and player solvency health.
class CoopCommandPanel extends StatelessWidget {
  final GameController controller;

  const CoopCommandPanel({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final rules = controller.config.rules;
    final combinedCash = state.players.fold<int>(0, (s, p) => s + p.money);
    final target = rules.coopWealthTarget;
    final pct = (combinedCash / target).clamp(0.0, 1.0);
    final totalStored = state.players.fold<int>(
      0,
      (s, p) => s + p.storage.fold<int>(0, (st, lot) => st + lot.batches),
    );
    final totalCap = state.players.fold<int>(
      0,
      (s, p) => s + controller.totalCapacity(p),
    );
    final lowCashCount = state.players.where((p) => p.money < 150).length;

    return ParchmentGameCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      fillColor: const Color(0xFFEFF8EE),
      borderColor: AppColors.leafGreen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.handshake_rounded,
                  size: 17, color: AppColors.leafGreen),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Co-op Harvest Command',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                    color: AppColors.soilDark,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.terracotta.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: AppColors.terracotta.withValues(alpha: 0.45),
                  ),
                ),
                child: Text(
                  'Storm Threat +${(state.year - 1).clamp(0, 99)}',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                    color: AppColors.terracotta,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    minHeight: 9,
                    value: pct,
                    backgroundColor: Colors.white,
                    color: AppColors.leafGreen,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${(pct * 100).round()}% (\$$combinedCash/\$$target)',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w900,
                  color: AppColors.soilDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 10,
            runSpacing: 4,
            children: [
              Text(
                'Depot Stock: $totalStored / $totalCap',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.soilDark,
                ),
              ),
              Text(
                lowCashCount > 0
                    ? '⚠ $lowCashCount farmer low on cash (<\$150)'
                    : 'All farmers solvent',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: lowCashCount > 0
                      ? AppColors.terracotta
                      : AppColors.leafGreen,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Interactive turn-handoff card for local multi-human Pass & Play games.
class PassDeviceHandoffCard extends StatelessWidget {
  final Player nextPlayer;
  final VoidCallback onReady;

  const PassDeviceHandoffCard({
    super.key,
    required this.nextPlayer,
    required this.onReady,
  });

  @override
  Widget build(BuildContext context) {
    return ParchmentGameCard(
      padding: const EdgeInsets.all(14),
      fillColor: const Color(0xFFFFF6DC),
      borderColor: AppColors.harvestAmber,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.soilDark, width: 1.5),
                ),
                child: PlayerTokenIcon(
                  token: nextPlayer.token,
                  size: 22,
                  color: AppColors.soilDark,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'PASS DEVICE TO NEXT FARMER',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.7,
                        color: AppColors.mutedText,
                      ),
                    ),
                    Text(
                      nextPlayer.name,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        color: AppColors.soilDark,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '\$${nextPlayer.money}',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: AppColors.leafGreen,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TactileGameButton(
            label: "I'm ${nextPlayer.name} — Ready",
            icon: Icons.check_circle_rounded,
            minHeight: 46,
            onPressed: onReady,
          ),
        ],
      ),
    );
  }
}

/// Interactive seasonal recap modal summarizing crop growth, spoilage, and price shifts.
Future<void> showSeasonRecapDialog(
  BuildContext context,
  SeasonRecapRecord recap,
) {
  final toColor = seasonColor(recap.toSeason);
  return showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: ParchmentGameCard(
          padding: EdgeInsets.zero,
          borderColor: toColor,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: toColor,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(15)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.wb_sunny_rounded,
                        color: Colors.white, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${seasonLabel(recap.toSeason)} • Year ${recap.year}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            'Transitioned from ${seasonLabel(recap.fromSeason)}',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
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
                    _RecapStatRow(
                      icon: Icons.spa_rounded,
                      color: AppColors.leafGreen,
                      label: 'Crops Grown',
                      value: '${recap.grownCount} plots advanced'
                          '${recap.newlyRipeCount > 0 ? ' (${recap.newlyRipeCount} ripe!)' : ''}',
                    ),
                    const SizedBox(height: 8),
                    if (recap.spoiledSummaries.isNotEmpty) ...[
                      _RecapStatRow(
                        icon: Icons.warning_amber_rounded,
                        color: AppColors.dangerRed,
                        label: 'Spoiled in Storage',
                        value: recap.spoiledSummaries.join(', '),
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (recap.marketChanges.isNotEmpty) ...[
                      const Text(
                        'Market Price Moves',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 12.5,
                          color: AppColors.soilDark,
                        ),
                      ),
                      const SizedBox(height: 5),
                      for (final c in recap.marketChanges)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Text(
                            '• $c',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.mutedText,
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),
                    ],
                    TactileGameButton(
                      label: 'Continue Season',
                      icon: Icons.play_arrow_rounded,
                      minHeight: 44,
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

class _RecapStatRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;

  const _RecapStatRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.parchmentBorder),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.mutedText,
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    color: AppColors.soilDark,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Dialog allowing players to copy deterministic match JSON or step through a replay.
Future<void> showSaveReplayDialog(
  BuildContext context,
  GameController controller,
) async {
  final record = controller.exportReplayRecord();
  final jsonStr = record.toJsonString();

  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.parchment,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.soilDark, width: 2),
      ),
      title: const Row(
        children: [
          Icon(Icons.save_rounded, color: AppColors.leafGreen),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Save & Deterministic Replay',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 16.5,
                color: AppColors.soilDark,
              ),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Seed ${record.seed} • ${record.actions.length} actions recorded • Year ${controller.state.year} ${seasonLabel(controller.state.season)}',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.soilDark,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            height: 110,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.parchmentBorder),
            ),
            child: SingleChildScrollView(
              child: SelectableText(
                jsonStr,
                style: const TextStyle(fontSize: 10.5, fontFamily: 'monospace'),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TactileGameButton.amber(
            label: 'Copy Save JSON',
            icon: Icons.copy_rounded,
            minHeight: 44,
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: jsonStr));
              if (ctx.mounted) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(
                    content: Text('Match replay JSON copied to clipboard.'),
                  ),
                );
              }
            },
          ),
          const SizedBox(height: 8),
          TactileGameButton(
            label: 'Open Step Replay Viewer',
            icon: Icons.replay_circle_filled_rounded,
            minHeight: 44,
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ReplayViewerScreen(
                    config: controller.config,
                    record: record,
                  ),
                ),
              );
            },
          ),
        ],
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

/// Interactive step-by-step deterministic replay viewer.
class ReplayViewerScreen extends StatefulWidget {
  final GameConfig config;
  final MatchReplayRecord record;

  const ReplayViewerScreen({
    super.key,
    required this.config,
    required this.record,
  });

  @override
  State<ReplayViewerScreen> createState() => _ReplayViewerScreenState();
}

class _ReplayViewerScreenState extends State<ReplayViewerScreen> {
  late int _step;
  late GameController _previewController;

  @override
  void initState() {
    super.initState();
    _step = widget.record.actions.length;
    _rebuildController();
  }

  @override
  void dispose() {
    _previewController.dispose();
    super.dispose();
  }

  void _rebuildController() {
    final seats = [
      for (final s in widget.record.seats)
        SeatSetup(id: s.id, name: s.name, isBot: s.isBot, token: s.token),
    ];
    final state = widget.record.replayState(widget.config, stepCount: _step);
    _previewController = GameController(
      config: widget.config,
      seats: seats,
      seed: widget.record.seed,
      mode: widget.record.mode,
      initialState: state,
      initialActions: widget.record.actions.take(_step).toList(),
    );
  }

  void _setStep(int next) {
    final clamped = next.clamp(0, widget.record.actions.length);
    if (clamped == _step) return;
    _previewController.dispose();
    setState(() {
      _step = clamped;
      _rebuildController();
    });
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.record.actions.length;
    final state = _previewController.state;

    return Scaffold(
      backgroundColor: const Color(0xFFF6EFDE),
      appBar: AppBar(
        backgroundColor: AppColors.soilDark,
        foregroundColor: Colors.white,
        title: Text('Match Replay (Seed ${widget.record.seed})'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          ParchmentGameCard(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Step $_step / $total • ${seasonLabel(state.season)} Year ${state.year} • Rd ${state.roundNumber}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13.5,
                    color: AppColors.soilDark,
                  ),
                ),
                if (_step > 0) ...[
                  const SizedBox(height: 3),
                  Text(
                    'Last Action: ${actionToJson(widget.record.actions[_step - 1])['type']}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.mutedText,
                    ),
                  ),
                ],
                Slider(
                  value: _step.toDouble(),
                  max: total == 0 ? 1 : total.toDouble(),
                  divisions: total > 0 ? total : 1,
                  onChanged: total == 0 ? null : (v) => _setStep(v.round()),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    IconButton.outlined(
                      onPressed: _step > 0 ? () => _setStep(0) : null,
                      icon: const Icon(Icons.first_page_rounded),
                    ),
                    IconButton.outlined(
                      onPressed: _step > 0 ? () => _setStep(_step - 1) : null,
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    IconButton.outlined(
                      onPressed:
                          _step < total ? () => _setStep(_step + 1) : null,
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                    IconButton.outlined(
                      onPressed: _step < total ? () => _setStep(total) : null,
                      icon: const Icon(Icons.last_page_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          BoardMiniMap(controller: _previewController),
          const SizedBox(height: 10),
          ParchmentGameCard(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Standings at Step',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 13.5,
                    color: AppColors.soilDark,
                  ),
                ),
                const SizedBox(height: 6),
                for (final p in state.players)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        PlayerTokenIcon(
                          token: p.token,
                          size: 16,
                          color: AppColors.soilDark,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${p.name} @ ${widget.config.tiles[p.position].name}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.soilDark,
                            ),
                          ),
                        ),
                        Text(
                          p.role == PlayerRole.weather
                              ? 'Weather'
                              : '\$${p.money}',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            color: p.role == PlayerRole.weather
                                ? AppColors.terracotta
                                : AppColors.leafGreen,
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
    );
  }
}
