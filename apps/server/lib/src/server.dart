import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:rules_engine/rules_engine.dart';
import 'package:simulator/simulator.dart';

class RoomSeat {
  final String id;
  final String name;
  final PlayerToken token;
  final bool isBot;
  final bool isBotTakeover;
  final bool isConnected;
  final BotCropPreference botPreference;

  const RoomSeat({
    required this.id,
    required this.name,
    required this.token,
    this.isBot = false,
    this.isBotTakeover = false,
    this.isConnected = true,
    this.botPreference = BotCropPreference.balanced,
  });

  RoomSeat copyWith({
    bool? isBotTakeover,
    bool? isConnected,
  }) {
    return RoomSeat(
      id: id,
      name: name,
      token: token,
      isBot: isBot,
      isBotTakeover: isBotTakeover ?? this.isBotTakeover,
      isConnected: isConnected ?? this.isConnected,
      botPreference: botPreference,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'token': token.name,
    'isBot': isBot,
    'isBotTakeover': isBotTakeover,
    'isConnected': isConnected,
    'botPreference': botPreference.name,
  };
}

class _GameRoom {
  final String code;
  final String presetId;
  final GameMode mode;
  final int seed;
  final GameConfig config;
  final int turnTimeoutMs;
  String hostId;
  final List<RoomSeat> seats = [];
  final Map<String, HeuristicBot> botsById = {};
  final Map<String, String> seatTokens = {};
  final Set<String> disconnectedTakeoverIds = {};
  final Map<WebSocket, String> connections = {};
  final List<GameAction> actionLog = [];
  GameState? state;
  Timer? botTimer;
  Timer? turnTimer;
  Timer? emptyRoomTimer;
  int? turnDeadlineEpochMs;
  int _nextSeatNum = 1;

  _GameRoom({
    required this.code,
    required this.presetId,
    required this.mode,
    required this.seed,
    required this.config,
    required this.hostId,
    this.turnTimeoutMs = 45000,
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

  bool isSeatConnected(String seatId) => connections.values.contains(seatId);
}

/// Authoritative WebSocket room server sharing [rules_engine] and [simulator].
class SeasonsGameServer {
  final Map<String, GameConfig> configsByPreset;
  final Duration botStepDelay;
  final int defaultTurnTimeoutMs;
  final Duration emptyRoomTtl;
  final int maxRooms;
  final int maxMessagesPerSecond;
  final void Function(String message)? onLog;
  final Map<String, _GameRoom> _rooms = {};
  final Map<WebSocket, List<int>> _msgTimestamps = {};
  final Random _tokenRng = Random.secure();
  HttpServer? _httpServer;
  int _roomSeq = 100;

  SeasonsGameServer({
    required this.configsByPreset,
    this.botStepDelay = const Duration(milliseconds: 220),
    this.defaultTurnTimeoutMs = 45000,
    this.emptyRoomTtl = const Duration(minutes: 5),
    this.maxRooms = 100,
    this.maxMessagesPerSecond = 25,
    this.onLog,
  });

  void _log(String msg) {
    final line = '[${DateTime.now().toUtc().toIso8601String()}] $msg';
    (onLog ?? stdout.writeln)(line);
  }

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
      room.turnTimer?.cancel();
      room.emptyRoomTimer?.cancel();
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

  bool _allowMessage(WebSocket ws) {
    if (maxMessagesPerSecond <= 0) return true;
    final now = DateTime.now().millisecondsSinceEpoch;
    final list = _msgTimestamps.putIfAbsent(ws, () => []);
    list.removeWhere((t) => now - t > 1000);
    if (list.length >= maxMessagesPerSecond) return false;
    list.add(now);
    return true;
  }

  void _attachClient(WebSocket ws) {
    ws.listen(
      (raw) {
        if (!_allowMessage(ws)) {
          _log('Rate limit exceeded for client socket');
          _sendError(ws, 'Rate limit exceeded. Slow down.');
          return;
        }
        if (raw is! String) {
          _sendError(ws, 'Unsupported binary frame.');
          return;
        }
        if (raw.length > 65536) {
          _sendError(ws, 'Message exceeds maximum allowed size.');
          return;
        }
        try {
          final decoded = jsonDecode(raw);
          if (decoded is! Map<String, dynamic>) {
            _sendError(ws, 'Message must be a JSON object.');
            return;
          }
          _handleMessage(ws, decoded);
        } catch (e) {
          _sendError(ws, 'Invalid message: $e');
        }
      },
      onDone: () {
        _msgTimestamps.remove(ws);
        _handleDisconnect(ws);
      },
      onError: (_) {
        _msgTimestamps.remove(ws);
        _handleDisconnect(ws);
      },
    );
  }

  String _generateSeatToken() {
    final bytes = List<int>.generate(16, (_) => _tokenRng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  void _handleDisconnect(WebSocket ws) {
    for (final room in _rooms.values.toList()) {
      final seatId = room.connections.remove(ws);
      if (seatId == null) continue;

      final seatIdx = room.seats.indexWhere((s) => s.id == seatId);
      final isStarted = room.state != null;

      if (isStarted && seatIdx != -1) {
        final seat = room.seats[seatIdx];
        if (!seat.isBot) {
          room.disconnectedTakeoverIds.add(seatId);
          room.botsById[seatId] = HeuristicBot(
            cropPreference: seat.botPreference,
          );
          room.seats[seatIdx] = seat.copyWith(
            isBotTakeover: true,
            isConnected: false,
          );
        }
      } else if (!isStarted && seatIdx != -1) {
        room.seats[seatIdx] = room.seats[seatIdx].copyWith(isConnected: false);
      }

      if (room.connections.isEmpty && !isStarted) {
        room.botTimer?.cancel();
        room.turnTimer?.cancel();
        room.emptyRoomTimer?.cancel();
        _rooms.remove(room.code);
      } else if (room.connections.isEmpty && isStarted) {
        room.emptyRoomTimer?.cancel();
        room.emptyRoomTimer = Timer(emptyRoomTtl, () {
          room.botTimer?.cancel();
          room.turnTimer?.cancel();
          _rooms.remove(room.code);
        });
        _scheduleNextStep(room);
      } else {
        _broadcastRoomUpdated(room);
        if (isStarted) {
          _scheduleNextStep(room);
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
      case 'reconnect_seat':
        _onReconnectSeat(ws, msg);
      case 'add_bot':
        _onAddBot(ws, msg);
      case 'start_match':
        _onStartMatch(ws, msg);
      case 'dispatch_action':
        _onDispatchAction(ws, msg);
      case 'get_replay':
        _onGetReplay(ws, msg);
      case 'ping':
        _send(ws, {'type': 'pong'});
      default:
        _sendError(ws, 'Unknown message type: $type');
    }
  }

  int _parseTurnTimeoutMs(Map<String, dynamic> msg) {
    final rawMs = msg['turnTimeoutMs'];
    if (rawMs is int) {
      if (rawMs <= 0) return 0;
      return rawMs.clamp(20, 600000);
    }
    final rawSec = msg['turnTimeoutSeconds'];
    if (rawSec is int) {
      if (rawSec <= 0) return 0;
      return (rawSec * 1000).clamp(1000, 600000);
    }
    return defaultTurnTimeoutMs;
  }

  void _onCreateRoom(WebSocket ws, Map<String, dynamic> msg) {
    if (_rooms.length >= maxRooms) {
      _sendError(ws, 'Server room limit reached ($maxRooms).');
      return;
    }
    final presetId = (msg['preset'] as String?) ?? 'tuned';
    final config = configsByPreset[presetId] ?? configsByPreset.values.first;
    final modeStr = (msg['mode'] as String?) ?? GameMode.competitive.name;
    final GameMode mode;
    try {
      mode = GameMode.values.byName(modeStr);
    } catch (_) {
      _sendError(ws, 'Invalid game mode: $modeStr');
      return;
    }
    final seed = (msg['seed'] is int) ? msg['seed'] as int : 42;
    final hostName = ((msg['playerName'] as String?) ?? 'Farmer 1').trim();
    final requestedToken = _parseToken(msg['token'] as String?);
    final botCount =
        ((msg['botCount'] is int) ? msg['botCount'] as int : 0).clamp(0, 7);
    final turnTimeoutMs = _parseTurnTimeoutMs(msg);

    final code = 'FARM-${++_roomSeq}';
    final room = _GameRoom(
      code: code,
      presetId: presetId,
      mode: mode,
      seed: seed,
      config: config,
      hostId: 'p1',
      turnTimeoutMs: turnTimeoutMs,
    );
    final hostSeat = RoomSeat(
      id: room.nextSeatId(),
      name: hostName.isEmpty ? 'Farmer 1' : hostName,
      token: room.nextAvailableToken(requestedToken),
      isBot: false,
      isConnected: true,
    );
    final hostToken = _generateSeatToken();
    room.seats.add(hostSeat);
    room.seatTokens[hostSeat.id] = hostToken;
    room.connections[ws] = hostSeat.id;

    for (var i = 0; i < botCount; i++) {
      if (room.seats.length >= 8) break;
      final id = room.nextSeatId();
      final seat = RoomSeat(
        id: id,
        name: 'Bot ${i + 1}',
        token: room.nextAvailableToken(),
        isBot: true,
        isConnected: true,
        botPreference:
            BotCropPreference.values[i % BotCropPreference.values.length],
      );
      room.seats.add(seat);
      room.botsById[id] = HeuristicBot(cropPreference: seat.botPreference);
    }

    _rooms[code] = room;
    _sendJoined(ws, room, hostSeat.id, seatToken: hostToken);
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
      isConnected: true,
    );
    final seatToken = _generateSeatToken();
    room.seats.add(seat);
    room.seatTokens[seat.id] = seatToken;
    room.connections[ws] = seat.id;

    _sendJoined(ws, room, seat.id, seatToken: seatToken);
    _broadcastRoomUpdated(room);
  }

  void _onReconnectSeat(WebSocket ws, Map<String, dynamic> msg) {
    final code = (msg['roomCode'] as String? ?? '').trim().toUpperCase();
    final room = _rooms[code];
    if (room == null) {
      _sendError(ws, 'Room $code not found.');
      return;
    }
    final playerId = (msg['playerId'] as String? ?? '').trim();
    final providedToken = (msg['seatToken'] as String? ?? '').trim();
    final seatIdx = room.seats.indexWhere((s) => s.id == playerId);
    if (seatIdx == -1 || room.seats[seatIdx].isBot) {
      _sendError(ws, 'Seat $playerId does not exist or is a bot.');
      return;
    }
    final expectedToken = room.seatTokens[playerId];
    if (expectedToken == null ||
        providedToken.isEmpty ||
        providedToken != expectedToken) {
      _sendError(ws, 'Invalid seat token for $playerId.');
      return;
    }
    if (room.isSeatConnected(playerId)) {
      _sendError(ws, 'Seat $playerId is already connected by another client.');
      return;
    }

    room.emptyRoomTimer?.cancel();
    room.connections[ws] = playerId;
    room.disconnectedTakeoverIds.remove(playerId);
    room.botsById.remove(playerId);
    room.seats[seatIdx] = room.seats[seatIdx].copyWith(
      isBotTakeover: false,
      isConnected: true,
    );

    _sendJoined(ws, room, playerId, seatToken: expectedToken);
    _broadcastRoomUpdated(room);
    if (room.state != null) {
      _sendStateTo(
        ws,
        room,
        actorName: room.seats[seatIdx].name,
      );
      _scheduleNextStep(room);
    }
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
      isConnected: true,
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
    _scheduleNextStep(room);
    _broadcastRoomUpdated(room);
    _broadcastState(room, actorName: room.seats.first.name);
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

    final rawAction = msg['action'];
    if (rawAction is! Map<String, dynamic>) {
      _sendError(ws, 'Missing or invalid action payload.');
      return;
    }
    final GameAction action;
    try {
      action = actionFromJson(rawAction);
    } catch (e) {
      _sendError(ws, 'Invalid action: $e');
      return;
    }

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
      room.actionLog.add(action);
      final actorName = room.seats
          .firstWhere((s) => s.id == senderId)
          .name;
      _scheduleNextStep(room);
      _broadcastState(room, actorName: actorName, lastAction: action);
    } on RuleViolationException catch (e) {
      _sendError(ws, e.message);
    } catch (e) {
      _sendError(ws, 'Invalid action: $e');
    }
  }

  void _onGetReplay(WebSocket ws, Map<String, dynamic> msg) {
    final room = _roomForSender(ws, msg['roomCode'] as String?);
    if (room == null) return;
    if (room.state == null) {
      _sendError(ws, 'Match has not started yet.');
      return;
    }
    final record = MatchReplayRecord(
      presetId: room.presetId,
      mode: room.mode,
      seed: room.seed,
      seats: [
        for (final s in room.seats)
          (id: s.id, name: s.name, token: s.token, isBot: s.isBot),
      ],
      actions: room.actionLog,
    );
    _send(ws, {
      'type': 'replay_record',
      'roomCode': room.code,
      'replay': record.toJson(),
    });
  }

  void _scheduleNextStep(_GameRoom room) {
    room.botTimer?.cancel();
    room.turnTimer?.cancel();
    room.turnDeadlineEpochMs = null;

    final state = room.state;
    if (state == null || state.phase == TurnPhase.gameOver) return;
    final actorId = _actingPlayerId(state);
    final bot = room.botsById[actorId];
    if (bot != null) {
      _scheduleBotStep(room);
      return;
    }

    if (room.turnTimeoutMs > 0) {
      room.turnDeadlineEpochMs =
          DateTime.now().millisecondsSinceEpoch + room.turnTimeoutMs;
      room.turnTimer = Timer(
        Duration(milliseconds: room.turnTimeoutMs),
        () => _onTurnTimerExpired(room, actorId),
      );
    }
  }

  void _onTurnTimerExpired(_GameRoom room, String timedOutActorId) {
    final latest = room.state;
    if (latest == null || latest.phase == TurnPhase.gameOver) return;
    final currentActor = _actingPlayerId(latest);
    if (currentActor != timedOutActorId) return;
    if (room.botsById.containsKey(currentActor)) return;

    final fallback = _chooseAutoFallbackAction(latest, currentActor);
    if (fallback == null) return;

    try {
      room.state = applyAction(latest, fallback, room.config);
      room.actionLog.add(fallback);
      final actorName = room.seats
          .firstWhere((s) => s.id == currentActor)
          .name;
      _scheduleNextStep(room);
      _broadcastState(
        room,
        actorName: '$actorName (auto)',
        lastAction: fallback,
        timedOut: true,
      );
    } on RuleViolationException {
      // Fallback safely to EndTurn if phase allows, otherwise ignore.
    }
  }

  GameAction? _chooseAutoFallbackAction(GameState state, String actorId) {
    switch (state.phase) {
      case TurnPhase.weatherTurn:
        return const TriggerWeatherDisaster();
      case TurnPhase.awaitingRoll:
        return const RollDice();
      case TurnPhase.awaitingBuyDecision:
        return const DeclineBuy();
      case TurnPhase.auction:
        return PassAuction(actorId);
      case TurnPhase.resolvingDebt:
        return const AutoResolveDebt();
      case TurnPhase.awaitingTradeResponse:
        return RejectTrade(actorId);
      case TurnPhase.postRoll:
        return const EndTurn();
      case TurnPhase.gameOver:
        return null;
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
      room.actionLog.add(action);
      final seat = room.seats.firstWhere((s) => s.id == latestActor);
      final actorName =
          seat.isBotTakeover ? '${seat.name} (bot)' : seat.name;
      _scheduleNextStep(room);
      _broadcastState(room, actorName: actorName, lastAction: action);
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

  void _sendJoined(
    WebSocket ws,
    _GameRoom room,
    String playerId, {
    required String seatToken,
  }) {
    _send(ws, {
      'type': 'room_joined',
      'roomCode': room.code,
      'playerId': playerId,
      'seatToken': seatToken,
      'hostId': room.hostId,
      'preset': room.presetId,
      'mode': room.mode.name,
      'seed': room.seed,
      'turnTimeoutMs': room.turnTimeoutMs,
      if (room.turnDeadlineEpochMs != null)
        'turnDeadlineEpochMs': room.turnDeadlineEpochMs,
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
      'turnTimeoutMs': room.turnTimeoutMs,
      if (room.turnDeadlineEpochMs != null)
        'turnDeadlineEpochMs': room.turnDeadlineEpochMs,
      'seats': [for (final s in room.seats) s.toJson()],
      'started': room.state != null,
    };
    for (final client in room.connections.keys.toList()) {
      _send(client, payload);
    }
  }

  Map<String, dynamic> _buildStatePayload(
    _GameRoom room, {
    required String actorName,
    GameAction? lastAction,
    bool timedOut = false,
  }) {
    return {
      'type': 'state_snapshot',
      'roomCode': room.code,
      'preset': room.presetId,
      'turnTimeoutMs': room.turnTimeoutMs,
      if (room.turnDeadlineEpochMs != null)
        'turnDeadlineEpochMs': room.turnDeadlineEpochMs,
      'seats': [for (final s in room.seats) s.toJson()],
      'state': stateToJson(room.state!),
      'lastActorName': actorName,
      if (lastAction != null) 'lastAction': actionToJson(lastAction),
      if (timedOut) 'timedOut': true,
    };
  }

  void _sendStateTo(
    WebSocket ws,
    _GameRoom room, {
    required String actorName,
    GameAction? lastAction,
  }) {
    if (room.state == null) return;
    _send(
      ws,
      _buildStatePayload(
        room,
        actorName: actorName,
        lastAction: lastAction,
      ),
    );
  }

  void _broadcastState(
    _GameRoom room, {
    required String actorName,
    GameAction? lastAction,
    bool timedOut = false,
  }) {
    if (room.state == null) return;
    final payload = _buildStatePayload(
      room,
      actorName: actorName,
      lastAction: lastAction,
      timedOut: timedOut,
    );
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
