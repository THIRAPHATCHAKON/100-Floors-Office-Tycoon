--!strict
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

-- Full 24-hour cycle every 360 seconds (6 minutes), starting at 10:00 AM
local CYCLE_DURATION_SEC = 360
local clockTime = 10.0
Lighting.ClockTime = clockTime

local DAY_AMBIENT = Color3.fromRGB(142, 152, 168)
local SUNSET_AMBIENT = Color3.fromRGB(168, 124, 102)
local NIGHT_AMBIENT = Color3.fromRGB(58, 72, 106)

local function smoothBlend(t: number): (number, Color3)
	if t >= 7 and t < 16.5 then
		return 1.65, DAY_AMBIENT
	elseif t >= 16.5 and t < 19.5 then
		local a = (t - 16.5) / 3.0
		if a < 0.5 then
			local k = a * 2
			return 1.65 - 0.35 * k, DAY_AMBIENT:Lerp(SUNSET_AMBIENT, k)
		else
			local k = (a - 0.5) * 2
			return 1.3 - 0.55 * k, SUNSET_AMBIENT:Lerp(NIGHT_AMBIENT, k)
		end
	elseif t >= 5 and t < 7 then
		local k = (t - 5) / 2.0
		return 0.75 + 0.9 * k, NIGHT_AMBIENT:Lerp(DAY_AMBIENT, k)
	else
		return 0.75, NIGHT_AMBIENT
	end
end

-- Throttled to 0.5s intervals (instead of 60Hz Heartbeat) to avoid 60x/s Lighting replication & shadow rebuilds
local STEP_SEC = 0.5
task.spawn(function()
	while true do
		task.wait(STEP_SEC)
		clockTime = (clockTime + (24 / CYCLE_DURATION_SEC) * STEP_SEC) % 24
		Lighting.ClockTime = clockTime
		local br, amb = smoothBlend(clockTime)
		Lighting.Brightness = br
		Lighting.OutdoorAmbient = amb
	end
end)
