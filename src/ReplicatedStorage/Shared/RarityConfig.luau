--!strict
local RarityConfig = {}

RarityConfig.Ordered = {
	{ Name = "Poor", Weight = 34, Multiplier = 0.6, Color = Color3.fromRGB(132, 122, 114) },
	{ Name = "Common", Weight = 32, Multiplier = 1, Color = Color3.fromRGB(180, 186, 196) },
	{ Name = "Uncommon", Weight = 18, Multiplier = 2.2, Color = Color3.fromRGB(92, 214, 118) },
	{ Name = "Rare", Weight = 9.5, Multiplier = 5, Color = Color3.fromRGB(72, 156, 255) },
	{ Name = "Epic", Weight = 4.2, Multiplier = 12, Color = Color3.fromRGB(184, 96, 255) },
	{ Name = "Legendary", Weight = 1.6, Multiplier = 30, Color = Color3.fromRGB(255, 196, 54) },
	{ Name = "Mythic", Weight = 0.5, Multiplier = 80, Color = Color3.fromRGB(255, 76, 112) },
	{ Name = "Secret", Weight = 0.2, Multiplier = 220, Color = Color3.fromRGB(255, 255, 255) },
}

RarityConfig.ByName = {} :: { [string]: any }
local totalWeight = 0
for i, r in ipairs(RarityConfig.Ordered) do
	(r :: any).Order = i
	totalWeight += r.Weight
	RarityConfig.ByName[r.Name] = r
end

function RarityConfig.RollRarity()
	local roll = math.random() * totalWeight
	local acc = 0
	for _, r in ipairs(RarityConfig.Ordered) do
		acc += r.Weight
		if roll <= acc then
			return r
		end
	end
	return RarityConfig.Ordered[1]
end

return RarityConfig
