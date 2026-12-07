--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local DataManager = require(script.Parent:WaitForChild("DataManager"))
local CurrencyService = require(script.Parent:WaitForChild("CurrencyService"))
local IncomeTick = Remotes:WaitForChild("IncomeTick") :: RemoteEvent

local IncomeService = {}
export type IncomeSummary = { IncomePerSecond: number, AssignedCount: number, GeneratingCount: number, Multiplier: number }

function IncomeService.GetIncomeMultiplier(profile: any): number
	local upgradeLvl = (profile.Upgrades and profile.Upgrades.Income) or 0
	local rebirths = profile.Rebirths or 0
	return (1 + upgradeLvl * 0.25) * (1 + rebirths * 0.5)
end

function IncomeService.CalculateProfileSummary(profile: any): IncomeSummary
	local baseIncome, assignedCount, generatingCount = 0, 0, 0
	local countedUids: { [string]: boolean } = {}
	for _, floorData in pairs(profile.Floors or {}) do
		for _, uid in ipairs(floorData.AssignedEmployeeIds or {}) do
			if not countedUids[uid] then
				countedUids[uid] = true
				local emp = profile.Employees and profile.Employees[uid]
				if emp then
					assignedCount += 1
					if typeof(emp.BaseIncome) == "number" and emp.BaseIncome > 0 then
						baseIncome += emp.BaseIncome
						generatingCount += 1
					end
				end
			end
		end
	end
	local mult = IncomeService.GetIncomeMultiplier(profile)
	return { IncomePerSecond = math.floor(baseIncome * mult + 0.5), AssignedCount = assignedCount, GeneratingCount = generatingCount, Multiplier = mult }
end

function IncomeService.RecalculateIncome(player: Player): IncomeSummary?
	local profile = DataManager.GetProfile(player)
	if not profile then return nil end
	local summary = IncomeService.CalculateProfileSummary(profile)
	CurrencyService.SetIncomePerSecond(player, summary.IncomePerSecond)
	IncomeTick:FireClient(player, { Earned = 0, IncomePerSecond = summary.IncomePerSecond, AssignedCount = summary.AssignedCount, GeneratingCount = summary.GeneratingCount, Multiplier = summary.Multiplier })
	return summary
end

function IncomeService.StartIncomeLoop()
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in ipairs(Players:GetPlayers()) do
				local profile = DataManager.GetProfile(player)
				if profile then
					local summary = IncomeService.CalculateProfileSummary(profile)
					if profile.IncomePerSecond ~= summary.IncomePerSecond then
						CurrencyService.SetIncomePerSecond(player, summary.IncomePerSecond)
					end
					if summary.IncomePerSecond > 0 then
						CurrencyService.AddCash(player, summary.IncomePerSecond, "AFKIncome")
						IncomeTick:FireClient(player, { Earned = summary.IncomePerSecond, IncomePerSecond = summary.IncomePerSecond, AssignedCount = summary.AssignedCount, GeneratingCount = summary.GeneratingCount, Multiplier = summary.Multiplier })
					end
				end
			end
		end
	end)
end

return IncomeService
