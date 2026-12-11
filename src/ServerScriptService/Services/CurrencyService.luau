--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local CurrencyUpdated = Remotes:WaitForChild("CurrencyUpdated") :: RemoteEvent

local CurrencyService = {}
local activeBuffs: { [Player]: { [string]: number } } = {}

local function isValidAmount(amount: number): boolean
	return typeof(amount) == "number" and amount == amount and amount > 0 and amount < math.huge
end

local function ensureFields(profile: any)
	if profile.Gems == nil then profile.Gems = 0 end
	if profile.Rebirths == nil then profile.Rebirths = 0 end
	if profile.Upgrades == nil then
		profile.Upgrades = { IncomeMult = 0, GemChance = 0, GemYield = 0, WalkSpeed = 0 }
	end
	if profile.PotionBag == nil then
		profile.PotionBag = { Cash2x = 0, Gem2x = 0, SpeedBoost = 0, MegaGold = 0 }
	end
	if profile.PermBuffs == nil then
		profile.PermBuffs = { Cash2x = false, Gem2x = false }
	end
end

function CurrencyService.SetupLeaderstats(player: Player)
	local profile = DataManager.GetProfile(player)
	if not profile then return end
	ensureFields(profile)

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player

	local cashVal = Instance.new("NumberValue")
	cashVal.Name = "Cash"
	cashVal.Value = math.floor(profile.Cash)
	cashVal.Parent = leaderstats

	local gemsVal = Instance.new("NumberValue")
	gemsVal.Name = "Gems"
	gemsVal.Value = math.floor(profile.Gems)
	gemsVal.Parent = leaderstats

	local incomeVal = Instance.new("NumberValue")
	incomeVal.Name = "Income/s"
	incomeVal.Value = math.floor(profile.IncomePerSecond)
	incomeVal.Parent = leaderstats

	local rebirthsVal = Instance.new("IntValue")
	rebirthsVal.Name = "Rebirths"
	rebirthsVal.Value = profile.Rebirths
	rebirthsVal.Parent = leaderstats
end

function CurrencyService.GetUpgradeLevel(player: Player, upgradeId: string): number
	local profile = DataManager.GetProfile(player)
	if not profile then return 0 end
	ensureFields(profile)
	return (profile.Upgrades[upgradeId] :: number?) or 0
end

function CurrencyService.GetIncomeMultiplier(player: Player): number
	local profile = DataManager.GetProfile(player)
	if not profile then return 1 end
	ensureFields(profile)
	local upgLv = (profile.Upgrades.IncomeMult :: number?) or 0
	local rebMult = GameConfig.GetRebirthMultiplier(profile.Rebirths or 0)
	local potMult = CurrencyService.GetPotionCashMult(player)
	local permCash = (profile.PermBuffs and profile.PermBuffs.Cash2x) and 2 or 1
	return (1 + upgLv * 0.25) * rebMult * potMult * permCash
end

function CurrencyService.GetGemChance(player: Player): number
	local lv = CurrencyService.GetUpgradeLevel(player, "GemChance")
	return math.min(0.95, (0.08 + lv * 0.025) * (CurrencyService.GetPotionGemMult(player) * CurrencyService.GetPermGemMult(player)))
end

function CurrencyService.GetGemYield(player: Player, maxFloor: number?): number
	local lv = CurrencyService.GetUpgradeLevel(player, "GemYield")
	local floorMult = 1 + math.floor((maxFloor or 1) / 5) * 0.8 + ((maxFloor or 1) >= 60 and (maxFloor or 1) * 0.5 or 0)
	local profile = DataManager.GetProfile(player)
	local rebGem = if GameConfig.GetRebirthGemMultiplier then GameConfig.GetRebirthGemMultiplier((profile and profile.Rebirths) or 0) else 1
	return math.max(1, math.floor((1 + lv) * floorMult * rebGem * CurrencyService.GetPotionGemMult(player) * CurrencyService.GetPermGemMult(player)))
end

function CurrencyService.GetWalkSpeed(player: Player): number
	local lv = CurrencyService.GetUpgradeLevel(player, "WalkSpeed")
	return 16 + lv * 2 + CurrencyService.GetPotionSpeedBonus(player)
end

local function syncStats(player: Player)
	local profile = DataManager.GetProfile(player)
	if not profile then return end
	ensureFields(profile)

	local leaderstats = player:FindFirstChild("leaderstats")
	if leaderstats then
		local cashVal = leaderstats:FindFirstChild("Cash") :: NumberValue?
		local gemsVal = leaderstats:FindFirstChild("Gems") :: NumberValue?
		local incomeVal = leaderstats:FindFirstChild("Income/s") :: NumberValue?
		local rebirthsVal = leaderstats:FindFirstChild("Rebirths") :: IntValue?
		if cashVal then cashVal.Value = math.floor(profile.Cash) end
		if gemsVal then gemsVal.Value = math.floor(profile.Gems) end
		if incomeVal then incomeVal.Value = math.floor(profile.IncomePerSecond) end
		if rebirthsVal then rebirthsVal.Value = profile.Rebirths end
	end

	CurrencyUpdated:FireClient(player, {
		Cash = profile.Cash,
		Gems = profile.Gems,
		IncomePerSecond = profile.IncomePerSecond,
		Rebirths = profile.Rebirths,
		Level = profile.Level,
		Upgrades = profile.Upgrades,
		IncomeMult = CurrencyService.GetIncomeMultiplier(player),
		ActiveBuffs = CurrencyService.GetActiveBuffsRemaining(player),
		PotionBag = profile.PotionBag,
		PermBuffs = profile.PermBuffs,
	})
end

function CurrencyService.SyncPlayer(player: Player)
	syncStats(player)
end

function CurrencyService.GetCash(player: Player): number
	local profile = DataManager.GetProfile(player)
	return if profile then profile.Cash else 0
end

function CurrencyService.GetGems(player: Player): number
	local profile = DataManager.GetProfile(player)
	if not profile then return 0 end
	ensureFields(profile)
	return profile.Gems
end

function CurrencyService.CanAfford(player: Player, cost: number): boolean
	if cost == 0 then return true end
	if not isValidAmount(cost) then return false end
	function CurrencyService.GetActiveBuffsRemaining(player: Player): { [string]: number }
	local now = os.clock()
	local map = activeBuffs[player]
	local res: { [string]: number } = {}
	if map then
		for id, exp in pairs(map) do
			if exp > now then
				res[id] = math.ceil(exp - now)
			else
				map[id] = nil
			end
		end
	end
	return res
end

function CurrencyService.GetPotionCashMult(player: Player): number
	local now = os.clock()
	local map = activeBuffs[player]
	local mult = 1
	if map then
		for id, exp in pairs(map) do
			if exp > now then
				local cfg = (GameConfig.POTIONS :: any)[id]
				if cfg and cfg.CashMult > mult then mult = cfg.CashMult end
			end
		end
	end
	return mult
end

function CurrencyService.GetPotionGemMult(player: Player): number
	local now = os.clock()
	local map = activeBuffs[player]
	local mult = 1
	if map then
		for id, exp in pairs(map) do
			if exp > now then
				local cfg = (GameConfig.POTIONS :: any)[id]
				if cfg and cfg.GemMult > mult then mult = cfg.GemMult end
			end
		end
	end
	return mult
end

function CurrencyService.GetPotionSpeedBonus(player: Player): number
	local now = os.clock()
	local map = activeBuffs[player]
	local bonus = 0
	if map then
		for id, exp in pairs(map) do
			if exp > now then
				local cfg = (GameConfig.POTIONS :: any)[id]
				if cfg and cfg.SpeedBonus > bonus then bonus = cfg.SpeedBonus end
			end
		end
	end
	return bonus
end

function CurrencyService.AddPotionToBag(player: Player, potionId: string, qty: number?): boolean
	local cfg = (GameConfig.POTIONS :: any)[potionId]
	if not cfg then return false end
	local profile = DataManager.GetProfile(player)
	if not profile then return false end
	ensureFields(profile)
	profile.PotionBag[potionId] = (profile.PotionBag[potionId] or 0) + (qty or 1)
	syncStats(player)
	return true
end

function CurrencyService.BuyPotion(player: Player, potionId: string): (boolean, string)
	local cfg = (GameConfig.POTIONS :: any)[potionId]
	if not cfg then return false, "Unknown potion!" end
	if not CurrencyService.SpendGems(player, cfg.Cost) then
		return false, "Need " .. GameConfig.FormatGems(cfg.Cost) .. " Gems!"
	end
	CurrencyService.AddPotionToBag(player, potionId, 1)
	return true, string.format("Bought %s -> Added to Potion Bag!", cfg.Name)
end

function CurrencyService.UsePotion(player: Player, potionId: string): (boolean, string)
	local cfg = (GameConfig.POTIONS :: any)[potionId]
	if not cfg then return false, "Unknown potion!" end
	local profile = DataManager.GetProfile(player)
	if not profile then return false, "Profile not loaded!" end
	ensureFields(profile)
	local count = (profile.PotionBag[potionId] :: number?) or 0
	if count <= 0 then
		return false, "No " .. cfg.Name .. " in Potion Bag!"
	end
	profile.PotionBag[potionId] = count - 1
	if not activeBuffs[player] then activeBuffs[player] = {} end
	local now = os.clock()
	local cur = activeBuffs[player][potionId]
	activeBuffs[player][potionId] = math.max(now, cur or now) + cfg.Duration
	syncStats(player)
	return true, string.format("Used %s (%dm active)!", cfg.Name, math.floor(cfg.Duration / 60))
end

function CurrencyService.GetPermGemMult(player: Player): number
	local profile = DataManager.GetProfile(player)
	if profile and profile.PermBuffs and profile.PermBuffs.Gem2x then return 2 end
	return 1
end

function CurrencyService.GrantPermBuff(player: Player, key: string): boolean
	local profile = DataManager.GetProfile(player)
	if not profile then return false end
	ensureFields(profile)
	if key ~= "Cash2x" and key ~= "Gem2x" then return false end
	profile.PermBuffs[key] = true
	syncStats(player)
	return true
end

return CurrencyService.GetCash(player) >= cost
end

function CurrencyService.CanAffordGems(player: Player, cost: number): boolean
	if cost == 0 then return true end
	if not isValidAmount(cost) then return false end
	function CurrencyService.GetActiveBuffsRemaining(player: Player): { [string]: number }
	local now = os.clock()
	local map = activeBuffs[player]
	local res: { [string]: number } = {}
	if map then
		for id, exp in pairs(map) do
			if exp > now then
				res[id] = math.ceil(exp - now)
			else
				map[id] = nil
			end
		end
	end
	return res
end

function CurrencyService.GetPotionCashMult(player: Player): number
	local now = os.clock()
	local map = activeBuffs[player]
	local mult = 1
	if map then
		for id, exp in pairs(map) do
			if exp > now then
				local cfg = (GameConfig.POTIONS :: any)[id]
				if cfg and cfg.CashMult > mult then mult = cfg.CashMult end
			end
		end
	end
	return mult
end

function CurrencyService.GetPotionGemMult(player: Player): number
	local now = os.clock()
	local map = activeBuffs[player]
	local mult = 1
	if map then
		for id, exp in pairs(map) do
			if exp > now then
				local cfg = (GameConfig.POTIONS :: any)[id]
				if cfg and cfg.GemMult > mult then mult = cfg.GemMult end
			end
		end
	end
	return mult
end

function CurrencyService.GetPotionSpeedBonus(player: Player): number
	local now = os.clock()
	local map = activeBuffs[player]
	local bonus = 0
	if map then
		for id, exp in pairs(map) do
			if exp > now then
				local cfg = (GameConfig.POTIONS :: any)[id]
				if cfg and cfg.SpeedBonus > bonus then bonus = cfg.SpeedBonus end
			end
		end
	end
	return bonus
end

function CurrencyService.BuyPotion(player: Player, potionId: string): (boolean, string)
	local cfg = (GameConfig.POTIONS :: any)[potionId]
	if not cfg then return false, "Unknown potion!" end
	if cfg.Currency == "Gems" then
		if not CurrencyService.SpendGems(player, cfg.Cost) then
			return false, "Need " .. GameConfig.FormatGems(cfg.Cost) .. " Gems!"
		end
	else
		if not CurrencyService.SpendCash(player, cfg.Cost, "Potion_" .. potionId) then
			return false, "Need " .. GameConfig.FormatCash(cfg.Cost) .. "!"
		end
	end
	if not activeBuffs[player] then activeBuffs[player] = {} end
	local now = os.clock()
	local cur = activeBuffs[player][potionId]
	activeBuffs[player][potionId] = math.max(now, cur or now) + cfg.Duration
	syncStats(player)
	return true, string.format("Activated %s (%dm)!", cfg.Name, math.floor(cfg.Duration / 60))
end

return CurrencyService.GetGems(player) >= cost
end

function CurrencyService.AddCash(player: Player, amount: number, _source: string?): boolean
	if not isValidAmount(amount) then return false end
	local profile = DataManager.GetProfile(player)
	if not profile then return false end
	profile.Cash += amount
	profile.TotalCashEarned += amount
	syncStats(player)
	return true
end

function CurrencyService.SpendCash(player: Player, amount: number, _reason: string?): boolean
	if amount == 0 then return true end
	if not isValidAmount(amount) then return false end
	local profile = DataManager.GetProfile(player)
	if not profile or profile.Cash < amount then return false end
	profile.Cash -= amount
	syncStats(player)
	return true
end

function CurrencyService.AddGems(player: Player, amount: number): boolean
	if not isValidAmount(amount) then return false end
	local profile = DataManager.GetProfile(player)
	if not profile then return false end
	ensureFields(profile)
	profile.Gems += math.floor(amount)
	syncStats(player)
	return true
end

function CurrencyService.SpendGems(player: Player, amount: number): boolean
	if amount == 0 then return true end
	if not isValidAmount(amount) then return false end
	local profile = DataManager.GetProfile(player)
	if not profile then return false end
	ensureFields(profile)
	if profile.Gems < amount then return false end
	profile.Gems -= math.floor(amount)
	syncStats(player)
	return true
end

function CurrencyService.SetIncomePerSecond(player: Player, rate: number)
	if typeof(rate) ~= "number" or rate ~= rate or rate < 0 then return end
	local profile = DataManager.GetProfile(player)
	if not profile then return end
	profile.IncomePerSecond = rate
	syncStats(player)
end

function CurrencyService.BuyUpgrade(player: Player, upgradeId: string): (boolean, string)
	local cfg = (GameConfig.UPGRADES :: any)[upgradeId]
	if not cfg then return false, "Unknown upgrade!" end
	local profile = DataManager.GetProfile(player)
	if not profile then return false, "Profile not loaded!" end
	ensureFields(profile)
	local curLv = (profile.Upgrades[upgradeId] :: number?) or 0
	if curLv >= cfg.MaxLevel then return false, "Already Max Level!" end
	local cost = GameConfig.GetUpgradeCost(upgradeId, curLv)
	if cfg.Currency == "Gems" then
		if not CurrencyService.SpendGems(player, cost) then
			return false, "Need " .. GameConfig.FormatGems(cost) .. " Gems!"
		end
	else
		if not CurrencyService.SpendCash(player, cost, "Upgrade_" .. upgradeId) then
			return false, "Need " .. GameConfig.FormatCash(cost) .. "!"
		end
	end
	profile.Upgrades[upgradeId] = curLv + 1
	syncStats(player)
	return true, string.format("Upgraded %s to Lv.%d!", cfg.Name, curLv + 1)
end

function CurrencyService.DoRebirth(player: Player): (boolean, string)
	local profile = DataManager.GetProfile(player)
	if not profile then return false, "Profile not loaded!" end
	ensureFields(profile)
	local cost = GameConfig.GetRebirthCost(profile.Rebirths)
	if profile.Cash < cost then
		return false, "Need " .. GameConfig.FormatCash(cost) .. " to Rebirth!"
	end
	profile.Rebirths += 1
	local RunService = game:GetService("RunService")
	if RunService:IsStudio() or player.UserId == game.CreatorId then
		-- Keep unlimited Dev Cash & Gems after Rebirth
		profile.Cash = math.max(profile.Cash, 1e55)
		profile.Gems = math.max(profile.Gems, 1000000)
	else
		profile.Cash = GameConfig.STARTING_CASH
	end
	profile.IncomePerSecond = 0
	local gemReward = GameConfig.GetRebirthGemReward(profile.Rebirths)
	profile.Gems += gemReward
	syncStats(player)
	return true, string.format("Rebirth #%d! +%d Gems & %.1fx Cash!", profile.Rebirths, gemReward, GameConfig.GetRebirthMultiplier(profile.Rebirths))
end

function CurrencyService.GetActiveBuffsRemaining(player: Player): { [string]: number }
	local now = os.clock()
	local map = activeBuffs[player]
	local res: { [string]: number } = {}
	if map then
		for id, exp in pairs(map) do
			if exp > now then
				res[id] = math.ceil(exp - now)
			else
				map[id] = nil
			end
		end
	end
	return res
end

function CurrencyService.GetPotionCashMult(player: Player): number
	local now = os.clock()
	local map = activeBuffs[player]
	local mult = 1
	if map then
		for id, exp in pairs(map) do
			if exp > now then
				local cfg = (GameConfig.POTIONS :: any)[id]
				if cfg and cfg.CashMult > mult then mult = cfg.CashMult end
			end
		end
	end
	return mult
end

function CurrencyService.GetPotionGemMult(player: Player): number
	local now = os.clock()
	local map = activeBuffs[player]
	local mult = 1
	if map then
		for id, exp in pairs(map) do
			if exp > now then
				local cfg = (GameConfig.POTIONS :: any)[id]
				if cfg and cfg.GemMult > mult then mult = cfg.GemMult end
			end
		end
	end
	return mult
end

function CurrencyService.GetPotionSpeedBonus(player: Player): number
	local now = os.clock()
	local map = activeBuffs[player]
	local bonus = 0
	if map then
		for id, exp in pairs(map) do
			if exp > now then
				local cfg = (GameConfig.POTIONS :: any)[id]
				if cfg and cfg.SpeedBonus > bonus then bonus = cfg.SpeedBonus end
			end
		end
	end
	return bonus
end

function CurrencyService.BuyPotion(player: Player, potionId: string): (boolean, string)
	local cfg = (GameConfig.POTIONS :: any)[potionId]
	if not cfg then return false, "Unknown potion!" end
	if cfg.Currency == "Gems" then
		if not CurrencyService.SpendGems(player, cfg.Cost) then
			return false, "Need " .. GameConfig.FormatGems(cfg.Cost) .. " Gems!"
		end
	else
		if not CurrencyService.SpendCash(player, cfg.Cost, "Potion_" .. potionId) then
			return false, "Need " .. GameConfig.FormatCash(cfg.Cost) .. "!"
		end
	end
	if not activeBuffs[player] then activeBuffs[player] = {} end
	local now = os.clock()
	local cur = activeBuffs[player][potionId]
	activeBuffs[player][potionId] = math.max(now, cur or now) + cfg.Duration
	syncStats(player)
	return true, string.format("Activated %s (%dm)!", cfg.Name, math.floor(cfg.Duration / 60))
end

function CurrencyService.GrantPermBuff(player: Player, buffKey: string)
	local profile = DataManager.GetProfile(player)
	if not profile then return end
	if type((profile :: any).PermBuffs) ~= "table" then
		(profile :: any).PermBuffs = { Cash2x = false, Gem2x = false }
	end
	(profile :: any).PermBuffs[buffKey] = true
	CurrencyService.SyncPlayer(player)
end

return CurrencyService
