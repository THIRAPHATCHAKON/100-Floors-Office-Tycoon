--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Services = ServerScriptService:WaitForChild("Services")

local DataManager = require(Services:WaitForChild("DataManager"))
local CurrencyService = require(Services:WaitForChild("CurrencyService"))
local RollingService = require(Services:WaitForChild("RollingService"))
local MapGenerationService = require(Services:WaitForChild("MapGenerationService"))
local PlotService = require(Services:WaitForChild("PlotService"))
local TycoonService = require(Services:WaitForChild("TycoonService"))
local BuildingService = require(Services:WaitForChild("BuildingService"))
local IncomeService = require(Services:WaitForChild("IncomeService"))
local OfflineIncomeService = require(Services:WaitForChild("OfflineIncomeService"))

local function getOrCreateRemote(name: string): RemoteEvent
	local existing = Remotes:FindFirstChild(name)
	if existing and existing:IsA("RemoteEvent") then return existing end
	local re = Instance.new("RemoteEvent")
	re.Name = name
	re.Parent = Remotes
	return re
end

local SyncPlayerData = Remotes:WaitForChild("SyncPlayerData") :: RemoteEvent
local RequestDataSync = Remotes:WaitForChild("RequestDataSync") :: RemoteEvent
local NotifyPlayer = Remotes:WaitForChild("NotifyPlayer") :: RemoteEvent
local RequestRoll = Remotes:WaitForChild("RequestRoll") :: RemoteEvent
local ToggleEquipEmployee = Remotes:WaitForChild("ToggleEquipEmployee") :: RemoteEvent
local RequestBuyFloor = Remotes:WaitForChild("RequestBuyFloor") :: RemoteEvent
local RequestAssignEmployee = Remotes:WaitForChild("RequestAssignEmployee") :: RemoteEvent
local RequestRemoveEmployee = Remotes:WaitForChild("RequestRemoveEmployee") :: RemoteEvent
local WorkClick = getOrCreateRemote("WorkClick")
local HireEmployee = getOrCreateRemote("HireEmployee")
local ElevatorTeleport = getOrCreateRemote("ElevatorTeleport")
local BuyUpgrade = getOrCreateRemote("BuyUpgrade")
local RequestRebirth = getOrCreateRemote("RequestRebirth")
local BuyPotion = getOrCreateRemote("BuyPotion")
local UsePotion = getOrCreateRemote("UsePotion")
local ClaimWorldPickup = getOrCreateRemote("ClaimWorldPickup")
local PurchasePermBuff = getOrCreateRemote("PurchasePermBuff")
local MarketplaceService = game:GetService("MarketplaceService")
local CollectionService = game:GetService("CollectionService")
local RetentionService = require(Services:WaitForChild("RetentionService"))
local LeaderboardService = require(Services:WaitForChild("LeaderboardService"))
local RetentionSync = getOrCreateRemote("RetentionSync")
local RetentionAction = getOrCreateRemote("RetentionAction")
local PlayFeedbackFX = getOrCreateRemote("PlayFeedbackFX")
local RequestAutoAction = getOrCreateRemote("RequestAutoAction")
local SpinAndSkinService = require(Services:WaitForChild("SpinAndSkinService"))
local SpinSkinAction = getOrCreateRemote("SpinSkinAction")
local SpinSkinSync = getOrCreateRemote("SpinSkinSync")

local lastPickupClaim: { [Player]: number } = {}
local lastWorkClick: { [Player]: number } = {}
local actionCooldowns: { [Player]: { [string]: number } } = {}

local function allowAction(player: Player, actionKey: string, cooldown: number): boolean
	local now = os.clock()
	local map = actionCooldowns[player]
	if not map then
		map = {}
		actionCooldowns[player] = map
	end
	if map[actionKey] and (now - map[actionKey]) < cooldown then
		return false
	end
	map[actionKey] = now
	return true
end

local function pushRetention(player: Player)
	local st = RetentionService.GetState(player)
	if st then RetentionSync:FireClient(player, st) end
end

MapGenerationService.GenerateMap()

-- Spawn stylized real R15 Shopkeeper Avatar inside POTION MART (hair, face, outfit & friendly idle wave!)
task.spawn(function()
	local env = workspace:FindFirstChild("SuburbanMap") and workspace.SuburbanMap:FindFirstChild("Environment")
	local shop = env and env:FindFirstChild("CityShop")
	if not shop then return end
	local oldNpc = shop:FindFirstChild("ShopkeeperNPC")
	if oldNpc then oldNpc:Destroy() end

	local ok, npc = pcall(function()
		local desc = Instance.new("HumanoidDescription")
		desc.HeadColor = Color3.fromRGB(245, 205, 168)
		desc.LeftArmColor = Color3.fromRGB(245, 205, 168)
		desc.RightArmColor = Color3.fromRGB(245, 205, 168)
		desc.TorsoColor = Color3.fromRGB(48, 152, 232)
		desc.LeftLegColor = Color3.fromRGB(36, 42, 56)
		desc.RightLegColor = Color3.fromRGB(36, 42, 56)
		desc.HairAccessory = "376524487"
		desc.Face = 586643392
		desc.Shirt = 0
		desc.Pants = 0
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok or not npc then
		local rsShared = ReplicatedStorage:WaitForChild("Shared")
		local EmployeeDatabase = require(rsShared:WaitForChild("EmployeeDatabase"))
		local EmployeeRigBuilder = require(rsShared:WaitForChild("EmployeeRigBuilder"))
		npc = EmployeeRigBuilder.BuildR15(EmployeeDatabase.Ordered[1], false)
	end
	npc.Name = "ShopkeeperNPC"
	local hrp = npc:FindFirstChild("HumanoidRootPart") :: BasePart?
	for _, p in ipairs(npc:GetDescendants()) do
		if p:IsA("BasePart") then p.Anchored = (p == hrp); p.CanCollide = false end
	end
	local hum = npc:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.AutomaticScalingEnabled = false
		hum.EvaluateStateMachine = false
		local anim = hum:FindFirstChildOfClass("Animator"); if anim then anim:Destroy() end
	end
	local counter = shop:FindFirstChild("ShopCounter") :: BasePart?
	-- Use CFrame.lookAt from behind counter -> front of counter so NPC ALWAYS faces the customer!
	local npcPos = if counter then (counter.CFrame * CFrame.new(0, 1.3, -3.4)).Position else Vector3.new(-396, 4.1, -89.4)
	local lookPos = if counter then (counter.CFrame * CFrame.new(0, 1.3, 6.0)).Position else Vector3.new(-396, 4.1, -80.0)
	local npcCF = CFrame.lookAt(npcPos, lookPos)
	if hrp then npc.PrimaryPart = hrp end
	npc:PivotTo(npcCF)
	npc.Parent = shop
	local headObj = npc:FindFirstChild("Head")
	if headObj then
		local faceDecal = headObj:FindFirstChildOfClass("Decal") or Instance.new("Decal")
		faceDecal.Name = "face"; faceDecal.Face = Enum.NormalId.Front; faceDecal.Texture = "rbxassetid://586643388"; faceDecal.Parent = headObj
	end

	-- Tag for distance-culled client-side waving animation (zero server CFrame replication!)
	CollectionService:AddTag(npc, "WavingNPC")

	local head = npc:FindFirstChild("Head")
	if head then
		local bb = Instance.new("BillboardGui"); bb.Size = UDim2.new(0, 150, 0, 34); bb.StudsOffset = Vector3.new(0, 2.3, 0); bb.MaxDistance = 65; bb.Parent = head
		local nLbl = Instance.new("TextLabel"); nLbl.Size = UDim2.fromScale(1, 1); nLbl.BackgroundColor3 = Color3.fromRGB(36, 178, 234); nLbl.Font = Enum.Font.FredokaOne; nLbl.Text = "Jame"; nLbl.TextColor3 = Color3.fromRGB(255, 255, 255); nLbl.TextStrokeColor3 = Color3.fromRGB(22, 34, 52); nLbl.TextStrokeTransparency = 0; nLbl.TextSize = 18; nLbl.Parent = bb
		local nc = Instance.new("UICorner"); nc.CornerRadius = UDim.new(0, 10); nc.Parent = nLbl
		-- Randomly pop short friendly NPC lines occasionally, then return to clean "Jame"
		task.spawn(function()
			local lines = { "Jame", "Welcome!", "Need Buffs?", "Jame", "Best Potions!", "Jame" }
			while npc.Parent and nLbl.Parent do
				task.wait(math.random(5, 9))
				nLbl.Text = lines[math.random(1, #lines)]
			end
		end)
	end
end)

local function getOrCreatePlotSpawn(plotIndex: number): SpawnLocation
	local mapFolder = workspace:FindFirstChild("SuburbanMap")
	local plotsFolder = mapFolder and mapFolder:FindFirstChild("Plots")
	local plotModel = plotsFolder and plotsFolder:FindFirstChild("Plot_" .. tostring(plotIndex))
	local parent: Instance = plotModel or workspace
	local existing = parent:FindFirstChild("PlotSpawn_" .. tostring(plotIndex))
	if existing and existing:IsA("SpawnLocation") then return existing end
	local sp = Instance.new("SpawnLocation")
	sp.Name = "PlotSpawn_" .. tostring(plotIndex)
	sp.Anchored = true
	sp.CanCollide = false
	sp.Transparency = 1
	sp.Neutral = false
	sp.Enabled = true
	sp.Duration = 0
	sp.Size = Vector3.new(6, 0.5, 6)
	sp.CFrame = PlotService.GetSpawnCFrame(plotIndex) * CFrame.new(0, -3.2, 0)
	local decal = sp:FindFirstChildOfClass("Decal")
	if decal then decal:Destroy() end
	sp.Parent = parent
	return sp
end

local function applyPlayerWalkSpeed(player: Player, character: Model)
	local hum = character:WaitForChild("Humanoid", 5) :: Humanoid?
	if hum then
		hum.WalkSpeed = CurrencyService.GetWalkSpeed(player)
	end
end

local function teleportToOwnPlot(player: Player, character: Model)
	local plot = PlotService.GetPlayerPlot(player)
	if not plot then return end
	local hrp = character:WaitForChild("HumanoidRootPart", 5)
	if hrp and hrp:IsA("BasePart") then
		local targetCF = PlotService.GetSpawnCFrame(plot.Index)
		task.wait(0.25)
		if character.Parent then
			character:PivotTo(targetCF)
		end
	end
	applyPlayerWalkSpeed(player, character)
end

local function onPlayerAdded(player: Player)
	local profile = DataManager.LoadProfile(player)
	CurrencyService.SetupLeaderstats(player)
	-- Unlimited Dev Cash (1 Td) & Dev Gems (500K) for Studio testing & Game Creator
	if RunService:IsStudio() or player.UserId == game.CreatorId then
		if (profile.Cash or 0) < 1e55 then
			CurrencyService.AddCash(player, 1e55 - (profile.Cash or 0), "DevUnlimitedCash")
		end
		if CurrencyService.GetGems(player) < 1000000 then
			CurrencyService.AddGems(player, 1000000 - CurrencyService.GetGems(player))
		end
	end
	OfflineIncomeService.ProcessOfflineEarnings(player)
	-- Auto-check real Roblox 9-Robux Gamepass ownership when player joins!
	task.spawn(function()
		local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
		for key, cfg in pairs(GameConfig.GAMEPASSES) do
			if cfg.GamePassId > 0 then
				local owns = false
				pcall(function() owns = MarketplaceService:UserOwnsGamePassAsync(player.UserId, cfg.GamePassId) end)
				if owns then
					CurrencyService.GrantPermBuff(player, key)
					TycoonService.RecalculateIncome(player)
				end
			end
		end
	end)
	TycoonService.SetupPlayerPlot(player)
	task.delay(1.5, function()
		if player.Parent == Players then
			SpinAndSkinService.ApplySkinToTower(player)
			local st = SpinAndSkinService.GetState(player)
			if st then SpinSkinSync:FireClient(player, { State = st }) end
		end
	end)
	SyncPlayerData:FireClient(player, profile)
	CurrencyService.SyncPlayer(player)

	local plot = PlotService.GetPlayerPlot(player)
	if plot then
		player.RespawnLocation = getOrCreatePlotSpawn(plot.Index)
	end

	player.CharacterAdded:Connect(function(character: Model)
		task.spawn(teleportToOwnPlot, player, character)
	end)
	if player.Character then
		task.spawn(teleportToOwnPlot, player, player.Character)
	end
end

local function onPlayerRemoving(player: Player)
	lastPickupClaim[player] = nil
	lastWorkClick[player] = nil
	actionCooldowns[player] = nil
	TycoonService.CleanupPlayer(player)
	RollingService.CleanupPlayer(player)
	OfflineIncomeService.CleanupPlayer(player)
	DataManager.ReleaseProfile(player)
end

RequestDataSync.OnServerEvent:Connect(function(player: Player)
	local profile = DataManager.WaitForProfile(player, 5)
	if profile then
		SyncPlayerData:FireClient(player, profile)
		CurrencyService.SyncPlayer(player)
		TycoonService.RecalculateIncome(player)
	end
end)
RequestRoll.OnServerEvent:Connect(function(player: Player, count: any) RollingService.HandleRollRequest(player, count) end)
ToggleEquipEmployee.OnServerEvent:Connect(function(player: Player, employeeUid: any) RollingService.HandleToggleEquip(player, employeeUid) end)
RequestBuyFloor.OnServerEvent:Connect(function(player: Player) BuildingService.HandleBuyFloor(player) end)
RequestAssignEmployee.OnServerEvent:Connect(function(player: Player, floorIndex: any, employeeUid: any) BuildingService.HandleAssignEmployee(player, floorIndex, employeeUid) end)
RequestRemoveEmployee.OnServerEvent:Connect(function(player: Player, floorIndex: any, employeeUid: any) BuildingService.HandleRemoveEmployee(player, floorIndex, employeeUid) end)

HireEmployee.OnServerEvent:Connect(function(player: Player, floorNum: any, deskSlot: any, empId: any)
	if not allowAction(player, "HireEmployee", 0.35) then return end
	local ok = TycoonService.HandleHireEmployee(player, floorNum, deskSlot, empId)
	if ok ~= false then
		RetentionService.IncrementStat(player, "Hires", 1)
		PlayFeedbackFX:FireClient(player, "Hire")
		pushRetention(player)
	end
end)

ElevatorTeleport.OnServerEvent:Connect(function(player: Player, floorNum: any)
	if not allowAction(player, "Elevator", 0.5) then return end
	TycoonService.HandleElevatorTeleport(player, floorNum)
end)

BuyUpgrade.OnServerEvent:Connect(function(player: Player, upgradeId: any)
	if not allowAction(player, "BuyUpgrade", 0.25) then return end
	if typeof(upgradeId) ~= "string" then return end
	local ok, msg = CurrencyService.BuyUpgrade(player, upgradeId)
	NotifyPlayer:FireClient(player, msg, if ok then "Success" else "Error")
	if ok then
		RetentionService.IncrementStat(player, "UpgradesBought", 1)
		PlayFeedbackFX:FireClient(player, "Buy")
		pushRetention(player)
		if upgradeId == "IncomeMult" then
			TycoonService.RecalculateIncome(player)
		elseif upgradeId == "WalkSpeed" and player.Character then
			applyPlayerWalkSpeed(player, player.Character)
		end
	end
end)

UsePotion.OnServerEvent:Connect(function(player: Player, potionId: any)
	if not allowAction(player, "UsePotion", 0.4) then return end
	if typeof(potionId) ~= "string" then return end
	local ok, msg = CurrencyService.UsePotion(player, potionId)
	NotifyPlayer:FireClient(player, msg, if ok then "Success" else "Error")
	if ok then
		TycoonService.RecalculateIncome(player)
		if player.Character then applyPlayerWalkSpeed(player, player.Character) end
	end
end)

ClaimWorldPickup.OnServerEvent:Connect(function(player: Player, kind: any)
	-- Strict whitelist + 10s server cooldown to prevent RemoteEvent pickup farming exploits
	if kind ~= "Potion" and kind ~= "Gem" and kind ~= "Cash" then return end
	local now = os.clock()
	if lastPickupClaim[player] and (now - lastPickupClaim[player]) < 10.0 then return end
	lastPickupClaim[player] = now
	local profile = DataManager.GetProfile(player)
	if not profile then return end
	if kind == "Potion" then
		local ids = { "Cash2x", "Gem2x", "SpeedBoost", "MegaGold" }
		local weights = { 35, 30, 28, 7 }
		local roll = math.random(1, 100)
		local acc, chosen = 0, "Cash2x"
		for i, w in ipairs(weights) do
			acc += w
			if roll <= acc then chosen = ids[i]; break end
		end
		CurrencyService.AddPotionToBag(player, chosen, 1)
		local cfg = (require(ReplicatedStorage.Shared.GameConfig).POTIONS :: any)[chosen]
		NotifyPlayer:FireClient(player, "Found " .. (cfg and cfg.Name or chosen) .. " -> Potion Bag!", "Success")
	elseif kind == "Gem" then
		local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
		local rebGem = if GameConfig.GetRebirthGemMultiplier then GameConfig.GetRebirthGemMultiplier(profile.Rebirths or 0) else 1
		local gemPerSec = math.max(1, (profile.GemsPerSecond or 1) * CurrencyService.GetPotionGemMult(player) * rebGem)
		local amt = math.max(3, math.floor(gemPerSec * 3))
		CurrencyService.AddGems(player, amt)
		NotifyPlayer:FireClient(player, string.format("Collected +%d Gems (3x/s)!", amt), "Success")
	else
		local incPerSec = (profile.IncomePerSecond or 0) * CurrencyService.GetIncomeMultiplier(player)
		local cashBonus = math.max(50, math.floor(incPerSec * 3))
		CurrencyService.AddCash(player, cashBonus, "WorldPickup")
		NotifyPlayer:FireClient(player, "Found Cash Drop +" .. require(ReplicatedStorage.Shared.GameConfig).FormatCash(cashBonus) .. "!", "Success")
	end
	RetentionService.IncrementStat(player, "Pickups", 1)
	PlayFeedbackFX:FireClient(player, "Pickup")
	pushRetention(player)
end)

PurchasePermBuff.OnServerEvent:Connect(function(player: Player, buffKey: any)
	if buffKey ~= "Cash2x" and buffKey ~= "Gem2x" then return end
	local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
	local cfg = (GameConfig.GAMEPASSES :: any)[buffKey]
	if not cfg then return end
	if cfg.GamePassId > 0 then
		local owns = false
		pcall(function() owns = MarketplaceService:UserOwnsGamePassAsync(player.UserId, cfg.GamePassId) end)
		if owns and not RunService:IsStudio() then
			CurrencyService.GrantPermBuff(player, buffKey)
			TycoonService.RecalculateIncome(player)
			NotifyPlayer:FireClient(player, cfg.Name .. " is already active!", "Success")
		else
			MarketplaceService:PromptGamePassPurchase(player, cfg.GamePassId)
		end
	else
		-- Studio / Dev Test Mode before GamePassId is configured: activate immediately so you can test!
		if RunService:IsStudio() or player.UserId == game.CreatorId then
			CurrencyService.GrantPermBuff(player, buffKey)
			TycoonService.RecalculateIncome(player)
			NotifyPlayer:FireClient(player, "[Studio Test] Activated " .. cfg.Name .. " (9 R$ Pass)!", "Success")
		else
			NotifyPlayer:FireClient(player, "Gamepass ID not configured yet!", "Error")
		end
	end
end)

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, purchased: boolean)
	if not purchased then return end
	local GameConfig = require(ReplicatedStorage.Shared.GameConfig)
	for key, cfg in pairs(GameConfig.GAMEPASSES) do
		if cfg.GamePassId == passId then
			CurrencyService.GrantPermBuff(player, key)
			TycoonService.RecalculateIncome(player)
			NotifyPlayer:FireClient(player, "Unlocked " .. cfg.Name .. "!", "Success")
		end
	end
end)

BuyPotion.OnServerEvent:Connect(function(player: Player, potionId: any)
	if typeof(potionId) ~= "string" then return end
	local ok, msg = CurrencyService.BuyPotion(player, potionId)
	NotifyPlayer:FireClient(player, msg, if ok then "Success" else "Error")
	if ok then
		TycoonService.RecalculateIncome(player)
		if player.Character then applyPlayerWalkSpeed(player, player.Character) end
	end
end)

task.spawn(function()
	while true do
		task.wait(5)
		for _, plr in ipairs(Players:GetPlayers()) do
			TycoonService.RecalculateIncome(plr)
			if plr.Character then applyPlayerWalkSpeed(plr, plr.Character) end
		end
	end
end)

RequestRebirth.OnServerEvent:Connect(function(player: Player)
	if not allowAction(player, "Rebirth", 1.5) then return end
	local ok, msg = CurrencyService.DoRebirth(player)
	NotifyPlayer:FireClient(player, msg, if ok then "Success" else "Error")
	if ok then
		PlayFeedbackFX:FireClient(player, "Rebirth")
		TycoonService.ResetForRebirth(player)
		if player.Character then
			teleportToOwnPlot(player, player.Character)
		end
		task.delay(0.5, function() pushRetention(player) end)
	end
end)

local AUTO_ASSIST_MIN_REBIRTHS = 8
RequestAutoAction.OnServerEvent:Connect(function(player: Player, mode: any)
	local profile = DataManager.GetProfile(player)
	if not profile or (profile.Rebirths or 0) < AUTO_ASSIST_MIN_REBIRTHS then
		NotifyPlayer:FireClient(player, string.format("Unlock Auto Assist at Rebirth %d!", AUTO_ASSIST_MIN_REBIRTHS), "Error")
		return
	end
	if mode == "AutoBuild" then
		if not allowAction(player, "AutoBuild", 0.7) then return end
		if TycoonService.HandleAutoBuyNext(player) then
			SpinAndSkinService.ApplySkinToTower(player)
			PlayFeedbackFX:FireClient(player, "AutoBuild")
		end
	elseif mode == "AutoHireBest" then
		if not allowAction(player, "AutoHireBest", 0.9) then return end
		if TycoonService.HandleAutoHireBest(player) then
			RetentionService.IncrementStat(player, "Hires", 1)
			PlayFeedbackFX:FireClient(player, "Hire")
			pushRetention(player)
		end
	end
end)

SpinSkinAction.OnServerEvent:Connect(function(player: Player, action: any, arg: any)
	if action == "Sync" then
		local st = SpinAndSkinService.GetState(player)
		if st then SpinSkinSync:FireClient(player, { State = st }) end
	elseif action == "Spin" then
		if not allowAction(player, "SpinWheel", 1.5) then return end
		local useGems = (arg == true)
		local ok, winIdx, msg, isBigWin = SpinAndSkinService.DoSpin(player, useGems)
		NotifyPlayer:FireClient(player, msg, if ok then "Success" else "Error")
		if ok then
			PlayFeedbackFX:FireClient(player, if isBigWin then "Milestone" else "Claim")
			SpinSkinSync:FireClient(player, {
				State = SpinAndSkinService.GetState(player),
				SpinResult = { Index = winIdx, Message = msg },
			})
		end
	elseif action == "Skin" and typeof(arg) == "string" then
		if not allowAction(player, "TowerSkin", 0.4) then return end
		local ok, msg = SpinAndSkinService.HandleSkinAction(player, arg)
		NotifyPlayer:FireClient(player, msg, if ok then "Success" else "Error")
		if ok then
			PlayFeedbackFX:FireClient(player, "Buy")
			SpinSkinSync:FireClient(player, { State = SpinAndSkinService.GetState(player) })
		end
	end
end)

WorkClick.OnServerEvent:Connect(function(player: Player)
	local now = os.clock()
	if lastWorkClick[player] and (now - lastWorkClick[player]) < 0.12 then return end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or not hum.SeatPart or hum.SeatPart.Name ~= "BossChairSeat" then return end
	local profile = DataManager.GetProfile(player)
	if not profile then return end
	lastWorkClick[player] = now
	local mult = CurrencyService.GetIncomeMultiplier(player)
	local payout = math.floor((5 * mult) + ((profile.IncomePerSecond or 0) * 0.15))
	CurrencyService.AddCash(player, payout, "BossDeskWork")
	WorkClick:FireClient(player, payout)
end)

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, player in ipairs(Players:GetPlayers()) do task.spawn(onPlayerAdded, player) end

DataManager.StartAutoSaveLoop()
IncomeService.StartIncomeLoop()
TycoonService.StartGemDropLoop()
print("[RollingSimulator] 50-Floor Tycoon Server initialized (Gems + Rebirth + Upgrades).")

-- ============================================================================
-- RETENTION (Playtime Gifts, Daily, Offline Earnings, Quests, Visit) + LEADERBOARDS + FX
-- ============================================================================
LeaderboardService.Start()

Players.PlayerAdded:Connect(function(player: Player)
	task.spawn(function()
		task.wait(2.2)
		local prof = DataManager.GetProfile(player)
		if prof then
			RetentionService.OnPlayerJoined(player, prof)
			pushRetention(player)
		end
	end)
end)

Players.PlayerRemoving:Connect(function(player: Player)
	RetentionService.OnPlayerRemoving(player)
end)

RetentionAction.OnServerEvent:Connect(function(player: Player, action: any, arg: any)
	if not allowAction(player, "RetentionAction", 0.4) then return end
	if action == "ClaimPlaytime" and type(arg) == "number" then
		local ok, msg = RetentionService.ClaimPlaytimeGift(player, arg)
		NotifyPlayer:FireClient(player, msg, if ok then "Success" else "Error")
		if ok then PlayFeedbackFX:FireClient(player, "Claim"); pushRetention(player) end
	elseif action == "ClaimDaily" then
		local ok, msg = RetentionService.ClaimDailyReward(player)
		NotifyPlayer:FireClient(player, msg, if ok then "Success" else "Error")
		if ok then PlayFeedbackFX:FireClient(player, "Claim"); pushRetention(player) end
	elseif action == "ClaimQuest" and type(arg) == "string" then
		local ok, msg = RetentionService.ClaimQuest(player, arg)
		NotifyPlayer:FireClient(player, msg, if ok then "Success" else "Error")
		if ok then PlayFeedbackFX:FireClient(player, "Milestone"); pushRetention(player) end
	elseif action == "ClaimOffline" then
		local ok, amt = RetentionService.ClaimOfflineEarnings(player)
		if ok then
			PlayFeedbackFX:FireClient(player, "Claim")
			NotifyPlayer:FireClient(player, "Claimed Offline Earnings!", "Success")
			pushRetention(player)
		end
	elseif action == "VisitTower" and type(arg) == "number" then
		local ok, msg = RetentionService.VisitPlayerTower(player, arg)
		NotifyPlayer:FireClient(player, msg, if ok then "Success" else "Error")
	end
end)
