import 'dart:async';
import 'dart:convert';

import 'package:rules_engine/rules_engine.dart';
import 'package:simulator/simulator.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../game_controller.dart';

class RemoteRoomInfo {
  final String roomCode;
  final String localPlayerId;
  final String? seatToken;
  final String hostId;
  final ConfigPreset preset;
  final GameMode mode;
  final int seed;
  final bool started;
  final int turnTimeoutMs;
  final int? turnDeadlineEpochMs;
  final List<SeatSetup> seats;

  const RemoteRoomInfo({
    required this.roomCode,
    required this.localPlayerId,
    this.seatToken,
    required this.hostId,
    required this.preset,
    required this.mode,
    required this.seed,
    required this.started,
    this.turnTimeoutMs = 45000,
    this.turnDeadlineEpochMs,
    required this.seats,
  });

  bool get isHost => localPlayerId == hostId;
}

/// WebSocket client talking to the authoritative Dart `apps/server`.
class RemoteRoomClient {
  final WebSocketChannel _channel;
  late final StreamSubscription<dynamic> _sub;

  RemoteRoomInfo? _room;
  RemoteRoomInfo? get room => _room;

  void Function(RemoteRoomInfo info)? onRoomUpdated;
  void Function(
    GameState state,
    List<SeatSetup> seats,
    ConfigPreset preset,
    String actorName,
    GameAction? lastAction,
  )? onStateSnapshot;
  void Function(String message)? onError;
  void Function()? onDisconnected;

  RemoteRoomClient._(this._channel) {
    _sub = _channel.stream.listen(
      (raw) {
        if (raw is! String) return;
        try {
          final msg = jsonDecode(raw) as Map<String, dynamic>;
          _handleMessage(msg);
        } catch (e) {
          onError?.call('Invalid server message: $e');
        }
      },
      onDone: () => onDisconnected?.call(),
      onError: (Object err) => onError?.call('Connection error: $err'),
    );
  }

  static Future<RemoteRoomClient> connect(String url) async {
    final uri = Uri.parse(url.trim());
    final channel = WebSocketChannel.connect(uri);
    await channel.ready;
    return RemoteRoomClient._(channel);
  }

  void createRoom({
    required String playerName,
    required PlayerToken token,
    required GameMode mode,
    required ConfigPreset preset,
    required int seed,
    int botCount = 0,
  }) {
    _send({
      'type': 'create_room',
      'playerName': playerName,
      'token': token.name,
      'mode': mode.name,
      'preset': preset == ConfigPreset.tuned ? 'tuned' : 'baseline',
      'seed': seed,
      'botCount': botCount,
    });
  }

  void joinRoom({
    required String roomCode,
    required String playerName,
    required PlayerToken token,
  }) {
    _send({
      'type': 'join_room',
      'roomCode': roomCode.trim().toUpperCase(),
      'playerName': playerName,
      'token': token.name,
    });
  }

  void reconnectSeat({
    required String roomCode,
    required String playerId,
    required String seatToken,
  }) {
    _send({
      'type': 'reconnect_seat',
      'roomCode': roomCode.trim().toUpperCase(),
      'playerId': playerId,
      'seatToken': seatToken,
    });
  }

  void addBot({
    required String roomCode,
    required String name,
    PlayerToken? token,
  }) {
    _send({
      'type': 'add_bot',
      'roomCode': roomCode,
      'name': name,
      if (token != null) 'token': token.name,
    });
  }

  void startMatch(String roomCode) {
    _send({'type': 'start_match', 'roomCode': roomCode});
  }

  void sendAction(String roomCode, GameAction action) {
    _send({
      'type': 'dispatch_action',
      'roomCode': roomCode,
      'action': actionToJson(action),
    });
  }

  void _handleMessage(Map<String, dynamic> msg) {
    final type = msg['type'] as String?;
    switch (type) {
      case 'room_joined':
        _room = _parseRoomInfo(
          msg,
          localPlayerId: msg['playerId'] as String,
          seatToken: msg['seatToken'] as String?,
        );
        onRoomUpdated?.call(_room!);
      case 'room_updated':
        final localId = _room?.localPlayerId ?? '';
        _room = _parseRoomInfo(
          msg,
          localPlayerId: localId,
          seatToken: _room?.seatToken,
        );
        onRoomUpdated?.call(_room!);
      case 'state_snapshot':
        final preset = ((msg['preset'] as String?) ?? 'tuned') == 'tuned'
            ? ConfigPreset.tuned
            : ConfigPreset.baseline;
        final seats = _parseSeats(msg['seats'] as List);
        final state = stateFromJson(msg['state'] as Map<String, dynamic>);
        final actorName = (msg['lastActorName'] as String?) ?? 'Player';
        final rawAct = msg['lastAction'] as Map<String, dynamic>?;
        final lastAction = rawAct != null ? actionFromJson(rawAct) : null;
        onStateSnapshot?.call(state, seats, preset, actorName, lastAction);
      case 'error':
        onError?.call((msg['message'] as String?) ?? 'Server rejected action');
    }
  }

  RemoteRoomInfo _parseRoomInfo(
    Map<String, dynamic> msg, {
    required String localPlayerId,
    String? seatToken,
  }) {
    return RemoteRoomInfo(
      roomCode: msg['roomCode'] as String,
      localPlayerId: localPlayerId,
      seatToken: seatToken,
      hostId: msg['hostId'] as String,
      preset: ((msg['preset'] as String?) ?? 'tuned') == 'tuned'
          ? ConfigPreset.tuned
          : ConfigPreset.baseline,
      mode: GameMode.values.byName(msg['mode'] as String),
      seed: msg['seed'] as int,
      started: (msg['started'] as bool?) ?? false,
      turnTimeoutMs: (msg['turnTimeoutMs'] as int?) ?? 45000,
      turnDeadlineEpochMs: msg['turnDeadlineEpochMs'] as int?,
      seats: _parseSeats(msg['seats'] as List),
    );
  }

  List<SeatSetup> _parseSeats(List raw) {
    return [
      for (final item in raw.cast<Map<String, dynamic>>())
        SeatSetup(
          id: item['id'] as String,
          name: item['name'] as String,
          isBot: (item['isBot'] as bool?) ?? false,
          botPreference: BotCropPreference.values.firstWhere(
            (p) => p.name == item['botPreference'],
            orElse: () => BotCropPreference.balanced,
          ),
          token: PlayerToken.values.firstWhere(
            (t) => t.name == item['token'],
            orElse: () => PlayerToken.tractor,
          ),
        ),
    ];
  }

  void _send(Map<String, dynamic> payload) {
    _channel.sink.add(jsonEncode(payload));
  }

  Future<void> dispose() async {
    await _sub.cancel();
    await _channel.sink.close();
  }
}
