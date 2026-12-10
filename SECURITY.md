# Security Policy — 100 Floors Office Tycoon

## Security Architecture & Anti-Exploit Rules

All gameplay-critical state is **strictly server-authoritative** in `ServerScriptService`:

1. **Zero Client Trust for Currency & Economy**
   - `Cash`, `Gems`, `Rebirths`, `IncomePerSecond`, and `Upgrades` are stored and mutated exclusively in `ServerScriptService/Services/DataManager` and `CurrencyService`.
   - Every purchase (`BuyUpgrade`, `BuyPotion`, `RequestRoll`, `RequestBuyFloor`, `HireEmployee`, `RequestRebirth`) validates type, finite bounds (`amount > 0`, `amount < math.huge`, not `NaN`), and server-side affordability before deducting currency.
2. **Server-Only RNG & Drop Tables**
   - Employee rarity (`RarityConfig.RollRarity`) and profession selection (`EmployeeDatabase`) run exclusively on the server (`RollingService`). The client only receives finalized server results via `RollResult`.
3. **RemoteEvent Rate Limiting & Input Whitelisting (`ServerMain`)**
   - All client-triggered `RemoteEvent`s enforce per-player server cooldowns (`allowAction`) and strict type/value whitelisting:
     - `ClaimWorldPickup`: strict whitelist (`"Potion" | "Gem" | "Cash"`) + `10.0s` server cooldown.
     - `WorkClick`: `0.12s` cooldown + server verification that `Humanoid.SeatPart.Name == "BossChairSeat"`.
     - `HireEmployee`, `BuyUpgrade`, `UsePotion`, `ElevatorTeleport`, `RequestRebirth`, `RetentionAction`: server cooldowns + ownership/state checks.
   - Quest/stat tracking (`RetentionService.IncrementStat`) is only invoked **after** server validation succeeds — never on raw unvalidated `OnServerEvent` fires.
   - All per-player cooldown tables are cleaned up on `PlayerRemoving` to prevent memory leaks.
4. **Offline Earnings & DataStore Safety**
   - `OfflineIncomeService` caps offline duration (`8 hours` max), calculates income strictly from assigned employees, and advances `LastSaveTime` immediately to prevent duplicate claim exploits.
   - `DataManager` wraps all `DataStoreService` calls in `pcall`, reconciles missing schema keys safely, auto-saves every 60s, and saves all active sessions on `game:BindToClose`.
5. **Game Pass & Dev Testing Safety**
   - Real Robux passes (`Cash2x`, `Gem2x`) are verified via `MarketplaceService:UserOwnsGamePassAsync` and `PromptGamePassPurchaseFinished`.
   - Note: `ServerMain` currently grants unlimited test Cash/Gems when `RunService:IsStudio() or player.UserId == game.CreatorId`. Restrict to `RunService:IsStudio()` only if you do not want creator dev balances on live public servers.

## Reporting a Vulnerability

If you discover an exploit, duplication bug, or RemoteEvent vulnerability, please open a private report or contact the repository owner (`@THIRAPHATCHAKON`) with reproduction steps. Do not publish active exploit scripts publicly before a fix is deployed.
