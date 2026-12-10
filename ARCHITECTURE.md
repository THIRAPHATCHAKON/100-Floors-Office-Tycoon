# Architecture & Code Guide — 100 Floors Office Tycoon

## 1. Animation & Visual FX Pipeline
- **R15 Character & NPC Rigging (`EmployeeRigBuilder.luau`):**
  - Builds stylized R15 employee rigs (skin tone, outfit, hair/accessories, rarity aura).
  - Anchors only `HumanoidRootPart`, disables unnecessary `Humanoid` state machine / physics evaluation (`EvaluateStateMachine = false`, `AutomaticScalingEnabled = false`) to save server CPU.
- **Distance-Culled Client NPC Animations (`NpcAnimatorClient.client.luau`):**
  - Server sets the initial seated/standing joint pose (`Motor6D.C0`) once and attaches a `CollectionService` tag (`"TypingNPC"` or `"WavingNPC"`).
  - `NpcAnimatorClient` runs a single ~15 FPS `Heartbeat` loop on the client and only animates tagged NPCs within **75 studs** of `CurrentCamera`, eliminating server-side `Motor6D.C0` network replication lag.
- **Roll & UI Animations (`RollAnimationClient.client.luau`, `ClientMain.client.luau`, `FeedbackFXClient.client.luau`):**
  - Uses `TweenService` for button press squash/stretch (`MouseButton1Down` / `MouseButton1Up`), toast slide-in/out banners, floating `+$Cash` popups, and gacha reveal cards with rarity-colored glow borders.

## 2. Server-Client Architecture & Data Flow
- **`ServerMain.server.luau`**: Entry point — boots `MapGenerationService`, wires all `RemoteEvent`s with rate limits & validation, handles `PlayerAdded` / `PlayerRemoving`, and starts background loops (`DataManager`, `IncomeService`, `TycoonService`, `LeaderboardService`).
- **`DataManager.luau`**: Loads/saves `PlayerProfile` via `DataStoreService`, reconciles schema fields, auto-saves every 60s, and flushes on `BindToClose`.
- **`CurrencyService.luau` & `IncomeService.luau`**: Authoritative Cash/Gems/Rebirths/Upgrades + 1-second server AFK income loop + `leaderstats` sync.
- **`PlotService.luau`, `BuildingService.luau`, `TycoonService.luau`**: Assigns non-overlapping plots (`Plot_1..8`), expands floors vertically up to 100 floors, spawns BuyPads, elevators, and desks, and releases plots cleanly when players leave.

## 3. UI & Button Logic
- **`ClientMain.client.luau`**: Main HUD (`Cash`, `Income/s`, `Level/Rebirths`), Roll Bar (`ROLL`, `x3 ROLL`, `AUTO`), Inventory Modal (Sort by Rarity/Income, Equip/Unequip), and Building Modal (Buy Floor, Assign/Remove employees).
- **`TycoonHireClient.client.luau`**: Desk hiring modal, Upgrades/Shop/Potions/Rebirth panels, and live currency/buff indicators.
- **`WorkDeskClient.client.luau`**: Detects sitting in `BossChairSeat` and sends rate-limited `WorkClick` events for active click income.
- **`ElevatorAndSettingsClient.client.luau`**: Floor selector teleport UI (`ElevatorTeleport`) and Audio/Settings toggles.
- **`BuyPadGuideClient.client.luau`**: Throttled (`0.25s`) translucent `Beam` guiding players to the nearest available `BuyPad` on their plot.
- **`WorldCollectiblesClient.client.luau` & `RetentionAndSocialClient.client.luau`**: Rare 3D world pickups, Playtime Gifts, Daily Rewards, Quests, Offline Earnings claim, and Visit Tower buttons.
