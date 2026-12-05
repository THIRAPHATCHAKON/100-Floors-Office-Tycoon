--!strict
--[[
	ServerMain.server.lua
	Main server entry point for Rolling Simulator (Phase 1: Core Foundation).
	Location: ServerScriptService/ServerMain
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Services = ServerScriptService:WaitForChild("Services")

local GameConfig = require(Shared:WaitForChild("GameConfig"))
local DataManager = require(Services:WaitForChild("DataManager"))
local CurrencyService = require(Services:WaitForChild("CurrencyService"))
local RollingService = require(Services:WaitForChild("RollingService"))
local BuildingService = require(Services:WaitForChild("BuildingService"))

local SyncPlayerData = Remotes:WaitForChild("SyncPlayerData") :: RemoteEvent
local RequestDataSync = Remotes:WaitForChild("RequestDataSync") :: RemoteEvent
local NotifyPlayer = Remotes:WaitForChild("NotifyPlayer") :: RemoteEvent
local RequestRoll = Remotes:WaitForChild("RequestRoll") :: RemoteEvent
local ToggleEquipEmployee = Remotes:WaitForChild("ToggleEquipEmployee") :: RemoteEvent
local RequestBuyFloor = Remotes:WaitForChild("RequestBuyFloor") :: RemoteEvent
local RequestAssignEmployee = Remotes:WaitForChild("RequestAssignEmployee") :: RemoteEvent
local RequestRemoveEmployee = Remotes:WaitForChild("RequestRemoveEmployee") :: RemoteEvent

local function onPlayerAdded(player: Player)
	local profile = DataManager.LoadProfile(player)

	-- Calculate offline earnings if returning player has passive income
	if profile.LastSaveTime > 0 and profile.IncomePerSecond > 0 then
		local offlineSeconds = math.clamp(
			os.time() - profile.LastSaveTime,
			0,
			GameConfig.OFFLINE_EARNINGS_CAP_SECONDS
		)
		if offlineSeconds >= 60 then
			local offlineEarned = math.floor(offlineSeconds * profile.IncomePerSecond * GameConfig.OFFLINE_EARNINGS_RATE)
			if offlineEarned > 0 then
				profile.Cash += offlineEarned
				profile.TotalCashEarned += offlineEarned
				task.delay(2, function()
					if player.Parent == Players then
						NotifyPlayer:FireClient(
							player,
							string.format("Welcome back! You earned %s while offline!", GameConfig.FormatCash(offlineEarned)),
							"Success"
						)
					end
				end)
			end
		end
	end

	CurrencyService.SetupLeaderstats(player)
	RollingService.RecalculateIncome(player)
	BuildingService.AssignPlot(player)
	SyncPlayerData:FireClient(player, profile)
end

local function onPlayerRemoving(player: Player)
	BuildingService.ReleasePlot(player)
	RollingService.CleanupPlayer(player)
	DataManager.ReleaseProfile(player)
end

RequestDataSync.OnServerEvent:Connect(function(player: Player)
	local profile = DataManager.WaitForProfile(player, 5)
	if profile then
		SyncPlayerData:FireClient(player, profile)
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

-- Handle players who joined before this script connected
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

DataManager.StartAutoSaveLoop()
print("[RollingSimulator] Phase 1 Core Foundation initialized successfully.")
