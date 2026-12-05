--!strict
--[[
	RarityConfig.luau
	Configurable 7-tier rarity system (total probability = 100%).
	Location: ReplicatedStorage/Shared/RarityConfig
]]

local RarityConfig = {}

export type RarityInfo = {
	Name: string,
	Order: number,
	Chance: number, -- percentage (sum must equal 100)
	Color: Color3,
	Glow: boolean,
}

RarityConfig.Ordered = {
	{ Name = "Common", Order = 1, Chance = 50.0, Color = Color3.fromRGB(175, 184, 198), Glow = false },
	{ Name = "Uncommon", Order = 2, Chance = 25.0, Color = Color3.fromRGB(82, 204, 114), Glow = false },
	{ Name = "Rare", Order = 3, Chance = 15.0, Color = Color3.fromRGB(64, 156, 255), Glow = false },
	{ Name = "Epic", Order = 4, Chance = 7.0, Color = Color3.fromRGB(178, 86, 255), Glow = true },
	{ Name = "Legendary", Order = 5, Chance = 2.5, Color = Color3.fromRGB(255, 184, 48), Glow = true },
	{ Name = "Mythic", Order = 6, Chance = 0.45, Color = Color3.fromRGB(255, 74, 116), Glow = true },
	{ Name = "Secret", Order = 7, Chance = 0.05, Color = Color3.fromRGB(36, 240, 230), Glow = true },
} :: { RarityInfo }

RarityConfig.ByName = {} :: { [string]: RarityInfo }

local totalChance = 0
for _, info in ipairs(RarityConfig.Ordered) do
	RarityConfig.ByName[info.Name] = info
	totalChance += info.Chance
end

-- Self-check: ensure total probability equals 100%
assert(math.abs(totalChance - 100) < 1e-6, string.format("[RarityConfig] Total chance must equal 100%%, got %.4f%%", totalChance))

local rng = Random.new()

function RarityConfig.RollRarity(): RarityInfo
	local roll = rng:NextNumber(0, 100)
	local cumulative = 0
	for _, info in ipairs(RarityConfig.Ordered) do
		cumulative += info.Chance
		if roll <= cumulative then
			return info
		end
	end
	return RarityConfig.Ordered[1]
end

return RarityConfig
