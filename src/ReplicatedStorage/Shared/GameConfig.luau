--!strict
--[[
	GameConfig.lua
	Shared configuration and formatting utilities for Rolling Simulator.
	Location: ReplicatedStorage/Shared/GameConfig
]]

local GameConfig = {}

GameConfig.GAME_NAME = "Rolling Simulator"
GameConfig.DATASTORE_NAME = "RollingSimulator_v1"

-- Economy defaults
GameConfig.STARTING_CASH = 100
GameConfig.ROLL_COST = 25
GameConfig.MULTI_ROLL_COUNT = 3
GameConfig.MAX_EQUIPPED_EMPLOYEES = 3
GameConfig.AUTO_SAVE_INTERVAL = 60 -- seconds
GameConfig.OFFLINE_EARNINGS_CAP_SECONDS = 8 * 3600 -- 8 hours max offline earnings
GameConfig.OFFLINE_EARNINGS_RATE = 0.5 -- 50% of active income while offline

-- Rarity metadata (used in Phase 2+ and UI indicators)
GameConfig.Rarities = {
	Common = { Order = 1, Color = Color3.fromRGB(180, 188, 200), Weight = 55.0 },
	Uncommon = { Order = 2, Color = Color3.fromRGB(82, 204, 114), Weight = 25.0 },
	Rare = { Order = 3, Color = Color3.fromRGB(64, 156, 255), Weight = 12.0 },
	Epic = { Order = 4, Color = Color3.fromRGB(178, 86, 255), Weight = 5.5 },
	Legendary = { Order = 5, Color = Color3.fromRGB(255, 184, 48), Weight = 2.0 },
	Mythic = { Order = 6, Color = Color3.fromRGB(255, 74, 116), Weight = 0.45 },
	Secret = { Order = 7, Color = Color3.fromRGB(36, 240, 230), Weight = 0.05 },
}

-- Compact number formatting (e.g., 1250 -> 1.25K)
local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc" }

function GameConfig.FormatNumber(value: number): string
	if typeof(value) ~= "number" or value ~= value then
		return "0"
	end
	local absVal = math.abs(value)
	local sign = if value < 0 then "-" else ""

	if absVal < 1000 then
		if absVal == math.floor(absVal) then
			return string.format("%s%d", sign, absVal)
		end
		return string.format("%s%.1f", sign, absVal)
	end

	local tier = math.floor(math.log10(absVal) / 3)
	tier = math.clamp(tier, 1, #SUFFIXES - 1)
	local scaled = absVal / (1000 ^ tier)
	return string.format("%s%.2f%s", sign, scaled, SUFFIXES[tier + 1])
end

function GameConfig.FormatCash(value: number): string
	return "$" .. GameConfig.FormatNumber(value)
end

return GameConfig
