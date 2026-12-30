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
  });
}
