--!strict
--[[
	CurrencyService.lua
	Server-authoritative currency & leaderstats manager.
	Location: ServerScriptService/Services/CurrencyService
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataManager = require(script.Parent:WaitForChild("DataManager"))
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local CurrencyUpdated = Remotes:WaitForChild("CurrencyUpdated") :: RemoteEvent

local CurrencyService = {}

local function isValidAmount(amount: number): boolean
	return typeof(amount) == "number" and amount == amount and amount > 0 and amount < math.huge
end

function CurrencyService.SetupLeaderstats(player: Player)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return
	end

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player

	local cashVal = Instance.new("NumberValue")
	cashVal.Name = "Cash"
	cashVal.Value = math.floor(profile.Cash)
	cashVal.Parent = leaderstats

	local incomeVal = Instance.new("NumberValue")
	incomeVal.Name = "Income/s"
	incomeVal.Value = math.floor(profile.IncomePerSecond)
	incomeVal.Parent = leaderstats

	local rebirthsVal = Instance.new("IntValue")
	rebirthsVal.Name = "Rebirths"
	rebirthsVal.Value = profile.Rebirths
	rebirthsVal.Parent = leaderstats
end

local function syncStats(player: Player)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return
	end

	local leaderstats = player:FindFirstChild("leaderstats")
	if leaderstats then
		local cashVal = leaderstats:FindFirstChild("Cash") :: NumberValue?
		local incomeVal = leaderstats:FindFirstChild("Income/s") :: NumberValue?
		local rebirthsVal = leaderstats:FindFirstChild("Rebirths") :: IntValue?
		if cashVal then
			cashVal.Value = math.floor(profile.Cash)
		end
		if incomeVal then
			incomeVal.Value = math.floor(profile.IncomePerSecond)
		end
		if rebirthsVal then
			rebirthsVal.Value = profile.Rebirths
		end
	end

	CurrencyUpdated:FireClient(player, {
		Cash = profile.Cash,
		IncomePerSecond = profile.IncomePerSecond,
		Rebirths = profile.Rebirths,
		Level = profile.Level,
	})
end

function CurrencyService.GetCash(player: Player): number
	local profile = DataManager.GetProfile(player)
	return if profile then profile.Cash else 0
end

function CurrencyService.CanAfford(player: Player, cost: number): boolean
	if not isValidAmount(cost) then
		return false
	end
	return CurrencyService.GetCash(player) >= cost
end

function CurrencyService.AddCash(player: Player, amount: number, _source: string?): boolean
	if not isValidAmount(amount) then
		return false
	end
	local profile = DataManager.GetProfile(player)
	if not profile then
		return false
	end

	profile.Cash += amount
	profile.TotalCashEarned += amount
	syncStats(player)
	return true
end

function CurrencyService.SpendCash(player: Player, amount: number, _reason: string?): boolean
	if not isValidAmount(amount) then
		return false
	end
	local profile = DataManager.GetProfile(player)
	if not profile or profile.Cash < amount then
		return false
	end

	profile.Cash -= amount
	syncStats(player)
	return true
end

function CurrencyService.SetIncomePerSecond(player: Player, rate: number)
	if typeof(rate) ~= "number" or rate ~= rate or rate < 0 then
		return
	end
	local profile = DataManager.GetProfile(player)
	if not profile then
		return
	end

	profile.IncomePerSecond = rate
	syncStats(player)
end

return CurrencyService
