--!strict
--[[
	OfflineIncomeService.luau
	Server-validated offline earnings calculation with duplicate-claim protection.
	Location: ServerScriptService/Services/OfflineIncomeService
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local GameConfig = require(Shared:WaitForChild("GameConfig"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))
local CurrencyService = require(script.Parent:WaitForChild("CurrencyService"))
local IncomeService = require(script.Parent:WaitForChild("IncomeService"))

local NotifyPlayer = Remotes:WaitForChild("NotifyPlayer") :: RemoteEvent

local OfflineIncomeService = {}
local claimedThisSession: { [Player]: boolean } = {}

local MIN_OFFLINE_SECONDS = 60

function OfflineIncomeService.ProcessOfflineEarnings(player: Player): number
	if claimedThisSession[player] then
		return 0
	end
	claimedThisSession[player] = true

	local profile = DataManager.GetProfile(player)
	if not profile or typeof(profile.LastSaveTime) ~= "number" or profile.LastSaveTime <= 0 then
		return 0
	end

	local now = os.time()
	local elapsed = math.clamp(now - profile.LastSaveTime, 0, GameConfig.OFFLINE_EARNINGS_CAP_SECONDS)
	-- Immediately advance LastSaveTime so reconnect/race cannot double-claim
	profile.LastSaveTime = now

	if elapsed < MIN_OFFLINE_SECONDS then
		return 0
	end

	-- Calculate strictly from employees assigned before leaving
	local summary = IncomeService.CalculateProfileSummary(profile)
	if summary.IncomePerSecond <= 0 then
		return 0
	end

	local earned = math.floor(elapsed * summary.IncomePerSecond * GameConfig.OFFLINE_EARNINGS_RATE)
	if earned <= 0 then
		return 0
	end

	CurrencyService.AddCash(player, earned, "OfflineEarnings")

	local mins = math.floor(elapsed / 60)
	task.delay(2, function()
		if player.Parent == Players then
			NotifyPlayer:FireClient(
				player,
				string.format("Offline Earnings (%dm): +%s from %d workers!", mins, GameConfig.FormatCash(earned), summary.GeneratingCount),
				"Success"
			)
		end
	end)

	return earned
end

function OfflineIncomeService.CleanupPlayer(player: Player)
	claimedThisSession[player] = nil
end

return OfflineIncomeService
