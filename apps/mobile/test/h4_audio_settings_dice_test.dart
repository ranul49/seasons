import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rules_engine/rules_engine.dart';
import 'package:seasons_mobile/src/game_controller.dart';
import 'package:seasons_mobile/src/screens/game_screen.dart';
import 'package:seasons_mobile/src/screens/lobby_screen.dart';
import 'package:seasons_mobile/src/services/game_feedback.dart';
import 'package:seasons_mobile/src/services/settings_store.dart';
import 'package:seasons_mobile/src/widgets/animated_dice.dart';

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
  test('H.4 all 5 CC0 WAV assets and LICENSES.md exist in assets/audio/', () {
    for (final fx in SoundEffect.values) {
      expect(File(fx.assetPath).existsSync(), isTrue, reason: fx.assetPath);
    }
    expect(File('assets/audio/LICENSES.md').existsSync(), isTrue);
  });

  test('H.4 SettingsStore persists soundEnabled and hapticsEnabled', () {
    final tmpPath =
        '${Directory.systemTemp.path}/seasons_test_settings_${DateTime.now().microsecondsSinceEpoch}.json';
    addTearDown(() {
      final f = File(tmpPath);
      if (f.existsSync()) f.deleteSync();
    });

    final store1 = SettingsStore(filePath: tmpPath);
    expect(store1.soundEnabled, isTrue);
    expect(store1.hapticsEnabled, isTrue);
    store1.setSoundEnabled(false);
    store1.setHapticsEnabled(false);

    final store2 = SettingsStore(filePath: tmpPath);
    expect(store2.soundEnabled, isFalse);
    expect(store2.hapticsEnabled, isFalse);
  });

  test('H.4 GameController triggers sounds/haptics when enabled and suppresses when disabled',
      () {
    final prevStore = SettingsStore.instance;
    final prevSound = GameFeedback.onSoundPlayed;
    final prevHaptic = GameFeedback.onHapticPlayed;
    SettingsStore.instance = SettingsStore.memory();
    final playedSounds = <SoundEffect>[];
    final playedHaptics = <String>[];
    GameFeedback.onSoundPlayed = playedSounds.add;
    GameFeedback.onHapticPlayed = playedHaptics.add;
    addTearDown(() {
      SettingsStore.instance = prevStore;
      GameFeedback.onSoundPlayed = prevSound;
      GameFeedback.onHapticPlayed = prevHaptic;
    });

    final config = _loadTunedConfig();
    final ctrl = GameController(
      config: config,
      seats: const [
        SeatSetup(id: 'p1', name: 'Ada', isBot: false),
        SeatSetup(id: 'p2', name: 'Tunde', isBot: false),
      ],
      seed: 404,
    );
    addTearDown(ctrl.dispose);

    expect(ctrl.dispatch(const RollDice()), isTrue);
    expect(playedSounds, contains(SoundEffect.diceTumble));
    expect(playedHaptics, contains('diceRoll'));

    playedSounds.clear();
    playedHaptics.clear();
    ctrl.setSoundEnabled(false);
    ctrl.setHapticsEnabled(false);
    expect(SettingsStore.instance.soundEnabled, isFalse);
    expect(SettingsStore.instance.hapticsEnabled, isFalse);

    // Next roll must suppress both sound and haptics
    if (ctrl.state.phase == TurnPhase.postRoll && !ctrl.state.canRollAgain) {
      ctrl.dispatch(const EndTurn());
    }
    ctrl.dispatch(const RollDice());
    expect(playedSounds, isEmpty);
    expect(playedHaptics, isEmpty);
  });

  testWidgets('H.4 Lobby and GameScreen expose Sound and Haptics toggles',
      (tester) async {
    final prevStore = SettingsStore.instance;
    SettingsStore.instance = SettingsStore.memory();
    addTearDown(() => SettingsStore.instance = prevStore);

    await tester.pumpWidget(const MaterialApp(home: LobbyScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Sound Effects'), findsOneWidget);
    expect(find.text('Haptic Feedback'), findsOneWidget);

    await tester.tap(find.text('Sound Effects'));
    await tester.pump();
    expect(SettingsStore.instance.soundEnabled, isFalse);

    final config = _loadTunedConfig();
    final ctrl = GameController(
      config: config,
      seats: const [
        SeatSetup(id: 'p1', name: 'Ada', isBot: false),
        SeatSetup(id: 'p2', name: 'Tunde', isBot: false),
      ],
      seed: 405,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(MaterialApp(home: GameScreen(controller: ctrl)));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Audio & Haptics'), findsOneWidget);
    await tester.tap(find.text('Haptic Feedback'));
    await tester.pump();
    expect(ctrl.hapticsEnabled, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('H.4 AnimatedDicePair shows tap-and-hold charge bar and rolls on release',
      (tester) async {
    var rolls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnimatedDicePair(
            die1: 2,
            die2: 5,
            rollTick: 1,
            canRoll: true,
            onTap: () => rolls++,
          ),
        ),
      ),
    );

    final center = tester.getCenter(find.byType(AnimatedDicePair));
    final gesture = await tester.startGesture(center);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Charging roll...'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(rolls, equals(0));

    await gesture.up();
    await tester.pump();
    expect(rolls, equals(1));
  });
}
