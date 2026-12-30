import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';
import 'package:seasons_mobile/main.dart';
import 'package:seasons_mobile/src/game_controller.dart';
import 'package:seasons_mobile/src/screens/game_screen.dart';
import 'package:seasons_mobile/src/widgets/card_reveal.dart';
import 'package:seasons_mobile/src/widgets/match_overlays.dart';
import 'package:seasons_mobile/src/widgets/mini_map.dart';
import 'package:seasons_mobile/src/widgets/property_card.dart';
import 'package:seasons_mobile/src/widgets/turn_modals.dart';

void main() {
  testWidgets('Lobby renders and starts a game onto Board, Farm, and Market tabs',
      (tester) async {
    await tester.pumpWidget(const SeasonsApp());
    expect(find.text('SEASONS'), findsOneWidget);
    expect(find.text('PLAY COMPETITIVE'), findsOneWidget);
    expect(find.text('CO-OP HARVEST'), findsOneWidget);
    expect(find.text('Quick Play (3 Farmers)'), findsOneWidget);

    await tester.tap(find.text('Quick Play (3 Farmers)'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();

    expect(find.text('Tap dice to roll'), findsOneWidget);
    expect(find.text('Planting • Year 1'), findsOneWidget);
    expect(find.text('FARM-TO-MARKET SUPPLY LOOP'), findsOneWidget);
    expect(find.text('Buy & Plant'), findsOneWidget);
    expect(find.text('Sell at Stalls'), findsOneWidget);

    // Tap the dice directly on the board to roll 2d6 for Player 1
    await tester.ensureVisible(find.text('Tap dice to roll'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tap dice to roll'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Text &&
            ((w.data?.startsWith('Total ') ?? false) ||
                (w.data?.contains('DOUBLES!') ?? false)),
      ),
      findsWidgets,
    );

    // Switch to My Farm tab and Market tab
    await tester.tap(find.text('My Farm'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Depot Storage'), findsOneWidget);

    await tester.tap(find.text('Market'));
    await tester.pumpAndSettle();
    expect(find.text('Live Crop Prices'), findsOneWidget);
    expect(find.text('Wheat'), findsOneWidget);
  });

  testWidgets('GameController loads tuned assets and steps bot turns cleanly',
      (tester) async {
    final cropsJson = jsonDecode(
      File('assets/game_data/tuned_crops.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final boardJson = jsonDecode(
      File('assets/game_data/tuned_board_and_cards.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final config = GameConfig.fromJson(
      cropsJson: cropsJson,
      boardAndCardsJson: boardJson,
    );

    final controller = GameController(
      config: config,
      seats: const [
        SeatSetup(id: 'p1', name: 'Human', isBot: false),
        SeatSetup(id: 'p2', name: 'Bot', isBot: true),
      ],
      seed: 77,
      mode: GameMode.competitive,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(controller: controller, ownsController: false),
      ),
    );
    expect(controller.state.currentPlayerId, 'p1');
    expect(controller.dispatch(const RollDice()), isTrue);
    await tester.pump();

    if (controller.state.phase == TurnPhase.postRoll &&
        !controller.state.canRollAgain) {
      expect(controller.dispatch(const EndTurn()), isTrue);
      expect(controller.isCurrentActorBot, isTrue);
      expect(controller.stepBotOnce(), isTrue);
      await tester.pump();
    }

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('PropertyDeedCard shows upgrade costs, returns, and mortgage values',
      (tester) async {
    final cropsJson = jsonDecode(
      File('assets/game_data/tuned_crops.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final boardJson = jsonDecode(
      File('assets/game_data/tuned_board_and_cards.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final config = GameConfig.fromJson(
      cropsJson: cropsJson,
      boardAndCardsJson: boardJson,
    );

    final controller = GameController(
      config: config,
      seats: const [
        SeatSetup(id: 'p1', name: 'Ada', isBot: false),
        SeatSetup(id: 'p2', name: 'Tunde', isBot: false),
      ],
      seed: 88,
    );

    // Tile 1 is Riverside Farm (price 60); board tiles hold their own names directly.
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(controller: controller, ownsController: false),
      ),
    );
    // Both center card stacks and all tile names are shown directly on BoardMiniMap.
    final boardFinder = find.byType(BoardMiniMap);
    expect(boardFinder, findsOneWidget);
    expect(
      find.descendant(of: boardFinder, matching: find.text('Courier Post')),
      findsWidgets,
    );
    expect(
      find.descendant(of: boardFinder, matching: find.text("Farmer's Guild")),
      findsWidgets,
    );
    expect(
      find.descendant(of: boardFinder, matching: find.text('Riverside Farm')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: boardFinder, matching: find.text('Royal Valley')),
      findsOneWidget,
    );

    await tester.tap(
      find.descendant(of: boardFinder, matching: find.text('Riverside Farm')),
    );
    await tester.pumpAndSettle();

    final deedFinder = find.byType(PropertyDeedCard);
    expect(deedFinder, findsOneWidget);
    expect(
      find.descendant(of: deedFinder, matching: find.text('Purchase Price')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: deedFinder, matching: find.text('\$60')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: deedFinder,
        matching: find.text('Site Rent (Unowned Set)'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: deedFinder, matching: find.text('\$2')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: deedFinder,
        matching: find.text('With Full Color Set + Soil'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: deedFinder, matching: find.text('With 4 Greenhouses')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: deedFinder, matching: find.text('Mortgage Return')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: deedFinder, matching: find.text('+\$30')),
      findsOneWidget,
    );

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    // Verify Route PropertyDeedCard (Tile 6: Timber Road, exponential 1..4 routes: $25..$200)
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: PropertyDeedCard(controller: controller, tileIndex: 6),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('If 1 Route Owned'), findsOneWidget);
    expect(find.text('\$25 toll'), findsOneWidget);
    expect(find.text('If 4 Routes Owned'), findsOneWidget);
    expect(find.text('\$200 toll'), findsOneWidget);

    // Verify top-tier Monopoly Deed Card (Tile 43: Royal Valley, $400 price, G.0b scaled costs, $2,373 GH4 / $3,153 Conservatory rent)
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: PropertyDeedCard(controller: controller, tileIndex: 43),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('\$400'), findsOneWidget);
    expect(find.text('\$50'), findsOneWidget);
    expect(find.textContaining('\$250 (sell +\$125)'), findsOneWidget);
    expect(find.textContaining('\$375–\$563'), findsOneWidget);
    expect(find.textContaining('\$625 (sell +\$312)'), findsOneWidget);
    expect(find.textContaining('\$2373 rent'), findsOneWidget);
    expect(find.text('With Export Conservatory'), findsOneWidget);
    expect(find.textContaining('\$3153 rent'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('Card deck inspector and animated card reveal dialog render and dismiss',
      (tester) async {
    final cropsJson = jsonDecode(
      File('assets/game_data/tuned_crops.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final boardJson = jsonDecode(
      File('assets/game_data/tuned_board_and_cards.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final config = GameConfig.fromJson(
      cropsJson: cropsJson,
      boardAndCardsJson: boardJson,
    );

    final controller = GameController(
      config: config,
      seats: const [
        SeatSetup(id: 'p1', name: 'Ada', isBot: false),
        SeatSetup(id: 'p2', name: 'Tunde', isBot: false),
      ],
      seed: 91,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(controller: controller, ownsController: false),
      ),
    );
    await tester.pumpAndSettle();

    // Tapping Courier Post card stack on BoardMiniMap opens deck inspector.
    final boardFinder = find.byType(BoardMiniMap);
    await tester.tap(
      find.descendant(of: boardFinder, matching: find.text('Courier Post')).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Courier Post Stack'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    // Render LatestCardBanner + open showCardDrawDialog via tap.
    const sampleCard = DrawnCardRecord(
      seq: 1,
      isDisaster: false,
      actorId: 'p1',
      actorName: 'Ada',
      actorToken: PlayerToken.tractor,
      drawnByBot: false,
      deckId: 'farmersGuild',
      deckTitle: "Farmer's Guild",
      cardId: 'test_grant',
      title: 'Harvest Grant',
      description: 'Collect a \$100 grant for seasonal seeds.',
      effectBadge: '+\$100 Grant',
      eventEffectKind: EventEffectKind.changeMoney,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: LatestCardBanner(
                card: sampleCard,
                onTap: () => showCardDrawDialog(context, sampleCard),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('View'), findsOneWidget);
    await tester.tap(find.text('View'));
    await tester.pumpAndSettle();

    expect(find.text('Harvest Grant'), findsOneWidget);
    expect(find.text('+\$100 Grant'), findsOneWidget);
    expect(find.text('Collect & Continue'), findsOneWidget);
    await tester.tap(find.text('Collect & Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Harvest Grant'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('Lobby adds up to 8 players with farm object tokens and starts game cleanly',
      (tester) async {
    await tester.pumpWidget(const SeasonsApp());
    await tester.tap(find.text('PLAY COMPETITIVE'));
    await tester.pumpAndSettle();

    expect(find.text('Match Setup'), findsOneWidget);
    expect(find.text('Players (3/8)'), findsOneWidget);

    for (var n = 4; n <= 8; n++) {
      await tester.ensureVisible(find.text('Add Seat'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add Seat'));
      await tester.pumpAndSettle();
    }

    await tester.scrollUntilVisible(
      find.text('Players (8/8)'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Players (8/8)'), findsOneWidget);
    expect(find.text('Add Seat'), findsNothing);
    expect(find.text('Tractor'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Windmill'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Windmill'), findsOneWidget);

    await tester.ensureVisible(find.text('Start Game'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start Game'));
    for (var i = 0; i < 40 && find.text('Tap dice to roll').evaluate().isEmpty; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pumpAndSettle();
    }

    expect(find.text('Tap dice to roll'), findsOneWidget);
    expect(find.text('Farmer Ada'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('Mobile bundled JSON assets match packages/game_data source files', () {
    const names = [
      'crops.json',
      'tuned_crops.json',
      'default_board_and_cards.json',
      'tuned_board_and_cards.json',
    ];
    for (final name in names) {
      final canonical =
          File('../../packages/game_data/$name').readAsStringSync();
      final bundled = File('assets/game_data/$name').readAsStringSync();
      expect(bundled, canonical, reason: 'Mismatch for $name');
    }
  });

  testWidgets('Home exposes Online Room and Load Replay; Co-op HUD, handoff, and ReplayViewer work',
      (tester) async {
    await tester.pumpWidget(const SeasonsApp());
    expect(find.text('Online Room'), findsOneWidget);
    expect(find.text('Load Replay'), findsOneWidget);

    final cropsJson = jsonDecode(
      File('assets/game_data/tuned_crops.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final boardJson = jsonDecode(
      File('assets/game_data/tuned_board_and_cards.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final config = GameConfig.fromJson(
      cropsJson: cropsJson,
      boardAndCardsJson: boardJson,
    );

    final controller = GameController(
      config: config,
      seats: const [
        SeatSetup(id: 'p1', name: 'Ada', isBot: false, token: PlayerToken.tractor),
        SeatSetup(id: 'p2', name: 'Tunde', isBot: false, token: PlayerToken.sickle),
      ],
      seed: 105,
      mode: GameMode.coop,
      passAndPlayHandoff: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(controller: controller, ownsController: false),
      ),
    );
    expect(find.text('Co-op Harvest Command'), findsOneWidget);

    // Advance Ada's turn cleanly to trigger PassDeviceHandoffCard for Tunde
    expect(controller.dispatch(const RollDice()), isTrue);
    await tester.pumpAndSettle();
    if (controller.state.phase == TurnPhase.postRoll &&
        !controller.state.canRollAgain) {
      expect(controller.dispatch(const EndTurn()), isTrue);
      await tester.pumpAndSettle();
      expect(find.text('PASS DEVICE TO NEXT FARMER'), findsOneWidget);
      await tester.ensureVisible(find.text("I'm Tunde — Ready"));
      await tester.pumpAndSettle();
      await tester.tap(find.text("I'm Tunde — Ready"));
      await tester.pumpAndSettle();
      expect(find.text('Tap dice to roll'), findsOneWidget);
    }

    // Export deterministic replay and open ReplayViewerScreen
    final record = controller.exportReplayRecord();
    expect(record.actions, isNotEmpty);
    await tester.pumpWidget(
      MaterialApp(
        home: ReplayViewerScreen(config: config, record: record),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Match Replay (Seed 105)'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Standings at Step'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Standings at Step'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('Interactive Farmer Guide and clarity hints render cleanly',
      (tester) async {
    final cropsJson = jsonDecode(
      File('assets/game_data/tuned_crops.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final boardJson = jsonDecode(
      File('assets/game_data/tuned_board_and_cards.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final config = GameConfig.fromJson(
      cropsJson: cropsJson,
      boardAndCardsJson: boardJson,
    );

    final baseState = createInitialState(
      config: config,
      players: const [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
      seed: 202,
      mode: GameMode.competitive,
    );
    final customState = baseState.copyWith(
      phase: TurnPhase.postRoll,
      players: [
        baseState.players[0].copyWith(
          position: 1,
          startPassCount: 0,
          plantings: const [
            PlantedCrop(tileIndex: 3, cropId: 'corn', seasonsGrown: 1),
          ],
        ),
        baseState.players[1],
      ],
    );

    final controller = GameController(
      config: config,
      seats: const [
        SeatSetup(id: 'p1', name: 'Ada', isBot: false, token: PlayerToken.tractor),
        SeatSetup(id: 'p2', name: 'Tunde', isBot: false, token: PlayerToken.sickle),
      ],
      seed: 202,
      mode: GameMode.competitive,
      initialState: customState,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(controller: controller, ownsController: false),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Buy locked (0/1 Start passes)'), findsOneWidget);
    expect(find.textContaining('Harvest blocked: Depot space'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.help_outline_rounded));
    await tester.pumpAndSettle();
    expect(find.text('1. Quiet Laps & Auctions'), findsOneWidget);

    await tester.tap(find.text('Next Tip'));
    await tester.pumpAndSettle();
    expect(find.text('2. Plant & Depot Storage'), findsOneWidget);

    await tester.tap(find.text('Next Tip'));
    await tester.pumpAndSettle();
    expect(find.text('3. Market Stall Selling'), findsOneWidget);

    await tester.tap(find.text('Next Tip'));
    await tester.pumpAndSettle();
    expect(find.text('4. Sets, Upgrades & Storms'), findsOneWidget);

    await tester.tap(find.text('Start Farming!'));
    await tester.pumpAndSettle();
    expect(find.text('4. Sets, Upgrades & Storms'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets(
      'F.2 UI shows near-insolvency warning, Case 3 property selector, and resolves debt',
      (tester) async {
    final cropsJson = jsonDecode(
      File('assets/game_data/tuned_crops.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final boardJson = jsonDecode(
      File('assets/game_data/tuned_board_and_cards.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final config = GameConfig.fromJson(
      cropsJson: cropsJson,
      boardAndCardsJson: boardJson,
    );

    final base = createInitialState(
      config: config,
      players: const [(id: 'p1', name: 'Ada'), (id: 'p2', name: 'Tunde')],
      seed: 303,
    );

    // 1) Low cash warning banner + strip icon when p1 cash < opponent threat.
    final warningState = base.copyWith(
      phase: TurnPhase.awaitingRoll,
      players: [
        base.players[0].copyWith(money: 20),
        base.players[1],
      ],
      tiles: [
        for (final t in base.tiles)
          if (t.index == 1 || t.index == 3)
            t.copyWith(
              ownerId: 'p2',
              upgrades: const {UpgradeType.soil, UpgradeType.irrigation},
            )
          else
            t,
      ],
    );
    final warnCtrl = GameController(
      config: config,
      seats: const [
        SeatSetup(id: 'p1', name: 'Ada', isBot: false),
        SeatSetup(id: 'p2', name: 'Tunde', isBot: false),
      ],
      seed: 303,
      initialState: warningState,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(controller: warnCtrl, ownsController: false),
      ),
    );
    await tester.pump();
    expect(find.textContaining('Low cash warning: \$20'), findsOneWidget);
    expect(find.byTooltip('Close to insolvency'), findsWidgets);

    // 2) Case 3 property selector during resolvingDebt.
    final case3State = base.copyWith(
      phase: TurnPhase.resolvingDebt,
      pendingDebt: const PendingDebt(
        debtorId: 'p1',
        creditorId: 'p2',
        amount: 45,
        reason: 'toll:farm',
      ),
      players: [
        base.players[0].copyWith(money: 20),
        base.players[1].copyWith(money: 400),
      ],
      tiles: [
        for (final t in base.tiles)
          if (t.index == 1 || t.index == 7) t.copyWith(ownerId: 'p1') else t,
      ],
    );
    final case3Ctrl = GameController(
      config: config,
      seats: const [
        SeatSetup(id: 'p1', name: 'Ada', isBot: false),
        SeatSetup(id: 'p2', name: 'Tunde', isBot: false),
      ],
      seed: 304,
      initialState: case3State,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: DebtResolutionPanel(controller: case3Ctrl)),
      ),
    );
    await tester.pump();
    await tester.tap(find.textContaining('Choose Properties to Sell'));
    await tester.pumpAndSettle();

    expect(find.text('Sell Properties to Bank (Case 3)'), findsOneWidget);
    await tester.tap(find.text('Auto-Pick Lowest'));
    await tester.pump();
    await tester.tap(find.text('Sell & Pay \$45'));
    await tester.pumpAndSettle();

    expect(case3Ctrl.state.phase, TurnPhase.postRoll);
    expect(case3Ctrl.state.tiles[1].ownerId, isNull);
    expect(case3Ctrl.state.tiles[7].ownerId, 'p1');
    expect(case3Ctrl.state.players[0].money, 5);

    await tester.pumpWidget(const SizedBox.shrink());
    warnCtrl.dispose();
    case3Ctrl.dispose();
  });

  testWidgets(
      'F.2 UI shows Bankruptcy confirmation with exact losses and handles timeout auto-sell',
      (tester) async {
    final cropsJson = jsonDecode(
      File('assets/game_data/tuned_crops.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final boardJson = jsonDecode(
      File('assets/game_data/tuned_board_and_cards.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final config = GameConfig.fromJson(
      cropsJson: cropsJson,
      boardAndCardsJson: boardJson,
    );

    final base = createInitialState(
      config: config,
      players: const [
        (id: 'p1', name: 'Ada'),
        (id: 'p2', name: 'Tunde'),
        (id: 'p3', name: 'Chidi'),
      ],
      seed: 305,
    );

    // 1) Confirmation dialog listing exact losses for Case 5 bank debt.
    final unpayableState = base.copyWith(
      phase: TurnPhase.resolvingDebt,
      pendingDebt: const PendingDebt(
        debtorId: 'p1',
        creditorId: null,
        amount: 200,
        reason: 'levy',
      ),
      players: [
        base.players[0].copyWith(
          money: 15,
          getOutCards: 1,
          storage: const [CropLot(cropId: 'wheat', batches: 2)],
          plantings: const [PlantedCrop(tileIndex: 1, cropId: 'corn')],
        ),
        base.players[1],
        base.players[2],
      ],
      tiles: [
        for (final t in base.tiles)
          if (t.index == 1) t.copyWith(ownerId: 'p1', isMortgaged: true) else t,
      ],
    );
    final bankCtrl = GameController(
      config: config,
      seats: const [
        SeatSetup(id: 'p1', name: 'Ada', isBot: false),
        SeatSetup(id: 'p2', name: 'Tunde', isBot: false),
        SeatSetup(id: 'p3', name: 'Chidi', isBot: false),
      ],
      seed: 305,
      initialState: unpayableState,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: DebtResolutionPanel(controller: bankCtrl)),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Declare Bankruptcy...'));
    await tester.pumpAndSettle();

    expect(find.text('Confirm Bankruptcy to Bank (Case 5)'), findsOneWidget);
    expect(find.textContaining('Cash lost: \$15'), findsOneWidget);
    expect(find.textContaining('Riverside Farm [Mortgaged]'), findsOneWidget);
    expect(find.textContaining('2x Wheat'), findsOneWidget);
    expect(find.textContaining('Corn @ Riverside Farm'), findsOneWidget);

    await tester.tap(find.text('Confirm Bankruptcy'));
    await tester.pumpAndSettle();
    expect(bankCtrl.state.players[0].role, PlayerRole.weather);
    expect(bankCtrl.state.tiles[1].ownerId, isNull);
    expect(bankCtrl.state.pendingAuctionTiles, isEmpty);

    // 2) Timeout auto-resolution chooses lowest bank price first.
    final timeoutState = base.copyWith(
      phase: TurnPhase.resolvingDebt,
      pendingDebt: const PendingDebt(
        debtorId: 'p1',
        creditorId: 'p2',
        amount: 45,
        reason: 'toll:farm',
      ),
      players: [
        base.players[0].copyWith(money: 20),
        base.players[1].copyWith(money: 400),
        base.players[2],
      ],
      tiles: [
        for (final t in base.tiles)
          if (t.index == 1 || t.index == 7) t.copyWith(ownerId: 'p1') else t,
      ],
    );
    final timeoutCtrl = GameController(
      config: config,
      seats: const [
        SeatSetup(id: 'p1', name: 'Ada', isBot: false),
        SeatSetup(id: 'p2', name: 'Tunde', isBot: false),
        SeatSetup(id: 'p3', name: 'Chidi', isBot: false),
      ],
      seed: 306,
      initialState: timeoutState,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DebtResolutionPanel(controller: timeoutCtrl, timeoutSeconds: 2),
        ),
      ),
    );
    expect(find.text('Auto in 2s'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(timeoutCtrl.state.phase, TurnPhase.postRoll);
    expect(timeoutCtrl.state.tiles[1].ownerId, isNull);
    expect(timeoutCtrl.state.tiles[7].ownerId, 'p1');
    expect(timeoutCtrl.state.players[0].money, 5);

    await tester.pumpWidget(const SizedBox.shrink());
    bankCtrl.dispose();
    timeoutCtrl.dispose();
  });
}
