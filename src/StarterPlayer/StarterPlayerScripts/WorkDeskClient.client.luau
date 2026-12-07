--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local WorkClick = Remotes:WaitForChild("WorkClick") :: RemoteEvent

local hud = playerGui:WaitForChild("RollingSimulatorHUD") :: ScreenGui

-- Subtle hint banner when seated at the Boss Desk
local hintFrame = Instance.new("Frame")
hintFrame.Name = "WorkDeskHint"
hintFrame.AnchorPoint = Vector2.new(0.5, 1)
hintFrame.Position = UDim2.new(0.5, 0, 1, -86)
hintFrame.Size = UDim2.new(0, 260, 0, 38)
hintFrame.BackgroundColor3 = Color3.fromRGB(24, 28, 38)
hintFrame.BackgroundTransparency = 0.18
hintFrame.Visible = false
hintFrame.Parent = hud
local hc = Instance.new("UICorner")
hc.CornerRadius = UDim.new(0, 12)
hc.Parent = hintFrame
local hs = Instance.new("UIStroke")
hs.Color = Color3.fromRGB(250, 198, 42)
hs.Thickness = 2
hs.Parent = hintFrame
local hl = Instance.new("TextLabel")
hl.Size = UDim2.fromScale(1, 1)
hl.BackgroundTransparency = 1
hl.Font = Enum.Font.GothamBold
hl.Text = "CLICK ANYWHERE TO WORK!"
hl.TextColor3 = Color3.fromRGB(255, 232, 140)
hl.TextSize = 15
hl.Parent = hintFrame

local isSeatedAtBossDesk = false

local function hookCharacter(char: Model)
	local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
	if not hum then return end
	local function updateSeat()
		isSeatedAtBossDesk = (hum.SeatPart ~= nil and hum.SeatPart.Name == "BossChairSeat")
		hintFrame.Visible = isSeatedAtBossDesk
	end
	hum:GetPropertyChangedSignal("SeatPart"):Connect(updateSeat)
	updateSeat()
end

if localPlayer.Character then task.spawn(hookCharacter, localPlayer.Character) end
localPlayer.CharacterAdded:Connect(hookCharacter)

local function spawnMoneyPopup(payout: number)
	-- Random position across the safe center area of the screen (never overlapping TopBar, SideNav, or bottom buttons)
	local randX = math.random(22, 78) / 100
	local randY = math.random(20, 72) / 100

	local popup = Instance.new("Frame")
	popup.Name = "MoneyClickPopup"
	popup.AnchorPoint = Vector2.new(0.5, 0.5)
	popup.Position = UDim2.fromScale(randX, randY)
	popup.Size = UDim2.fromOffset(176, 54)
	popup.BackgroundTransparency = 1
	popup.ZIndex = 20
	popup.Parent = hud
	local popScale = Instance.new("UIScale")
	popScale.Scale = 0.55
	popScale.Parent = popup
	TweenService:Create(popScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.08 }):Play()

	-- Larger golden coin icon (46x46)
	local coin = Instance.new("Frame")
	coin.Size = UDim2.fromOffset(46, 46)
	coin.Position = UDim2.new(0, 0, 0.5, -23)
	coin.BackgroundColor3 = Color3.fromRGB(250, 198, 42)
	coin.BorderSizePixel = 0
	coin.ZIndex = 21
	local cc = Instance.new("UICorner")
	cc.CornerRadius = UDim.new(1, 0)
	cc.Parent = coin
	local cs = Instance.new("UIStroke")
	cs.Color = Color3.fromRGB(255, 244, 178)
	cs.Thickness = 2.5
	cs.Parent = coin
	local cSym = Instance.new("TextLabel")
	cSym.Size = UDim2.fromScale(1, 1)
	cSym.BackgroundTransparency = 1
	cSym.Font = Enum.Font.FredokaOne
	cSym.Text = "$"
	cSym.TextColor3 = Color3.fromRGB(130, 74, 8)
	cSym.TextSize = 30
	cSym.ZIndex = 22
	cSym.Parent = coin
	coin.Parent = popup

	-- Larger +$X text
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -54, 1, 0)
	lbl.Position = UDim2.new(0, 54, 0, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.Text = "+" .. GameConfig.FormatCash(payout)
	lbl.TextColor3 = Color3.fromRGB(102, 245, 134)
	lbl.TextStrokeColor3 = Color3.fromRGB(16, 46, 24)
	lbl.TextStrokeTransparency = 0
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextSize = 32
	lbl.ZIndex = 21
	lbl.Parent = popup

	local floatTween = TweenService:Create(popup, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.fromScale(randX, randY - 0.08),
	})
	local fadeLbl = TweenService:Create(lbl, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	})
	local fadeCoin = TweenService:Create(coin, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		BackgroundTransparency = 1,
	})
	local fadeSym = TweenService:Create(cSym, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
	})
	floatTween:Play()
	fadeLbl:Play()
	fadeCoin:Play()
	fadeSym:Play()
	floatTween.Completed:Once(function()
		popup:Destroy()
	end)
end

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed or not isSeatedAtBossDesk then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		WorkClick:FireServer()
	end
end)

WorkClick.OnClientEvent:Connect(function(payout: any)
	if typeof(payout) == "number" and payout > 0 then
		spawnMoneyPopup(payout)
	end
end)

-- Sprint System (Hold LeftShift or click on-screen SPRINT button)
local isSprinting = false
local sprintBtn = Instance.new("TextButton")
sprintBtn.Name = "SprintButton"
sprintBtn.AnchorPoint = Vector2.new(1, 1)
sprintBtn.Position = UDim2.new(1, -20, 1, -20)
sprintBtn.Size = UDim2.fromOffset(116, 46)
sprintBtn.BackgroundColor3 = Color3.fromRGB(58, 168, 248)
sprintBtn.Font = Enum.Font.FredokaOne
sprintBtn.Text = "SPRINT [Shift]"
sprintBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
sprintBtn.TextStrokeColor3 = Color3.fromRGB(24, 28, 38)
sprintBtn.TextStrokeTransparency = 0
sprintBtn.TextSize = 16
sprintBtn.ZIndex = 15
sprintBtn.Parent = hud
local sbc = Instance.new("UICorner")
sbc.CornerRadius = UDim.new(0, 14)
sbc.Parent = sprintBtn
local sbs = Instance.new("UIStroke")
sbs.Color = Color3.fromRGB(24, 28, 38)
sbs.Thickness = 3.5
sbs.Parent = sprintBtn

local function applySprint(active: boolean)
	isSprinting = active
	sprintBtn.BackgroundColor3 = if active then Color3.fromRGB(72, 214, 114) else Color3.fromRGB(58, 168, 248)
	local char = localPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = if active then 28 else 16
	end
	local cam = workspace.CurrentCamera
	if cam then
		TweenService:Create(cam, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			FieldOfView = if active then 78 else 70,
		}):Play()
	end
end

sprintBtn.MouseButton1Click:Connect(function() applySprint(not isSprinting) end)
UserInputService.InputBegan:Connect(function(input: InputObject, gp: boolean)
	if not gp and input.KeyCode == Enum.KeyCode.LeftShift then applySprint(true) end
end)
UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.KeyCode == Enum.KeyCode.LeftShift then applySprint(false) end
end)
