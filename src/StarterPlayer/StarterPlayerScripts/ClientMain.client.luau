--!strict
--[[
	ClientMain.client.luau
	Client controller for Rolling Simulator (Phase 1 + Phase 2 Rolling & Inventory).
	Location: StarterPlayer/StarterPlayerScripts/ClientMain
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RarityConfig = require(Shared:WaitForChild("RarityConfig"))

local SyncPlayerData = Remotes:WaitForChild("SyncPlayerData") :: RemoteEvent
local RequestDataSync = Remotes:WaitForChild("RequestDataSync") :: RemoteEvent
local CurrencyUpdated = Remotes:WaitForChild("CurrencyUpdated") :: RemoteEvent
local NotifyPlayer = Remotes:WaitForChild("NotifyPlayer") :: RemoteEvent
local RequestRoll = Remotes:WaitForChild("RequestRoll") :: RemoteEvent
local RollResult = Remotes:WaitForChild("RollResult") :: RemoteEvent
local ToggleEquipEmployee = Remotes:WaitForChild("ToggleEquipEmployee") :: RemoteEvent
local InventoryUpdated = Remotes:WaitForChild("InventoryUpdated") :: RemoteEvent

local hud = playerGui:WaitForChild("RollingSimulatorHUD") :: ScreenGui
local topBar = hud:WaitForChild("TopBar") :: Frame
local cashLabel = (topBar:WaitForChild("CashPill"):WaitForChild("ValueLabel")) :: TextLabel
local incomeLabel = (topBar:WaitForChild("IncomePill"):WaitForChild("ValueLabel")) :: TextLabel
local progressLabel = (topBar:WaitForChild("ProgressPill"):WaitForChild("ValueLabel")) :: TextLabel
local toastBanner = hud:WaitForChild("ToastBanner") :: Frame
local toastMessage = toastBanner:WaitForChild("Message") :: TextLabel
local sideNav = hud:WaitForChild("SideNav") :: Frame

-- State
local currentCash = 0
local inventoryMap: { [string]: any } = {}
local equippedIds: { string } = {}
local sortMode: "Rarity" | "Income" = "Rarity"
local autoRollEnabled = false
local toastToken = 0

local function addCorner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function addStroke(parent: Instance, color: Color3, thickness: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function showToast(message: string, kind: string?)
	toastToken += 1
	local currentToken = toastToken

	local stroke = toastBanner:FindFirstChildOfClass("UIStroke")
	if stroke then
		if kind == "Success" then
			stroke.Color = Color3.fromRGB(92, 232, 138)
		elseif kind == "Error" then
			stroke.Color = Color3.fromRGB(255, 92, 108)
		else
			stroke.Color = Color3.fromRGB(92, 200, 255)
		end
	end

	toastMessage.Text = message
	toastBanner.Visible = true
	toastBanner.Position = UDim2.new(0.5, 0, 0, -60)

	TweenService:Create(
		toastBanner,
		TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0.5, 0, 0, 76) }
	):Play()

	task.delay(3, function()
		if currentToken ~= toastToken then
			return
		end
		local outTween = TweenService:Create(
			toastBanner,
			TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Position = UDim2.new(0.5, 0, 0, -60) }
		)
		outTween:Play()
		outTween.Completed:Once(function()
			if currentToken == toastToken then
				toastBanner.Visible = false
			end
		end)
	end)
end

local function bindButtonAnimation(button: TextButton, onClick: () -> ())
	local baseSize = button.Size
	button.MouseButton1Down:Connect(function()
		TweenService:Create(
			button,
			TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = UDim2.new(baseSize.X.Scale, baseSize.X.Offset * 0.94, baseSize.Y.Scale, baseSize.Y.Offset * 0.94) }
		):Play()
	end)
	button.MouseButton1Up:Connect(function()
		TweenService:Create(
			button,
			TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Size = baseSize }
		):Play()
	end)
	button.MouseLeave:Connect(function()
		TweenService:Create(
			button,
			TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = baseSize }
		):Play()
	end)
	button.Activated:Connect(onClick)
end

-- Build Phase 2 Bottom Roll Bar (replaces single Phase 1 RollButton)
local oldRollBtn = hud:FindFirstChild("RollButton")
if oldRollBtn then
	oldRollBtn:Destroy()
end

local rollBar = Instance.new("Frame")
rollBar.Name = "RollBar"
rollBar.AnchorPoint = Vector2.new(0.5, 1)
rollBar.Position = UDim2.new(0.5, 0, 1, -18)
rollBar.Size = UDim2.new(0, 470, 0, 64)
rollBar.BackgroundTransparency = 1
rollBar.Parent = hud

local rollLayout = Instance.new("UIListLayout")
rollLayout.FillDirection = Enum.FillDirection.Horizontal
rollLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
rollLayout.VerticalAlignment = Enum.VerticalAlignment.Center
rollLayout.Padding = UDim.new(0, 10)
rollLayout.Parent = rollBar

local function makeRollBtn(name: string, text: string, width: number, bg: Color3, stroke: Color3): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Size = UDim2.new(0, width, 0, 58)
	btn.BackgroundColor3 = bg
	btn.Font = Enum.Font.FredokaOne
	btn.Text = text
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.TextSize = 20
	btn.AutoButtonColor = false
	btn.Parent = rollBar
	addCorner(btn, 16)
	addStroke(btn, stroke, 2.5)
	return btn
end

local singleRollBtn = makeRollBtn(
	"SingleRollBtn",
	"ROLL (" .. GameConfig.FormatCash(GameConfig.ROLL_COST) .. ")",
	165,
	Color3.fromRGB(255, 174, 34),
	Color3.fromRGB(255, 232, 138)
)

local multiRollBtn = makeRollBtn(
	"MultiRollBtn",
	string.format("x%d ROLL (%s)", GameConfig.MULTI_ROLL_COUNT, GameConfig.FormatCash(GameConfig.ROLL_COST * GameConfig.MULTI_ROLL_COUNT)),
	165,
	Color3.fromRGB(54, 152, 255),
	Color3.fromRGB(152, 208, 255)
)

local autoRollBtn = makeRollBtn(
	"AutoRollBtn",
	"AUTO: OFF",
	118,
	Color3.fromRGB(88, 96, 114),
	Color3.fromRGB(178, 186, 202)
)

-- Roll Result Overlay
local rollOverlay = Instance.new("Frame")
rollOverlay.Name = "RollResultOverlay"
rollOverlay.AnchorPoint = Vector2.new(0.5, 0.5)
rollOverlay.Position = UDim2.new(0.5, 0, 0.48, 0)
rollOverlay.Size = UDim2.new(0, 520, 0, 220)
rollOverlay.BackgroundColor3 = Color3.fromRGB(22, 26, 38)
rollOverlay.BackgroundTransparency = 0.08
rollOverlay.Visible = false
rollOverlay.ZIndex = 20
rollOverlay.Parent = hud
addCorner(rollOverlay, 20)
local overlayStroke = addStroke(rollOverlay, Color3.fromRGB(255, 210, 90), 3)

local overlayTitle = Instance.new("TextLabel")
overlayTitle.Size = UDim2.new(1, -20, 0, 34)
overlayTitle.Position = UDim2.new(0, 10, 0, 8)
overlayTitle.BackgroundTransparency = 1
overlayTitle.Font = Enum.Font.FredokaOne
overlayTitle.Text = "NEW EMPLOYEE!"
overlayTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
overlayTitle.TextSize = 24
overlayTitle.ZIndex = 21
overlayTitle.Parent = rollOverlay

local cardsContainer = Instance.new("Frame")
cardsContainer.Size = UDim2.new(1, -24, 1, -54)
cardsContainer.Position = UDim2.new(0, 12, 0, 44)
cardsContainer.BackgroundTransparency = 1
cardsContainer.ZIndex = 21
cardsContainer.Parent = rollOverlay

local cardsLayout = Instance.new("UIListLayout")
cardsLayout.FillDirection = Enum.FillDirection.Horizontal
cardsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
cardsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
cardsLayout.Padding = UDim.new(0, 12)
cardsLayout.Parent = cardsContainer

local rollOverlayToken = 0

local function showRollResults(results: { any })
	rollOverlayToken += 1
	local myToken = rollOverlayToken

	for _, child in ipairs(cardsContainer:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	local bestOrder = 0
	local bestColor = Color3.fromRGB(180, 188, 200)

	for _, emp in ipairs(results) do
		local rInfo = RarityConfig.ByName[emp.Rarity] or RarityConfig.Ordered[1]
		if rInfo.Order > bestOrder then
			bestOrder = rInfo.Order
			bestColor = rInfo.Color
		end

		local card = Instance.new("Frame")
		card.Size = UDim2.new(0, 150, 0, 152)
		card.BackgroundColor3 = Color3.fromRGB(34, 40, 56)
		card.ZIndex = 22
		card.Parent = cardsContainer
		addCorner(card, 14)
		addStroke(card, rInfo.Color, if rInfo.Glow then 3.5 else 2)

		local icon = Instance.new("TextLabel")
		icon.Size = UDim2.new(0, 52, 0, 52)
		icon.Position = UDim2.new(0.5, -26, 0, 10)
		icon.BackgroundColor3 = rInfo.Color
		icon.Font = Enum.Font.FredokaOne
		icon.Text = emp.IconText or "?"
		icon.TextColor3 = Color3.fromRGB(20, 24, 34)
		icon.TextSize = 22
		icon.ZIndex = 23
		icon.Parent = card
		addCorner(icon, 26)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(1, -10, 0, 24)
		nameLbl.Position = UDim2.new(0, 5, 0, 68)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.FredokaOne
		nameLbl.Text = emp.DisplayName
		nameLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		nameLbl.TextScaled = true
		nameLbl.ZIndex = 23
		nameLbl.Parent = card

		local rarityLbl = Instance.new("TextLabel")
		rarityLbl.Size = UDim2.new(1, -10, 0, 20)
		rarityLbl.Position = UDim2.new(0, 5, 0, 94)
		rarityLbl.BackgroundTransparency = 1
		rarityLbl.Font = Enum.Font.GothamBold
		rarityLbl.Text = string.format("%s • %s", emp.Rarity, emp.Profession)
		rarityLbl.TextColor3 = rInfo.Color
		rarityLbl.TextScaled = true
		rarityLbl.ZIndex = 23
		rarityLbl.Parent = card

		local incLbl = Instance.new("TextLabel")
		incLbl.Size = UDim2.new(1, -10, 0, 22)
		incLbl.Position = UDim2.new(0, 5, 0, 118)
		incLbl.BackgroundTransparency = 1
		incLbl.Font = Enum.Font.GothamBold
		incLbl.Text = "+" .. GameConfig.FormatCash(emp.BaseIncome) .. "/s"
		incLbl.TextColor3 = Color3.fromRGB(110, 240, 150)
		incLbl.TextSize = 15
		incLbl.ZIndex = 23
		incLbl.Parent = card
	end

	overlayStroke.Color = bestColor
	overlayTitle.Text = if #results > 1 then string.format("ROLLED x%d EMPLOYEES!", #results) else "NEW EMPLOYEE!"
	rollOverlay.Size = UDim2.new(0, 440, 0, 180)
	rollOverlay.Visible = true

	TweenService:Create(
		rollOverlay,
		TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Size = UDim2.new(0, 520, 0, 220) }
	):Play()

	task.delay(2.6, function()
		if myToken == rollOverlayToken then
			rollOverlay.Visible = false
		end
	end)
end

-- Employee Inventory Modal
local invModal = Instance.new("Frame")
invModal.Name = "InventoryModal"
invModal.AnchorPoint = Vector2.new(0.5, 0.5)
invModal.Position = UDim2.new(0.5, 0, 0.5, 0)
invModal.Size = UDim2.new(0.76, 0, 0.72, 0)
invModal.BackgroundColor3 = Color3.fromRGB(24, 28, 40)
invModal.Visible = false
invModal.ZIndex = 15
invModal.Parent = hud
addCorner(invModal, 18)
addStroke(invModal, Color3.fromRGB(84, 156, 255), 2.5)

local invHeader = Instance.new("Frame")
invHeader.Size = UDim2.new(1, 0, 0, 52)
invHeader.BackgroundColor3 = Color3.fromRGB(32, 38, 54)
invHeader.ZIndex = 16
invHeader.Parent = invModal
addCorner(invHeader, 18)

local invTitle = Instance.new("TextLabel")
invTitle.Size = UDim2.new(0.45, 0, 1, 0)
invTitle.Position = UDim2.new(0, 16, 0, 0)
invTitle.BackgroundTransparency = 1
invTitle.Font = Enum.Font.FredokaOne
invTitle.Text = "EMPLOYEES (0/3 Equipped)"
invTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
invTitle.TextSize = 22
invTitle.TextXAlignment = Enum.TextXAlignment.Left
invTitle.ZIndex = 17
invTitle.Parent = invHeader

local sortBtn = Instance.new("TextButton")
sortBtn.Size = UDim2.new(0, 130, 0, 34)
sortBtn.AnchorPoint = Vector2.new(1, 0.5)
sortBtn.Position = UDim2.new(1, -56, 0.5, 0)
sortBtn.BackgroundColor3 = Color3.fromRGB(58, 128, 224)
sortBtn.Font = Enum.Font.GothamBold
sortBtn.Text = "Sort: Rarity"
sortBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
sortBtn.TextSize = 14
sortBtn.ZIndex = 17
sortBtn.Parent = invHeader
addCorner(sortBtn, 10)

local closeInvBtn = Instance.new("TextButton")
closeInvBtn.Size = UDim2.new(0, 34, 0, 34)
closeInvBtn.AnchorPoint = Vector2.new(1, 0.5)
closeInvBtn.Position = UDim2.new(1, -12, 0.5, 0)
closeInvBtn.BackgroundColor3 = Color3.fromRGB(224, 68, 84)
closeInvBtn.Font = Enum.Font.FredokaOne
closeInvBtn.Text = "X"
closeInvBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
closeInvBtn.TextSize = 18
closeInvBtn.ZIndex = 17
closeInvBtn.Parent = invHeader
addCorner(closeInvBtn, 10)

local invScroll = Instance.new("ScrollingFrame")
invScroll.Size = UDim2.new(1, -24, 1, -68)
invScroll.Position = UDim2.new(0, 12, 0, 58)
invScroll.BackgroundTransparency = 1
invScroll.ScrollBarThickness = 6
invScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
invScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
invScroll.ZIndex = 16
invScroll.Parent = invModal

local invGrid = Instance.new("UIGridLayout")
invGrid.CellSize = UDim2.new(0, 160, 0, 175)
invGrid.CellPadding = UDim2.new(0, 10, 0, 10)
invGrid.SortOrder = Enum.SortOrder.LayoutOrder
invGrid.Parent = invScroll

local function isUidEquipped(uid: string): boolean
	for _, id in ipairs(equippedIds) do
		if id == uid then
			return true
		end
	end
	return false
end

local function renderInventory()
	invTitle.Text = string.format("EMPLOYEES (%d/%d Equipped)", #equippedIds, GameConfig.MAX_EQUIPPED_EMPLOYEES)

	for _, child in ipairs(invScroll:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	local list = {}
	for _, emp in pairs(inventoryMap) do
		table.insert(list, emp)
	end

	table.sort(list, function(a, b)
		if sortMode == "Income" then
			return (a.BaseIncome or 0) > (b.BaseIncome or 0)
		end
		local ra = (RarityConfig.ByName[a.Rarity] or RarityConfig.Ordered[1]).Order
		local rb = (RarityConfig.ByName[b.Rarity] or RarityConfig.Ordered[1]).Order
		if ra ~= rb then
			return ra > rb
		end
		return (a.BaseIncome or 0) > (b.BaseIncome or 0)
	end)

	for idx, emp in ipairs(list) do
		local rInfo = RarityConfig.ByName[emp.Rarity] or RarityConfig.Ordered[1]
		local equipped = isUidEquipped(emp.Uid)

		local card = Instance.new("Frame")
		card.LayoutOrder = idx
		card.BackgroundColor3 = if equipped then Color3.fromRGB(36, 56, 48) else Color3.fromRGB(34, 40, 56)
		card.ZIndex = 17
		card.Parent = invScroll
		addCorner(card, 12)
		addStroke(card, if equipped then Color3.fromRGB(92, 232, 138) else rInfo.Color, 2)

		local icon = Instance.new("TextLabel")
		icon.Size = UDim2.new(0, 44, 0, 44)
		icon.Position = UDim2.new(0.5, -22, 0, 8)
		icon.BackgroundColor3 = rInfo.Color
		icon.Font = Enum.Font.FredokaOne
		icon.Text = emp.IconText or "?"
		icon.TextColor3 = Color3.fromRGB(20, 24, 34)
		icon.TextSize = 18
		icon.ZIndex = 18
		icon.Parent = card
		addCorner(icon, 22)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(1, -10, 0, 22)
		nameLbl.Position = UDim2.new(0, 5, 0, 56)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.FredokaOne
		nameLbl.Text = emp.DisplayName
		nameLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		nameLbl.TextScaled = true
		nameLbl.ZIndex = 18
		nameLbl.Parent = card

		local subLbl = Instance.new("TextLabel")
		subLbl.Size = UDim2.new(1, -10, 0, 18)
		subLbl.Position = UDim2.new(0, 5, 0, 78)
		subLbl.BackgroundTransparency = 1
		subLbl.Font = Enum.Font.GothamBold
		subLbl.Text = string.format("%s • %s", emp.Rarity, emp.Profession)
		subLbl.TextColor3 = rInfo.Color
		subLbl.TextScaled = true
		subLbl.ZIndex = 18
		subLbl.Parent = card

		local incLbl = Instance.new("TextLabel")
		incLbl.Size = UDim2.new(1, -10, 0, 20)
		incLbl.Position = UDim2.new(0, 5, 0, 98)
		incLbl.BackgroundTransparency = 1
		incLbl.Font = Enum.Font.GothamBold
		incLbl.Text = "+" .. GameConfig.FormatCash(emp.BaseIncome) .. "/s"
		incLbl.TextColor3 = Color3.fromRGB(110, 240, 150)
		incLbl.TextSize = 14
		incLbl.ZIndex = 18
		incLbl.Parent = card

		local equipBtn = Instance.new("TextButton")
		equipBtn.Size = UDim2.new(1, -16, 0, 32)
		equipBtn.Position = UDim2.new(0, 8, 1, -40)
		equipBtn.BackgroundColor3 = if equipped then Color3.fromRGB(214, 76, 86) else Color3.fromRGB(46, 186, 114)
		equipBtn.Font = Enum.Font.FredokaOne
		equipBtn.Text = if equipped then "UNEQUIP" else "EQUIP"
		equipBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		equipBtn.TextSize = 15
		equipBtn.ZIndex = 18
		equipBtn.Parent = card
		addCorner(equipBtn, 8)

		equipBtn.Activated:Connect(function()
			ToggleEquipEmployee:FireServer(emp.Uid)
		end)
	end
end

local function updateCurrencyUI(data: any)
	if typeof(data) ~= "table" then
		return
	end
	if data.Cash ~= nil then
		currentCash = data.Cash
		cashLabel.Text = GameConfig.FormatCash(data.Cash)
	end
	if data.IncomePerSecond ~= nil then
		incomeLabel.Text = "+" .. GameConfig.FormatCash(data.IncomePerSecond) .. "/s"
	end
	if data.Level ~= nil or data.Rebirths ~= nil then
		local lv = data.Level or 1
		local rb = data.Rebirths or 0
		progressLabel.Text = string.format("Lv. %d | %d Rebirths", lv, rb)
	end
end

-- Button bindings
bindButtonAnimation(singleRollBtn, function()
	RequestRoll:FireServer(1)
end)

bindButtonAnimation(multiRollBtn, function()
	RequestRoll:FireServer(GameConfig.MULTI_ROLL_COUNT)
end)

bindButtonAnimation(autoRollBtn, function()
	autoRollEnabled = not autoRollEnabled
	autoRollBtn.Text = if autoRollEnabled then "AUTO: ON" else "AUTO: OFF"
	autoRollBtn.BackgroundColor3 = if autoRollEnabled then Color3.fromRGB(46, 186, 114) else Color3.fromRGB(88, 96, 114)
	if autoRollEnabled then
		task.spawn(function()
			while autoRollEnabled do
				if currentCash >= GameConfig.ROLL_COST then
					RequestRoll:FireServer(1)
				else
					autoRollEnabled = false
					autoRollBtn.Text = "AUTO: OFF"
					autoRollBtn.BackgroundColor3 = Color3.fromRGB(88, 96, 114)
					showToast("Auto Roll stopped: not enough cash.", "Info")
					break
				end
				task.wait(0.8)
			end
		end)
	end
end)

sortBtn.Activated:Connect(function()
	sortMode = if sortMode == "Rarity" then "Income" else "Rarity"
	sortBtn.Text = "Sort: " .. sortMode
	renderInventory()
end)

closeInvBtn.Activated:Connect(function()
	invModal.Visible = false
end)

-- Side Nav bindings
local employeesBtn = sideNav:FindFirstChild("EmployeesBtn")
if employeesBtn and employeesBtn:IsA("TextButton") then
	bindButtonAnimation(employeesBtn, function()
		invModal.Visible = not invModal.Visible
		if invModal.Visible then
			renderInventory()
		end
	end)
end

local navMessages = {
	BuildingBtn = "Building & Floors unlock in Phase 3!",
	UpgradesBtn = "Upgrades unlock in Phase 4!",
	RebirthBtn = "Rebirth System unlocks in Phase 4!",
	SettingsBtn = "Settings menu ready for Phase 5!",
}
for btnName, msg in pairs(navMessages) do
	local btn = sideNav:FindFirstChild(btnName)
	if btn and btn:IsA("TextButton") then
		bindButtonAnimation(btn, function()
			showToast(msg, "Info")
		end)
	end
end

-- RemoteEvent listeners
SyncPlayerData.OnClientEvent:Connect(function(profile)
	updateCurrencyUI(profile)
	if typeof(profile) == "table" then
		inventoryMap = profile.Employees or {}
		equippedIds = profile.EquippedEmployeeIds or {}
		if invModal.Visible then
			renderInventory()
		end
	end
end)

CurrencyUpdated.OnClientEvent:Connect(function(payload)
	updateCurrencyUI(payload)
end)

RollResult.OnClientEvent:Connect(function(payload)
	if typeof(payload) == "table" and typeof(payload.Results) == "table" then
		showRollResults(payload.Results)
	end
end)

InventoryUpdated.OnClientEvent:Connect(function(payload)
	if typeof(payload) == "table" then
		inventoryMap = payload.Employees or inventoryMap
		equippedIds = payload.EquippedEmployeeIds or equippedIds
		if invModal.Visible then
			renderInventory()
		end
	end
end)

NotifyPlayer.OnClientEvent:Connect(function(message, kind)
	showToast(tostring(message), kind)
end)

RequestDataSync:FireServer()
print("[RollingSimulator] ClientMain Phase 2 initialized.")
