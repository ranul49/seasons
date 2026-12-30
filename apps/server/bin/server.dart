import 'dart:io';

import 'package:seasons_server/seasons_server.dart';

Future<void> main(List<String> args) async {
  var host = Platform.environment['HOST'] ?? '0.0.0.0';
  var port = int.tryParse(Platform.environment['PORT'] ?? '') ?? 8080;
  var maxRooms = int.tryParse(Platform.environment['MAX_ROOMS'] ?? '') ?? 100;
  var defaultTimeoutMs =
      int.tryParse(Platform.environment['TURN_TIMEOUT_MS'] ?? '') ?? 45000;

  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--port' && i + 1 < args.length) {
      port = int.tryParse(args[i + 1]) ?? port;
    } else if (args[i] == '--host' && i + 1 < args.length) {
      host = args[i + 1];
    }
  }

  final configs = SeasonsGameServer.loadConfigsFromDisk();
  final server = SeasonsGameServer(
    configsByPreset: configs,
    maxRooms: maxRooms,
    defaultTurnTimeoutMs: defaultTimeoutMs,
  );
  await server.start(host: host, port: port);
  stdout.writeln(
    '[seasons_server] listening on ws://$host:${server.port} '
    '(health: /health, maxRooms: $maxRooms, turnTimeoutMs: $defaultTimeoutMs)',
  );
}
