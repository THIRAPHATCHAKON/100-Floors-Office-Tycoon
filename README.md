# 100 Floors Office Tycoon (Roblox)

A Roblox Office Tycoon & Rolling Simulator game built in Luau where players build and expand a multi-floor office tower up to 100 floors, roll and hire employees across 7 rarities, earn AFK and offline income, and compete on global leaderboards.

## Project Structure

```text
src/
├── ReplicatedStorage/
│   └── Shared/
│       ├── GameConfig.luau
│       ├── RarityConfig.luau
│       ├── FloorConfig.luau
│       ├── EmployeeDatabase.luau
│       └── EmployeeRigBuilder.luau
├── ServerScriptService/
│   ├── ServerMain.server.luau
│   ├── DayNightCycle.server.luau
│   └── Services/
│       ├── DataManager.luau
│       ├── CurrencyService.luau
│       ├── RollingService.luau
│       ├── BuildingService.luau
│       ├── IncomeService.luau
│       ├── OfflineIncomeService.luau
│       ├── PlotService.luau
│       ├── MapGenerationService.luau
│       ├── TycoonService.luau
│       ├── RetentionService.luau
│       └── LeaderboardService.luau
└── StarterPlayer/
    └── StarterPlayerScripts/
        ├── ClientMain.client.luau
        ├── WorkDeskClient.client.luau
        ├── RollAnimationClient.client.luau
        ├── TycoonHireClient.client.luau
        ├── ElevatorAndSettingsClient.client.luau
        ├── BuyPadGuideClient.client.luau
        ├── WorldCollectiblesClient.client.luau
        ├── RetentionAndSocialClient.client.luau
        └── FeedbackFXClient.client.luau
```

## Core Features

- **Core Foundation & Data Persistence:** Server-authoritative currency (`CurrencyService`), `DataStoreService` auto-save & schema reconciliation (`DataManager`), and `leaderstats`.
- **Employee Rolling & R15 NPCs:** 7 rarity tiers (`Common` → `Secret`), modular `EmployeeDatabase`, server-side RNG rolling (`RollingService`), animated roll reveals (`RollAnimationClient`), and R15 character building (`EmployeeRigBuilder`).
- **100-Floor Office Tycoon & Building System:** Personal fenced plots (`PlotService`), modular vertical floor expansion (`BuildingService`, `TycoonService`), interactive work desks, elevator navigation, and buy-pad guidance.
- **AFK & Offline Income:** 1-second server payout loop (`IncomeService`) and server-validated offline earnings (`OfflineIncomeService`).
- **Suburban Business District Map:** Green valley with central asphalt road, raised sidewalks, street lamps, benches, low-poly trees, distant green hills, and dynamic day/night cycle (`MapGenerationService`, `DayNightCycle`).
- **Retention, Collectibles & Social:** World collectibles, daily/retention rewards, global leaderboards, and visual feedback FX (`RetentionService`, `LeaderboardService`, `FeedbackFXClient`).
