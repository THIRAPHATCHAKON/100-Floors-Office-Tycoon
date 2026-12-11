--!strict
--[[
	SpinAndSkinClient.client.luau
	Client UI for Daily Spin Wheel (Free 24h / 250 Gems) and Tower Skins (buy/equip with Gems).
	Location: StarterPlayer/StarterPlayerScripts/SpinAndSkinClient
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local lp = Players.LocalPlayer
local playerGui = lp:WaitForChild("PlayerGui")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local SpinSkinAction = Remotes:WaitForChild("SpinSkinAction") :: RemoteEvent
local SpinSkinSync = Remotes:WaitForChild("SpinSkinSync") :: RemoteEvent

local hud = playerGui:WaitForChild("RollingSimulatorHUD") :: ScreenGui

local REWARDS = {
	{ Label = "Cash Jackpot",     Color = Color3.fromRGB(46, 204, 102) },
	{ Label = "+150 Gems",        Color = Color3.fromRGB(54, 168, 255) },
	{ Label = "2x Cash Potion",   Color = Color3.fromRGB(255, 174, 34) },
	{ Label = "2x Gems Potion",   Color = Color3.fromRGB(168, 86, 255) },
	{ Label = "Mega Gold Potion", Color = Color3.fromRGB(255, 212, 64) },
	{ Label = "Rare+ Employee!",  Color = Color3.fromRGB(255, 74, 128) },
}

local SKINS = {
	{ Id = "Classic",      Name = "Classic Office", Cost = 0,    Col1 = Color3.fromRGB(238, 242, 248), Col2 = Color3.fromRGB(96, 178, 245) },
	{ Id = "GoldTower",    Name = "Gold Luxury",    Cost = 500,  Col1 = Color3.fromRGB(246, 236, 210), Col2 = Color3.fromRGB(255, 204, 58) },
	{ Id = "CyberNeon",    Name = "Cyber Neon",     Cost = 1200, Col1 = Color3.fromRGB(28, 34, 52),    Col2 = Color3.fromRGB(42, 236, 255) },
	{ Id = "SakuraOffice", Name = "Sakura Bloom",   Cost = 1800, Col1 = Color3.fromRGB(255, 232, 240), Col2 = Color3.fromRGB(255, 134, 182) },
	{ Id = "EmeraldRoyal", Name = "Emerald Royal",  Cost = 3000, Col1 = Color3.fromRGB(24, 62, 48),    Col2 = Color3.fromRGB(64, 236, 148) },
}

local state = {
	FreeSpinRemaining = 0,
	GemSpinCost = 250,
	OwnedSkins = { Classic = true } :: { [string]: boolean },
	EquippedSkin = "Classic",
}
local isSpinning = false

local function addCorner(p: Instance, r: number)
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r); c.Parent = p
end
local function addStroke(p: Instance, col: Color3, thick: number)
	local s = Instance.new("UIStroke"); s.Color = col; s.Thickness = thick; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = p
end

-- Compact buttons stacked neatly above AutoAssistDock (bottom-right)
local dock = Instance.new("Frame")
dock.Name = "SpinSkinDock"
dock.AnchorPoint = Vector2.new(1, 1)
dock.Position = UDim2.new(1, -16, 1, -112)
dock.Size = UDim2.fromOffset(172, 86)
dock.BackgroundTransparency = 1
dock.ZIndex = 12
dock.Parent = hud
local dLay = Instance.new("UIListLayout")
dLay.FillDirection = Enum.FillDirection.Vertical
dLay.HorizontalAlignment = Enum.HorizontalAlignment.Right
dLay.VerticalAlignment = Enum.VerticalAlignment.Bottom
dLay.Padding = UDim.new(0, 8)
dLay.Parent = dock

local function makeDockBtn(name: string, text: string, bg: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Name = name; b.Size = UDim2.fromOffset(168, 38); b.BackgroundColor3 = bg
	b.Font = Enum.Font.FredokaOne; b.Text = text; b.TextColor3 = Color3.new(1, 1, 1); b.TextSize = 15
	b.AutoButtonColor = false; b.ZIndex = 13; b.Parent = dock
	addCorner(b, 12); addStroke(b, Color3.fromRGB(22, 28, 40), 2.5)
	return b
end

local openSpinBtn = makeDockBtn("OpenSpinBtn", "DAILY SPIN", Color3.fromRGB(246, 152, 34))
local openSkinsBtn = makeDockBtn("OpenSkinsBtn", "TOWER SKINS", Color3.fromRGB(168, 72, 236))

-- ======================== DAILY SPIN WHEEL MODAL ========================
local spinModal = Instance.new("Frame")
spinModal.Name = "DailySpinModal"
spinModal.AnchorPoint = Vector2.new(0.5, 0.5)
spinModal.Position = UDim2.fromScale(0.5, 0.5)
spinModal.Size = UDim2.fromOffset(440, 420)
spinModal.BackgroundColor3 = Color3.fromRGB(22, 28, 42)
spinModal.Visible = false
spinModal.ZIndex = 30
spinModal.Parent = hud
addCorner(spinModal, 18); addStroke(spinModal, Color3.fromRGB(255, 196, 54), 3)

local sTitle = Instance.new("TextLabel")
sTitle.Size = UDim2.new(1, -50, 0, 46); sTitle.Position = UDim2.new(0, 16, 0, 4); sTitle.BackgroundTransparency = 1
sTitle.Font = Enum.Font.FredokaOne; sTitle.Text = "DAILY SPIN WHEEL"; sTitle.TextColor3 = Color3.fromRGB(255, 218, 76)
sTitle.TextSize = 24; sTitle.TextXAlignment = Enum.TextXAlignment.Left; sTitle.ZIndex = 31; sTitle.Parent = spinModal

local sClose = Instance.new("TextButton")
sClose.Size = UDim2.fromOffset(34, 34); sClose.AnchorPoint = Vector2.new(1, 0); sClose.Position = UDim2.new(1, -10, 0, 10)
sClose.BackgroundColor3 = Color3.fromRGB(224, 68, 84); sClose.Font = Enum.Font.FredokaOne; sClose.Text = "X"
sClose.TextColor3 = Color3.new(1, 1, 1); sClose.TextSize = 18; sClose.ZIndex = 31; sClose.Parent = spinModal
addCorner(sClose, 10)

-- Reward Wheel Grid (6 glowing reward tiles with animated highlight selector)
local wheelFrame = Instance.new("Frame")
wheelFrame.Size = UDim2.new(1, -28, 0, 230); wheelFrame.Position = UDim2.new(0, 14, 0, 56)
wheelFrame.BackgroundColor3 = Color3.fromRGB(16, 20, 32); wheelFrame.ZIndex = 31; wheelFrame.Parent = spinModal
addCorner(wheelFrame, 14)
local wGrid = Instance.new("UIGridLayout")
wGrid.CellSize = UDim2.new(0.48, -6, 0, 64); wGrid.CellPadding = UDim2.fromOffset(10, 10)
wGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center; wGrid.VerticalAlignment = Enum.VerticalAlignment.Center
wGrid.Parent = wheelFrame

local rewardTiles: { Frame } = {}
for idx, r in ipairs(REWARDS) do
	local tile = Instance.new("Frame")
	tile.BackgroundColor3 = Color3.fromRGB(32, 40, 58); tile.ZIndex = 32; tile.Parent = wheelFrame
	addCorner(tile, 12); addStroke(tile, r.Color, 2.5)
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -12, 1, 0); lbl.Position = UDim2.new(0, 6, 0, 0); lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne; lbl.Text = r.Label; lbl.TextColor3 = r.Color; lbl.TextScaled = true; lbl.ZIndex = 33; lbl.Parent = tile
	rewardTiles[idx] = tile
end

local spinResultLbl = Instance.new("TextLabel")
spinResultLbl.Size = UDim2.new(1, -28, 0, 30); spinResultLbl.Position = UDim2.new(0, 14, 0, 294); spinResultLbl.BackgroundTransparency = 1
spinResultLbl.Font = Enum.Font.GothamBold; spinResultLbl.Text = "Spin for Cash, Gems, Potions & Rare Employees!"
spinResultLbl.TextColor3 = Color3.fromRGB(220, 232, 250); spinResultLbl.TextScaled = true; spinResultLbl.ZIndex = 31; spinResultLbl.Parent = spinModal

local freeSpinBtn = Instance.new("TextButton")
freeSpinBtn.Size = UDim2.new(0.47, -14, 0, 48); freeSpinBtn.Position = UDim2.new(0, 14, 1, -64)
freeSpinBtn.BackgroundColor3 = Color3.fromRGB(46, 196, 108); freeSpinBtn.Font = Enum.Font.FredokaOne
freeSpinBtn.Text = "FREE SPIN!"; freeSpinBtn.TextColor3 = Color3.new(1, 1, 1); freeSpinBtn.TextSize = 17; freeSpinBtn.ZIndex = 31; freeSpinBtn.Parent = spinModal
addCorner(freeSpinBtn, 12); addStroke(freeSpinBtn, Color3.fromRGB(20, 32, 26), 2.5)

local gemSpinBtn = Instance.new("TextButton")
gemSpinBtn.Size = UDim2.new(0.47, -14, 0, 48); gemSpinBtn.AnchorPoint = Vector2.new(1, 0); gemSpinBtn.Position = UDim2.new(1, -14, 1, -64)
gemSpinBtn.BackgroundColor3 = Color3.fromRGB(54, 152, 255); gemSpinBtn.Font = Enum.Font.FredokaOne
gemSpinBtn.Text = "SPIN (250 Gems)"; gemSpinBtn.TextColor3 = Color3.new(1, 1, 1); gemSpinBtn.TextSize = 17; gemSpinBtn.ZIndex = 31; gemSpinBtn.Parent = spinModal
addCorner(gemSpinBtn, 12); addStroke(gemSpinBtn, Color3.fromRGB(20, 28, 44), 2.5)

local function formatTimer(sec: number): string
	local h = math.floor(sec / 3600)
	local m = math.floor((sec % 3600) / 60)
	return string.format("FREE IN %dh %dm", h, m)
end

local function refreshSpinUI()
	if state.FreeSpinRemaining <= 0 then
		freeSpinBtn.Text = "FREE SPIN!"
		freeSpinBtn.BackgroundColor3 = Color3.fromRGB(46, 196, 108)
		openSpinBtn.Text = "DAILY SPIN (!)"
	else
		freeSpinBtn.Text = formatTimer(state.FreeSpinRemaining)
		freeSpinBtn.BackgroundColor3 = Color3.fromRGB(68, 76, 94)
		openSpinBtn.Text = "DAILY SPIN"
	end
	gemSpinBtn.Text = string.format("SPIN (%d Gems)", state.GemSpinCost)
end

local function animateSpinTo(winIdx: number, msg: string)
	isSpinning = true
	local totalSteps = 18 + winIdx
	for step = 1, totalSteps do
		local cur = ((step - 1) % #REWARDS) + 1
		for i, tile in ipairs(rewardTiles) do
			tile.BackgroundColor3 = if i == cur then Color3.fromRGB(78, 92, 128) else Color3.fromRGB(32, 40, 58)
		end
		local delaySec = 0.05 + (step / totalSteps) * 0.14
		task.wait(delaySec)
	end
	spinResultLbl.Text = msg
	isSpinning = false
end

-- ======================== TOWER SKINS MODAL ========================
local skinModal = Instance.new("Frame")
skinModal.Name = "TowerSkinsModal"
skinModal.AnchorPoint = Vector2.new(0.5, 0.5)
skinModal.Position = UDim2.fromScale(0.5, 0.5)
skinModal.Size = UDim2.fromOffset(440, 410)
skinModal.BackgroundColor3 = Color3.fromRGB(22, 28, 42)
skinModal.Visible = false
skinModal.ZIndex = 30
skinModal.Parent = hud
addCorner(skinModal, 18); addStroke(skinModal, Color3.fromRGB(178, 86, 255), 3)

local kTitle = Instance.new("TextLabel")
kTitle.Size = UDim2.new(1, -50, 0, 46); kTitle.Position = UDim2.new(0, 16, 0, 4); kTitle.BackgroundTransparency = 1
kTitle.Font = Enum.Font.FredokaOne; kTitle.Text = "TOWER SKINS"; kTitle.TextColor3 = Color3.fromRGB(218, 152, 255)
kTitle.TextSize = 24; kTitle.TextXAlignment = Enum.TextXAlignment.Left; kTitle.ZIndex = 31; kTitle.Parent = skinModal

local kClose = Instance.new("TextButton")
kClose.Size = UDim2.fromOffset(34, 34); kClose.AnchorPoint = Vector2.new(1, 0); kClose.Position = UDim2.new(1, -10, 0, 10)
kClose.BackgroundColor3 = Color3.fromRGB(224, 68, 84); kClose.Font = Enum.Font.FredokaOne; kClose.Text = "X"
kClose.TextColor3 = Color3.new(1, 1, 1); kClose.TextSize = 18; kClose.ZIndex = 31; kClose.Parent = skinModal
addCorner(kClose, 10)

local skinList = Instance.new("ScrollingFrame")
skinList.Size = UDim2.new(1, -24, 1, -64); skinList.Position = UDim2.new(0, 12, 0, 54)
skinList.BackgroundTransparency = 1; skinList.ScrollBarThickness = 5; skinList.AutomaticCanvasSize = Enum.AutomaticSize.Y
skinList.CanvasSize = UDim2.new(0, 0, 0, 0); skinList.ZIndex = 31; skinList.Parent = skinModal
local sLay = Instance.new("UIListLayout"); sLay.Padding = UDim.new(0, 10); sLay.Parent = skinList

local function renderSkins()
	for _, c in ipairs(skinList:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
	for _, sk in ipairs(SKINS) do
		local owned = state.OwnedSkins[sk.Id] == true
		local equipped = state.EquippedSkin == sk.Id

		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -8, 0, 60); row.BackgroundColor3 = if equipped then Color3.fromRGB(36, 56, 48) else Color3.fromRGB(32, 38, 56)
		row.ZIndex = 32; row.Parent = skinList
		addCorner(row, 12); addStroke(row, if equipped then Color3.fromRGB(92, 232, 138) else sk.Col2, 2)

		local swatch = Instance.new("Frame")
		swatch.Size = UDim2.fromOffset(40, 40); swatch.Position = UDim2.new(0, 10, 0.5, -20)
		swatch.BackgroundColor3 = sk.Col1; swatch.ZIndex = 33; swatch.Parent = row
		addCorner(swatch, 10); addStroke(swatch, sk.Col2, 3)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(0.48, 0, 1, 0); nameLbl.Position = UDim2.new(0, 62, 0, 0); nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.FredokaOne; nameLbl.Text = sk.Name; nameLbl.TextColor3 = Color3.new(1, 1, 1)
		nameLbl.TextSize = 18; nameLbl.TextXAlignment = Enum.TextXAlignment.Left; nameLbl.ZIndex = 33; nameLbl.Parent = row

		local actBtn = Instance.new("TextButton")
		actBtn.Size = UDim2.fromOffset(118, 38); actBtn.AnchorPoint = Vector2.new(1, 0.5); actBtn.Position = UDim2.new(1, -10, 0.5, 0)
		actBtn.BackgroundColor3 = if equipped then Color3.fromRGB(72, 86, 104) elseif owned then Color3.fromRGB(46, 196, 108) else Color3.fromRGB(168, 72, 236)
		actBtn.Font = Enum.Font.FredokaOne; actBtn.TextColor3 = Color3.new(1, 1, 1); actBtn.TextSize = 15; actBtn.ZIndex = 33; actBtn.Parent = row
		actBtn.Text = if equipped then "EQUIPPED" elseif owned then "EQUIP" else string.format("%d Gems", sk.Cost)
		addCorner(actBtn, 10)
		actBtn.Activated:Connect(function()
			if not equipped then SpinSkinAction:FireServer("Skin", sk.Id) end
		end)
	end
end

-- Button bindings
openSpinBtn.Activated:Connect(function()
	skinModal.Visible = false
	spinModal.Visible = not spinModal.Visible
	if spinModal.Visible then refreshSpinUI() end
end)
openSkinsBtn.Activated:Connect(function()
	spinModal.Visible = false
	skinModal.Visible = not skinModal.Visible
	if skinModal.Visible then renderSkins() end
end)
sClose.Activated:Connect(function() spinModal.Visible = false end)
kClose.Activated:Connect(function() skinModal.Visible = false end)

freeSpinBtn.Activated:Connect(function()
	if isSpinning or state.FreeSpinRemaining > 0 then return end
	SpinSkinAction:FireServer("Spin", false)
end)
gemSpinBtn.Activated:Connect(function()
	if isSpinning then return end
	SpinSkinAction:FireServer("Spin", true)
end)

SpinSkinSync.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" then return end
	if payload.State then
		state = payload.State
		refreshSpinUI()
		if skinModal.Visible then renderSkins() end
	end
	if payload.SpinResult then
		task.spawn(animateSpinTo, payload.SpinResult.Index, payload.SpinResult.Message)
	end
end)

-- Tick free spin countdown locally every minute
task.spawn(function()
	while true do
		task.wait(60)
		if state.FreeSpinRemaining > 0 then
			state.FreeSpinRemaining = math.max(0, state.FreeSpinRemaining - 60)
			refreshSpinUI()
		end
	end
end)

SpinSkinAction:FireServer("Sync")
