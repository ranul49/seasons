import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';

import '../game_controller.dart';
import '../screens/game_screen.dart';
import '../services/room_client.dart';
import '../theme.dart';
import 'cartoon_chrome.dart';
import 'game_icons.dart';
import 'match_overlays.dart';

/// Opens a dialog to paste a saved match JSON and either resume live play or
/// inspect moves step by step in [ReplayViewerScreen].
Future<void> showLoadReplayDialog(BuildContext context) async {
  final textCtrl = TextEditingController();
  String? errorMsg;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        backgroundColor: AppColors.parchment,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.soilDark, width: 2),
        ),
        title: const Row(
          children: [
            Icon(Icons.replay_circle_filled_rounded,
                color: AppColors.leafGreen),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Load Save / Replay',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 17,
                  color: AppColors.soilDark,
                ),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Paste exported match JSON from Save & Replay to continue playing or scrub through every turn.',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.mutedText,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: textCtrl,
                maxLines: 5,
                style: const TextStyle(fontSize: 11.5, fontFamily: 'monospace'),
                decoration: const InputDecoration(
                  hintText: '{"version": 1, "presetId": "tuned", ...}',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(),
                ),
              ),
              if (errorMsg != null) ...[
                const SizedBox(height: 6),
                Text(
                  errorMsg!,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.dangerRed,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TactileGameButton(
                label: 'Resume Saved Match',
                icon: Icons.play_arrow_rounded,
                minHeight: 44,
                onPressed: () async {
                  try {
                    final record =
                        MatchReplayRecord.fromJsonString(textCtrl.text.trim());
                    final controller =
                        await GameController.fromReplayRecord(record);
                    if (!ctx.mounted) return;
                    Navigator.of(ctx).pop();
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => GameScreen(controller: controller),
                      ),
                    );
                  } catch (e) {
                    setLocal(() => errorMsg = 'Invalid replay JSON: $e');
                  }
                },
              ),
              const SizedBox(height: 8),
              TactileGameButton.amber(
                label: 'Open Step Replay Viewer',
                icon: Icons.history_rounded,
                minHeight: 44,
                onPressed: () async {
                  try {
                    final record =
                        MatchReplayRecord.fromJsonString(textCtrl.text.trim());
                    final preset = record.presetId == 'baseline'
                        ? ConfigPreset.baseline
                        : ConfigPreset.tuned;
                    final config =
                        await GameController.loadConfigForPreset(preset);
                    if (!ctx.mounted) return;
                    Navigator.of(ctx).pop();
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            ReplayViewerScreen(config: config, record: record),
                      ),
                    );
                  } catch (e) {
                    setLocal(() => errorMsg = 'Invalid replay JSON: $e');
                  }
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
        ],
      ),
    ),
  );
  textCtrl.dispose();
}

/// Opens the WebSocket online room dialog backed by `apps/server`.
Future<void> showOnlineRoomDialog(
  BuildContext context, {
  required ConfigPreset preset,
  required int seed,
}) async {
  final urlCtrl = TextEditingController(text: 'ws://localhost:8080');
  final nameCtrl = TextEditingController(text: 'Farmer Ada');
  final codeCtrl = TextEditingController();

  RemoteRoomClient? client;
  RemoteRoomInfo? room;
  String? errorMsg;
  var busy = false;
  var mode = GameMode.competitive;
  var token = PlayerToken.tractor;
  var startedPush = false;

  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) {
        Future<RemoteRoomClient?> ensureConnected() async {
          if (client != null) return client;
          final c = await RemoteRoomClient.connect(urlCtrl.text);
          c.onError = (m) {
            if (ctx.mounted) setLocal(() => errorMsg = m);
          };
          c.onRoomUpdated = (info) {
            if (ctx.mounted) {
              setLocal(() {
                room = info;
                errorMsg = null;
              });
            }
          };
          c.onStateSnapshot = (
            state,
            seats,
            snapPreset,
            actorName,
            lastAction,
          ) async {
            if (startedPush || !ctx.mounted || room == null) return;
            startedPush = true;
            final config = await GameController.loadConfigForPreset(snapPreset);
            final controller = GameController(
              config: config,
              seats: seats,
              seed: state.seed,
              mode: state.mode,
              preset: snapPreset,
              remoteClient: c,
              remoteRoomCode: room!.roomCode,
              localPlayerId: room!.localPlayerId,
              initialState: state,
            );
            if (!ctx.mounted) return;
            Navigator.of(ctx).pop();
            await Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => GameScreen(controller: controller),
              ),
            );
            await c.dispose();
          };
          client = c;
          return c;
        }

        return AlertDialog(
          backgroundColor: AppColors.parchment,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: AppColors.soilDark, width: 2),
          ),
          title: const Row(
            children: [
              Icon(Icons.wifi_tethering_rounded, color: AppColors.skyBlue),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Online Room (WebSocket)',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 17,
                    color: AppColors.soilDark,
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (room == null) ...[
                  TextField(
                    controller: urlCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Server WebSocket URL',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Your Farmer Name',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<PlayerToken>(
                    initialValue: token,
                    decoration: const InputDecoration(
                      labelText: 'Farm Token',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: [
                      for (final t in PlayerToken.values)
                        DropdownMenuItem(
                          value: t,
                          child: Row(
                            children: [
                              PlayerTokenIcon(
                                token: t,
                                size: 15,
                                color: AppColors.soilDark,
                              ),
                              const SizedBox(width: 8),
                              Text(playerTokenLabel(t)),
                            ],
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) setLocal(() => token = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<GameMode>(
                    segments: const [
                      ButtonSegment(
                        value: GameMode.competitive,
                        label: Text('Competitive'),
                      ),
                      ButtonSegment(
                        value: GameMode.coop,
                        label: Text('Co-op'),
                      ),
                    ],
                    selected: {mode},
                    onSelectionChanged: (sel) =>
                        setLocal(() => mode = sel.first),
                  ),
                  const SizedBox(height: 10),
                  TactileGameButton(
                    label: busy ? 'Connecting...' : 'Create Online Room',
                    icon: Icons.add_circle_outline_rounded,
                    minHeight: 44,
                    onPressed: busy
                        ? null
                        : () async {
                            setLocal(() {
                              busy = true;
                              errorMsg = null;
                            });
                            try {
                              final c = await ensureConnected();
                              c?.createRoom(
                                playerName: nameCtrl.text,
                                token: token,
                                mode: mode,
                                preset: preset,
                                seed: seed,
                              );
                            } catch (e) {
                              setLocal(() => errorMsg = 'Connect failed: $e');
                            } finally {
                              if (ctx.mounted) setLocal(() => busy = false);
                            }
                          },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: codeCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Room Code (e.g. FARM-101)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: busy
                            ? null
                            : () async {
                                setLocal(() {
                                  busy = true;
                                  errorMsg = null;
                                });
                                try {
                                  final c = await ensureConnected();
                                  c?.joinRoom(
                                    roomCode: codeCtrl.text,
                                    playerName: nameCtrl.text,
                                    token: token,
                                  );
                                } catch (e) {
                                  setLocal(
                                      () => errorMsg = 'Connect failed: $e');
                                } finally {
                                  if (ctx.mounted) setLocal(() => busy = false);
                                }
                              },
                        child: const Text('Join'),
                      ),
                    ],
                  ),
                ] else ...[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.skyBlue, width: 1.5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Room ${room!.roomCode} • You are ${room!.localPlayerId}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 14,
                            color: AppColors.soilDark,
                          ),
                        ),
                        const SizedBox(height: 6),
                        for (final s in room!.seats)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              children: [
                                PlayerTokenIcon(
                                  token: s.token,
                                  size: 14,
                                  color: AppColors.soilDark,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${s.name}${s.isBot ? ' (Bot)' : ''}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (room!.isHost) ...[
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: room!.seats.length >= 8
                                ? null
                                : () => client?.addBot(
                                      roomCode: room!.roomCode,
                                      name: 'Bot ${room!.seats.length + 1}',
                                    ),
                            icon: const Icon(Icons.smart_toy_rounded, size: 16),
                            label: const Text('Add Bot'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TactileGameButton(
                            label: 'Start Match',
                            icon: Icons.play_arrow_rounded,
                            minHeight: 42,
                            onPressed: room!.seats.length >= 2
                                ? () => client?.startMatch(room!.roomCode)
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ] else
                    const Text(
                      'Waiting for host to start the online match...',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.mutedText,
                      ),
                    ),
                ],
                if (errorMsg != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    errorMsg!,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.dangerRed,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                if (!startedPush) {
                  client?.dispose();
                }
                Navigator.of(ctx).pop();
              },
              child: const Text('Close'),
            ),
          ],
        );
      },
    ),
  );
  urlCtrl.dispose();
  nameCtrl.dispose();
  codeCtrl.dispose();
}
