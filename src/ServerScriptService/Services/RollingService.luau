--!strict
--[[
	RollingService.luau
	Server-authoritative employee rolling, inventory management, and equip/unequip logic.
	Location: ServerScriptService/Services/RollingService
]]

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RarityConfig = require(Shared:WaitForChild("RarityConfig"))
local EmployeeDatabase = require(Shared:WaitForChild("EmployeeDatabase"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))
local CurrencyService = require(script.Parent:WaitForChild("CurrencyService"))

local RollResult = Remotes:WaitForChild("RollResult") :: RemoteEvent
local InventoryUpdated = Remotes:WaitForChild("InventoryUpdated") :: RemoteEvent
local NotifyPlayer = Remotes:WaitForChild("NotifyPlayer") :: RemoteEvent

local RollingService = {}

local lastRollTime: { [Player]: number } = {}
local ROLL_COOLDOWN = 0.45

local function isEquipped(equippedList: { string }, uid: string): number?
	for idx, id in ipairs(equippedList) do
		if id == uid then
			return idx
		end
	end
	return nil
end

function RollingService.RecalculateIncome(player: Player)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return
	end

	local totalIncome = 0
	for _, uid in ipairs(profile.EquippedEmployeeIds) do
		local emp = profile.Employees[uid]
		if emp and typeof(emp.BaseIncome) == "number" then
			totalIncome += emp.BaseIncome
		end
	end
	CurrencyService.SetIncomePerSecond(player, totalIncome)
end

function RollingService.HandleRollRequest(player: Player, requestedCount: any)
	-- Validate input (prevent client exploit)
	if typeof(requestedCount) ~= "number" then
		return
	end
	local count = math.floor(requestedCount)
	if count ~= 1 and count ~= GameConfig.MULTI_ROLL_COUNT then
		return
	end

	-- Rate limit
	local now = os.clock()
	if lastRollTime[player] and (now - lastRollTime[player]) < ROLL_COOLDOWN then
		return
	end

	local profile = DataManager.GetProfile(player)
	if not profile then
		return
	end

	local totalCost = GameConfig.ROLL_COST * count
	if not CurrencyService.CanAfford(player, totalCost) then
		NotifyPlayer:FireClient(player, "Not enough cash! Need " .. GameConfig.FormatCash(totalCost), "Error")
		return
	end

	if not CurrencyService.SpendCash(player, totalCost, "EmployeeRoll") then
		return
	end

	lastRollTime[player] = now

	local rolledList = {}
	for _ = 1, count do
		local rarity = RarityConfig.RollRarity()
		local template = EmployeeDatabase.GetRandomByRarity(rarity.Name)
		local uid = HttpService:GenerateGUID(false)

		local employeeRecord = {
			Uid = uid,
			TemplateId = template.TemplateId,
			DisplayName = template.DisplayName,
			Profession = template.Profession,
			Rarity = template.Rarity,
			BaseIncome = template.BaseIncome,
			ModelRef = template.ModelRef,
			IconText = template.IconText,
			Level = 1,
		}

		profile.Employees[uid] = employeeRecord
		profile.Stats.TotalRolls += 1
		table.insert(rolledList, employeeRecord)
	end

	RollResult:FireClient(player, {
		Results = rolledList,
		TotalRolls = profile.Stats.TotalRolls,
	})

	InventoryUpdated:FireClient(player, {
		Employees = profile.Employees,
		EquippedEmployeeIds = profile.EquippedEmployeeIds,
		TotalRolls = profile.Stats.TotalRolls,
	})
end

function RollingService.HandleToggleEquip(player: Player, employeeUid: any)
	if typeof(employeeUid) ~= "string" then
		return
	end
	local profile = DataManager.GetProfile(player)
	if not profile or not profile.Employees[employeeUid] then
		return
	end

	local equippedIdx = isEquipped(profile.EquippedEmployeeIds, employeeUid)
	if equippedIdx then
		table.remove(profile.EquippedEmployeeIds, equippedIdx)
	else
		if #profile.EquippedEmployeeIds >= GameConfig.MAX_EQUIPPED_EMPLOYEES then
			NotifyPlayer:FireClient(
				player,
				string.format("Max %d employees equipped! Unequip one first.", GameConfig.MAX_EQUIPPED_EMPLOYEES),
				"Error"
			)
			return
		end
		table.insert(profile.EquippedEmployeeIds, employeeUid)
	end

	RollingService.RecalculateIncome(player)

	InventoryUpdated:FireClient(player, {
		Employees = profile.Employees,
		EquippedEmployeeIds = profile.EquippedEmployeeIds,
		TotalRolls = profile.Stats.TotalRolls,
	})
end

function RollingService.CleanupPlayer(player: Player)
	lastRollTime[player] = nil
end

return RollingService
