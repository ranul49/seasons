# Seasons: Architecture & Rules Reference (`v0.9.0`)

## 1. Game Design Overview

### Board & Turn Loop
- **44-tile loop** (`0..43`), with corners at `0` (Start / Harvest Gate), `11` (Customs Hold), `22` (Fallow Grounds), and `33` (Border Inspection).
- **8 color groups** of Farms (six 3-farm groups and two 2-farm groups), plus **3 Depots**, **3 Market Stalls**, **4 Transport Routes**, **6 Event Tiles** (Farmer's Guild & Courier Post), and **2 Levy Tiles**.
- **Movement:** Roll two 6-sided dice. Doubles grant an extra roll; three consecutive doubles send the player to **Customs Hold** without collecting Start payout.
- **Season Clock:** Four abstract seasons (`Planting`, `Growing`, `Harvest`, `Off-season`). Configurable via `SeasonAdvanceRule` (`everyRound` default, `everyNRounds`, or `leaderStartPasses`).
- **Buy Lock & Auctions:** Players must pass Start `lapsBeforeBuy` times (`1` by default, `2` selectable in Lobby Settings) before buying tiles directly on landing. Declined purchases trigger a live auction open to all players (including locked players).

### Farm Supply Chain & Market
- **9 Crops** across three tiers:
  - **Staples:** `wheat`, `corn`, `rice`
  - **Cash Crops:** `soybeans`, `cotton`, `sugarcane`, `coffee`
  - **Perishables:** `tomatoes`, `potatoes`
- **Planting & Harvesting:** Planting costs cash and occurs in `Planting`. Harvesting requires available storage (`baseStorageCapacity` = `2` by default, plus owned Depots or temporary seasonal capacity gained by paying another player's Depot toll). Ripe unharvested crops wait in the field without spoiling; harvested lots spoil if held past `shelfLifeSeasons`.
- **Selling:** Crops are sold FIFO at **Market Stalls** (with `marketSellBonus` = `$15`). Each batch sold lowers that crop's market price by `sellImpact`; prices recover `marketRecoveryPerSeason` steps toward `basePrice` each season with Harvest/Off-season nudges.

### Region Ownership, Upgrades & Rent
- **Full Color Group:** Doubles rent on un-upgraded farms and grants `+1` extra batch per harvest on every farm in the group.
- **6-Tier Upgrade Ladder (rent-only):** `soil` → `irrigation` → `greenhouse 1..4` → `conservatory`.
  - Upgrades require owning the full color group and must be built and sold **evenly** across the group.
  - Global bank caps: **32 greenhouses** and **12 conservatories** (buying a conservatory returns 4 greenhouses to the bank).
  - `irrigation` and greenhouses/conservatory reduce disaster severity progressively (`25%` per level).
  - Upgrades must be sold back to the bank (at 50%) before trading a farm; if a trade breaks a full group, remaining upgrades on that group are stripped.

### Event Decks, Levies & Customs Hold
- **Farmer's Guild** (crop yields, planting discounts/surcharges, market shifts) and **Courier Post** (movement, cash, and *Get Out of Customs Hold*). Drawn cards cycle back to the bottom of the deck.
- **Customs Hold:** Exit by paying `customsHoldFee`, using a *Get Out* card, or rolling doubles (up to 3 attempts before forced payment).

### Debt Resolution (Cases 1–5) & Game Modes
When a player owes more cash than they hold:
1. **Cases 1–2 (Cash-raising):** Mortgage un-upgraded properties (`50%` of price; lift at loan + `10%`), sell upgrades back at `50%`, or emergency-sell stored crops at distress price (`50%` of market).
2. **Case 3 (Forced bank property sales):** If cash + selling properties to the bank at `50%` (minus outstanding mortgage loan) covers the debt, the player sells only as many properties as needed (human chooses; bots/timeouts sell lowest bank price first) and stays in the game. Sold tiles become unowned.
3. **Case 4 (Bankrupt to player):** Creditor receives all properties, upgrades, mortgages, and cash; crops return to the bank; debtor becomes **Weather** (draws a random disaster card each turn).
4. **Case 5 (Bankrupt to bank):** All properties return unowned to the bank (upgrades/mortgages cleared); debtor becomes **Weather**.
- **Co-op Mode:** Players share `coopWealthTarget` (`$6,150` in tuned config), face periodic escalating storms (`coopAutoDisasterEveryNRounds`), and lose together if any player cannot pay a debt.

---

## 2. Technical Architecture

### Pure Deterministic Rules Engine (`packages/rules_engine`)
- Entry point: `applyAction(GameState state, GameAction action, GameConfig config) -> GameState`.
- Immutable state (`GameState`, `Player`, `TileState`, `MarketState`) and sealed `GameAction` hierarchy.
- Deterministic RNG driven by `(seed, rngCounter)` — works identically across Dart VM, Flutter mobile, and web.
- JSON serialization (`stateToJson` / `stateFromJson`, `actionToJson` / `actionFromJson`, `MatchReplayRecord` v2).

### Authoritative WebSocket Server (`apps/server`)
- Shares `rules_engine` and `simulator` directly.
- **Room lifecycle:** `create_room` (`FARM-101`), `join_room`, `add_bot`, `start_match`, `dispatch_action`, `reconnect_seat`, `get_replay`, `ping`, and `GET /health`.
- **Seat security & resilience:**
  - Issues a 128-bit `Random.secure()` `seatToken` privately in `room_joined`.
  - Disconnecting mid-match triggers `HeuristicBot` takeover (`isBotTakeover: true`). Reconnecting with `reconnect_seat` + `seatToken` restores human control; duplicate active connections to the same seat are rejected.
  - Configurable per-room `turnTimeoutMs` (`45000ms` default) executes deterministic fallbacks (`RollDice`, `DeclineBuy`, `PassAuction`, `AutoResolveDebt`, `RejectTrade`, `EndTurn`) on expiry.
  - Per-socket sliding-window rate limit (`25 msg/s`), 64 KB frame cap, `MAX_ROOMS` cap (`100`), and UTC stdout logging.

### Mobile & Web Client (`apps/mobile`)
- `GameController` manages local hot-seat/bot games and online `RemoteRoomClient` (`web_socket_channel`) rooms.
- UI includes `LobbyScreen`, `GameScreen` (board track view + corner `MiniMap` with `MiniMapBuildingSilhouettes` + `SupplyChainMiniPill` + `AnimatedDicePair` with hold-to-charge), `FarmScreen`, `MarketScreen`, `CoopPrepCard`, `ReplayViewer`, and `SettingsStore` (persisted sound/haptics toggles + 5 CC0 WAV effects).
