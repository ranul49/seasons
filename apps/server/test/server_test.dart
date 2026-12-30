import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:rules_engine/rules_engine.dart';
import 'package:seasons_server/seasons_server.dart';
import 'package:test/test.dart';

Future<List<Map<String, dynamic>>> _collectMessages(
  Stream<dynamic> stream,
) {
  final list = <Map<String, dynamic>>[];
  stream.listen((raw) {
    list.add(jsonDecode(raw as String) as Map<String, dynamic>);
  });
  return Future.value(list);
}

Future<Map<String, dynamic>> _waitFor(
  List<Map<String, dynamic>> messages,
  bool Function(Map<String, dynamic>) testFn,
) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (DateTime.now().isBefore(deadline)) {
    for (final m in messages) {
      if (testFn(m)) return m;
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  throw TimeoutException('Timed out waiting for matching WebSocket message.');
}

void main() {
  group('SeasonsGameServer WebSocket Authority', () {
    test('creates room, joins 2 players, rejects out-of-turn action, and syncs RollDice',
        () async {
      final server = SeasonsGameServer(
        configsByPreset: SeasonsGameServer.loadConfigsFromDisk(),
        botStepDelay: Duration.zero,
      );
      await server.start(host: '127.0.0.1', port: 0);
      addTearDown(server.close);

      final url = 'ws://127.0.0.1:${server.port}';
      final ws1 = await WebSocket.connect(url);
      final ws2 = await WebSocket.connect(url);
      addTearDown(() async {
        await ws1.close();
        await ws2.close();
      });

      final msgs1 = await _collectMessages(ws1.asBroadcastStream());
      final msgs2 = await _collectMessages(ws2.asBroadcastStream());

      // Player 1 creates room
      ws1.add(jsonEncode({
        'type': 'create_room',
        'playerName': 'Ada',
        'token': 'tractor',
        'preset': 'tuned',
        'seed': 42,
      }));
      final joined1 = await _waitFor(
        msgs1,
        (m) => m['type'] == 'room_joined',
      );
      final roomCode = joined1['roomCode'] as String;
      expect(joined1['playerId'], 'p1');

      // Player 2 joins room
      ws2.add(jsonEncode({
        'type': 'join_room',
        'roomCode': roomCode,
        'playerName': 'Tunde',
        'token': 'sickle',
      }));
      final joined2 = await _waitFor(
        msgs2,
        (m) => m['type'] == 'room_joined',
      );
      expect(joined2['playerId'], 'p2');

      // Start match
      ws1.add(jsonEncode({'type': 'start_match', 'roomCode': roomCode}));
      final snap1 = await _waitFor(
        msgs1,
        (m) => m['type'] == 'state_snapshot',
      );
      final snap2 = await _waitFor(
        msgs2,
        (m) => m['type'] == 'state_snapshot',
      );
      expect(snap1['state'], snap2['state']);

      // Out-of-turn action from p2 must be rejected cleanly
      ws2.add(jsonEncode({
        'type': 'dispatch_action',
        'roomCode': roomCode,
        'action': actionToJson(const RollDice()),
      }));
      final err = await _waitFor(msgs2, (m) => m['type'] == 'error');
      expect(err['message'], contains('Not your turn'));

      // Authoritative p1 roll succeeds and broadcasts identical updated state
      msgs1.clear();
      msgs2.clear();
      ws1.add(jsonEncode({
        'type': 'dispatch_action',
        'roomCode': roomCode,
        'action': actionToJson(const RollDice()),
      }));
      final rolled1 = await _waitFor(
        msgs1,
        (m) => m['type'] == 'state_snapshot',
      );
      final rolled2 = await _waitFor(
        msgs2,
        (m) => m['type'] == 'state_snapshot',
      );
      final parsed1 = stateFromJson(rolled1['state'] as Map<String, dynamic>);
      final parsed2 = stateFromJson(rolled2['state'] as Map<String, dynamic>);
      expect(parsed1.lastRoll, isNotNull);
      expect(parsed1.players.first.position, parsed2.players.first.position);
      expect(parsed1.players.first.position, greaterThan(0));
    });

    test('validates and rejects out-of-phase SellPropertyToBank and AutoResolveDebt actions cleanly',
        () async {
      final server = SeasonsGameServer(
        configsByPreset: SeasonsGameServer.loadConfigsFromDisk(),
        botStepDelay: Duration.zero,
      );
      await server.start(host: '127.0.0.1', port: 0);
      addTearDown(server.close);

      final url = 'ws://127.0.0.1:${server.port}';
      final ws1 = await WebSocket.connect(url);
      final ws2 = await WebSocket.connect(url);
      addTearDown(() async {
        await ws1.close();
        await ws2.close();
      });

      final msgs1 = await _collectMessages(ws1.asBroadcastStream());
      final msgs2 = await _collectMessages(ws2.asBroadcastStream());

      ws1.add(jsonEncode({
        'type': 'create_room',
        'playerName': 'Ada',
        'preset': 'tuned',
        'seed': 99,
      }));
      final joined1 =
          await _waitFor(msgs1, (m) => m['type'] == 'room_joined');
      final roomCode = joined1['roomCode'] as String;

      ws2.add(jsonEncode({
        'type': 'join_room',
        'roomCode': roomCode,
        'playerName': 'Tunde',
      }));
      await _waitFor(msgs2, (m) => m['type'] == 'room_joined');
      ws1.add(jsonEncode({'type': 'start_match', 'roomCode': roomCode}));
      await _waitFor(msgs1, (m) => m['type'] == 'state_snapshot');

      msgs1.clear();
      ws1.add(jsonEncode({
        'type': 'dispatch_action',
        'roomCode': roomCode,
        'action': actionToJson(const SellPropertyToBank(1)),
      }));
      final sellErr = await _waitFor(msgs1, (m) => m['type'] == 'error');
      expect(sellErr['message'], contains('resolving a debt'));

      msgs1.clear();
      ws1.add(jsonEncode({
        'type': 'dispatch_action',
        'roomCode': roomCode,
        'action': actionToJson(const AutoResolveDebt()),
      }));
      final autoErr = await _waitFor(msgs1, (m) => m['type'] == 'error');
      expect(autoErr['message'], contains('resolving a debt'));
    });

    test('H.11 per-turn timer expiry triggers auto-roll and auto-end/decline fallbacks',
        () async {
      final server = SeasonsGameServer(
        configsByPreset: SeasonsGameServer.loadConfigsFromDisk(),
        botStepDelay: Duration.zero,
      );
      await server.start(host: '127.0.0.1', port: 0);
      addTearDown(server.close);

      final url = 'ws://127.0.0.1:${server.port}';
      final ws1 = await WebSocket.connect(url);
      final ws2 = await WebSocket.connect(url);
      addTearDown(() async {
        await ws1.close();
        await ws2.close();
      });

      final msgs1 = await _collectMessages(ws1.asBroadcastStream());
      final msgs2 = await _collectMessages(ws2.asBroadcastStream());

      ws1.add(jsonEncode({
        'type': 'create_room',
        'playerName': 'Ada',
        'preset': 'tuned',
        'seed': 77,
        'turnTimeoutMs': 60,
      }));
      final joined1 =
          await _waitFor(msgs1, (m) => m['type'] == 'room_joined');
      final roomCode = joined1['roomCode'] as String;
      expect(joined1['turnTimeoutMs'], 60);
      expect((joined1['seatToken'] as String).length, greaterThanOrEqualTo(16));

      ws2.add(jsonEncode({
        'type': 'join_room',
        'roomCode': roomCode,
        'playerName': 'Tunde',
      }));
      await _waitFor(msgs2, (m) => m['type'] == 'room_joined');

      ws1.add(jsonEncode({'type': 'start_match', 'roomCode': roomCode}));
      await _waitFor(msgs1, (m) => m['type'] == 'state_snapshot');
      msgs1.clear();

      // Do nothing as p1 — timer should auto-roll and advance turn.
      final autoSnap = await _waitFor(
        msgs1,
        (m) =>
            m['type'] == 'state_snapshot' &&
            m['timedOut'] == true &&
            m['lastAction'] != null,
      );
      expect(autoSnap['lastActorName'], contains('(auto)'));
      final parsed = stateFromJson(autoSnap['state'] as Map<String, dynamic>);
      expect(parsed.lastRoll, isNotNull);
    });

    test('H.11 disconnect triggers bot takeover, reconnect restores seat, second client rejected, and replay matches',
        () async {
      final configs = SeasonsGameServer.loadConfigsFromDisk();
      final server = SeasonsGameServer(
        configsByPreset: configs,
        botStepDelay: const Duration(milliseconds: 20),
      );
      await server.start(host: '127.0.0.1', port: 0);
      addTearDown(server.close);

      final url = 'ws://127.0.0.1:${server.port}';
      final ws1 = await WebSocket.connect(url);
      final ws2 = await WebSocket.connect(url);
      addTearDown(() async {
        await ws1.close();
        await ws2.close();
      });

      final msgs1 = await _collectMessages(ws1.asBroadcastStream());
      final msgs2 = await _collectMessages(ws2.asBroadcastStream());

      ws1.add(jsonEncode({
        'type': 'create_room',
        'playerName': 'Ada',
        'preset': 'tuned',
        'seed': 123,
        'turnTimeoutMs': 0,
      }));
      final joined1 =
          await _waitFor(msgs1, (m) => m['type'] == 'room_joined');
      final roomCode = joined1['roomCode'] as String;
      final p1Token = joined1['seatToken'] as String;

      ws2.add(jsonEncode({
        'type': 'join_room',
        'roomCode': roomCode,
        'playerName': 'Tunde',
      }));
      final joined2 =
          await _waitFor(msgs2, (m) => m['type'] == 'room_joined');
      final p2Token = joined2['seatToken'] as String;

      ws1.add(jsonEncode({'type': 'start_match', 'roomCode': roomCode}));
      await _waitFor(msgs1, (m) => m['type'] == 'state_snapshot');

      // Second client trying to take p1's seat while p1 is still connected -> rejected
      final thiefWs = await WebSocket.connect(url);
      addTearDown(thiefWs.close);
      final thiefMsgs = await _collectMessages(thiefWs.asBroadcastStream());

      thiefWs.add(jsonEncode({
        'type': 'reconnect_seat',
        'roomCode': roomCode,
        'playerId': 'p1',
        'seatToken': 'wrong-token',
      }));
      final badTokErr = await _waitFor(thiefMsgs, (m) => m['type'] == 'error');
      expect(badTokErr['message'], contains('Invalid seat token'));

      thiefMsgs.clear();
      thiefWs.add(jsonEncode({
        'type': 'reconnect_seat',
        'roomCode': roomCode,
        'playerId': 'p1',
        'seatToken': p1Token,
      }));
      final occupiedErr =
          await _waitFor(thiefMsgs, (m) => m['type'] == 'error');
      expect(occupiedErr['message'], contains('already connected'));

      // Illegal action from disconnected/unauthenticated socket -> rejected
      thiefMsgs.clear();
      thiefWs.add(jsonEncode({
        'type': 'dispatch_action',
        'roomCode': roomCode,
        'action': {'type': 'totallyIllegalAction'},
      }));
      final illegalErr =
          await _waitFor(thiefMsgs, (m) => m['type'] == 'error');
      expect(illegalErr['message'], contains('not connected'));

      // Disconnect p1 -> bot takes over p1 and executes RollDice automatically
      msgs2.clear();
      await ws1.close();
      final takeoverUpdate = await _waitFor(
        msgs2,
        (m) =>
            m['type'] == 'room_updated' &&
            (m['seats'] as List).any(
              (s) => s['id'] == 'p1' && s['isBotTakeover'] == true,
            ),
      );
      expect(takeoverUpdate['roomCode'], roomCode);

      final botActedSnap = await _waitFor(
        msgs2,
        (m) =>
            m['type'] == 'state_snapshot' &&
            (m['lastActorName'] as String).contains('(bot)'),
      );
      expect(botActedSnap['lastAction'], isNotNull);

      // Reconnect p1 with valid seatToken -> restores human seat
      final ws1Reconnect = await WebSocket.connect(url);
      addTearDown(ws1Reconnect.close);
      final msgs1Re =
          await _collectMessages(ws1Reconnect.asBroadcastStream());
      ws1Reconnect.add(jsonEncode({
        'type': 'reconnect_seat',
        'roomCode': roomCode,
        'playerId': 'p1',
        'seatToken': p1Token,
      }));
      final reJoined =
          await _waitFor(msgs1Re, (m) => m['type'] == 'room_joined');
      expect(reJoined['playerId'], 'p1');
      final reSnap =
          await _waitFor(msgs1Re, (m) => m['type'] == 'state_snapshot');
      expect(
        (reSnap['seats'] as List).firstWhere((s) => s['id'] == 'p1')['isBotTakeover'],
        isFalse,
      );

      // Verify illegal action type from the currently active seat is rejected
      final activeActorId = (reSnap['state'] as Map<String, dynamic>)['currentPlayerId'] as String;
      final activeWs = activeActorId == 'p1' ? ws1Reconnect : ws2;
      final activeMsgs = activeActorId == 'p1' ? msgs1Re : msgs2;
      activeMsgs.clear();
      activeWs.add(jsonEncode({
        'type': 'dispatch_action',
        'roomCode': roomCode,
        'action': {'type': 'unknownAction'},
      }));
      final badActErr = await _waitFor(activeMsgs, (m) => m['type'] == 'error');
      expect(badActErr['message'], contains('Invalid action'));
      expect(p2Token, isNotEmpty);

      // Replay verification: get_replay matches live state deterministically
      msgs1Re.clear();
      ws1Reconnect.add(jsonEncode({'type': 'get_replay', 'roomCode': roomCode}));
      final replayMsg =
          await _waitFor(msgs1Re, (m) => m['type'] == 'replay_record');
      final record =
          MatchReplayRecord.fromJson(replayMsg['replay'] as Map<String, dynamic>);
      expect(record.actions, isNotEmpty);
      var replayed = createInitialState(
        config: configs['tuned']!,
        players: [for (final s in record.seats) (id: s.id, name: s.name)],
        playerTokens: [for (final s in record.seats) s.token],
        seed: record.seed,
        mode: record.mode,
      );
      for (final a in record.actions) {
        replayed = applyAction(replayed, a, configs['tuned']!);
      }
      final liveState = stateFromJson(reSnap['state'] as Map<String, dynamic>);
      expect(stateToJson(replayed), equals(stateToJson(liveState)));
    });

    test('H.12 enforces maxRooms and per-socket rate limiting', () async {
      final server = SeasonsGameServer(
        configsByPreset: SeasonsGameServer.loadConfigsFromDisk(),
        botStepDelay: Duration.zero,
        maxRooms: 1,
        maxMessagesPerSecond: 3,
      );
      await server.start(host: '127.0.0.1', port: 0);
      addTearDown(server.close);

      final url = 'ws://127.0.0.1:${server.port}';
      final ws1 = await WebSocket.connect(url);
      final ws2 = await WebSocket.connect(url);
      addTearDown(() async {
        await ws1.close();
        await ws2.close();
      });

      final msgs1 = await _collectMessages(ws1.asBroadcastStream());
      final msgs2 = await _collectMessages(ws2.asBroadcastStream());

      ws1.add(jsonEncode({'type': 'create_room', 'playerName': 'Ada'}));
      await _waitFor(msgs1, (m) => m['type'] == 'room_joined');

      // Second room exceeds maxRooms=1
      ws2.add(jsonEncode({'type': 'create_room', 'playerName': 'Tunde'}));
      final roomErr = await _waitFor(msgs2, (m) => m['type'] == 'error');
      expect(roomErr['message'], contains('room limit'));

      // Exceeding maxMessagesPerSecond=3 triggers rate limit error
      msgs1.clear();
      for (var i = 0; i < 5; i++) {
        ws1.add(jsonEncode({'type': 'ping'}));
      }
      final rateErr = await _waitFor(msgs1, (m) => m['type'] == 'error');
      expect(rateErr['message'], contains('Rate limit'));
    });
  });
}
