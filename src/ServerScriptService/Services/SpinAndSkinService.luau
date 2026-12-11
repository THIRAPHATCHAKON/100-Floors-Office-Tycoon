--!strict
--[[
	SpinAndSkinService.luau
	Server-authoritative Daily Spin Wheel (Free every 24h or 250 Gems) + Tower Skins (buy/equip with Gems).
	Location: ServerScriptService/Services/SpinAndSkinService
]]

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local GameConfig = require(Shared:WaitForChild("GameConfig"))
local EmployeeDatabase = require(Shared:WaitForChild("EmployeeDatabase"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))
local CurrencyService = require(script.Parent:WaitForChild("CurrencyService"))

local SpinAndSkinService = {}

SpinAndSkinService.FREE_SPIN_COOLDOWN = 24 * 3600
SpinAndSkinService.GEM_SPIN_COST = 250

SpinAndSkinService.SPIN_REWARDS = {
	{ Id = "CashJackpot", Label = "Cash Jackpot",    Weight = 35, Color = Color3.fromRGB(46, 204, 102) },
	{ Id = "GemPouch",    Label = "+150 Gems",       Weight = 25, Color = Color3.fromRGB(54, 168, 255) },
	{ Id = "CashPotion",  Label = "2x Cash Potion",  Weight = 15, Color = Color3.fromRGB(255, 174, 34) },
	{ Id = "GemPotion",   Label = "2x Gems Potion",  Weight = 12, Color = Color3.fromRGB(168, 86, 255) },
	{ Id = "MegaGold",    Label = "Mega Gold Potion",Weight = 8,  Color = Color3.fromRGB(255, 212, 64) },
	{ Id = "RareEmp",     Label = "Rare+ Employee!", Weight = 5,  Color = Color3.fromRGB(255, 74, 128) },
}

SpinAndSkinService.TOWER_SKINS = {
	{
		Id = "Classic",
		Name = "Classic Office",
		GemCost = 0,
		WallColor = Color3.fromRGB(238, 242, 248),
		AccentColor = Color3.fromRGB(96, 178, 245),
		TrimColor = Color3.fromRGB(58, 66, 84),
		WallMat = Enum.Material.SmoothPlastic,
	},
	{
		Id = "GoldTower",
		Name = "Gold Luxury",
		GemCost = 500,
		WallColor = Color3.fromRGB(246, 236, 210),
		AccentColor = Color3.fromRGB(255, 204, 58),
		TrimColor = Color3.fromRGB(218, 168, 42),
		WallMat = Enum.Material.Marble,
	},
	{
		Id = "CyberNeon",
		Name = "Cyber Neon",
		GemCost = 1200,
		WallColor = Color3.fromRGB(28, 34, 52),
		AccentColor = Color3.fromRGB(42, 236, 255),
		TrimColor = Color3.fromRGB(224, 64, 248),
		WallMat = Enum.Material.Metal,
	},
	{
		Id = "SakuraOffice",
		Name = "Sakura Bloom",
		GemCost = 1800,
		WallColor = Color3.fromRGB(255, 232, 240),
		AccentColor = Color3.fromRGB(255, 134, 182),
		TrimColor = Color3.fromRGB(214, 96, 146),
		WallMat = Enum.Material.SmoothPlastic,
	},
	{
		Id = "EmeraldRoyal",
		Name = "Emerald Royal",
		GemCost = 3000,
		WallColor = Color3.fromRGB(24, 62, 48),
		AccentColor = Color3.fromRGB(64, 236, 148),
		TrimColor = Color3.fromRGB(248, 204, 76),
		WallMat = Enum.Material.Marble,
	},
}

local skinById: { [string]: any } = {}
for _, sk in ipairs(SpinAndSkinService.TOWER_SKINS) do
	skinById[sk.Id] = sk
end

local function ensureFields(profile: any)
	if typeof(profile.LastFreeSpinTime) ~= "number" then profile.LastFreeSpinTime = 0 end
	if typeof(profile.OwnedSkins) ~= "table" then profile.OwnedSkins = { Classic = true } end
	profile.OwnedSkins.Classic = true
	if typeof(profile.EquippedSkin) ~= "string" or not skinById[profile.EquippedSkin] then
		profile.EquippedSkin = "Classic"
	end
end

function SpinAndSkinService.GetState(player: Player): any?
	local profile = DataManager.GetProfile(player)
	if not profile then return nil end
	ensureFields(profile)
	local now = os.time()
	local nextFreeAt = (profile.LastFreeSpinTime or 0) + SpinAndSkinService.FREE_SPIN_COOLDOWN
	local remaining = math.max(0, nextFreeAt - now)
	return {
		FreeSpinRemaining = remaining,
		GemSpinCost = SpinAndSkinService.GEM_SPIN_COST,
		OwnedSkins = profile.OwnedSkins,
		EquippedSkin = profile.EquippedSkin,
	}
end

local rng = Random.new()

function SpinAndSkinService.DoSpin(player: Player, useGems: boolean): (boolean, number, string, boolean)
	local profile = DataManager.GetProfile(player)
	if not profile then return false, 1, "Profile not loaded!", false end
	ensureFields(profile)

	local now = os.time()
	local freeReady = (now - (profile.LastFreeSpinTime or 0)) >= SpinAndSkinService.FREE_SPIN_COOLDOWN

	if freeReady and not useGems then
		profile.LastFreeSpinTime = now
	else
		if not CurrencyService.CanAffordGems(player, SpinAndSkinService.GEM_SPIN_COST) then
			return false, 1, string.format("Need %d Gems to spin!", SpinAndSkinService.GEM_SPIN_COST), false
		end
		if not CurrencyService.SpendGems(player, SpinAndSkinService.GEM_SPIN_COST) then
			return false, 1, "Not enough Gems!", false
		end
	end

	-- Weighted server-only RNG
	local totalW = 0
	for _, r in ipairs(SpinAndSkinService.SPIN_REWARDS) do totalW += r.Weight end
	local roll = rng:NextNumber(0, totalW)
	local acc, chosenIdx = 0, 1
	for idx, r in ipairs(SpinAndSkinService.SPIN_REWARDS) do
		acc += r.Weight
		if roll <= acc then chosenIdx = idx; break end
	end

	local reward = SpinAndSkinService.SPIN_REWARDS[chosenIdx]
	local isBigWin = false
	local msg = ""

	if reward.Id == "CashJackpot" then
		local inc = (profile.IncomePerSecond or 0) * CurrencyService.GetIncomeMultiplier(player)
		local bonus = math.max(5000, math.floor(inc * 120))
		CurrencyService.AddCash(player, bonus, "SpinWheel")
		msg = "Spin Won: +" .. GameConfig.FormatCash(bonus) .. " Cash!"
	elseif reward.Id == "GemPouch" then
		CurrencyService.AddGems(player, 150)
		msg = "Spin Won: +150 Gems!"
	elseif reward.Id == "CashPotion" then
		CurrencyService.AddPotionToBag(player, "Cash2x", 1)
		msg = "Spin Won: 2x Cash Potion -> Bag!"
	elseif reward.Id == "GemPotion" then
		CurrencyService.AddPotionToBag(player, "Gem2x", 1)
		msg = "Spin Won: 2x Gems Potion -> Bag!"
	elseif reward.Id == "MegaGold" then
		CurrencyService.AddPotionToBag(player, "MegaGold", 1)
		msg = "Spin Won: Mega Gold Potion -> Bag!"
		isBigWin = true
	else
		-- Rare+ Employee (Epic / Legendary / Mythic)
		local pool = {}
		for _, emp in ipairs(EmployeeDatabase.Ordered or EmployeeDatabase.List or {}) do
			if emp.Rarity == "Epic" or emp.Rarity == "Legendary" or emp.Rarity == "Mythic" then
				table.insert(pool, emp)
			end
		end
		local pick = if #pool > 0 then pool[rng:NextInteger(1, #pool)] else (EmployeeDatabase.Ordered or EmployeeDatabase.List)[1]
		if pick then
			local uid = HttpService:GenerateGUID(false)
			profile.Employees[uid] = {
				Uid = uid,
				TemplateId = pick.Id or pick.TemplateId,
				DisplayName = pick.Name or pick.DisplayName,
				Profession = pick.Profession or pick.Role or "Specialist",
				Rarity = pick.Rarity,
				BaseIncome = pick.BaseIncome,
				IconText = pick.IconText or "★",
				Level = 1,
			}
			local invRem = Remotes:FindFirstChild("InventoryUpdated") :: RemoteEvent?
			if invRem then
				invRem:FireClient(player, {
					Employees = profile.Employees,
					EquippedEmployeeIds = profile.EquippedEmployeeIds or {},
					TotalRolls = (profile.Stats and profile.Stats.TotalRolls) or 0,
				})
			end
			msg = string.format("JACKPOT! Won [%s] %s!", pick.Rarity, pick.Name or pick.DisplayName)
			isBigWin = true
		end
	end

	return true, chosenIdx, msg, isBigWin
end

function SpinAndSkinService.ApplySkinToTower(player: Player)
	local profile = DataManager.GetProfile(player)
	if not profile then return end
	ensureFields(profile)
	local skin = skinById[profile.EquippedSkin]
	if not skin then return end

	local pb = workspace:FindFirstChild("PlayerBuildings")
	if not pb then return end
	local roots = {
		pb:FindFirstChild("Tycoon_" .. tostring(player.UserId)),
		pb:FindFirstChild("Building_" .. tostring(player.UserId)),
	}
	for _, root in ipairs(roots) do
		if not root then continue end
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("BasePart") then
				local n = d.Name
				if n == "BackWall" or n == "LeftWall" or n == "RightWall" or n == "Wall" or string.find(n, "Wall") then
					d.Color = skin.WallColor
					d.Material = skin.WallMat
				elseif string.find(n, "Glass") or string.find(n, "Window") then
					d.Color = skin.AccentColor
				elseif n == "CeilingSlab" or n == "RoofSlab" or string.find(n, "Trim") or string.find(n, "Pillar") then
					d.Color = skin.TrimColor
				end
			end
		end
	end
end

function SpinAndSkinService.HandleSkinAction(player: Player, skinId: any): (boolean, string)
	if typeof(skinId) ~= "string" or not skinById[skinId] then
		return false, "Invalid tower skin!"
	end
	local profile = DataManager.GetProfile(player)
	if not profile then return false, "Profile not loaded!" end
	ensureFields(profile)
	local skin = skinById[skinId]

	if not profile.OwnedSkins[skinId] then
		if skin.GemCost > 0 then
			if not CurrencyService.CanAffordGems(player, skin.GemCost) then
				return false, string.format("Need %d Gems for %s!", skin.GemCost, skin.Name)
			end
			if not CurrencyService.SpendGems(player, skin.GemCost) then
				return false, "Not enough Gems!"
			end
		end
		profile.OwnedSkins[skinId] = true
	end

	profile.EquippedSkin = skinId
	SpinAndSkinService.ApplySkinToTower(player)
	return true, "Equipped Tower Skin: " .. skin.Name .. "!"
end

return SpinAndSkinService
