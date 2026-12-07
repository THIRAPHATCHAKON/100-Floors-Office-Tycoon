--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RarityConfig = require(Shared:WaitForChild("RarityConfig"))
local EmployeeDatabase = require(Shared:WaitForChild("EmployeeDatabase"))
local EmployeeRigBuilder = require(Shared:WaitForChild("EmployeeRigBuilder"))
local RollResult = Remotes:WaitForChild("RollResult") :: RemoteEvent

local hud = playerGui:WaitForChild("RollingSimulatorHUD") :: ScreenGui

local overlay = Instance.new("Frame")
overlay.Name = "RollAnimOverlay"
overlay.Size = UDim2.fromScale(1, 1)
overlay.BackgroundColor3 = Color3.fromRGB(8, 10, 16)
overlay.BackgroundTransparency = 0.35
overlay.Visible = false
overlay.ZIndex = 60
overlay.Parent = hud

local card = Instance.new("Frame")
card.Name = "RevealCard"
card.AnchorPoint = Vector2.new(0.5, 0.5)
card.Position = UDim2.fromScale(0.5, 0.48)
card.Size = UDim2.fromOffset(350, 430)
card.BackgroundColor3 = Color3.fromRGB(26, 30, 44)
card.ZIndex = 61
card.Parent = overlay
local cc = Instance.new("UICorner")
cc.CornerRadius = UDim.new(0, 22)
cc.Parent = card
local cardStroke = Instance.new("UIStroke")
cardStroke.Color = Color3.fromRGB(255, 204, 64)
cardStroke.Thickness = 4
cardStroke.Parent = card
local cardGrad = Instance.new("UIGradient")
cardGrad.Rotation = 90
cardGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(48, 56, 78)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(22, 26, 38)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(14, 16, 26)),
})
cardGrad.Parent = card

local titleLbl = Instance.new("TextLabel")
titleLbl.Size = UDim2.new(1, 0, 0, 38)
titleLbl.Position = UDim2.new(0, 0, 0, 14)
titleLbl.BackgroundTransparency = 1
titleLbl.Font = Enum.Font.GothamBlack
titleLbl.Text = "ROLLING..."
titleLbl.TextColor3 = Color3.fromRGB(255, 224, 120)
titleLbl.TextSize = 22
titleLbl.ZIndex = 62
titleLbl.Parent = card

local vpBg = Instance.new("Frame")
vpBg.Name = "CharacterGlowBg"
vpBg.AnchorPoint = Vector2.new(0.5, 0)
vpBg.Position = UDim2.new(0.5, 0, 0, 58)
vpBg.Size = UDim2.fromOffset(236, 236)
vpBg.BackgroundColor3 = Color3.fromRGB(18, 22, 34)
vpBg.ZIndex = 62
vpBg.Parent = card
local vpBgCorner = Instance.new("UICorner")
vpBgCorner.CornerRadius = UDim.new(0, 18)
vpBgCorner.Parent = vpBg
local vpStroke = Instance.new("UIStroke")
vpStroke.Color = Color3.fromRGB(180, 186, 196)
vpStroke.Thickness = 3
vpStroke.Parent = vpBg
local vpBgGrad = Instance.new("UIGradient")
vpBgGrad.Rotation = 90
vpBgGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(70, 82, 108)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 20, 30)),
})
vpBgGrad.Parent = vpBg

local vpFrame = Instance.new("ViewportFrame")
vpFrame.Name = "CharacterPreview"
vpFrame.Size = UDim2.fromScale(1, 1)
vpFrame.BackgroundTransparency = 1
vpFrame.ZIndex = 63
vpFrame.Parent = vpBg

local nameLbl = Instance.new("TextLabel")
nameLbl.Size = UDim2.new(1, -28, 0, 34)
nameLbl.Position = UDim2.new(0, 14, 0, 304)
nameLbl.BackgroundTransparency = 1
nameLbl.Font = Enum.Font.GothamBlack
nameLbl.Text = ""
nameLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
nameLbl.TextScaled = true
nameLbl.ZIndex = 62
nameLbl.Parent = card

local rarityPill = Instance.new("Frame")
rarityPill.Name = "RarityPill"
rarityPill.AnchorPoint = Vector2.new(0.5, 0)
rarityPill.Position = UDim2.new(0.5, 0, 0, 344)
rarityPill.Size = UDim2.fromOffset(130, 28)
rarityPill.BackgroundColor3 = Color3.fromRGB(132, 122, 114)
rarityPill.ZIndex = 62
rarityPill.Parent = card
local rpc = Instance.new("UICorner")
rpc.CornerRadius = UDim.new(1, 0)
rpc.Parent = rarityPill

local rarityLbl = Instance.new("TextLabel")
rarityLbl.Size = UDim2.fromScale(1, 1)
rarityLbl.BackgroundTransparency = 1
rarityLbl.Font = Enum.Font.GothamBlack
rarityLbl.Text = ""
rarityLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
rarityLbl.TextSize = 14
rarityLbl.ZIndex = 63
rarityLbl.Parent = rarityPill

local incomePill = Instance.new("Frame")
incomePill.Name = "IncomePill"
incomePill.AnchorPoint = Vector2.new(0.5, 0)
incomePill.Position = UDim2.new(0.5, 0, 0, 380)
incomePill.Size = UDim2.fromOffset(156, 32)
incomePill.BackgroundColor3 = Color3.fromRGB(20, 56, 34)
incomePill.ZIndex = 62
incomePill.Parent = card
local ipc = Instance.new("UICorner")
ipc.CornerRadius = UDim.new(1, 0)
ipc.Parent = incomePill
local ips = Instance.new("UIStroke")
ips.Color = Color3.fromRGB(92, 232, 138)
ips.Thickness = 2
ips.Parent = incomePill

local incomeLbl = Instance.new("TextLabel")
incomeLbl.Size = UDim2.fromScale(1, 1)
incomeLbl.BackgroundTransparency = 1
incomeLbl.Font = Enum.Font.GothamBlack
incomeLbl.Text = ""
incomeLbl.TextColor3 = Color3.fromRGB(118, 255, 154)
incomeLbl.TextSize = 17
incomeLbl.ZIndex = 63
incomeLbl.Parent = incomePill

local animToken = 0

local function showCandidate(emp: any, isFinal: boolean)
	local rInfo = RarityConfig.ByName[emp.Rarity] or RarityConfig.Ordered[1]
	EmployeeRigBuilder.RenderInViewport(vpFrame, emp)
	nameLbl.Text = emp.Name or emp.Profession or "Employee"
	rarityLbl.Text = string.upper(emp.Rarity or "Common")
	rarityPill.BackgroundColor3 = rInfo.Color
	incomeLbl.Text = "+" .. GameConfig.FormatCash(emp.BaseIncome or 0) .. "/s"
	cardStroke.Color = rInfo.Color
	vpStroke.Color = rInfo.Color
	vpBgGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, rInfo.Color:Lerp(Color3.fromRGB(24, 28, 42), 0.45)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(14, 18, 28)),
	})
	if isFinal then
		titleLbl.Text = "NEW EMPLOYEE!"
		titleLbl.TextColor3 = rInfo.Color
		card.Size = UDim2.fromOffset(315, 385)
		TweenService:Create(card, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Size = UDim2.fromOffset(360, 436),
		}):Play()
	end
end

local function playRollAnimation(winningEmp: any, totalCount: number)
	animToken += 1
	local myToken = animToken
	overlay.Visible = true
	titleLbl.Text = if totalCount > 1 then string.format("ROLLING x%d...", totalCount) else "ROLLING..."
	titleLbl.TextColor3 = Color3.fromRGB(255, 224, 120)
	card.Size = UDim2.fromOffset(350, 430)

	local delays = { 0.05, 0.05, 0.06, 0.06, 0.08, 0.09, 0.11, 0.14, 0.18, 0.24 }
	for _, dt in ipairs(delays) do
		if animToken ~= myToken then return end
		local rnd = EmployeeDatabase.List[math.random(1, #EmployeeDatabase.List)]
		showCandidate(rnd, false)
		task.wait(dt)
	end
	if animToken ~= myToken then return end
	showCandidate(winningEmp, true)

	task.delay(1.6, function()
		if animToken == myToken then
			overlay.Visible = false
		end
	end)
end

RollResult.OnClientEvent:Connect(function(rolled: any)
	if typeof(rolled) ~= "table" or #rolled == 0 then return end
	local best = rolled[1]
	for i = 2, #rolled do
		if (rolled[i].BaseIncome or 0) > (best.BaseIncome or 0) then
			best = rolled[i]
		end
	end
	task.spawn(playRollAnimation, best, #rolled)
end)
