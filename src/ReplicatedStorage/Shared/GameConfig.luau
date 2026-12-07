--!strict
local GameConfig = {
	STARTING_CASH = 500,
	STARTING_FLOOR_SLOTS = 4,
	MAX_FLOORS = 100,
	ROLL_COST = 50,
	MULTI_ROLL_COUNT = 5,
	MAX_INVENTORY = 200,
	MAX_EQUIPPED_EMPLOYEES = 6,
	DATASTORE_NAME = "RollingSimulator_v1",
	AUTOSAVE_INTERVAL = 120,
	INCOME_TICK_INTERVAL = 1,
	OFFLINE_MAX_SECONDS = 28800,
	OFFLINE_EFFICIENCY = 0.5,
}

local SUFFIXES = {
	{ 1e63, "Vg" },
	{ 1e60, "Nod" },
	{ 1e57, "Ocd" },
	{ 1e54, "Spd" },
	{ 1e51, "Sxd" },
	{ 1e48, "Qid" },
	{ 1e45, "Qad" },
	{ 1e42, "Td" },
	{ 1e39, "Dd" },
	{ 1e36, "Ud" },
	{ 1e33, "Dc" },
	{ 1e30, "No" },
	{ 1e27, "Oc" },
	{ 1e24, "Sp" },
	{ 1e21, "Sx" },
	{ 1e18, "Qi" },
	{ 1e15, "Qa" },
	{ 1e12, "T" },
	{ 1e9,  "B" },
	{ 1e6,  "M" },
	{ 1e3,  "K" },
}

function GameConfig.FormatNumber(amount: number): string
	if amount ~= amount then return "0" end
	local abs = math.abs(amount)
	local sign = if amount < 0 then "-" else ""
	for _, s in ipairs(SUFFIXES) do
		if abs >= s[1] then
			return string.format("%s%.2f%s", sign, abs / s[1], s[2])
		end
	end
	return string.format("%s%d", sign, math.floor(abs))
end

function GameConfig.FormatCash(amount: number): string
	if amount ~= amount then return "$0" end
	local sign = if amount < 0 then "-" else ""
	return sign .. "$" .. GameConfig.FormatNumber(math.abs(amount))
end

function GameConfig.FormatGems(amount: number): string
	return GameConfig.FormatNumber(math.max(0, amount))
end

function GameConfig.GetFloorCost(floorNum: number): number
	if floorNum <= 1 then return 0 end
	return math.floor(3500 * (2.95 ^ (floorNum - 2)))
end

function GameConfig.GetTargetSeconds(floorNum: number): number
	return 35 + (floorNum * 3.0)
end

function GameConfig.GetFloorEquipmentBonus(floorNum: number, unlockFloor: number): number
	local diff = floorNum - unlockFloor
	if diff <= 0 then return 1 end
	return 2.65 ^ diff
end

function GameConfig.GetDeskCost(floorNum: number, slot: number): number
	if floorNum <= 1 then
		local f1 = { 200, 450, 800, 1300 }
		return f1[slot] or 1300
	end
	local fc = GameConfig.GetFloorCost(floorNum)
	if floorNum == GameConfig.MAX_FLOORS then
		return math.floor(fc * 0.25)
	end
	return math.floor(fc * (0.06 + slot * 0.015))
end

function GameConfig.GetDecorCost(floorNum: number): number
	if floorNum <= 1 then return 300 end
	return math.floor(GameConfig.GetFloorCost(floorNum) * 0.16)
end

GameConfig.UPGRADES = {
	IncomeMult = {
		Id = "IncomeMult",
		Name = "Income Boost",
		Desc = "+25% Cash from Employees & Boss Desk",
		Currency = "Cash",
		MaxLevel = 40,
		BaseCost = 400,
		CostGrowth = 4.5,
	},
	GemChance = {
		Id = "GemChance",
		Name = "Gem Drop Chance",
		Desc = "+2.5% chance for employees to find Gems",
		Currency = "Gems",
		MaxLevel = 25,
		BaseCost = 15,
		CostGrowth = 1.55,
	},
	GemYield = {
		Id = "GemYield",
		Name = "Gem Production",
		Desc = "+1 base Gem per drop (scales with Max Floor!)",
		Currency = "Gems",
		MaxLevel = 30,
		BaseCost = 25,
		CostGrowth = 1.65,
	},
	WalkSpeed = {
		Id = "WalkSpeed",
		Name = "Walk Speed",
		Desc = "+2 Walk Speed per level",
		Currency = "Cash",
		MaxLevel = 20,
		BaseCost = 350,
		CostGrowth = 2.8,
	},
}

function GameConfig.GetUpgradeCost(upgradeId: string, currentLevel: number): number
	local cfg = (GameConfig.UPGRADES :: any)[upgradeId]
	if not cfg then return math.huge end
	return math.floor(cfg.BaseCost * (cfg.CostGrowth ^ currentLevel))
end

function GameConfig.GetRebirthCost(rebirths: number): number
	return math.floor(15000 * (3.2 ^ math.max(0, rebirths)))
end

function GameConfig.GetRebirthMultiplier(rebirths: number): number
	return 1 + math.max(0, rebirths) * 0.2
end

function GameConfig.GetRebirthGemMultiplier(rebirths: number): number
	return 1 + math.max(0, rebirths) * 0.1
end

function GameConfig.GetRebirthGemReward(rebirths: number): number
	return 100 + (rebirths * 150)
end

GameConfig.POTIONS = {
	Cash2x = {
		Id = "Cash2x",
		Name = "2x Cash Potion",
		Desc = "Doubles ALL Cash income for 5 minutes!",
		Duration = 300,
		Currency = "Gems",
		Cost = 15,
		CashMult = 2,
		GemMult = 1,
		SpeedBonus = 0,
		Icon = "rbxassetid://91327419684177",
		Color = Color3.fromRGB(118, 224, 36),
	},
	Gem2x = {
		Id = "Gem2x",
		Name = "2x Gem Luck Potion",
		Desc = "2x Gem Drop Chance & Yield for 5 minutes!",
		Duration = 300,
		Currency = "Gems",
		Cost = 25,
		CashMult = 1,
		GemMult = 2,
		SpeedBonus = 0,
		Icon = "rbxassetid://112606918371001",
		Color = Color3.fromRGB(186, 56, 245),
	},
	SpeedBoost = {
		Id = "SpeedBoost",
		Name = "Super Speed Potion",
		Desc = "+20 Walk Speed boost for 3 minutes!",
		Duration = 180,
		Currency = "Gems",
		Cost = 12,
		CashMult = 1,
		GemMult = 1,
		SpeedBonus = 20,
		Icon = "rbxassetid://135834504829911",
		Color = Color3.fromRGB(52, 196, 238),
	},
	MegaGold = {
		Id = "MegaGold",
		Name = "Mega Golden Elixir",
		Desc = "3x Cash + 2x Gems + Speed for 10 minutes!",
		Duration = 600,
		Currency = "Gems",
		Cost = 65,
		CashMult = 3,
		GemMult = 2,
		SpeedBonus = 8,
		Icon = "rbxassetid://139779355619544",
		Color = Color3.fromRGB(255, 186, 36),
	},
}

GameConfig.GAMEPASSES = {
	Cash2x = {
		Key = "Cash2x",
		GamePassId = 2108631794, -- Paste your 9 Robux 2x Cash Gamepass ID here!
		PriceRobux = 9,
		Name = "2x Cash Forever",
		Desc = "Permanently doubles ALL Cash earned from Employees & Boss Desk!",
		Color = Color3.fromRGB(118, 224, 36),
	},
	Gem2x = {
		Key = "Gem2x",
		GamePassId = 2110600051, -- Paste your 9 Robux 2x Gems Gamepass ID here!
		PriceRobux = 9,
		Name = "2x Gems Forever",
		Desc = "Permanently doubles ALL Gem drop chance & Gem yield!",
		Color = Color3.fromRGB(186, 56, 245),
	},
}

return GameConfig
