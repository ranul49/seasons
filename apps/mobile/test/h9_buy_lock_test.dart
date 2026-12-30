import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';
import 'package:seasons_mobile/src/screens/lobby_screen.dart';

void main() {
  test('H.9 default RuleSettings and tuned config have lapsBeforeBuy == 1', () {
    expect(const RuleSettings().lapsBeforeBuy, 1);

    final cropsJson = jsonDecode(
      File('assets/game_data/tuned_crops.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final boardJson = jsonDecode(
      File('assets/game_data/tuned_board_and_cards.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final cfg = GameConfig.fromJson(
      cropsJson: cropsJson,
      boardAndCardsJson: boardJson,
    );
    expect(cfg.rules.lapsBeforeBuy, 1);

    final overrideBoard = jsonDecode(jsonEncode(boardJson)) as Map<String, dynamic>;
    (overrideBoard['rules'] as Map<String, dynamic>)['lapsBeforeBuy'] = 2;
    final cfg2 = GameConfig.fromJson(
      cropsJson: cropsJson,
      boardAndCardsJson: overrideBoard,
    );
    expect(cfg2.rules.lapsBeforeBuy, 2);
  });

  testWidgets('H.9 Lobby settings allows selecting 1 or 2 Start passes',
      (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await tester.pumpWidget(
      const MaterialApp(home: LobbyScreen()),
    );
    await tester.pump();

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('1 Pass'), findsOneWidget);
    expect(find.text('2 Passes'), findsOneWidget);

    await tester.tap(find.text('2 Passes'));
    await tester.pump();

    final seg = tester.widget<SegmentedButton<int>>(
      find.byType(SegmentedButton<int>),
    );
    expect(seg.selected, {2});
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
