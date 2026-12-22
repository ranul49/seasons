# Seasons — Farm-to-Market Board Game (Dart + Flutter Monorepo)

A turn-based, dice-and-tile supply-chain board game built around a pure deterministic Dart rules engine. Players buy farms, market stalls, depots, and transport routes, plant and harvest crops across four seasons, sell into a dynamic supply-and-demand market, manage upgrades and mortgages, and survive weather and disaster cards in Competitive or Co-op mode.

## Packages & Apps

- `packages/game_data`: JSON configurations for crops, board regions/tiles, event cards, and disaster cards (`crops.json`, `default_board_and_cards.json`, plus simulation-tuned `tuned_crops.json` and `tuned_board_and_cards.json`).
- `packages/rules_engine`: Pure, deterministic Dart rules engine (`applyAction(state, action, config) -> GameState`) with zero Flutter or `dart:io` dependencies, seeded `(seed, counter)` RNG, and 43 unit tests.
- `packages/simulator`: Heuristic bot players and batch simulation runner (`bin/simulate.dart`) for tuning game length, Co-op difficulty, and crop balance.
- `apps/mobile`: Mobile-first Flutter app (Android/iOS + Chrome web) wired to `rules_engine` and `simulator` (Lobby, Season Banner, Corner Mini-Map, Board Track View, My Farm, Market, and Auction/Debt/Trade panels).

## Running Tests, Simulator & Flutter App

```bash
cd packages/rules_engine && dart pub get && dart analyze && dart test
cd packages/simulator && dart pub get && dart analyze && dart test && dart run bin/simulate.dart
```

```bash
cd apps/mobile
flutter pub get
flutter analyze
flutter test
flutter run -d chrome
```
