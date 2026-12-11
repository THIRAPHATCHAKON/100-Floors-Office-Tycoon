--!strict
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local ElevatorUI = Remotes:WaitForChild("ElevatorUI") :: RemoteEvent
local ElevatorTeleport = Remotes:WaitForChild("ElevatorTeleport") :: RemoteEvent

local hud = playerGui:WaitForChild("RollingSimulatorHUD") :: ScreenGui

local COL_CYAN = Color3.fromRGB(252, 248, 240)
local COL_CYAN_TOP = Color3.fromRGB(255, 253, 248)
local COL_CYAN_BOT = Color3.fromRGB(242, 234, 218)
local COL_OUTLINE = Color3.fromRGB(74, 62, 50)
local COL_WHITE = Color3.fromRGB(255, 255, 255)
local COL_PINK_RED = Color3.fromRGB(244, 62, 108)
local COL_LIME = Color3.fromRGB(118, 224, 36)
local COL_DARK_TEXT = Color3.fromRGB(32, 42, 58)

local function addStroke(parent: Instance, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color = COL_OUTLINE
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

local function addCorner(parent: Instance, radius: number, scale: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale or 0, radius)
	c.Parent = parent
end

local function addCyanGrad(parent: Instance)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, COL_CYAN_TOP),
		ColorSequenceKeypoint.new(1, COL_CYAN_BOT),
	})
	g.Parent = parent
end

-- Split Cyan Header Bar + Cyan Body Modal (matching user's Blue Cartoon UI Pack!)
local function makeBluePackCard(name: string, titleText: string, width: number, bodyHeight: number)
	local headerH = 48
	local gap = 7
	local wrapper = Instance.new("Frame")
	wrapper.Name = name
	wrapper.AnchorPoint = Vector2.new(0.5, 0.5)
	wrapper.Position = UDim2.fromScale(0.5, 0.5)
	wrapper.Size = UDim2.fromOffset(width, headerH + gap + bodyHeight)
	wrapper.BackgroundTransparency = 1
	wrapper.Visible = false
	wrapper.ZIndex = 55
	wrapper.Parent = hud
	local sc = Instance.new("UIScale"); sc.Parent = wrapper

	local headerBar = Instance.new("Frame")
	headerBar.Size = UDim2.new(1, 0, 0, headerH)
	headerBar.BackgroundColor3 = COL_CYAN
	headerBar.ZIndex = 56
	headerBar.Parent = wrapper
	addCorner(headerBar, 12)
	addStroke(headerBar, 3.5)
	addCyanGrad(headerBar)

	local rl = Instance.new("TextLabel")
	rl.Size = UDim2.new(1, -60, 1, 0)
	rl.Position = UDim2.new(0, 16, 0, 0)
	rl.BackgroundTransparency = 1
	rl.Font = Enum.Font.FredokaOne
	rl.Text = titleText
	rl.TextXAlignment = Enum.TextXAlignment.Left
	rl.TextColor3 = COL_WHITE
	rl.TextStrokeColor3 = COL_OUTLINE
	rl.TextStrokeTransparency = 0
	rl.TextSize = 24
	rl.ZIndex = 57
	rl.Parent = headerBar

	local close = Instance.new("TextButton")
	close.AnchorPoint = Vector2.new(1, 0.5)
	close.Position = UDim2.new(1, -8, 0.5, 0)
	close.Size = UDim2.fromOffset(34, 34)
	close.BackgroundColor3 = COL_PINK_RED
	close.Font = Enum.Font.FredokaOne
	close.Text = "X"
	close.TextColor3 = COL_WHITE
	close.TextStrokeColor3 = COL_OUTLINE
	close.TextStrokeTransparency = 0
	close.TextSize = 20
	close.ZIndex = 58
	close.Parent = headerBar
	addCorner(close, 8)
	addStroke(close, 2.5)

	local body = Instance.new("Frame")
	body.Size = UDim2.new(1, 0, 0, bodyHeight)
	body.Position = UDim2.new(0, 0, 0, headerH + gap)
	body.BackgroundColor3 = COL_CYAN
	body.ZIndex = 56
	body.Parent = wrapper
	addCorner(body, 12)
	addStroke(body, 3.5)
	addCyanGrad(body)

	local function setOpen(open: boolean)
		if open then
			wrapper.Visible = true
			sc.Scale = 0.78
			TweenService:Create(sc, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		else
			if not wrapper.Visible then return end
			local tw = TweenService:Create(sc, TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0.78 })
			tw:Play()
			tw.Completed:Once(function() wrapper.Visible = false; sc.Scale = 1 end)
		end
	end
	close.MouseButton1Click:Connect(function() setOpen(false) end)
	return wrapper, body, setOpen
end

-- 1. ELEVATOR! FLOOR SELECTOR UI
local _elevCard, elevBody, setElevOpen = makeBluePackCard("ElevatorModal", "Elevator!", 380, 310)
-- Quick-jump Top Floor / Floor 1 buttons at top of ElevatorModal
local quickBar = Instance.new("Frame")
quickBar.Size = UDim2.new(1, -24, 0, 38)
quickBar.Position = UDim2.new(0, 12, 0, 10)
quickBar.BackgroundTransparency = 1
quickBar.ZIndex = 57
quickBar.Parent = elevBody

local topBtn = Instance.new("TextButton")
topBtn.Size = UDim2.new(0.48, 0, 1, 0)
topBtn.BackgroundColor3 = COL_LIME
topBtn.Font = Enum.Font.FredokaOne; topBtn.Text = "⬆ Top Floor"
topBtn.TextColor3 = COL_WHITE; topBtn.TextStrokeColor3 = COL_OUTLINE; topBtn.TextStrokeTransparency = 0; topBtn.TextSize = 16; topBtn.ZIndex = 58; topBtn.Parent = quickBar
addCorner(topBtn, 8); addStroke(topBtn, 2.2)

local f1Btn = Instance.new("TextButton")
f1Btn.Size = UDim2.new(0.48, 0, 1, 0)
f1Btn.Position = UDim2.new(0.52, 0, 0, 0)
f1Btn.BackgroundColor3 = COL_PINK_RED
f1Btn.Font = Enum.Font.FredokaOne; f1Btn.Text = "⬇ Floor 1 (Lobby)"
f1Btn.TextColor3 = COL_WHITE; f1Btn.TextStrokeColor3 = COL_OUTLINE; f1Btn.TextStrokeTransparency = 0; f1Btn.TextSize = 16; f1Btn.ZIndex = 58; f1Btn.Parent = quickBar
addCorner(f1Btn, 8); addStroke(f1Btn, 2.2)

local latestMaxFloor = 1
topBtn.MouseButton1Click:Connect(function() ElevatorTeleport:FireServer(latestMaxFloor); setElevOpen(false) end)
f1Btn.MouseButton1Click:Connect(function() ElevatorTeleport:FireServer(1); setElevOpen(false) end)

local elevList = Instance.new("ScrollingFrame")
elevList.Size = UDim2.new(1, -24, 1, -66)
elevList.Position = UDim2.new(0, 12, 0, 56)
elevList.BackgroundTransparency = 1
elevList.BorderSizePixel = 0
elevList.ScrollBarThickness = 6
elevList.ZIndex = 57
elevList.Parent = elevBody
local elLayout = Instance.new("UIListLayout"); elLayout.Padding = UDim.new(0, 10); elLayout.Parent = elevList

ElevatorUI.OnClientEvent:Connect(function(maxFloors: number, currentFloor: number)
	latestMaxFloor = maxFloors
	topBtn.Text = string.format("⬆ Top Floor (F%d)", maxFloors)
	for _, c in ipairs(elevList:GetChildren()) do
		if c:IsA("Frame") or c:IsA("TextButton") then c:Destroy() end
	end
	elevList.CanvasSize = UDim2.new(0, 0, 0, maxFloors * 78)
	for f = maxFloors, 1, -1 do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 68)
		row.BackgroundColor3 = COL_WHITE
		row.ZIndex = 58
		row.Parent = elevList
		addCorner(row, 10)
		addStroke(row, 2.5)

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.54, 0, 1, 0)
		lbl.Position = UDim2.new(0, 14, 0, 0)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.FredokaOne
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextColor3 = COL_DARK_TEXT
		lbl.TextSize = 21
		lbl.Text = string.format("Floor %d", f)
		lbl.ZIndex = 59
		lbl.Parent = row

		local btn = Instance.new("TextButton")
		btn.AnchorPoint = Vector2.new(1, 0.5)
		btn.Position = UDim2.new(1, -10, 0.5, 0)
		btn.Size = UDim2.fromOffset(128, 42)
		btn.BackgroundColor3 = if f == currentFloor then Color3.fromRGB(150, 162, 178) else COL_LIME
		btn.Font = Enum.Font.FredokaOne
		btn.TextColor3 = COL_WHITE
		btn.TextStrokeColor3 = COL_OUTLINE
		btn.TextStrokeTransparency = 0
		btn.TextSize = 18
		btn.Text = if f == currentFloor then "Current" else "Go!"
		btn.ZIndex = 59
		btn.Parent = row
		addCorner(btn, 8)
		addStroke(btn, 2.2)
		btn.MouseButton1Click:Connect(function()
			ElevatorTeleport:FireServer(f)
			setElevOpen(false)
		end)
	end
	setElevOpen(true)
end)

-- 2. SETTINGS! MODAL (Blue Cartoon Pack Style with white inner cards + green/pink-red toggles)
local setCard, setBody, setSettingsOpen = makeBluePackCard("CartoonSettingsModal", "Settings!", 440, 290)
local setList = Instance.new("Frame")
setList.Size = UDim2.new(1, -24, 1, -24)
setList.Position = UDim2.new(0, 12, 0, 12)
setList.BackgroundTransparency = 1
setList.ZIndex = 57
setList.Parent = setBody
local slLayout = Instance.new("UIListLayout"); slLayout.Padding = UDim.new(0, 10); slLayout.Parent = setList

local function addToggleRow(labelText: string, defaultOn: boolean, onToggle: (boolean) -> ())
	local state = defaultOn
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 58)
	row.BackgroundColor3 = COL_WHITE
	row.ZIndex = 58
	row.Parent = setList
	addCorner(row, 10)
	addStroke(row, 2.5)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0.65, 0, 1, 0)
	lbl.Position = UDim2.new(0, 14, 0, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.Text = labelText
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextColor3 = COL_DARK_TEXT
	lbl.TextSize = 19
	lbl.ZIndex = 59
	lbl.Parent = row

	local btn = Instance.new("TextButton")
	btn.AnchorPoint = Vector2.new(1, 0.5)
	btn.Position = UDim2.new(1, -10, 0.5, 0)
	btn.Size = UDim2.fromOffset(88, 36)
	btn.BackgroundColor3 = if state then COL_LIME else COL_PINK_RED
	btn.Font = Enum.Font.FredokaOne
	btn.Text = if state then "ON" else "OFF"
	btn.TextColor3 = COL_WHITE
	btn.TextStrokeColor3 = COL_OUTLINE
	btn.TextStrokeTransparency = 0
	btn.TextSize = 18
	btn.ZIndex = 59
	btn.Parent = row
	addCorner(btn, 8)
	addStroke(btn, 2.2)

	btn.MouseButton1Click:Connect(function()
		state = not state
		btn.Text = if state then "ON" else "OFF"
		TweenService:Create(btn, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			BackgroundColor3 = if state then COL_LIME else COL_PINK_RED,
		}):Play()
		onToggle(state)
	end)
end

-- Real Chill Background Lo-Fi Music + Low Graphics Mode Toggle in Settings!
local SoundService = game:GetService("SoundService")
local bgm = SoundService:FindFirstChild("ChillOfficeBGM") :: Sound?
if not bgm then
	local s = Instance.new("Sound")
	s.Name = "ChillOfficeBGM"
	s.SoundId = "rbxassetid://1848354536" -- Calm chill ambient background music (Roblox official audio)
	s.Volume = 0.25
	s.Looped = true
	s.Parent = SoundService
	s:Play()
	bgm = s
end

addToggleRow("Low Graphics Mode", false, function(low)
	Lighting.GlobalShadows = not low
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds then clouds.Enabled = not low end
	local bloom = Lighting:FindFirstChild("SuburbanBloom") :: BloomEffect?
	if bloom then bloom.Enabled = not low end
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmo then atmo.Density = if low then 0.05 else 0.24 end
end)
addToggleRow("Chill Lo-Fi Music", true, function(on)
	if bgm then
		bgm.Volume = if on then 0.25 else 0
		if on and not bgm.IsPlaying then bgm:Play() end
	end
end)
addToggleRow("Global Shadows", Lighting.GlobalShadows, function(on) Lighting.GlobalShadows = on end)
SoundService:SetAttribute("SfxEnabled", true)
addToggleRow("Sound Effects", true, function(on)
	SoundService:SetAttribute("SfxEnabled", on)
end)

local sideNav = hud:WaitForChild("SideNav")
local setBtn = sideNav:FindFirstChild("SettingsBtn")
if setBtn and setBtn:IsA("TextButton") then
	setBtn.MouseButton1Click:Connect(function()
		for _, c in ipairs(hud:GetChildren()) do
			if c:IsA("Frame") and c ~= setCard and not table.find({ "TopBar", "SideNav", "RightPromoNav", "ToastBanner", "WorkDeskHint", "ActiveBuffsBar", "RetentionDock", "PlaytimeSideBtn", "SpinSkinDock", "AutoAssistDock" }, c.Name) then
				c.Visible = false
			end
		end
		setSettingsOpen(not setCard.Visible)
	end)
end
