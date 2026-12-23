import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:rules_engine/rules_engine.dart';
import 'package:simulator/simulator.dart';

class RoomSeat {
  final String id;
  final String name;
  final PlayerToken token;
  final bool isBot;
  final BotCropPreference botPreference;

  const RoomSeat({
    required this.id,
    required this.name,
    required this.token,
    this.isBot = false,
    this.botPreference = BotCropPreference.balanced,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'token': token.name,
    'isBot': isBot,
    'botPreference': botPreference.name,
  };
}

class _GameRoom {
  final String code;
  final String presetId;
  final GameMode mode;
  final int seed;
  final GameConfig config;
  String hostId;
  final List<RoomSeat> seats = [];
  final Map<String, HeuristicBot> botsById = {};
  final Map<WebSocket, String> connections = {};
  GameState? state;
  Timer? botTimer;
  int _nextSeatNum = 1;

  _GameRoom({
    required this.code,
    required this.presetId,
    required this.mode,
    required this.seed,
    required this.config,
    required this.hostId,
  });

  String nextSeatId() => 'p${_nextSeatNum++}';

  PlayerToken nextAvailableToken([PlayerToken? preferred]) {
    final used = {for (final s in seats) s.token};
    if (preferred != null && !used.contains(preferred)) return preferred;
    for (final t in PlayerToken.values) {
      if (!used.contains(t)) return t;
    }
    return PlayerToken.values[seats.length % PlayerToken.values.length];
  }
}

/// Authoritative WebSocket room server sharing [rules_engine] and [simulator].
class SeasonsGameServer {
  final Map<String, GameConfig> configsByPreset;
  final Duration botStepDelay;
  final Map<String, _GameRoom> _rooms = {};
  HttpServer? _httpServer;
  int _roomSeq = 100;

  SeasonsGameServer({
    required this.configsByPreset,
    this.botStepDelay = const Duration(milliseconds: 220),
  });

  int? get port => _httpServer?.port;
  int get activeRoomCount => _rooms.length;

  /// Loads `tuned` and `baseline` configs from disk cleanly across working dirs.
  static Map<String, GameConfig> loadConfigsFromDisk([String? gameDataDir]) {
    final dir = gameDataDir ?? _resolveGameDataDir();
    GameConfig loadPair(String cropsFile, String boardFile) {
      final crops = jsonDecode(
        File('$dir/$cropsFile').readAsStringSync(),
      ) as Map<String, dynamic>;
      final board = jsonDecode(
        File('$dir/$boardFile').readAsStringSync(),
      ) as Map<String, dynamic>;
      return GameConfig.fromJson(cropsJson: crops, boardAndCardsJson: board);
    }

    return {
      'tuned': loadPair('tuned_crops.json', 'tuned_board_and_cards.json'),
      'baseline': loadPair('crops.json', 'default_board_and_cards.json'),
    };
  }

  static String _resolveGameDataDir() {
    const candidates = [
      '../../packages/game_data',
      'packages/game_data',
      '../game_data',
    ];
    for (final path in candidates) {
      if (File('$path/tuned_crops.json').existsSync()) {
        return path;
      }
    }
    throw StateError('Unable to locate packages/game_data directory.');
  }

  Future<void> start({String host = '127.0.0.1', int port = 8080}) async {
    _httpServer = await HttpServer.bind(host, port);
    _httpServer!.listen(_handleHttpRequest);
  }

  Future<void> close() async {
    for (final room in _rooms.values) {
      room.botTimer?.cancel();
      for (final ws in room.connections.keys.toList()) {
        await ws.close();
      }
    }
    _rooms.clear();
    await _httpServer?.close(force: true);
    _httpServer = null;
  }

  Future<void> _handleHttpRequest(HttpRequest request) async {
    request.response.headers
      ..set('Access-Control-Allow-Origin', '*')
      ..set('Access-Control-Allow-Methods', 'GET, OPTIONS');

    if (WebSocketTransformer.isUpgradeRequest(request)) {
      final ws = await WebSocketTransformer.upgrade(request);
      _attachClient(ws);
      return;
    }

    if (request.uri.path == '/health') {
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode({
        'status': 'ok',
        'rooms': _rooms.length,
      }));
      await request.response.close();
      return;
    }

    request.response.statusCode = HttpStatus.notFound;
    await request.response.close();
  }

  void _attachClient(WebSocket ws) {
    ws.listen(
      (raw) {
        if (raw is! String) {
          _sendError(ws, 'Unsupported binary frame.');
          return;
        }
        try {
          final msg = jsonDecode(raw) as Map<String, dynamic>;
          _handleMessage(ws, msg);
        } catch (e) {
          _sendError(ws, 'Invalid message: $e');
        }
      },
      onDone: () => _handleDisconnect(ws),
      onError: (_) => _handleDisconnect(ws),
    );
  }

  void _handleDisconnect(WebSocket ws) {
    for (final room in _rooms.values.toList()) {
      if (room.connections.remove(ws) != null) {
        if (room.connections.isEmpty) {
          room.botTimer?.cancel();
          _rooms.remove(room.code);
        } else {
          _broadcastRoomUpdated(room);
        }
      }
    }
  }

  void _handleMessage(WebSocket ws, Map<String, dynamic> msg) {
    final type = msg['type'] as String?;
    switch (type) {
      case 'create_room':
        _onCreateRoom(ws, msg);
      case 'join_room':
        _onJoinRoom(ws, msg);
      case 'add_bot':
        _onAddBot(ws, msg);
      case 'start_match':
        _onStartMatch(ws, msg);
      case 'dispatch_action':
        _onDispatchAction(ws, msg);
      case 'ping':
        _send(ws, {'type': 'pong'});
      default:
        _sendError(ws, 'Unknown message type: $type');
    }
  }

  void _onCreateRoom(WebSocket ws, Map<String, dynamic> msg) {
    final presetId = (msg['preset'] as String?) ?? 'tuned';
    final config = configsByPreset[presetId] ?? configsByPreset.values.first;
    final modeStr = (msg['mode'] as String?) ?? GameMode.competitive.name;
    final mode = GameMode.values.byName(modeStr);
    final seed = (msg['seed'] as int?) ?? 42;
    final hostName = ((msg['playerName'] as String?) ?? 'Farmer 1').trim();
    final requestedToken = _parseToken(msg['token'] as String?);
    final botCount = ((msg['botCount'] as int?) ?? 0).clamp(0, 7);

    final code = 'FARM-${++_roomSeq}';
    final room = _GameRoom(
      code: code,
      presetId: presetId,
      mode: mode,
      seed: seed,
      config: config,
      hostId: 'p1',
    );
    final hostSeat = RoomSeat(
      id: room.nextSeatId(),
      name: hostName.isEmpty ? 'Farmer 1' : hostName,
      token: room.nextAvailableToken(requestedToken),
      isBot: false,
    );
    room.seats.add(hostSeat);
    room.connections[ws] = hostSeat.id;

    for (var i = 0; i < botCount; i++) {
      if (room.seats.length >= 8) break;
      final id = room.nextSeatId();
      final seat = RoomSeat(
        id: id,
        name: 'Bot ${i + 1}',
        token: room.nextAvailableToken(),
        isBot: true,
        botPreference:
            BotCropPreference.values[i % BotCropPreference.values.length],
      );
      room.seats.add(seat);
      room.botsById[id] = HeuristicBot(cropPreference: seat.botPreference);
    }

    _rooms[code] = room;
    _sendJoined(ws, room, hostSeat.id);
    _broadcastRoomUpdated(room);
  }

  void _onJoinRoom(WebSocket ws, Map<String, dynamic> msg) {
    final code = (msg['roomCode'] as String? ?? '').trim().toUpperCase();
    final room = _rooms[code];
    if (room == null) {
      _sendError(ws, 'Room $code not found.');
      return;
    }
    if (room.state != null) {
      _sendError(ws, 'Match in $code has already started.');
      return;
    }
    if (room.seats.length >= 8) {
      _sendError(ws, 'Room $code already has 8 farmers.');
      return;
    }

    final name = ((msg['playerName'] as String?) ?? '').trim();
    final token = _parseToken(msg['token'] as String?);
    final seat = RoomSeat(
      id: room.nextSeatId(),
      name: name.isEmpty ? 'Farmer ${room.seats.length + 1}' : name,
      token: room.nextAvailableToken(token),
      isBot: false,
    );
    room.seats.add(seat);
    room.connections[ws] = seat.id;

    _sendJoined(ws, room, seat.id);
    _broadcastRoomUpdated(room);
  }

  void _onAddBot(WebSocket ws, Map<String, dynamic> msg) {
    final room = _roomForSender(ws, msg['roomCode'] as String?);
    if (room == null) return;
    if (room.connections[ws] != room.hostId) {
      _sendError(ws, 'Only the room host can add bots.');
      return;
    }
    if (room.state != null) {
      _sendError(ws, 'Cannot add bots after match starts.');
      return;
    }
    if (room.seats.length >= 8) {
      _sendError(ws, 'Maximum 8 seats allowed.');
      return;
    }

    final id = room.nextSeatId();
    final pref = BotCropPreference.values.firstWhere(
      (p) => p.name == msg['preference'],
      orElse: () => BotCropPreference.balanced,
    );
    final seat = RoomSeat(
      id: id,
      name: ((msg['name'] as String?) ?? 'Bot ${room.seats.length + 1}').trim(),
      token: room.nextAvailableToken(_parseToken(msg['token'] as String?)),
      isBot: true,
      botPreference: pref,
    );
    room.seats.add(seat);
    room.botsById[id] = HeuristicBot(cropPreference: pref);
    _broadcastRoomUpdated(room);
  }

  void _onStartMatch(WebSocket ws, Map<String, dynamic> msg) {
    final room = _roomForSender(ws, msg['roomCode'] as String?);
    if (room == null) return;
    if (room.connections[ws] != room.hostId) {
      _sendError(ws, 'Only the room host can start the match.');
      return;
    }
    if (room.seats.length < 2) {
      _sendError(ws, 'At least 2 seats are required to start.');
      return;
    }
    if (room.state != null) {
      _sendError(ws, 'Match already started.');
      return;
    }

    room.state = createInitialState(
      config: room.config,
      players: [for (final s in room.seats) (id: s.id, name: s.name)],
      playerTokens: [for (final s in room.seats) s.token],
      seed: room.seed,
      mode: room.mode,
    );
    _broadcastRoomUpdated(room);
    _broadcastState(room, actorName: room.seats.first.name);
    _scheduleBotStep(room);
  }

  void _onDispatchAction(WebSocket ws, Map<String, dynamic> msg) {
    final room = _roomForSender(ws, msg['roomCode'] as String?);
    if (room == null) return;
    final state = room.state;
    if (state == null) {
      _sendError(ws, 'Match has not started yet.');
      return;
    }
    final senderId = room.connections[ws]!;
    final expectedActorId = _actingPlayerId(state);
    if (senderId != expectedActorId) {
      _sendError(
        ws,
        'Not your turn (waiting on $expectedActorId, sender is $senderId).',
      );
      return;
    }

    final rawAction = msg['action'] as Map<String, dynamic>?;
    if (rawAction == null) {
      _sendError(ws, 'Missing action payload.');
      return;
    }
    final action = actionFromJson(rawAction);

    // Enforce seat identity inside player-scoped actions.
    if (action is PlaceBid && action.playerId != senderId) {
      _sendError(ws, 'Cannot bid on behalf of another player.');
      return;
    }
    if (action is PassAuction && action.playerId != senderId) {
      _sendError(ws, 'Cannot pass auction on behalf of another player.');
      return;
    }
    if (action is AcceptTrade && action.playerId != senderId) {
      _sendError(ws, 'Cannot accept trade on behalf of another player.');
      return;
    }
    if (action is RejectTrade && action.playerId != senderId) {
      _sendError(ws, 'Cannot reject trade on behalf of another player.');
      return;
    }

    try {
      room.state = applyAction(state, action, room.config);
      final actorName = room.seats
          .firstWhere((s) => s.id == senderId)
          .name;
      _broadcastState(room, actorName: actorName, lastAction: action);
      _scheduleBotStep(room);
    } on RuleViolationException catch (e) {
      _sendError(ws, e.message);
    } catch (e) {
      _sendError(ws, 'Invalid action: $e');
    }
  }

  void _scheduleBotStep(_GameRoom room) {
    room.botTimer?.cancel();
    final state = room.state;
    if (state == null || state.phase == TurnPhase.gameOver) return;
    final actorId = _actingPlayerId(state);
    final bot = room.botsById[actorId];
    if (bot == null) return;

    room.botTimer = Timer(botStepDelay, () {
      final latest = room.state;
      if (latest == null || latest.phase == TurnPhase.gameOver) return;
      final latestActor = _actingPlayerId(latest);
      final activeBot = room.botsById[latestActor];
      if (activeBot == null) return;

      final action = activeBot.chooseAction(latest, room.config);
      room.state = applyAction(latest, action, room.config);
      final actorName = room.seats
          .firstWhere((s) => s.id == latestActor)
          .name;
      _broadcastState(room, actorName: actorName, lastAction: action);
      _scheduleBotStep(room);
    });
  }

  _GameRoom? _roomForSender(WebSocket ws, String? codeRaw) {
    final code = (codeRaw ?? '').trim().toUpperCase();
    final room = _rooms[code];
    if (room == null) {
      _sendError(ws, 'Room $code not found.');
      return null;
    }
    if (!room.connections.containsKey(ws)) {
      _sendError(ws, 'You are not connected to room $code.');
      return null;
    }
    return room;
  }

  String _actingPlayerId(GameState state) {
    if (state.phase == TurnPhase.auction && state.auction != null) {
      return state.auction!.currentBidderId;
    }
    if (state.phase == TurnPhase.awaitingTradeResponse &&
        state.pendingTrade != null) {
      return state.pendingTrade!.toPlayerId;
    }
    if (state.phase == TurnPhase.resolvingDebt && state.pendingDebt != null) {
      return state.pendingDebt!.debtorId;
    }
    return state.currentPlayerId;
  }

  PlayerToken? _parseToken(String? raw) {
    if (raw == null) return null;
    for (final t in PlayerToken.values) {
      if (t.name == raw) return t;
    }
    return null;
  }

  void _sendJoined(WebSocket ws, _GameRoom room, String playerId) {
    _send(ws, {
      'type': 'room_joined',
      'roomCode': room.code,
      'playerId': playerId,
      'hostId': room.hostId,
      'preset': room.presetId,
      'mode': room.mode.name,
      'seed': room.seed,
      'seats': [for (final s in room.seats) s.toJson()],
      'started': room.state != null,
    });
  }

  void _broadcastRoomUpdated(_GameRoom room) {
    final payload = {
      'type': 'room_updated',
      'roomCode': room.code,
      'hostId': room.hostId,
      'preset': room.presetId,
      'mode': room.mode.name,
      'seed': room.seed,
      'seats': [for (final s in room.seats) s.toJson()],
      'started': room.state != null,
    };
    for (final client in room.connections.keys.toList()) {
      _send(client, payload);
    }
  }

  void _broadcastState(
    _GameRoom room, {
    required String actorName,
    GameAction? lastAction,
  }) {
    final state = room.state;
    if (state == null) return;
    final payload = {
      'type': 'state_snapshot',
      'roomCode': room.code,
      'preset': room.presetId,
      'seats': [for (final s in room.seats) s.toJson()],
      'state': stateToJson(state),
      'lastActorName': actorName,
      if (lastAction != null) 'lastAction': actionToJson(lastAction),
    };
    for (final client in room.connections.keys.toList()) {
      _send(client, payload);
    }
  }

  void _sendError(WebSocket ws, String message) {
    _send(ws, {'type': 'error', 'message': message});
  }

  void _send(WebSocket ws, Map<String, dynamic> payload) {
    if (ws.readyState == WebSocket.open) {
      ws.add(jsonEncode(payload));
    }
  }
}
