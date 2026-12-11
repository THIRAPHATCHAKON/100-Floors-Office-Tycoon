--!strict
--[[
	FeedbackFXClient.client.luau
	Full SFX & visual feedback controller (respects Settings -> Sound Effects toggle).
	Plays crisp audio for UI clicks, Buy, AutoBuild, Hire, Roll, Rare Roll (Epic+ fanfare + fireworks),
	Pickups, Claims, Rebirth, and Milestones.
	Location: StarterPlayer/StarterPlayerScripts/FeedbackFXClient
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")

local lp = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local RarityConfig = require(Shared:WaitForChild("RarityConfig"))
local PlayFeedbackFX = Remotes:WaitForChild("PlayFeedbackFX") :: RemoteEvent
local RollResult = Remotes:FindFirstChild("RollResult") :: RemoteEvent?

local SFX_CONFIG: { [string]: { Id: string, Vol: number, Pitch: number } } = {
	Click     = { Id = "rbxassetid://9125402735", Vol = 0.25, Pitch = 1.35 },
	Buy       = { Id = "rbxassetid://9125402735", Vol = 0.45, Pitch = 1.05 },
	AutoBuild = { Id = "rbxassetid://9125402735", Vol = 0.32, Pitch = 1.2 },
	Hire      = { Id = "rbxassetid://9125402735", Vol = 0.45, Pitch = 1.15 },
	Claim     = { Id = "rbxassetid://9125402735", Vol = 0.50, Pitch = 1.25 },
	Pickup    = { Id = "rbxassetid://9125402735", Vol = 0.48, Pitch = 1.35 },
	Roll      = { Id = "rbxassetid://9125402735", Vol = 0.40, Pitch = 0.95 },
	RareRoll  = { Id = "rbxassetid://9125402735", Vol = 0.60, Pitch = 1.45 },
	Rebirth   = { Id = "rbxassetid://9125402735", Vol = 0.60, Pitch = 1.3 },
	Milestone = { Id = "rbxassetid://9125402735", Vol = 0.55, Pitch = 1.2 },
}

local function playSfx(kind: string, pitchOverride: number?)
	if SoundService:GetAttribute("SfxEnabled") == false then
		return
	end
	local cfg = SFX_CONFIG[kind] or SFX_CONFIG.Buy
	local s = Instance.new("Sound")
	s.SoundId = cfg.Id
	s.Volume = cfg.Vol
	s.PlaybackSpeed = pitchOverride or cfg.Pitch
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, 3)
end

local function spawnFireworks()
	local char = lp.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then return end
	local colors = {
		Color3.fromRGB(255, 214, 42),
		Color3.fromRGB(72, 224, 118),
		Color3.fromRGB(64, 186, 255),
		Color3.fromRGB(244, 78, 152),
	}
	for i = 1, 3 do
		task.delay((i - 1) * 0.25, function()
			local part = Instance.new("Part")
			part.Anchored = true; part.CanCollide = false; part.Transparency = 1; part.Size = Vector3.new(1, 1, 1)
			part.CFrame = hrp.CFrame * CFrame.new(math.random(-8, 8), 8 + math.random(0, 5), math.random(-8, 8))
			part.Parent = workspace
			local pe = Instance.new("ParticleEmitter")
			pe.Color = ColorSequence.new(colors[math.random(1, #colors)], Color3.new(1, 1, 1))
			pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) })
			pe.Lifetime = NumberRange.new(0.8, 1.4)
			pe.Speed = NumberRange.new(18, 34)
			pe.SpreadAngle = Vector2.new(180, 180)
			pe.Acceleration = Vector3.new(0, -18, 0)
			pe.Rate = 0
			pe.Parent = part
			pe:Emit(45)
			playSfx("Milestone", 1.15 + i * 0.08)
			Debris:AddItem(part, 2.5)
		end)
	end
end

PlayFeedbackFX.OnClientEvent:Connect(function(kind: string)
	if kind == "Milestone" or kind == "Rebirth" then
		spawnFireworks()
	else
		playSfx(kind)
	end
end)

-- Play Roll & RareRoll (Epic+) fanfare automatically on RollResult!
if RollResult then
	RollResult.OnClientEvent:Connect(function(payload: any)
		if typeof(payload) ~= "table" or typeof(payload.Results) ~= "table" then return end
		local bestOrder = 0
		for _, emp in ipairs(payload.Results) do
			local rInfo = RarityConfig.ByName[emp.Rarity]
			if rInfo and rInfo.Order > bestOrder then
				bestOrder = rInfo.Order
			end
		end
		if bestOrder >= 4 then -- Epic, Legendary, Mythic, Secret
			playSfx("RareRoll")
			spawnFireworks()
		else
			playSfx("Roll")
		end
	end)
end
