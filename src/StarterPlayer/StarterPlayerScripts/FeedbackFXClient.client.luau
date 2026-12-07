--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")

local lp = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local PlayFeedbackFX = Remotes:WaitForChild("PlayFeedbackFX") :: RemoteEvent

local SFX_IDS = {
	Buy      = "rbxassetid://9125402735", -- crisp pop/chime
	Hire     = "rbxassetid://9125402735",
	Claim    = "rbxassetid://9125402735",
	Pickup   = "rbxassetid://9125402735",
	Rebirth  = "rbxassetid://9125402735",
	Milestone= "rbxassetid://9125402735",
}

local function playSfx(kind: string, pitch: number?)
	local s = Instance.new("Sound")
	s.SoundId = SFX_IDS[kind] or SFX_IDS.Buy
	s.Volume = 0.45
	s.PlaybackSpeed = pitch or 1.0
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
	elseif kind == "Pickup" then
		playSfx("Pickup", 1.25)
	elseif kind == "Claim" then
		playSfx("Claim", 1.15)
	else
		playSfx(kind, 1.0)
	end
end)
