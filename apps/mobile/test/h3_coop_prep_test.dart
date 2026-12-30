import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';
import 'package:seasons_mobile/src/game_controller.dart';
import 'package:seasons_mobile/src/screens/game_screen.dart';
import 'package:seasons_mobile/src/widgets/match_overlays.dart';

GameConfig _loadTunedConfig() {
  final cropsJson = jsonDecode(
    File('assets/game_data/tuned_crops.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final boardJson = jsonDecode(
    File('assets/game_data/tuned_board_and_cards.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  return GameConfig.fromJson(
    cropsJson: cropsJson,
    boardAndCardsJson: boardJson,
  );
}

void main() {
  testWidgets(
      'H.3 CoopPrepCard shows next storm countdown and team cash gap from config before turn 1',
      (tester) async {
    final config = _loadTunedConfig();
    final ctrl = GameController(
      config: config,
      seats: const [
        SeatSetup(id: 'p1', name: 'Ada', isBot: false),
        SeatSetup(id: 'p2', name: 'Tunde', isBot: false),
      ],
      seed: 303,
      mode: GameMode.coop,
    );

    await tester.pumpWidget(
      MaterialApp(home: GameScreen(controller: ctrl)),
    );
    await tester.pump();

    final expectedCountdown = config.rules.coopAutoDisasterEveryNRounds;
    final expectedTarget = config.rules.coopWealthTarget;
    final expectedGap = expectedTarget - 3000;
    expect(find.byType(CoopPrepCard), findsOneWidget);
    expect(find.text('Co-op Prep — Before Turn 1'), findsOneWidget);
    expect(find.text('Next Storm in $expectedCountdown rounds'), findsOneWidget);
    expect(find.text('Team Cash Gap: \$$expectedGap'), findsOneWidget);
    expect(find.text('\$3000 / \$$expectedTarget target'), findsOneWidget);

    await tester.tap(find.text('Ready'));
    await tester.pump();
    expect(find.byType(CoopPrepCard), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
