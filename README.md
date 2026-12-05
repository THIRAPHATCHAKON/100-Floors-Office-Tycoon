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

- **Phase 1: Core Foundation** (Completed & Verified)
  - Project folder architecture (`ReplicatedStorage`, `ServerScriptService`, `StarterGui`, `StarterPlayer`, `Workspace/Map`) & `default.project.json` for Rojo
  - `DataManager` with `DataStoreService`, schema reconciliation, auto-save, and `BindToClose`
  - Server-authoritative `CurrencyService` (`$100` starting cash) & `leaderstats`
  - Offline earnings calculation
  - Responsive `RollingSimulatorHUD` & `ClientMain` controller
  - Starting Office Building (`Workspace/Map/StartingBuilding/Floor_1` with 3 starter workstations) & `PlayerPlaza`
- **Phase 2: Employee Rolling System** (Completed & Verified)
  - `RarityConfig` (7 tiers summing to 100%, assert self-checked)
  - `EmployeeDatabase` (12 employees across 9 professions & 7 rarities)
  - Server-authoritative `RollingService` (Single Roll, Multi Roll x3, rate limit, GUIDs, Equip/Unequip)
  - Responsive Roll Bar (Single, x3, Auto Roll), animated Roll Result Overlay, and Employee Inventory Modal (Sort by Rarity/Income, Equip/Unequip)
- **Phase 3: Building & Floor System** (Completed & Verified)
  - `FloorConfig` (5 themed floors: Basic Office → Restaurant → Hospital → Technology Company → Research Laboratory, sequential pricing `$0` → `$50,000`)
  - `BuildingService` (8 non-overlapping multiplayer personal building plots in `Workspace/PlayerBuildings`, vertical floor expansion, stairwell connectors, visual employee placement with duplicate prevention & slot limits, plot release on leave)
  - Building Overview Modal in `ClientMain` (floor count, next floor price & Buy button, floor selector, Assign/Remove employees)
- **Phase 4: AFK Income System & Suburban Map Redesign** (Completed & Verified)
  - `IncomeService` (server-authoritative 1s AFK income loop calculated strictly from employees assigned to unlocked floors, with upgrade/rebirth multiplier hooks)
  - `OfflineIncomeService` (server-validated offline earnings with cap & duplicate-claim protection)
  - `PlotService` (8 symmetrical server-owned plots: Plots 1–4 North, Plots 5–8 South, live owner signs, release on leave)
  - `MapGenerationService` (green suburban tycoon district: central asphalt road with lane markings, sidewalks, street lamps, benches, low-poly trees/bushes/flowers/rocks, 8 individually fenced plots with entrance gates)
  - `BuildingService` integrated with `PlotService` CFrames & `IncomeService`, plus floating `+$X` income feedback & smooth cash counter in `ClientMain`
- **Phase 5: Polish & Optimization** (Planned)
