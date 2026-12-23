import 'dart:io';

import 'package:seasons_server/seasons_server.dart';

Future<void> main(List<String> args) async {
  var host = '0.0.0.0';
  var port = 8080;

  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--port' && i + 1 < args.length) {
      port = int.tryParse(args[i + 1]) ?? port;
    } else if (args[i] == '--host' && i + 1 < args.length) {
      host = args[i + 1];
    }
  }

  final configs = SeasonsGameServer.loadConfigsFromDisk();
  final server = SeasonsGameServer(configsByPreset: configs);
  await server.start(host: host, port: port);
  stdout.writeln(
    'Seasons WebSocket server listening on ws://$host:${server.port} (health: /health)',
  );
}
