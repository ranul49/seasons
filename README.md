# Seasons: Farm to Market

A turn-based, dice-and-tile farm-to-market board game built as a Dart + Flutter monorepo (`v0.9.0`). Players buy farms across 8 color groups, plant and harvest 9 crops across 4 seasons, store harvests in depots, sell into a supply-and-demand market at market stalls, develop farms through a 6-tier upgrade ladder, trade, bid in live auctions, and weather disasters in **Competitive** or **Co-op** mode (up to 8 players, local or online).

---

## Monorepo Structure

| Path | Description |
|---|---|
| `packages/game_data/` | JSON configs for crops (`crops.json`, `tuned_crops.json`), 44-tile 8-color-group board, regions, disaster cards, and two event decks (`default_board_and_cards.json`, `tuned_board_and_cards.json`). |
| `packages/rules_engine/` | Pure, deterministic Dart rules engine (`applyAction(state, action, config) -> GameState`) with zero Flutter or `dart:io` imports, seeded `(seed, counter)` RNG, and `MatchReplayRecord` v2 JSON serialization (`66` unit tests). |
| `packages/simulator/` | Heuristic bots (`HeuristicBot`) and batch simulation runner (`SimulationRunner`, `bin/simulate.dart`) for balance and economy benchmarking (`5` tests). |
| `apps/server/` | Authoritative Dart WebSocket server (`SeasonsGameServer`) with room codes (`FARM-101`), configurable per-turn timers + auto-fallbacks, disconnect bot takeover, 128-bit `seatToken` reconnect, replay export, per-socket rate limiting, `MAX_ROOMS`, `Dockerfile`, and `fly.toml` (`5` tests). |
| `apps/mobile/` | Mobile-first Flutter app (Android, Web/Chrome, Windows) featuring Lobby, Match Setup (2–8 farm-object tokens), Corner Mini-Map with building silhouettes, Board Track View, Supply-Chain Mini-Pill, My Farm, Market, Card Reveal, Auction/Debt/Trade modals, Replay Viewer, and CC0 audio/haptics (`28` tests). |
| `docs/` | [ARCHITECTURE.md](docs/ARCHITECTURE.md) (game rules, engine architecture, and WebSocket protocol) and [DEPLOYMENT.md](docs/DEPLOYMENT.md) (Fly.io, Render, and Cloud Run deployment guide). |

---

## Quick Start

### 1. Run Pure Dart Tests & Simulator
```bash
cd packages/rules_engine && dart pub get && dart analyze && dart test
cd ../simulator && dart pub get && dart analyze && dart test && dart run bin/simulate.dart
```

### 2. Run the Authoritative WebSocket Server
```bash
cd apps/server && dart pub get && dart analyze && dart test
dart run bin/server.dart --host 0.0.0.0 --port 8080
# Health check: curl http://localhost:8080/health
```

### 3. Run the Flutter App
```bash
cd apps/mobile
flutter pub get
flutter analyze
flutter test
flutter run -d chrome
```

> **Note on JSON assets:** `apps/mobile/assets/game_data/` mirrors `packages/game_data/`. Any edit to `packages/game_data/*.json` must be copied to `apps/mobile/assets/game_data/` (enforced by `apps/mobile/test/widget_test.dart`).

---

## Further Documentation

- **[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)** — Full rules reference, engine design, replay format, and WebSocket protocol.
- **[docs/DEPLOYMENT.md](docs/DEPLOYMENT.md)** — Hosting comparison (Fly.io, Render, Google Cloud Run), security controls (`wss://`, rate limiting, `seatToken`), Docker build, and Windows PowerShell deploy steps.
- **[apps/mobile/assets/audio/LICENSES.md](apps/mobile/assets/audio/LICENSES.md)** — CC0 audio asset attribution.
