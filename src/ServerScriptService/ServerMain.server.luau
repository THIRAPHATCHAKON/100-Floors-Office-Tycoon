--!strict
--[[
	ServerMain.server.luau
	Main server entry point for Rolling Simulator (Phases 1-4).
	Location: ServerScriptService/ServerMain
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Services = ServerScriptService:WaitForChild("Services")

local DataManager = require(Services:WaitForChild("DataManager"))
local CurrencyService = require(Services:WaitForChild("CurrencyService"))
local RollingService = require(Services:WaitForChild("RollingService"))
local MapGenerationService = require(Services:WaitForChild("MapGenerationService"))
local BuildingService = require(Services:WaitForChild("BuildingService"))
local IncomeService = require(Services:WaitForChild("IncomeService"))
local OfflineIncomeService = require(Services:WaitForChild("OfflineIncomeService"))

local SyncPlayerData = Remotes:WaitForChild("SyncPlayerData") :: RemoteEvent
local RequestDataSync = Remotes:WaitForChild("RequestDataSync") :: RemoteEvent
local RequestRoll = Remotes:WaitForChild("RequestRoll") :: RemoteEvent
local ToggleEquipEmployee = Remotes:WaitForChild("ToggleEquipEmployee") :: RemoteEvent
local RequestBuyFloor = Remotes:WaitForChild("RequestBuyFloor") :: RemoteEvent
local RequestAssignEmployee = Remotes:WaitForChild("RequestAssignEmployee") :: RemoteEvent
local RequestRemoveEmployee = Remotes:WaitForChild("RequestRemoveEmployee") :: RemoteEvent

-- Build the green suburban tycoon map before players spawn
MapGenerationService.GenerateMap()

local function onPlayerAdded(player: Player)
	local profile = DataManager.LoadProfile(player)
	CurrencyService.SetupLeaderstats(player)
	OfflineIncomeService.ProcessOfflineEarnings(player)
	BuildingService.AssignPlot(player)
	IncomeService.RecalculateIncome(player)
	SyncPlayerData:FireClient(player, profile)
end

local function onPlayerRemoving(player: Player)
	BuildingService.ReleasePlot(player)
	RollingService.CleanupPlayer(player)
	OfflineIncomeService.CleanupPlayer(player)
	DataManager.ReleaseProfile(player)
end

RequestDataSync.OnServerEvent:Connect(function(player: Player)
	local profile = DataManager.WaitForProfile(player, 5)
	if profile then
		SyncPlayerData:FireClient(player, profile)
		IncomeService.RecalculateIncome(player)
	end
end)

RequestRoll.OnServerEvent:Connect(function(player: Player, count: any)
	RollingService.HandleRollRequest(player, count)
end)

ToggleEquipEmployee.OnServerEvent:Connect(function(player: Player, employeeUid: any)
	RollingService.HandleToggleEquip(player, employeeUid)
end)

RequestBuyFloor.OnServerEvent:Connect(function(player: Player)
	BuildingService.HandleBuyFloor(player)
end)

RequestAssignEmployee.OnServerEvent:Connect(function(player: Player, floorIndex: any, employeeUid: any)
	BuildingService.HandleAssignEmployee(player, floorIndex, employeeUid)
end)

RequestRemoveEmployee.OnServerEvent:Connect(function(player: Player, floorIndex: any, employeeUid: any)
	BuildingService.HandleRemoveEmployee(player, floorIndex, employeeUid)
end)

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

DataManager.StartAutoSaveLoop()
IncomeService.StartIncomeLoop()
print("[RollingSimulator] Phase 1-4 Server initialized successfully (AFK Income + Suburban Map).")
