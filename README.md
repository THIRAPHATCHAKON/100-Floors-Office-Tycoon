# Office Rolling Simulator (Roblox)

A Roblox Simulator game built in Luau where players roll for employees across 7 rarities, assign them to expandable office floors, earn AFK and offline income, and progress through upgrades and rebirths.

## Project Structure

```text
src/
├── ReplicatedStorage/
│   └── Shared/
│       └── GameConfig.luau
├── ServerScriptService/
│   ├── Services/
│   │   ├── DataManager.luau
│   │   └── CurrencyService.luau
│   └── ServerMain.server.luau
└── StarterPlayer/
    └── StarterPlayerScripts/
        └── ClientMain.client.luau
```

## Development Phases

- **Phase 1: Core Foundation** (Completed)
  - Project folder architecture & RemoteEvents
  - `DataManager` with `DataStoreService`, schema reconciliation, auto-save, and `BindToClose`
  - Server-authoritative `CurrencyService` & `leaderstats`
  - Offline earnings calculation
  - Responsive `RollingSimulatorHUD` & `ClientMain` controller
- **Phase 2: Rolling System** (Planned)
- **Phase 3: Building & Floor System** (Planned)
- **Phase 4: Progression, Upgrades & Rebirth** (Planned)
- **Phase 5: Polish & Optimization** (Planned)
