--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local localPlayer = Players.LocalPlayer

-- Subtle translucent Beam guide arrow from player to nearest BuyPad on their plot
local beam = Instance.new("Beam")
beam.Name = "BuyPadGuideBeam"
beam.Color = ColorSequence.new(Color3.fromRGB(126, 255, 176))
beam.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.82),
	NumberSequenceKeypoint.new(0.25, 0.58),
	NumberSequenceKeypoint.new(0.75, 0.58),
	NumberSequenceKeypoint.new(1, 0.78),
})
beam.Width0 = 1.4
beam.Width1 = 1.4
beam.LightEmission = 0.7
beam.FaceCamera = true
beam.Texture = "rbxassetid://6060542021"
beam.TextureMode = Enum.TextureMode.Wrap
beam.TextureLength = 3.2
beam.TextureSpeed = 1.8
beam.Enabled = false
beam.Parent = workspace

local playerAtt: Attachment? = nil
local targetAtt = Instance.new("Attachment")
targetAtt.Name = "BuyPadGuideTarget"

local targetPart = Instance.new("Part")
targetPart.Name = "BuyPadGuideAnchor"
targetPart.Size = Vector3.new(0.2, 0.2, 0.2)
targetPart.Anchored = true
targetPart.CanCollide = false
targetPart.CanQuery = false
targetPart.CanTouch = false
targetPart.Transparency = 1
targetPart.Parent = workspace
targetAtt.Parent = targetPart
beam.Attachment1 = targetAtt

local function bindCharacter(char: Model)
	local hrp = char:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	if not hrp then return end
	local att = hrp:FindFirstChild("BuyPadGuideOrigin") :: Attachment?
	if not att then
		att = Instance.new("Attachment")
		att.Name = "BuyPadGuideOrigin"
		att.Position = Vector3.new(0, -1.2, 0)
		att.Parent = hrp
	end
	playerAtt = att
	beam.Attachment0 = att
end

if localPlayer.Character then task.spawn(bindCharacter, localPlayer.Character) end
localPlayer.CharacterAdded:Connect(bindCharacter)

local tycoonName = "Tycoon_" .. tostring(localPlayer.UserId)
local lastScan = 0

RunService.RenderStepped:Connect(function()
	local now = os.clock()
	if (now - lastScan) < 0.25 then
		return
	end
	lastScan = now

	local char = localPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp or not playerAtt or not playerAtt.Parent then
		beam.Enabled = false
		return
	end

	local pb = workspace:FindFirstChild("PlayerBuildings")
	local myTycoon = pb and pb:FindFirstChild(tycoonName)
	if not myTycoon then
		beam.Enabled = false
		return
	end

	local bestSameFloor: BasePart? = nil
	local bestSameDist = math.huge
	local bestAny: BasePart? = nil
	local bestAnyDist = math.huge
	local pPos = hrp.Position

	for _, child in ipairs(myTycoon:GetChildren()) do
		if child:IsA("Model") and string.sub(child.Name, 1, 7) == "BuyPad_" then
			local pad = child:FindFirstChild("Pad") :: BasePart?
			if pad then
				local dist = (pad.Position - pPos).Magnitude
				if math.abs(pad.Position.Y - pPos.Y) < 11 then
					if dist < bestSameDist then
						bestSameDist = dist
						bestSameFloor = pad
					end
				end
				if dist < bestAnyDist then
					bestAnyDist = dist
					bestAny = pad
				end
			end
		end
	end

	local chosen = bestSameFloor or bestAny
	local chosenDist = if bestSameFloor then bestSameDist else bestAnyDist
	if chosen and chosenDist > 4.5 then
		targetPart.Position = chosen.Position + Vector3.new(0, 0.8, 0)
		beam.Enabled = true
	else
		beam.Enabled = false
	end
end)
