--!strict
--[[
	DataManager.lua
	Handles loading, reconciling, caching, and saving player data via DataStoreService.
	Location: ServerScriptService/Services/DataManager
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local DataManager = {}

export type FloorData = {
	Level: number,
	Theme: string,
	MaxSlots: number,
	AssignedEmployeeIds: { string },
}

export type PlayerProfile = {
	Cash: number,
	TotalCashEarned: number,
	Rebirths: number,
	Level: number,
	XP: number,
	IncomePerSecond: number,
	Employees: { [string]: any },
	EquippedEmployeeIds: { string },
	Floors: { [number]: FloorData },
	Upgrades: {
		Luck: number,
		Income: number,
		RollSpeed: number,
		Capacity: number,
	},
	Settings: {
		MusicEnabled: boolean,
		SfxEnabled: boolean,
	},
	Stats: {
		TotalRolls: number,
		TimePlayed: number,
	},
	Achievements: { [string]: boolean },
	LastSaveTime: number,
}

local DEFAULT_PROFILE: PlayerProfile = {
	Cash = GameConfig.STARTING_CASH,
	TotalCashEarned = GameConfig.STARTING_CASH,
	Rebirths = 0,
	Level = 1,
	XP = 0,
	IncomePerSecond = 0,
	Employees = {},
	EquippedEmployeeIds = {},
	Floors = {
		[1] = {
			Level = 1,
			Theme = "StarterOffice",
			MaxSlots = 3,
			AssignedEmployeeIds = {},
		},
	},
	Upgrades = {
		Luck = 0,
		Income = 0,
		RollSpeed = 0,
		Capacity = 0,
	},
	Settings = {
		MusicEnabled = true,
		SfxEnabled = true,
	},
	Stats = {
		TotalRolls = 0,
		TimePlayed = 0,
	},
	Achievements = {},
	LastSaveTime = 0,
}

local profiles: { [Player]: PlayerProfile } = {}
local loadingPlayers: { [Player]: boolean } = {}
local dataStore: DataStore? = nil

local okStore, storeResult = pcall(function()
	return DataStoreService:GetDataStore(GameConfig.DATASTORE_NAME)
end)
if okStore then
	dataStore = storeResult
else
	warn("[DataManager] DataStore unavailable (Studio API access may be disabled). Using session-only memory.")
end

local function deepCopy(tbl: any): any
	if typeof(tbl) ~= "table" then
		return tbl
	end
	local copy = {}
	for k, v in pairs(tbl) do
		copy[k] = deepCopy(v)
	end
	return copy
end

local function reconcile(target: any, template: any)
	for k, v in pairs(template) do
		if target[k] == nil then
			target[k] = deepCopy(v)
		elseif typeof(v) == "table" and typeof(target[k]) == "table" then
			if k ~= "Employees" and k ~= "EquippedEmployeeIds" and k ~= "Floors" and k ~= "Achievements" then
				reconcile(target[k], v)
			end
		end
	end
end

local function getKey(userId: number): string
	return "Player_" .. tostring(userId)
end

function DataManager.LoadProfile(player: Player): PlayerProfile
	loadingPlayers[player] = true
	local profile: PlayerProfile = deepCopy(DEFAULT_PROFILE)

	if dataStore then
		local key = getKey(player.UserId)
		local success, savedData = pcall(function()
			return (dataStore :: DataStore):GetAsync(key)
		end)

		if success and typeof(savedData) == "table" then
			reconcile(savedData, DEFAULT_PROFILE)
			profile = savedData :: PlayerProfile
		elseif not success then
			warn(string.format("[DataManager] Failed to load data for %s: %s", player.Name, tostring(savedData)))
		end
	end

	profiles[player] = profile
	loadingPlayers[player] = nil
	return profile
end

function DataManager.GetProfile(player: Player): PlayerProfile?
	return profiles[player]
end

function DataManager.WaitForProfile(player: Player, timeout: number?): PlayerProfile?
	local maxWait = timeout or 10
	local elapsed = 0
	while not profiles[player] and player.Parent == Players and elapsed < maxWait do
		elapsed += task.wait(0.1)
	end
	return profiles[player]
end

function DataManager.SaveProfile(player: Player): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end

	profile.LastSaveTime = os.time()

	if not dataStore then
		return true
	end

	local key = getKey(player.UserId)
	local success, err = pcall(function()
		(dataStore :: DataStore):SetAsync(key, profile)
	end)

	if not success then
		warn(string.format("[DataManager] Failed to save data for %s: %s", player.Name, tostring(err)))
		return false
	end
	return true
end

function DataManager.ReleaseProfile(player: Player)
	DataManager.SaveProfile(player)
	profiles[player] = nil
	loadingPlayers[player] = nil
end

function DataManager.StartAutoSaveLoop()
	task.spawn(function()
		while true do
			task.wait(GameConfig.AUTO_SAVE_INTERVAL)
			for _, player in ipairs(Players:GetPlayers()) do
				if profiles[player] then
					DataManager.SaveProfile(player)
				end
			end
		end
	end)

	game:BindToClose(function()
		for _, player in ipairs(Players:GetPlayers()) do
			if profiles[player] then
				DataManager.SaveProfile(player)
			end
		end
		if RunService:IsStudio() then
			task.wait(1)
		end
	end)
end

return DataManager
