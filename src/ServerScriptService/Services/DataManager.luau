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
	Gems = 0,
	GemsPerSecond = 0,
	PotionBag = {},
	ActiveBuffs = {},
	PermBuffs = { Cash2x = false, Gem2x = false },	DailyStreak = 0,
	LastDailyClaimDay = 0,
	QuestStats = { Pickups = 0, UpgradesBought = 0, Hires = 0 },
	ClaimedQuests = {},
	Tycoon = { MaxFloor = 1, Floors = {}, Exterior = {} },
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
		IncomeMult = 0,
		GemChance = 0,
		GemYield = 0,
		WalkSpeed = 0,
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
			if k ~= "Employees" and k ~= "Floors" and k ~= "Achievements" and k ~= "PotionBag" and k ~= "ActiveBuffs" and k ~= "Tycoon" and k ~= "ClaimedQuests" then
				reconcile(target[k], v)
			end
		end
	end
end

local loadFailed: { [Player]: boolean } = {}

local function getKey(userId: number): string
	return "Player_" .. tostring(userId)
end

-- Sanitize table so DataStore NEVER rejects NaN, inf, Instance, or mixed-key errors
local function sanitizeForDataStore(val: any): any
	local t = typeof(val)
	if t == "number" then
		if val ~= val or val == math.huge or val == -math.huge then
			return 0
		end
		return val
	elseif t == "string" or t == "boolean" then
		return val
	elseif t == "table" then
		local out = {}
		local hasStr, hasNum = false, false
		for k in pairs(val) do
			if typeof(k) == "string" then hasStr = true
			elseif typeof(k) == "number" then hasNum = true end
		end
		for k, v in pairs(val) do
			local cleanV = sanitizeForDataStore(v)
			if cleanV ~= nil then
				local cleanK = if (hasStr and hasNum) then tostring(k) else k
				out[cleanK] = cleanV
			end
		end
		return out
	end
	return nil
end

function DataManager.LoadProfile(player: Player): PlayerProfile
	loadingPlayers[player] = true
	loadFailed[player] = false
	local profile: PlayerProfile = deepCopy(DEFAULT_PROFILE)

	if dataStore then
		local key = getKey(player.UserId)
		local success, savedData = false, nil
		-- 3x Retry with backoff so transient Roblox outages NEVER lose data
		for attempt = 1, 3 do
			success, savedData = pcall(function()
				return (dataStore :: DataStore):GetAsync(key)
			end)
			if success then break end
			task.wait(0.5 * attempt)
		end

		if success and typeof(savedData) == "table" then
			reconcile(savedData, DEFAULT_PROFILE)
			profile = savedData :: PlayerProfile
		elseif not success then
			-- CRITICAL: Mark loadFailed so SaveProfile NEVER overwrites real player data!
			loadFailed[player] = true
			warn(string.format("[DataManager] Load failed after 3 tries for %s (Save locked to protect data): %s", player.Name, tostring(savedData)))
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
	if loadFailed[player] then
		-- Never overwrite real DataStore data if initial load failed!
		return false
	end

	profile.LastSaveTime = os.time()

	if not dataStore then
		return true
	end

	local key = getKey(player.UserId)
	local payload = sanitizeForDataStore(profile)
	local success, err = false, nil
	-- 3x Retry with UpdateAsync (prevents server-hop race conditions!)
	for attempt = 1, 3 do
		success, err = pcall(function()
			(dataStore :: DataStore):UpdateAsync(key, function()
				return payload
			end)
		end)
		if success then break end
		task.wait(0.5 * attempt)
	end

	if not success then
		warn(string.format("[DataManager] Failed to save data for %s after 3 tries: %s", player.Name, tostring(err)))
		return false
	end
	return true
end

function DataManager.ReleaseProfile(player: Player)
	DataManager.SaveProfile(player)
	profiles[player] = nil
	loadingPlayers[player] = nil
	loadFailed[player] = nil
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

	-- Parallel BindToClose so ALL players finish saving before server shutdown
	game:BindToClose(function()
		local plrs = Players:GetPlayers()
		local remaining = #plrs
		if remaining == 0 then return end
		for _, player in ipairs(plrs) do
			task.spawn(function()
				if profiles[player] then
					DataManager.SaveProfile(player)
				end
				remaining -= 1
			end)
		end
		local waited = 0
		while remaining > 0 and waited < 8 do
			waited += task.wait(0.1)
		end
	end)
end

return DataManager
