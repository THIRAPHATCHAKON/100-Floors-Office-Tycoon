--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Services = script.Parent
local DataManager = require(Services:WaitForChild("DataManager"))
local CurrencyService = require(Services:WaitForChild("CurrencyService"))
local PlotService = require(Services:WaitForChild("PlotService"))
local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local RetentionService = {}

RetentionService.PLAYTIME_GIFTS = {
	{ Id = 1, Secs = 120,  Label = "2 Min",  Kind = "Cash",   Amount = 30,  Desc = "30s Cash Boost" },
	{ Id = 2, Secs = 300,  Label = "5 Min",  Kind = "Gems",   Amount = 15,  Desc = "+15 Gems" },
	{ Id = 3, Secs = 600,  Label = "10 Min", Kind = "Potion", Potion = "SpeedBoost", Desc = "1x Speed Potion" },
	{ Id = 4, Secs = 900,  Label = "15 Min", Kind = "Gems",   Amount = 40,  Desc = "+40 Gems" },
	{ Id = 5, Secs = 1500, Label = "25 Min", Kind = "Potion", Potion = "Cash2x",     Desc = "1x 2x Cash Potion" },
	{ Id = 6, Secs = 2400, Label = "40 Min", Kind = "Gems",   Amount = 100, Desc = "+100 Gems" },
	{ Id = 7, Secs = 3600, Label = "1 Hour", Kind = "Potion", Potion = "Gem2x",      Desc = "1x 2x Gem Potion" },
	{ Id = 8, Secs = 5400, Label = "1.5 Hr", Kind = "Gems",   Amount = 250, Desc = "+250 Gems" },
	{ Id = 9, Secs = 7200, Label = "2 Hours",Kind = "Potion", Potion = "MegaGold",   Desc = "1x Mega Elixir!" },
}

RetentionService.DAILY_REWARDS = {
	{ Day = 1, Kind = "Cash",   Amount = 5000, Desc = "$5,000 Cash" },
	{ Day = 2, Kind = "Gems",   Amount = 25,   Desc = "+25 Gems" },
	{ Day = 3, Kind = "Potion", Potion = "SpeedBoost", Desc = "Speed Potion" },
	{ Day = 4, Kind = "Gems",   Amount = 60,   Desc = "+60 Gems" },
	{ Day = 5, Kind = "Potion", Potion = "Cash2x",     Desc = "2x Cash Potion" },
	{ Day = 6, Kind = "Gems",   Amount = 120,  Desc = "+120 Gems" },
	{ Day = 7, Kind = "Gems",   Amount = 250,  Desc = "+250 Gems!" },
}

RetentionService.QUESTS = {
	-- DAILY QUESTS
	{ Id = "D_Floors3",   Tab = "Daily",   Title = "Build 3 Floors",         Goal = 3,  RewardGems = 25,  Stat = "MaxFloor" },
	{ Id = "D_Hire3",     Tab = "Daily",   Title = "Hire 3 Employees",       Goal = 3,  RewardGems = 20,  Stat = "Hires" },
	{ Id = "D_Pickups3",  Tab = "Daily",   Title = "Collect 3 World Drops",  Goal = 3,  RewardGems = 30,  Stat = "Pickups" },
	-- WEEKLY QUESTS
	{ Id = "W_Floors15",  Tab = "Weekly",  Title = "Reach Floor 15",         Goal = 15, RewardGems = 100, Stat = "MaxFloor" },
	{ Id = "W_Upgrades5", Tab = "Weekly",  Title = "Buy 5 Upgrades",         Goal = 5,  RewardGems = 80,  Stat = "UpgradesBought" },
	{ Id = "W_Rebirth2",  Tab = "Weekly",  Title = "Complete 2 Rebirths",    Goal = 2,  RewardGems = 120, Stat = "Rebirths" },
	-- MONTHLY QUESTS
	{ Id = "M_Floors50",  Tab = "Monthly", Title = "Reach Floor 50",         Goal = 50, RewardGems = 350, Stat = "MaxFloor" },
	{ Id = "M_Floors100", Tab = "Monthly", Title = "Reach Floor 100 (CEO!)", Goal = 100,RewardGems = 800, Stat = "MaxFloor" },
	{ Id = "M_Rebirth10", Tab = "Monthly", Title = "Complete 10 Rebirths",   Goal = 10, RewardGems = 500, Stat = "Rebirths" },
}

local joinTimes: { [Player]: number } = {}
local sessionClaimedPlaytime: { [Player]: { [number]: boolean } } = {}
local pendingOfflineCash: { [Player]: number } = {}

local function getUtcDay(): number
	return math.floor(os.time() / 86400)
end

local function ensureFields(profile: any)
	if profile.DailyStreak == nil then profile.DailyStreak = 0 end
	if profile.LastDailyClaimDay == nil then profile.LastDailyClaimDay = 0 end
	if type(profile.QuestStats) ~= "table" then profile.QuestStats = { Pickups = 0, UpgradesBought = 0, Hires = 0 } end
	if type(profile.ClaimedQuests) ~= "table" then profile.ClaimedQuests = {} end
end

function RetentionService.OnPlayerJoined(player: Player, profile: any): number
	ensureFields(profile)
	joinTimes[player] = os.clock()
	sessionClaimedPlaytime[player] = {}

	-- Calculate Offline Earnings (15% of IncomePerSecond, capped at 6 hours)
	local offlineCash = 0
	local lastSave = tonumber(profile.LastSaveTime) or 0
	local inc = tonumber(profile.IncomePerSecond) or 0
	if lastSave > 0 and inc > 0 then
		local elapsed = math.clamp(os.time() - lastSave, 0, 21600) -- up to 6 hours
		if elapsed >= 60 then
			offlineCash = math.floor(inc * elapsed * 0.15)
		end
	end
	if offlineCash > 0 then
		pendingOfflineCash[player] = offlineCash
	end
	return offlineCash
end

function RetentionService.OnPlayerRemoving(player: Player)
	joinTimes[player] = nil
	sessionClaimedPlaytime[player] = nil
	pendingOfflineCash[player] = nil
end

function RetentionService.IncrementStat(player: Player, statName: string, delta: number?)
	local profile = DataManager.GetProfile(player)
	if not profile then return end
	ensureFields(profile)
	profile.QuestStats[statName] = (profile.QuestStats[statName] or 0) + (delta or 1)
end

function RetentionService.GetState(player: Player): any
	local profile = DataManager.GetProfile(player)
	if not profile then return nil end
	ensureFields(profile)

	local elapsed = math.floor(os.clock() - (joinTimes[player] or os.clock()))
	local today = getUtcDay()
	local canClaimDaily = (profile.LastDailyClaimDay or 0) < today
	local nextDay = ((profile.DailyStreak or 0) % 7) + 1

	local maxFloor = (profile.Tycoon and profile.Tycoon.MaxFloor) or 1
	local questProgress: { [string]: { Current: number, Claimed: boolean } } = {}
	for _, q in ipairs(RetentionService.QUESTS) do
		local cur = 0
		if q.Stat == "MaxFloor" then cur = maxFloor
		elseif q.Stat == "Rebirths" then cur = profile.Rebirths or 0
		else cur = profile.QuestStats[q.Stat] or 0 end
		questProgress[q.Id] = {
			Current = cur,
			Claimed = profile.ClaimedQuests[q.Id] == true,
		}
	end

	return {
		SessionSecs = elapsed,
		ClaimedPlaytime = sessionClaimedPlaytime[player] or {},
		CanClaimDaily = canClaimDaily,
		DailyDay = nextDay,
		DailyStreak = profile.DailyStreak or 0,
		Quests = questProgress,
		OfflineCash = pendingOfflineCash[player] or 0,
	}
end

function RetentionService.ClaimOfflineEarnings(player: Player): (boolean, number)
	local amt = pendingOfflineCash[player] or 0
	if amt <= 0 then return false, 0 end
	pendingOfflineCash[player] = nil
	CurrencyService.AddCash(player, amt, "OfflineEarnings")
	return true, amt
end

function RetentionService.ClaimPlaytimeGift(player: Player, giftId: number): (boolean, string)
	local profile = DataManager.GetProfile(player)
	if not profile then return false, "No profile" end
	local claimed = sessionClaimedPlaytime[player]
	if not claimed then return false, "Not ready" end
	if claimed[giftId] then return false, "Already claimed!" end

	local cfg = RetentionService.PLAYTIME_GIFTS[giftId]
	if not cfg then return false, "Invalid gift" end
	local elapsed = os.clock() - (joinTimes[player] or os.clock())
	if elapsed < cfg.Secs then return false, "Keep playing to unlock!" end

	claimed[giftId] = true
	if cfg.Kind == "Cash" then
		local bonus = math.max(500, math.floor((profile.IncomePerSecond or 10) * CurrencyService.GetIncomeMultiplier(player) * (cfg.Amount or 30)))
		CurrencyService.AddCash(player, bonus, "PlaytimeGift")
		return true, "Claimed +" .. GameConfig.FormatCash(bonus) .. "!"
	elseif cfg.Kind == "Gems" then
		CurrencyService.AddGems(player, cfg.Amount or 15)
		return true, string.format("Claimed +%d Gems!", cfg.Amount or 15)
	elseif cfg.Kind == "Potion" and cfg.Potion then
		CurrencyService.AddPotionToBag(player, cfg.Potion, 1)
		return true, "Claimed " .. cfg.Desc .. " -> Bag!"
	end
	return false, "Unknown reward"
end

function RetentionService.ClaimDailyReward(player: Player): (boolean, string)
	local profile = DataManager.GetProfile(player)
	if not profile then return false, "No profile" end
	ensureFields(profile)
	local today = getUtcDay()
	if (profile.LastDailyClaimDay or 0) >= today then
		return false, "Already claimed today!"
	end
	if profile.LastDailyClaimDay == today - 1 then
		profile.DailyStreak = (profile.DailyStreak or 0) + 1
	else
		profile.DailyStreak = 1
	end
	profile.LastDailyClaimDay = today
	local dayIdx = ((profile.DailyStreak - 1) % 7) + 1
	local cfg = RetentionService.DAILY_REWARDS[dayIdx]
	if cfg.Kind == "Cash" then
		CurrencyService.AddCash(player, cfg.Amount or 5000, "DailyReward")
	elseif cfg.Kind == "Gems" then
		CurrencyService.AddGems(player, cfg.Amount or 25)
	elseif cfg.Kind == "Potion" and cfg.Potion then
		CurrencyService.AddPotionToBag(player, cfg.Potion, 1)
	end
	return true, string.format("Day %d Reward: %s!", dayIdx, cfg.Desc)
end

function RetentionService.ClaimQuest(player: Player, questId: string): (boolean, string)
	local profile = DataManager.GetProfile(player)
	if not profile then return false, "No profile" end
	ensureFields(profile)
	if profile.ClaimedQuests[questId] then return false, "Already claimed!" end

	local cfg = nil
	for _, q in ipairs(RetentionService.QUESTS) do
		if q.Id == questId then cfg = q break end
	end
	if not cfg then return false, "Invalid quest" end

	local state = RetentionService.GetState(player)
	local prog = state and state.Quests[questId]
	if not prog or prog.Current < cfg.Goal then
		return false, "Quest not completed yet!"
	end

	profile.ClaimedQuests[questId] = true
	CurrencyService.AddGems(player, cfg.RewardGems)
	return true, string.format("Quest Complete! +%d Gems!", cfg.RewardGems)
end

function RetentionService.VisitPlayerTower(player: Player, targetUserId: number): (boolean, string)
	local target = Players:GetPlayerByUserId(targetUserId)
	if not target then return false, "Player left the server" end
	local plotId = PlotService.GetPlotId(target)
	if not plotId then return false, target.Name .. " has no plot yet" end
	local spawnCF = PlotService.GetSpawnCFrame(plotId)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp and spawnCF then
		hrp.CFrame = spawnCF + Vector3.new(0, 3, 0)
		return true, "Visited " .. target.Name .. "'s Tower!"
	end
	return false, "Could not teleport"
end

return RetentionService
