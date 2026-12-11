--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local GameConfig = require(Shared:WaitForChild("GameConfig"))
local EmployeeDatabase = require(Shared:WaitForChild("EmployeeDatabase"))
local HireEmployee = Remotes:WaitForChild("HireEmployee") :: RemoteEvent
local TycoonSync = Remotes:WaitForChild("TycoonSync") :: RemoteEvent
local CurrencyUpdated = Remotes:WaitForChild("CurrencyUpdated") :: RemoteEvent
local BuyUpgrade = Remotes:WaitForChild("BuyUpgrade") :: RemoteEvent
local RequestRebirth = Remotes:WaitForChild("RequestRebirth") :: RemoteEvent
local BuyPotion = Remotes:WaitForChild("BuyPotion") :: RemoteEvent
local UsePotion = Remotes:WaitForChild("UsePotion") :: RemoteEvent
local PurchasePermBuff = Remotes:WaitForChild("PurchasePermBuff") :: RemoteEvent

local hud = playerGui:WaitForChild("RollingSimulatorHUD") :: ScreenGui

local COL_CYAN = Color3.fromRGB(252, 248, 240)
local COL_CYAN_TOP = Color3.fromRGB(255, 253, 248)
local COL_CYAN_BOT = Color3.fromRGB(242, 234, 218)
local COL_OUTLINE = Color3.fromRGB(74, 62, 50)
local COL_WHITE = Color3.fromRGB(255, 255, 255)
local COL_PINK_RED = Color3.fromRGB(244, 62, 108)
local COL_LIME = Color3.fromRGB(118, 224, 36)
local COL_ORANGE = Color3.fromRGB(255, 166, 24)
local COL_PURPLE = Color3.fromRGB(186, 56, 245)
local COL_DARK_TEXT = Color3.fromRGB(32, 42, 58)
local COL_MUTED = Color3.fromRGB(130, 142, 160)

local function addStroke(parent: Instance, thickness: number)
	local s = parent:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke")
	s.Color = COL_OUTLINE; s.Thickness = thickness; s.Transparency = 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end
local function addCorner(parent: Instance, radius: number, scale: number?)
	local c = parent:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale or 0, radius); c.Parent = parent
end
local function addCyanGrad(parent: Instance)
	local g = parent:FindFirstChildOfClass("UIGradient") or Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, COL_CYAN_TOP), ColorSequenceKeypoint.new(1, COL_CYAN_BOT) })
	g.Parent = parent
end

local economyState = {
	Cash = 0,
	Gems = 0,
	IncomePerSecond = 0,
	Rebirths = 0,
	IncomeMult = 1,
	Upgrades = { IncomeMult = 0, GemChance = 0, GemYield = 0, WalkSpeed = 0 } :: { [string]: number },
	ActiveBuffs = {} :: { [string]: number },
	PotionBag = { Cash2x = 0, Gem2x = 0, SpeedBoost = 0, MegaGold = 0 } :: { [string]: number },
	PermBuffs = { Cash2x = false, Gem2x = false } :: { [string]: boolean },
}

local tycoonState = {
	OfficeBuilt = false,
	MaxFloor = 1,
	TotalDesks = 0,
	TotalEmployees = 0,
	Floors = {} :: { [string]: any },
}

local gemsValueLbl: TextLabel? = nil

local function applyBluePackTheme()
	-- Hide legacy Roll UI
	for _, child in ipairs(hud:GetDescendants()) do
		local n = string.lower(child.Name)
		if child:IsA("TextButton") then
			local t = string.lower(child.Text)
			if string.find(n, "roll") or string.find(t, "roll") or string.find(t, "auto:") then
				child.Visible = false
			end
		elseif child:IsA("Frame") and (string.find(n, "roll") or string.find(n, "bottom")) then
			child.Visible = false
		end
	end

	-- 1. TopBar + GemsPill (Cohesive Cream White Cartoon Pills!)
	local topBar = hud:FindFirstChild("TopBar")
	if topBar then
		local tbLayout = topBar:FindFirstChildOfClass("UIListLayout")
		if tbLayout then tbLayout.Padding = UDim.new(0, 10) end

		if not topBar:FindFirstChild("GemsPill") then
			local gp = Instance.new("Frame")
			gp.Name = "GemsPill"
			gp.Size = UDim2.fromOffset(156, 44)
			gp.BackgroundColor3 = COL_CYAN
			gp.LayoutOrder = 3
			gp.Parent = topBar
			local gl = Instance.new("TextLabel")
			gl.Name = "ValueLabel"
			gl.BackgroundTransparency = 1
			gl.Font = Enum.Font.FredokaOne
			gl.Text = "0"
			gl.Parent = gp
			gemsValueLbl = gl
		else
			local gp = topBar:FindFirstChild("GemsPill")
			gemsValueLbl = gp and (gp:FindFirstChild("ValueLabel") :: TextLabel?)
		end

		local PILL_STYLES = {
			cash    = { Badge = Color3.fromRGB(46, 198, 92),  Text = Color3.fromRGB(24, 124, 62),  Glyph = "$",  Width = 168 },
			gem     = { Badge = Color3.fromRGB(168, 76, 238), Text = Color3.fromRGB(114, 42, 168), Glyph = "💎", Width = 168 },
			income  = { Badge = Color3.fromRGB(52, 152, 232), Text = Color3.fromRGB(26, 98, 162),  Glyph = "▲",  Width = 168 },
			rebirth = { Badge = Color3.fromRGB(244, 174, 42), Text = Color3.fromRGB(118, 68, 22),  Glyph = "★",  Width = 168 },
		}

		for _, pill in ipairs(topBar:GetChildren()) do
			if pill:IsA("Frame") then
				local pn = string.lower(pill.Name)
				local st = PILL_STYLES.rebirth
				if string.find(pn, "cash") or string.find(pn, "money") then st = PILL_STYLES.cash
				elseif string.find(pn, "gem") then st = PILL_STYLES.gem
				elseif string.find(pn, "inc") or string.find(pn, "rate") then st = PILL_STYLES.income end

				pill.Size = UDim2.fromOffset(st.Width, 44)
				pill.BackgroundColor3 = COL_CYAN
				addCorner(pill, 14)
				addStroke(pill, 2.8)
				addCyanGrad(pill)

				-- Hide any legacy dark square icon boxes inside the pill
				for _, ch in ipairs(pill:GetChildren()) do
					if (ch:IsA("ImageLabel") or ch:IsA("Frame")) and ch.Name ~= "CreamBadge" then
						ch.Visible = false
					end
				end

				-- Add uniform circular pastel badge on the left
				local badge = pill:FindFirstChild("CreamBadge") :: Frame?
				if not badge then
					badge = Instance.new("Frame")
					badge.Name = "CreamBadge"
					badge.AnchorPoint = Vector2.new(0, 0.5)
					badge.Position = UDim2.new(0, 6, 0.5, 0)
					badge.Size = UDim2.fromOffset(32, 32)
					badge.ZIndex = 4
					badge.Parent = pill
					addCorner(badge, 999)
					addStroke(badge, 2.0)
					local bgLbl = Instance.new("TextLabel")
					bgLbl.Name = "Glyph"
					bgLbl.Size = UDim2.fromScale(1, 1)
					bgLbl.BackgroundTransparency = 1
					bgLbl.Font = Enum.Font.FredokaOne
					bgLbl.TextColor3 = COL_WHITE
					bgLbl.TextStrokeColor3 = COL_OUTLINE
					bgLbl.TextStrokeTransparency = 0.25
					bgLbl.TextSize = 18
					bgLbl.ZIndex = 5
					bgLbl.Parent = badge
				end
				badge.BackgroundColor3 = st.Badge
				local gLbl = badge:FindFirstChild("Glyph") :: TextLabel?
				if gLbl then gLbl.Text = st.Glyph end

				-- Clean single-line readable ValueLabel
				local lbl = pill:FindFirstChild("ValueLabel")
				if lbl and lbl:IsA("TextLabel") then
					lbl.Position = UDim2.new(0, 44, 0, 0)
					lbl.Size = UDim2.new(1, -52, 1, 0)
					lbl.BackgroundTransparency = 1
					lbl.Font = Enum.Font.FredokaOne
					lbl.TextXAlignment = Enum.TextXAlignment.Center
					lbl.TextColor3 = st.Text
					lbl.TextStrokeTransparency = 1
					lbl.TextWrapped = false
					lbl.TextScaled = true
					lbl.ZIndex = 4
					local tcst = lbl:FindFirstChildOfClass("UITextSizeConstraint") or Instance.new("UITextSizeConstraint")
					tcst.MaxTextSize = 20
					tcst.MinTextSize = 12
					tcst.Parent = lbl
				end
			end
		end
	end

	-- 1b. Restyle ToastBanner to Cream White Cartoon Pill!
	local toast = hud:FindFirstChild("ToastBanner")
	if toast and toast:IsA("Frame") then
		toast.BackgroundColor3 = COL_CYAN
		toast.BackgroundTransparency = 0
		addCorner(toast, 14)
		addStroke(toast, 3.0)
		addCyanGrad(toast)
		for _, ch in ipairs(toast:GetDescendants()) do
			if ch:IsA("TextLabel") then
				ch.Font = Enum.Font.FredokaOne
				ch.TextColor3 = Color3.fromRGB(58, 46, 36)
				ch.TextStrokeTransparency = 1
				ch.TextSize = 20
			elseif ch:IsA("UIStroke") then
				ch.Color = COL_OUTLINE
				ch.Thickness = 3.0
			end
		end
	end

	-- 2. SideNav -> Circular glossy cyan icon grid (2 columns)
	local sn = hud:FindFirstChild("SideNav")
	if sn and sn:IsA("Frame") then
		sn.AnchorPoint = Vector2.new(0, 0.5)
		sn.Position = UDim2.new(0, 18, 0.54, 0)
		sn.Size = UDim2.fromOffset(164, 290)
		sn.BackgroundTransparency = 1
		local oldList = sn:FindFirstChildOfClass("UIListLayout")
		if oldList then oldList:Destroy() end
		local grid = sn:FindFirstChildOfClass("UIGridLayout") or Instance.new("UIGridLayout")
		grid.CellSize = UDim2.fromOffset(72, 88)
		grid.CellPadding = UDim2.fromOffset(12, 10)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = sn

		local orderMap = {
			BuildingBtn  = { Order = 1, Label = "Building",  Icon = "rbxassetid://112722043609799" },
			EmployeesBtn = { Order = 2, Label = "Employees", Icon = "rbxassetid://135808440591911" },
			UpgradesBtn  = { Order = 3, Label = "Upgrades",  Icon = "rbxassetid://103909375809448" },
			RebirthBtn   = { Order = 4, Label = "Rebirth",   Icon = "rbxassetid://131366898243102" },
			PotionsBtn   = { Order = 5, Label = "Bag",       Icon = "rbxassetid://102409199434403" },
			SettingsBtn  = { Order = 6, Label = "Settings",  Icon = "rbxassetid://103492686946900" },
		}
		if not sn:FindFirstChild("PotionsBtn") then
			local pb = Instance.new("TextButton")
			pb.Name = "PotionsBtn"; pb.Text = "Bag"; pb.ZIndex = 10; pb.Parent = sn
			local icon = Instance.new("ImageLabel")
			icon.Name = "IconBadge"; icon.Image = "rbxassetid://102409199434403"
			icon.BackgroundTransparency = 1; icon.ScaleType = Enum.ScaleType.Crop; icon.Parent = pb
			addCorner(icon, 0, 1)
		end
		for _, btn in ipairs(sn:GetChildren()) do
			if btn:IsA("TextButton") then
				local info = orderMap[btn.Name]
				if info then btn.LayoutOrder = info.Order end
				local origText = (info and info.Label) or btn.Text
				btn.Text = ""
				btn.BackgroundTransparency = 1
				local os = btn:FindFirstChildOfClass("UIStroke"); if os then os:Destroy() end
				local op = btn:FindFirstChildOfClass("UIPadding"); if op then op:Destroy() end
				-- Remove legacy StarterGui Frame/TextLabel children that overlap CircleBg & CircleLabel
				for _, child in ipairs(btn:GetChildren()) do
					if (child:IsA("Frame") and child.Name ~= "CircleBg") or (child:IsA("TextLabel") and child.Name ~= "CircleLabel") then
						child:Destroy()
					end
				end
				local circle = btn:FindFirstChild("CircleBg") :: Frame?
				if not circle then
					circle = Instance.new("Frame")
					circle.Name = "CircleBg"; circle.AnchorPoint = Vector2.new(0.5, 0)
					circle.Position = UDim2.new(0.5, 0, 0, 0); circle.Size = UDim2.fromOffset(62, 62)
					circle.BackgroundColor3 = COL_CYAN; circle.ClipsDescendants = true; circle.ZIndex = btn.ZIndex + 1; circle.Parent = btn
					addCorner(circle, 0, 1); addStroke(circle, 3.2); addCyanGrad(circle)
				end
				-- Clean circular Roblox-style icon medallion with ZERO black square corners!
				local badge = btn:FindFirstChild("IconBadge") or circle:FindFirstChild("IconBadge")
				if not badge and info and info.Icon then
					local img = Instance.new("ImageLabel")
					img.Name = "IconBadge"; img.Image = info.Icon
					img.BackgroundTransparency = 1; img.ScaleType = Enum.ScaleType.Crop
					img.Parent = circle
					badge = img
				end
				if badge and badge:IsA("GuiObject") then
					badge.Parent = circle; badge.AnchorPoint = Vector2.new(0.5, 0.5)
					badge.Position = UDim2.fromScale(0.5, 0.5); badge.Size = UDim2.fromOffset(58, 58)
					badge.BackgroundTransparency = 1; badge.ZIndex = circle.ZIndex + 1
					addCorner(badge, 0, 1)
					local bs = badge:FindFirstChildOfClass("UIStroke"); if bs then bs:Destroy() end
					if info and info.Icon then
						if badge:IsA("ImageLabel") then
							badge.Image = info.Icon; badge.ScaleType = Enum.ScaleType.Crop
						else
							local subImg = badge:FindFirstChildOfClass("ImageLabel")
							if subImg then
								subImg.Image = info.Icon; subImg.ScaleType = Enum.ScaleType.Crop
								subImg.Size = UDim2.fromScale(1, 1); subImg.Position = UDim2.fromScale(0, 0)
							end
						end
					end
					for _, sub in ipairs(badge:GetDescendants()) do
						if sub:IsA("GuiObject") then
							sub.BackgroundTransparency = 1
							addCorner(sub, 0, 1)
							local ss = sub:FindFirstChildOfClass("UIStroke"); if ss then ss:Destroy() end
						end
					end
				end
				local lbl = btn:FindFirstChild("CircleLabel") :: TextLabel?
				if not lbl then
					lbl = Instance.new("TextLabel")
					lbl.Name = "CircleLabel"; lbl.AnchorPoint = Vector2.new(0.5, 0)
					lbl.Position = UDim2.new(0.5, 0, 0, 64); lbl.Size = UDim2.new(1, 8, 0, 22)
					lbl.BackgroundTransparency = 1; lbl.Font = Enum.Font.FredokaOne; lbl.Text = origText
					lbl.TextColor3 = COL_WHITE; lbl.TextStrokeColor3 = COL_OUTLINE; lbl.TextStrokeTransparency = 0
					lbl.TextSize = 15; lbl.ZIndex = btn.ZIndex + 2; lbl.Parent = btn
				end
				if not btn:GetAttribute("HoverBound") then
					btn:SetAttribute("HoverBound", true)
					local sc = btn:FindFirstChildOfClass("UIScale") or Instance.new("UIScale"); sc.Parent = btn
					btn.MouseEnter:Connect(function() TweenService:Create(sc, TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.1 }):Play() end)
					btn.MouseLeave:Connect(function() TweenService:Create(sc, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play() end)
				end
			end
		end
	end

	-- Block legacy dark modals permanently
	for _, fr in ipairs(hud:GetChildren()) do
		if fr:IsA("Frame") and not table.find({ "TopBar", "SideNav", "RightPromoNav", "ToastBanner", "WorkDeskHint", "TycoonHireModal", "TycoonEmpPickerModal", "TycoonBuildingModal", "TycoonUpgradesModal", "TycoonRebirthModal", "TycoonPotionShopModal", "TycoonPotionBagModal", "TycoonGamepassModal", "ActiveBuffsBar", "HireToast", "ElevatorModal", "CartoonSettingsModal", "RetentionDock", "RetentionGiftsModal", "RetentionQuestsModal", "RetentionVisitModal", "OfflineEarningsModal", "PlaytimeSideBtn", "RetentionPlaytimeModal", "SpinSkinDock", "DailySpinModal", "TowerSkinsModal", "AutoAssistDock" }, fr.Name) then
			fr.Visible = false
			fr:GetPropertyChangedSignal("Visible"):Connect(function()
				if fr.Visible then fr.Visible = false end
			end)
		end
	end
end
task.defer(applyBluePackTheme)
task.delay(0.6, applyBluePackTheme)

local allModals: { Frame } = {}
local function closeAllModals(except: Frame?)
	for _, m in ipairs(allModals) do
		if m ~= except then m.Visible = false end
	end
end

local function createBluePackModal(name: string, titleText: string, width: number, bodyHeight: number)
	local headerH, gap = 48, 7
	local wrapper = Instance.new("Frame")
	wrapper.Name = name; wrapper.AnchorPoint = Vector2.new(0.5, 0.5); wrapper.Position = UDim2.fromScale(0.5, 0.5)
	wrapper.Size = UDim2.fromOffset(width, headerH + gap + bodyHeight); wrapper.BackgroundTransparency = 1
	wrapper.Visible = false; wrapper.ZIndex = 50; wrapper.Parent = hud
	table.insert(allModals, wrapper)

	local sc = Instance.new("UIScale"); sc.Scale = 1; sc.Parent = wrapper

	local headerBar = Instance.new("Frame")
	headerBar.Size = UDim2.new(1, 0, 0, headerH); headerBar.BackgroundColor3 = COL_CYAN; headerBar.ZIndex = 51; headerBar.Parent = wrapper
	addCorner(headerBar, 12); addStroke(headerBar, 3.5); addCyanGrad(headerBar)

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(1, -64, 1, 0); titleLbl.Position = UDim2.new(0, 16, 0, 0); titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.FredokaOne; titleLbl.Text = titleText; titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextColor3 = Color3.fromRGB(58, 46, 36); titleLbl.TextStrokeTransparency = 1; titleLbl.TextSize = 24; titleLbl.ZIndex = 52; titleLbl.Parent = headerBar

	local closeBtn = Instance.new("TextButton")
	closeBtn.AnchorPoint = Vector2.new(1, 0.5); closeBtn.Position = UDim2.new(1, -8, 0.5, 0); closeBtn.Size = UDim2.fromOffset(34, 34)
	closeBtn.BackgroundColor3 = COL_PINK_RED; closeBtn.Font = Enum.Font.FredokaOne; closeBtn.Text = "X"
	closeBtn.TextColor3 = COL_WHITE; closeBtn.TextStrokeColor3 = COL_OUTLINE; closeBtn.TextStrokeTransparency = 0; closeBtn.TextSize = 20; closeBtn.ZIndex = 53; closeBtn.Parent = headerBar
	addCorner(closeBtn, 8); addStroke(closeBtn, 2.5)

	local body = Instance.new("Frame")
	body.Size = UDim2.new(1, 0, 0, bodyHeight); body.Position = UDim2.new(0, 0, 0, headerH + gap); body.BackgroundColor3 = COL_CYAN; body.ZIndex = 51; body.Parent = wrapper
	addCorner(body, 12); addStroke(body, 3.5); addCyanGrad(body)

	local function setOpen(open: boolean)
		if open then
			closeAllModals(wrapper)
			wrapper.Visible = true; sc.Scale = 0.8
			TweenService:Create(sc, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		else
			wrapper.Visible = false
		end
	end
	closeBtn.MouseButton1Click:Connect(function() setOpen(false) end)
	return wrapper, headerBar, titleLbl, body, setOpen
end

-- 1. EMPLOYEES! MODAL (50 Floors + 10 Tiers + Cash & Gem costs)
local empModal, empHeaderBar, empTitle, empBody, setEmpOpen = createBluePackModal("TycoonHireModal", "Employees!", 640, 390)
local selectedFloor = 1
local selectedTierIdx = 1

local prev10Btn = Instance.new("TextButton")
prev10Btn.AnchorPoint = Vector2.new(1, 0.5); prev10Btn.Position = UDim2.new(1, -264, 0.5, 0); prev10Btn.Size = UDim2.fromOffset(42, 32)
prev10Btn.BackgroundColor3 = COL_WHITE; prev10Btn.Font = Enum.Font.GothamBold; prev10Btn.Text = "-10"; prev10Btn.TextColor3 = COL_DARK_TEXT; prev10Btn.TextSize = 14; prev10Btn.ZIndex = 53; prev10Btn.Parent = empHeaderBar
addCorner(prev10Btn, 8); addStroke(prev10Btn, 2.2)

local prevFBtn = Instance.new("TextButton")
prevFBtn.AnchorPoint = Vector2.new(1, 0.5); prevFBtn.Position = UDim2.new(1, -226, 0.5, 0); prevFBtn.Size = UDim2.fromOffset(32, 32)
prevFBtn.BackgroundColor3 = COL_WHITE; prevFBtn.Font = Enum.Font.GothamBlack; prevFBtn.Text = "<"; prevFBtn.TextColor3 = COL_DARK_TEXT; prevFBtn.TextSize = 18; prevFBtn.ZIndex = 53; prevFBtn.Parent = empHeaderBar
addCorner(prevFBtn, 8); addStroke(prevFBtn, 2.2)

local floorLbl = Instance.new("TextLabel")
floorLbl.AnchorPoint = Vector2.new(1, 0.5); floorLbl.Position = UDim2.new(1, -124, 0.5, 0); floorLbl.Size = UDim2.fromOffset(96, 32)
floorLbl.BackgroundColor3 = COL_WHITE; floorLbl.Font = Enum.Font.GothamBold; floorLbl.Text = "F1 / 1"; floorLbl.TextColor3 = COL_DARK_TEXT; floorLbl.TextSize = 15; floorLbl.ZIndex = 53; floorLbl.Parent = empHeaderBar
addCorner(floorLbl, 8); addStroke(floorLbl, 2.2)

local nextFBtn = Instance.new("TextButton")
nextFBtn.AnchorPoint = Vector2.new(1, 0.5); nextFBtn.Position = UDim2.new(1, -88, 0.5, 0); nextFBtn.Size = UDim2.fromOffset(32, 32)
nextFBtn.BackgroundColor3 = COL_WHITE; nextFBtn.Font = Enum.Font.GothamBlack; nextFBtn.Text = ">"; nextFBtn.TextColor3 = COL_DARK_TEXT; nextFBtn.TextSize = 18; nextFBtn.ZIndex = 53; nextFBtn.Parent = empHeaderBar
addCorner(nextFBtn, 8); addStroke(nextFBtn, 2.2)

local next10Btn = Instance.new("TextButton")
next10Btn.AnchorPoint = Vector2.new(1, 0.5); next10Btn.Position = UDim2.new(1, -46, 0.5, 0); next10Btn.Size = UDim2.fromOffset(42, 32)
next10Btn.BackgroundColor3 = COL_WHITE; next10Btn.Font = Enum.Font.GothamBold; next10Btn.Text = "+10"; next10Btn.TextColor3 = COL_DARK_TEXT; next10Btn.TextSize = 14; next10Btn.ZIndex = 53; next10Btn.Parent = empHeaderBar
addCorner(next10Btn, 8); addStroke(next10Btn, 2.2)

local empScroll = Instance.new("ScrollingFrame")
empScroll.Size = UDim2.new(1, -20, 1, -20); empScroll.Position = UDim2.new(0, 10, 0, 10); empScroll.BackgroundTransparency = 1; empScroll.BorderSizePixel = 0
empScroll.ScrollBarThickness = 6; empScroll.ScrollBarImageColor3 = COL_OUTLINE; empScroll.ZIndex = 52; empScroll.Parent = empBody
empScroll.ClipsDescendants = true
local empPad = Instance.new("UIPadding"); empPad.PaddingTop = UDim.new(0, 8); empPad.PaddingBottom = UDim.new(0, 8); empPad.PaddingLeft = UDim.new(0, 6); empPad.PaddingRight = UDim.new(0, 10); empPad.Parent = empScroll
local empLayout = Instance.new("UIListLayout"); empLayout.Padding = UDim.new(0, 10); empLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center; empLayout.Parent = empScroll

-- Helper: renders a crisp Roblox Employee Portrait (uploaded 3D portrait OR live 3D Roblox Avatar ViewportFrame!)
local function createEmployeePortrait(parent: Instance, emp: any, sizePx: number): GuiObject
	if emp.Icon and emp.Icon ~= "" then
		local img = Instance.new("ImageLabel")
		img.Size = UDim2.fromOffset(sizePx, sizePx)
		img.BackgroundColor3 = emp.ShirtColor or COL_CYAN
		img.Image = emp.Icon
		img.ScaleType = Enum.ScaleType.Crop
		img.ZIndex = 54
		img.Parent = parent
		addCorner(img, 10); addStroke(img, 2.2)
		return img
	end
	-- Live 3D Roblox Character Headshot ViewportFrame (shows actual Roblox Employee avatar!)
	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.fromOffset(sizePx, sizePx)
	vp.BackgroundColor3 = emp.ShirtColor or COL_CYAN
	vp.LightColor = Color3.fromRGB(255, 255, 255)
	vp.Ambient = Color3.fromRGB(210, 220, 235)
	vp.ZIndex = 54
	vp.Parent = parent
	addCorner(vp, 10); addStroke(vp, 2.2)

	local wm = Instance.new("WorldModel"); wm.Parent = vp
	-- Clone matching DummyWorkshop dummy if available, otherwise build a crisp 3D Roblox bust!
	local dw = workspace:FindFirstChild("DummyWorkshop")
	local dummies = dw and dw:FindFirstChild("Dummies")
	local tmpl = dummies and dummies:FindFirstChild(emp.Id)
	local model: Model
	if tmpl and tmpl:IsA("Model") then
		model = tmpl:Clone()
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("BillboardGui") then d:Destroy() end
		end
		model:PivotTo(CFrame.new(0, 0, 0))
		model.Parent = wm
	else
		model = Instance.new("Model"); model.Parent = wm
		local torso = Instance.new("Part"); torso.Size = Vector3.new(2, 2, 1); torso.Color = emp.ShirtColor or COL_CYAN; torso.Material = Enum.Material.SmoothPlastic; torso.CFrame = CFrame.new(0, 0, 0); torso.Parent = model
		local head = Instance.new("Part"); head.Size = Vector3.new(1.25, 1.25, 1.25); head.Color = Color3.fromRGB(246, 212, 174); head.Material = Enum.Material.SmoothPlastic; head.CFrame = CFrame.new(0, 1.65, 0); head.Parent = model
		local mesh = Instance.new("SpecialMesh"); mesh.MeshType = Enum.MeshType.Head; mesh.Scale = Vector3.new(1.2, 1.2, 1.2); mesh.Parent = head
		local face = Instance.new("Decal"); face.Face = Enum.NormalId.Front; face.Texture = "rbxassetid://586643388"; face.Parent = head
		local lArm = Instance.new("Part"); lArm.Size = Vector3.new(0.95, 1.9, 0.95); lArm.Color = emp.ShirtColor or COL_CYAN; lArm.CFrame = CFrame.new(-1.5, 0, 0); lArm.Parent = model
		local rArm = Instance.new("Part"); rArm.Size = Vector3.new(0.95, 1.9, 0.95); rArm.Color = emp.ShirtColor or COL_CYAN; rArm.CFrame = CFrame.new(1.5, 0, 0); rArm.Parent = model
		if emp.Id == "CEO" then
			local crown = Instance.new("Part"); crown.Size = Vector3.new(1.3, 0.5, 1.3); crown.Color = Color3.fromRGB(255, 206, 48); crown.Material = Enum.Material.Metal; crown.CFrame = CFrame.new(0, 2.5, 0); crown.Parent = model
		end
	end
	local cam = Instance.new("Camera")
	local headPart = model:FindFirstChild("Head") :: BasePart?
	local focusPos = if headPart then (headPart.Position + Vector3.new(0, -0.35, 0)) else Vector3.new(0, 1.2, 0)
	cam.CFrame = CFrame.lookAt(focusPos + Vector3.new(0, 0.25, -3.4), focusPos)
	cam.FieldOfView = 42
	cam.Parent = vp
	vp.CurrentCamera = cam
	return vp
end

-- Dedicated Employee Picker Modal (opens when clicking HIRE on any built desk -> shows ALL 10 Roblox Employees!)
local pickerModal, _, pickerTitle, pickerBody, setPickerOpen = createBluePackModal("TycoonEmpPickerModal", "Hire Employee!", 640, 410)
local pickerScroll = Instance.new("ScrollingFrame")
pickerScroll.Size = UDim2.new(1, -20, 1, -20); pickerScroll.Position = UDim2.new(0, 10, 0, 10); pickerScroll.BackgroundTransparency = 1; pickerScroll.BorderSizePixel = 0
pickerScroll.ScrollBarThickness = 6; pickerScroll.ScrollBarImageColor3 = COL_OUTLINE; pickerScroll.ZIndex = 52; pickerScroll.Parent = pickerBody
local pickerLayout = Instance.new("UIListLayout"); pickerLayout.Padding = UDim.new(0, 8); pickerLayout.Parent = pickerScroll

local pickerTargetFloor = 1
local pickerTargetSlot = 1

local renderHireList: () -> ()

local function openEmployeePicker(floorNum: number, slot: number)
	pickerTargetFloor = floorNum
	pickerTargetSlot = slot
	pickerTitle.Text = if floorNum == GameConfig.MAX_FLOORS then "Hire CEO (Floor 100)!" else string.format("Choose Employee (F%d Desk %d)", floorNum, slot)
	for _, c in ipairs(pickerScroll:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end

	local list = EmployeeDatabase.Ordered
	pickerScroll.ClipsDescendants = true; pickerScroll.CanvasSize = UDim2.new(0, 0, 0, #list * 84 + 14)
	for _, emp in ipairs(list) do
		local isCEOOnlyFloor = (floorNum == GameConfig.MAX_FLOORS)
		local unlocked = tycoonState.MaxFloor >= emp.UnlockFloor
		local validForFloor = if isCEOOnlyFloor then (emp.Id == "CEO") else (emp.Id ~= "CEO")
		local canPick = unlocked and validForFloor

		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -14, 0, 74); row.ClipsDescendants = true; row.BackgroundColor3 = if canPick then COL_WHITE else Color3.fromRGB(224, 236, 246); row.ZIndex = 53; row.Parent = pickerScroll
		addCorner(row, 10); addStroke(row, 2.4)

		local portrait = createEmployeePortrait(row, emp, 58)
		portrait.AnchorPoint = Vector2.new(0, 0.5)
		portrait.Position = UDim2.new(0, 8, 0.5, 0)

		local effInc = math.floor(emp.BaseIncome * GameConfig.GetFloorEquipmentBonus(floorNum, emp.UnlockFloor))
		local gemStr = if emp.GemCost > 0 then ("  +  💎 " .. GameConfig.FormatGems(emp.GemCost)) else ""

		local l1 = Instance.new("TextLabel")
		l1.Size = UDim2.new(1, -218, 0, 28); l1.Position = UDim2.new(0, 76, 0, 8); l1.TextTruncate = Enum.TextTruncate.AtEnd; l1.TextScaled = true; local c1 = Instance.new("UITextSizeConstraint"); c1.MaxTextSize = 18; c1.Parent = l1; l1.BackgroundTransparency = 1
		l1.Font = Enum.Font.FredokaOne; l1.TextXAlignment = Enum.TextXAlignment.Left; l1.TextColor3 = if canPick then COL_DARK_TEXT else COL_MUTED; l1.TextSize = 19
		l1.Text = string.format("%s  (%s)", emp.Name, emp.Rarity)
		l1.ZIndex = 54; l1.Parent = row

		local l2 = Instance.new("TextLabel")
		l2.Size = UDim2.new(1, -218, 0, 24); l2.Position = UDim2.new(0, 76, 0, 40); l2.TextTruncate = Enum.TextTruncate.AtEnd; l2.TextScaled = true; local c2 = Instance.new("UITextSizeConstraint"); c2.MaxTextSize = 13; c2.Parent = l2; l2.BackgroundTransparency = 1
		l2.Font = Enum.Font.GothamBold; l2.TextXAlignment = Enum.TextXAlignment.Left; l2.TextColor3 = if canPick then Color3.fromRGB(48, 134, 72) else COL_PINK_RED; l2.TextSize = 13
		l2.Text = string.format("%s%s   •   +%s/s", GameConfig.FormatCash(emp.HireCost), gemStr, GameConfig.FormatCash(effInc))
		l2.ZIndex = 54; l2.Parent = row

		local btn = Instance.new("TextButton")
		btn.AnchorPoint = Vector2.new(1, 0.5); btn.Position = UDim2.new(1, -10, 0.5, 0); btn.Size = UDim2.fromOffset(122, 44)
		btn.BackgroundColor3 = if canPick then COL_LIME else COL_MUTED
		btn.Font = Enum.Font.GothamBlack
		btn.Text = if canPick then "HIRE!" elseif not unlocked then ("FLOOR " .. tostring(emp.UnlockFloor)) elseif emp.Id == "CEO" then "F100 ONLY" else "CEO ONLY"
		btn.TextColor3 = COL_WHITE; btn.TextStrokeColor3 = COL_OUTLINE; btn.TextStrokeTransparency = 0.6; btn.TextSize = 15; btn.ZIndex = 54; btn.Parent = row
		addCorner(btn, 8); addStroke(btn, 2.2)
		btn.MouseButton1Click:Connect(function()
			if canPick then
				HireEmployee:FireServer(pickerTargetFloor, pickerTargetSlot, emp.Id)
				setPickerOpen(false)
				setEmpOpen(true)
			end
		end)
	end
	setPickerOpen(true)
end

renderHireList = function()
	selectedFloor = math.clamp(selectedFloor, 1, math.max(1, tycoonState.MaxFloor))
	floorLbl.Text = string.format("F%d / %d", selectedFloor, tycoonState.MaxFloor)
	empTitle.Text = if selectedFloor == GameConfig.MAX_FLOORS then "CEO Penthouse!" else string.format("Employees! (F%d)", selectedFloor)

	for _, c in ipairs(empScroll:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
	local fData = tycoonState.Floors[tostring(selectedFloor)]
	local maxSlots = if fData then fData.MaxSlots elseif selectedFloor == 1 then 4 elseif selectedFloor == GameConfig.MAX_FLOORS then 1 else 6
	empScroll.CanvasSize = UDim2.new(0, 0, 0, maxSlots * 74)

	for slot = 1, maxSlots do
		local built = fData and fData.DesksBuilt and fData.DesksBuilt[slot] == true
		local hiredId = fData and fData.Employees and fData.Employees[slot]
		if hiredId == "" then hiredId = nil end

		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -8, 0, 66); row.BackgroundColor3 = if built then COL_WHITE else Color3.fromRGB(224, 238, 246); row.ZIndex = 53; row.Parent = empScroll
		addCorner(row, 10); addStroke(row, 2.5)

		local textLeft = 14
		if hiredId and EmployeeDatabase.ById[hiredId] then
			local p = createEmployeePortrait(row, EmployeeDatabase.ById[hiredId], 50)
			p.AnchorPoint = Vector2.new(0, 0.5); p.Position = UDim2.new(0, 8, 0.5, 0)
			textLeft = 68
		end

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.5, 0, 1, 0); lbl.Position = UDim2.new(0, textLeft, 0, 0); lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.FredokaOne; lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.TextColor3 = if built then COL_DARK_TEXT else COL_MUTED; lbl.TextSize = 19
		lbl.Text = if not built then string.format("Desk %d  [Build Pad First]", slot)
			elseif hiredId then string.format("Desk %d  •  %s", slot, hiredId)
			else string.format("Desk %d  •  [Empty]", slot)
		lbl.ZIndex = 54; lbl.Parent = row

		if built then
			local hireBtn = Instance.new("TextButton")
			hireBtn.AnchorPoint = Vector2.new(1, 0.5); hireBtn.Position = UDim2.new(1, if hiredId then -86 else -10, 0.5, 0); hireBtn.Size = UDim2.fromOffset(128, 42)
			hireBtn.BackgroundColor3 = COL_LIME
			hireBtn.Font = Enum.Font.GothamBlack; hireBtn.Text = if hiredId then "CHANGE" else "HIRE"
			hireBtn.TextColor3 = COL_WHITE; hireBtn.TextStrokeColor3 = COL_OUTLINE; hireBtn.TextStrokeTransparency = 0.6; hireBtn.TextSize = 16; hireBtn.ZIndex = 54; hireBtn.Parent = row
			addCorner(hireBtn, 8); addStroke(hireBtn, 2.2)
			hireBtn.MouseButton1Click:Connect(function()
				openEmployeePicker(selectedFloor, slot)
			end)

			if hiredId then
				local fireBtn = Instance.new("TextButton")
				fireBtn.AnchorPoint = Vector2.new(1, 0.5); fireBtn.Position = UDim2.new(1, -10, 0.5, 0); fireBtn.Size = UDim2.fromOffset(68, 42)
				fireBtn.BackgroundColor3 = COL_PINK_RED; fireBtn.Font = Enum.Font.GothamBlack; fireBtn.Text = "FIRE"
				fireBtn.TextColor3 = COL_WHITE; fireBtn.TextStrokeColor3 = COL_OUTLINE; fireBtn.TextStrokeTransparency = 0.6; fireBtn.TextSize = 15; fireBtn.ZIndex = 54; fireBtn.Parent = row
				addCorner(fireBtn, 8); addStroke(fireBtn, 2.2)
				fireBtn.MouseButton1Click:Connect(function()
					HireEmployee:FireServer(selectedFloor, slot, "FIRE")
				end)
			end
		end
	end
end

prev10Btn.MouseButton1Click:Connect(function() selectedFloor = math.max(1, selectedFloor - 10); renderHireList() end)
prevFBtn.MouseButton1Click:Connect(function() selectedFloor = math.max(1, selectedFloor - 1); renderHireList() end)
nextFBtn.MouseButton1Click:Connect(function() selectedFloor = math.min(tycoonState.MaxFloor, selectedFloor + 1); renderHireList() end)
next10Btn.MouseButton1Click:Connect(function() selectedFloor = math.min(tycoonState.MaxFloor, selectedFloor + 10); renderHireList() end)

-- 2. BUILDING! MODAL
local bModal, _, _, bBody, setBOpen = createBluePackModal("TycoonBuildingModal", "Building!", 520, 310)
local bList = Instance.new("Frame"); bList.Size = UDim2.new(1, -24, 1, -24); bList.Position = UDim2.new(0, 12, 0, 12); bList.BackgroundTransparency = 1; bList.ZIndex = 52; bList.Parent = bBody
local bLayout = Instance.new("UIListLayout"); bLayout.Padding = UDim.new(0, 10); bLayout.Parent = bList

local function renderBuilding()
	for _, c in ipairs(bList:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
	local rows = {
		{ Label = "Floors Built", Value = string.format("%d / %d", if tycoonState.OfficeBuilt then tycoonState.MaxFloor else 0, GameConfig.MAX_FLOORS), Col = COL_LIME },
		{ Label = "Total Work Desks", Value = tostring(tycoonState.TotalDesks), Col = COL_CYAN },
		{ Label = "Hired Employees", Value = tostring(tycoonState.TotalEmployees), Col = COL_ORANGE },
		{ Label = "Total Cash Multiplier", Value = string.format("%.2fx", economyState.IncomeMult), Col = COL_PURPLE },
	}
	for _, r in ipairs(rows) do
		local row = Instance.new("Frame"); row.Size = UDim2.new(1, 0, 0, 62); row.BackgroundColor3 = COL_WHITE; row.ZIndex = 53; row.Parent = bList
		addCorner(row, 10); addStroke(row, 2.5)
		local l1 = Instance.new("TextLabel"); l1.Size = UDim2.new(0.6, 0, 1, 0); l1.Position = UDim2.new(0, 16, 0, 0); l1.BackgroundTransparency = 1
		l1.Font = Enum.Font.FredokaOne; l1.TextXAlignment = Enum.TextXAlignment.Left; l1.TextColor3 = COL_DARK_TEXT; l1.TextSize = 19; l1.Text = r.Label; l1.ZIndex = 54; l1.Parent = row
		local badge = Instance.new("TextLabel"); badge.AnchorPoint = Vector2.new(1, 0.5); badge.Position = UDim2.new(1, -12, 0.5, 0); badge.Size = UDim2.fromOffset(124, 38)
		badge.BackgroundColor3 = r.Col; badge.Font = Enum.Font.FredokaOne; badge.TextColor3 = COL_WHITE; badge.TextStrokeColor3 = COL_OUTLINE; badge.TextStrokeTransparency = 0; badge.TextSize = 17; badge.Text = r.Value; badge.ZIndex = 54; badge.Parent = row
		addCorner(badge, 8); addStroke(badge, 2.2)
	end
end

-- 3. UPGRADES! MODAL (4 Upgrade Paths: Income, Gem Chance, Gem Yield, Walk Speed)
local uModal, _, _, uBody, setUOpen = createBluePackModal("TycoonUpgradesModal", "Upgrades!", 560, 340)
local uList = Instance.new("Frame"); uList.Size = UDim2.new(1, -24, 1, -24); uList.Position = UDim2.new(0, 12, 0, 12); uList.BackgroundTransparency = 1; uList.ZIndex = 52; uList.Parent = uBody
local uLayout = Instance.new("UIListLayout"); uLayout.Padding = UDim.new(0, 10); uLayout.Parent = uList

local UPGRADE_ORDER = { "IncomeMult", "GemChance", "GemYield", "WalkSpeed" }
local function renderUpgrades()
	for _, c in ipairs(uList:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
	for _, id in ipairs(UPGRADE_ORDER) do
		local cfg = (GameConfig.UPGRADES :: any)[id]
		local lv = economyState.Upgrades[id] or 0
		local isMax = lv >= cfg.MaxLevel
		local cost = GameConfig.GetUpgradeCost(id, lv)
		local costStr = if isMax then "MAX" elseif cfg.Currency == "Gems" then ("💎 " .. GameConfig.FormatGems(cost)) else GameConfig.FormatCash(cost)

		local row = Instance.new("Frame"); row.Size = UDim2.new(1, 0, 0, 70); row.BackgroundColor3 = COL_WHITE; row.ZIndex = 53; row.Parent = uList
		local UPG_ICONS = {
			IncomeMult = "rbxassetid://91327419684177",
			GemChance  = "rbxassetid://112606918371001",
			GemYield   = "rbxassetid://139779355619544",
			WalkSpeed  = "rbxassetid://135834504829911",
		}
		local icoFrame = Instance.new("Frame"); icoFrame.AnchorPoint = Vector2.new(0, 0.5); icoFrame.Position = UDim2.new(0, 10, 0.5, 0); icoFrame.Size = UDim2.fromOffset(50, 50); icoFrame.BackgroundColor3 = Color3.fromRGB(246, 240, 228); icoFrame.ZIndex = 54; icoFrame.Parent = row
		addCorner(icoFrame, 10); addStroke(icoFrame, 2)
		local icoImg = Instance.new("ImageLabel"); icoImg.Size = UDim2.fromScale(0.84, 0.84); icoImg.Position = UDim2.fromScale(0.08, 0.08); icoImg.BackgroundTransparency = 1; icoImg.Image = UPG_ICONS[id] or "rbxassetid://103909375809448"; icoImg.ScaleType = Enum.ScaleType.Fit; icoImg.ZIndex = 55; icoImg.Parent = icoFrame
		addCorner(row, 10); addStroke(row, 2.5)

		local l1 = Instance.new("TextLabel"); l1.Size = UDim2.new(0.65, 0, 0.52, 0); l1.Position = UDim2.new(0, 70, 0, 6); l1.BackgroundTransparency = 1
		l1.Font = Enum.Font.FredokaOne; l1.TextXAlignment = Enum.TextXAlignment.Left; l1.TextColor3 = COL_DARK_TEXT; l1.TextSize = 19
		l1.Text = string.format("%s  (Lv.%d/%d)", cfg.Name, lv, cfg.MaxLevel); l1.ZIndex = 54; l1.Parent = row

		local l2 = Instance.new("TextLabel"); l2.Size = UDim2.new(0.65, 0, 0.4, 0); l2.Position = UDim2.new(0, 70, 0.52, 0); l2.BackgroundTransparency = 1
		l2.Font = Enum.Font.GothamMedium; l2.TextXAlignment = Enum.TextXAlignment.Left; l2.TextColor3 = COL_MUTED; l2.TextSize = 13; l2.Text = cfg.Desc; l2.ZIndex = 54; l2.Parent = row

		local btn = Instance.new("TextButton"); btn.AnchorPoint = Vector2.new(1, 0.5); btn.Position = UDim2.new(1, -10, 0.5, 0); btn.Size = UDim2.fromOffset(136, 44)
		btn.BackgroundColor3 = if isMax then COL_MUTED elseif cfg.Currency == "Gems" then COL_PURPLE else COL_LIME
		btn.Font = Enum.Font.FredokaOne; btn.Text = costStr; btn.TextColor3 = COL_WHITE; btn.TextStrokeColor3 = COL_OUTLINE; btn.TextStrokeTransparency = 0; btn.TextSize = 16; btn.ZIndex = 54; btn.Parent = row
		addCorner(btn, 8); addStroke(btn, 2.2)
		btn.MouseButton1Click:Connect(function()
			if not isMax then BuyUpgrade:FireServer(id) end
		end)
	end
end

-- 4. REBIRTH! MODAL
local rModal, _, _, rBody, setROpen = createBluePackModal("TycoonRebirthModal", "Rebirth!", 520, 340)
local rCard = Instance.new("Frame"); rCard.Size = UDim2.new(1, -24, 1, -24); rCard.Position = UDim2.new(0, 12, 0, 12); rCard.BackgroundColor3 = COL_WHITE; rCard.ZIndex = 52; rCard.Parent = rBody
addCorner(rCard, 10); addStroke(rCard, 2.5)

local rInfo = Instance.new("TextLabel"); rInfo.Size = UDim2.new(1, -24, 0, 152); rInfo.Position = UDim2.new(0, 12, 0, 10); rInfo.BackgroundTransparency = 1
rInfo.Font = Enum.Font.FredokaOne; rInfo.TextColor3 = COL_DARK_TEXT; rInfo.TextSize = 23; rInfo.TextWrapped = true; rInfo.ZIndex = 53; rInfo.Parent = rCard
local rBarBg = Instance.new("Frame"); rBarBg.Size = UDim2.new(1, -36, 0, 36); rBarBg.Position = UDim2.new(0, 18, 0, 168); rBarBg.BackgroundColor3 = Color3.fromRGB(230, 222, 206); rBarBg.ClipsDescendants = true; rBarBg.ZIndex = 53; rBarBg.Parent = rCard
addCorner(rBarBg, 10); addStroke(rBarBg, 2.2)
local rBarFill = Instance.new("Frame"); rBarFill.Size = UDim2.fromScale(0, 1); rBarFill.BackgroundColor3 = COL_LIME; rBarFill.BorderSizePixel = 0; rBarFill.ZIndex = 54; rBarFill.Parent = rBarBg
addCorner(rBarFill, 9)
local rBarTxt = Instance.new("TextLabel"); rBarTxt.Size = UDim2.fromScale(1, 1); rBarTxt.BackgroundTransparency = 1; rBarTxt.Font = Enum.Font.GothamBlack; rBarTxt.TextColor3 = COL_DARK_TEXT; rBarTxt.TextSize = 17; rBarTxt.ZIndex = 55; rBarTxt.Parent = rBarBg

local rBtn = Instance.new("TextButton"); rBtn.AnchorPoint = Vector2.new(0.5, 1); rBtn.Position = UDim2.new(0.5, 0, 1, -14); rBtn.Size = UDim2.fromOffset(220, 50)
rBtn.BackgroundColor3 = COL_LIME; rBtn.Font = Enum.Font.FredokaOne; rBtn.Text = "REBIRTH!"; rBtn.TextColor3 = COL_WHITE; rBtn.TextStrokeColor3 = COL_OUTLINE; rBtn.TextStrokeTransparency = 0; rBtn.TextSize = 26; rBtn.ZIndex = 53; rBtn.Parent = rCard
addCorner(rBtn, 10); addStroke(rBtn, 2.5)
rBtn.MouseButton1Click:Connect(function() RequestRebirth:FireServer() end)

local function renderRebirth()
	local reb = economyState.Rebirths
	local cost = GameConfig.GetRebirthCost(reb)
	local curCash = economyState.Cash or 0
	local pct = math.clamp(if cost > 0 then (curCash / cost) else 1, 0, 1)
	local curCashMult = GameConfig.GetRebirthMultiplier(reb)
	local nextCashMult = GameConfig.GetRebirthMultiplier(reb + 1)
	local curGemMult = if GameConfig.GetRebirthGemMultiplier then GameConfig.GetRebirthGemMultiplier(reb) else (1 + reb * 0.1)
	local nextGemMult = if GameConfig.GetRebirthGemMultiplier then GameConfig.GetRebirthGemMultiplier(reb + 1) else (1 + (reb + 1) * 0.1)
	rInfo.Text = string.format(
		"Rebirths: %d\nCash Mult: %.1fx -> %.1fx (+0.2x)\nGem Mult: %.1fx -> %.1fx (+0.1x)\nRequired Cash: %s",
		reb, curCashMult, nextCashMult, curGemMult, nextGemMult, GameConfig.FormatCash(cost)
	)
	rBarFill.Size = UDim2.fromScale(pct, 1)
	rBarTxt.Text = string.format("%s / %s (%d%%)", GameConfig.FormatCash(curCash), GameConfig.FormatCash(cost), math.floor(pct * 100))
	local canReb = curCash >= cost
	rBtn.BackgroundColor3 = if canReb then COL_LIME else COL_MUTED
end

-- Bind SideNav Buttons
local sideNav = hud:WaitForChild("SideNav")
local function bindNav(btnName: string, onClick: () -> ())
	local b = sideNav:FindFirstChild(btnName)
	if b and b:IsA("TextButton") then b.MouseButton1Click:Connect(onClick) end
end
bindNav("EmployeesBtn", function() renderHireList(); setEmpOpen(not empModal.Visible) end)
bindNav("BuildingBtn", function() renderBuilding(); setBOpen(not bModal.Visible) end)
bindNav("UpgradesBtn", function() renderUpgrades(); setUOpen(not uModal.Visible) end)
bindNav("RebirthBtn", function() renderRebirth(); setROpen(not rModal.Visible) end)

-- 5. POTION SHOP! MODAL (Gem-only Buff Potions sold by R15 Shopkeeper with real 3D Potion Icons!)
local pModal, pHeader, _, pBody, setPOpen = createBluePackModal("TycoonPotionShopModal", "Potion Shop!", 610, 368)
local pList = Instance.new("Frame"); pList.Size = UDim2.new(1, -24, 1, -24); pList.Position = UDim2.new(0, 12, 0, 12); pList.BackgroundTransparency = 1; pList.ZIndex = 52; pList.Parent = pBody
local pLayout = Instance.new("UIListLayout"); pLayout.Padding = UDim.new(0, 10); pLayout.Parent = pList

-- 6. POTION BAG! MODAL (Inventory for bought & collected potions -> click USE anytime!)
local bagModal, _, _, bagBody, setBagOpen = createBluePackModal("TycoonPotionBagModal", "Potion Bag!", 610, 368)
local bagList = Instance.new("Frame"); bagList.Size = UDim2.new(1, -24, 1, -24); bagList.Position = UDim2.new(0, 12, 0, 12); bagList.BackgroundTransparency = 1; bagList.ZIndex = 52; bagList.Parent = bagBody
local bagLayout = Instance.new("UIListLayout"); bagLayout.Padding = UDim.new(0, 10); bagLayout.Parent = bagList

-- Quick "Open Bag" button right inside Potion Shop header bar
local shopToBagBtn = Instance.new("TextButton")
shopToBagBtn.AnchorPoint = Vector2.new(1, 0.5); shopToBagBtn.Position = UDim2.new(1, -50, 0.5, 0); shopToBagBtn.Size = UDim2.fromOffset(108, 32)
shopToBagBtn.BackgroundColor3 = COL_ORANGE; shopToBagBtn.Font = Enum.Font.FredokaOne; shopToBagBtn.Text = "My Bag"
shopToBagBtn.TextColor3 = COL_WHITE; shopToBagBtn.TextStrokeColor3 = COL_OUTLINE; shopToBagBtn.TextStrokeTransparency = 0; shopToBagBtn.TextSize = 16; shopToBagBtn.ZIndex = 53; shopToBagBtn.Parent = pHeader
addCorner(shopToBagBtn, 8); addStroke(shopToBagBtn, 2.2)

-- Active Buff Countdown Badges neatly stacked at BOTTOM-LEFT!
local buffsBar = Instance.new("Frame")
buffsBar.Name = "ActiveBuffsBar"; buffsBar.AnchorPoint = Vector2.new(0, 1); buffsBar.Position = UDim2.new(0, 18, 1, -18)
buffsBar.Size = UDim2.fromOffset(180, 160); buffsBar.BackgroundTransparency = 1; buffsBar.ZIndex = 40; buffsBar.Parent = hud
local buffsLayout = Instance.new("UIListLayout"); buffsLayout.FillDirection = Enum.FillDirection.Vertical; buffsLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom; buffsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left; buffsLayout.Padding = UDim.new(0, 6); buffsLayout.Parent = buffsBar

local POTION_ORDER = { "Cash2x", "Gem2x", "SpeedBoost", "MegaGold" }
local function fmtTime(sec: number): string
	local m = math.floor(sec / 60)
	local s = math.floor(sec % 60)
	return string.format("%02d:%02d", m, s)
end

local function renderActiveBuffs()
	for _, c in ipairs(buffsBar:GetChildren()) do if c:IsA("TextLabel") then c:Destroy() end end
	for _, id in ipairs(POTION_ORDER) do
		local rem = economyState.ActiveBuffs[id]
		if rem and rem > 0 then
			local cfg = (GameConfig.POTIONS :: any)[id]
			local tag = Instance.new("TextLabel")
			tag.Size = UDim2.fromOffset(158, 30); tag.BackgroundColor3 = cfg.Color; tag.Font = Enum.Font.FredokaOne
			tag.Text = string.format("%s %s", cfg.Name:gsub(" Potion", ""):gsub(" Elixir", ""), fmtTime(rem))
			tag.TextColor3 = COL_WHITE; tag.TextStrokeColor3 = COL_OUTLINE; tag.TextStrokeTransparency = 0; tag.TextSize = 14; tag.ZIndex = 41; tag.Parent = buffsBar
			addCorner(tag, 8); addStroke(tag, 2.2)
		end
	end
end

local function renderPotionShop()
	for _, c in ipairs(pList:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
	for _, id in ipairs({ "SpeedBoost" }) do
		local cfg = (GameConfig.POTIONS :: any)[id]
		local owned = economyState.PotionBag[id] or 0

		local row = Instance.new("Frame"); row.Size = UDim2.new(1, 0, 0, 76); row.BackgroundColor3 = COL_WHITE; row.ZIndex = 53; row.Parent = pList
		addCorner(row, 10); addStroke(row, 2.5)

		local img = Instance.new("ImageLabel"); img.AnchorPoint = Vector2.new(0, 0.5); img.Position = UDim2.new(0, 10, 0.5, 0); img.Size = UDim2.fromOffset(56, 56)
		img.BackgroundColor3 = Color3.fromRGB(24, 30, 44); img.Image = cfg.Icon or ""; img.ScaleType = Enum.ScaleType.Fit; img.ZIndex = 54; img.Parent = row
		addCorner(img, 10); addStroke(img, 2.2)

		local l1 = Instance.new("TextLabel"); l1.Size = UDim2.new(0.56, 0, 0.5, 0); l1.Position = UDim2.new(0, 76, 0, 6); l1.BackgroundTransparency = 1
		l1.Font = Enum.Font.FredokaOne; l1.TextXAlignment = Enum.TextXAlignment.Left; l1.TextColor3 = COL_DARK_TEXT; l1.TextSize = 19
		l1.Text = string.format("%s  (Bag: x%d)", cfg.Name, owned)
		l1.ZIndex = 54; l1.Parent = row

		local l2 = Instance.new("TextLabel"); l2.Size = UDim2.new(0.56, 0, 0.42, 0); l2.Position = UDim2.new(0, 76, 0.52, 0); l2.BackgroundTransparency = 1
		l2.Font = Enum.Font.GothamMedium; l2.TextXAlignment = Enum.TextXAlignment.Left; l2.TextColor3 = COL_MUTED; l2.TextSize = 13; l2.Text = cfg.Desc; l2.ZIndex = 54; l2.Parent = row

		local btn = Instance.new("TextButton"); btn.AnchorPoint = Vector2.new(1, 0.5); btn.Position = UDim2.new(1, -10, 0.5, 0); btn.Size = UDim2.fromOffset(132, 46)
		btn.BackgroundColor3 = COL_PURPLE
		btn.Font = Enum.Font.FredokaOne; btn.Text = "BUY 💎 " .. GameConfig.FormatGems(cfg.Cost); btn.TextColor3 = COL_WHITE; btn.TextStrokeColor3 = COL_OUTLINE; btn.TextStrokeTransparency = 0; btn.TextSize = 16; btn.ZIndex = 54; btn.Parent = row
		addCorner(btn, 8); addStroke(btn, 2.2)
		btn.MouseButton1Click:Connect(function() BuyPotion:FireServer(id) end)
	end
end

local function renderPotionBag()
	for _, c in ipairs(bagList:GetChildren()) do if c:IsA("Frame") or c:IsA("TextLabel") then c:Destroy() end end
	local shown = 0
	for _, id in ipairs(POTION_ORDER) do
		local owned = economyState.PotionBag[id] or 0
		if owned < 1 then continue end -- ONLY display potions the player owns (>= 1)!
		shown += 1
		local cfg = (GameConfig.POTIONS :: any)[id]
		local rem = economyState.ActiveBuffs[id] or 0

		local row = Instance.new("Frame"); row.Size = UDim2.new(1, 0, 0, 76); row.BackgroundColor3 = COL_WHITE; row.ZIndex = 53; row.Parent = bagList
		addCorner(row, 10); addStroke(row, 2.5)

		local img = Instance.new("ImageLabel"); img.AnchorPoint = Vector2.new(0, 0.5); img.Position = UDim2.new(0, 10, 0.5, 0); img.Size = UDim2.fromOffset(56, 56)
		img.BackgroundColor3 = Color3.fromRGB(24, 30, 44); img.Image = cfg.Icon or ""; img.ScaleType = Enum.ScaleType.Fit; img.ZIndex = 54; img.Parent = row
		addCorner(img, 10); addStroke(img, 2.2)

		local l1 = Instance.new("TextLabel"); l1.Size = UDim2.new(0.56, 0, 0.5, 0); l1.Position = UDim2.new(0, 76, 0, 6); l1.BackgroundTransparency = 1
		l1.Font = Enum.Font.FredokaOne; l1.TextXAlignment = Enum.TextXAlignment.Left; l1.TextColor3 = COL_DARK_TEXT; l1.TextSize = 19
		l1.Text = if rem > 0 then string.format("%s  x%d  [%s]", cfg.Name, owned, fmtTime(rem)) else string.format("%s  x%d", cfg.Name, owned)
		l1.ZIndex = 54; l1.Parent = row

		local l2 = Instance.new("TextLabel"); l2.Size = UDim2.new(0.56, 0, 0.42, 0); l2.Position = UDim2.new(0, 76, 0.52, 0); l2.BackgroundTransparency = 1
		l2.Font = Enum.Font.GothamMedium; l2.TextXAlignment = Enum.TextXAlignment.Left; l2.TextColor3 = COL_MUTED; l2.TextSize = 13; l2.Text = cfg.Desc; l2.ZIndex = 54; l2.Parent = row

		local btn = Instance.new("TextButton"); btn.AnchorPoint = Vector2.new(1, 0.5); btn.Position = UDim2.new(1, -10, 0.5, 0); btn.Size = UDim2.fromOffset(118, 46)
		btn.BackgroundColor3 = COL_LIME
		btn.Font = Enum.Font.FredokaOne; btn.Text = "USE!"; btn.TextColor3 = COL_WHITE; btn.TextStrokeColor3 = COL_OUTLINE; btn.TextStrokeTransparency = 0; btn.TextSize = 18; btn.ZIndex = 54; btn.Parent = row
		addCorner(btn, 8); addStroke(btn, 2.2)
		btn.MouseButton1Click:Connect(function() UsePotion:FireServer(id) end)
	end
	if shown == 0 then
		local emptyCard = Instance.new("Frame"); emptyCard.Size = UDim2.new(1, 0, 0, 140); emptyCard.BackgroundColor3 = COL_WHITE; emptyCard.ZIndex = 53; emptyCard.Parent = bagList
		addCorner(emptyCard, 12); addStroke(emptyCard, 2.5)
		local el = Instance.new("TextLabel"); el.Size = UDim2.new(1, -24, 1, -24); el.Position = UDim2.new(0, 12, 0, 12); el.BackgroundTransparency = 1
		el.Font = Enum.Font.FredokaOne; el.TextColor3 = COL_MUTED; el.TextSize = 19; el.TextWrapped = true; el.ZIndex = 54
		el.Text = "Your Potion Bag is empty!\n\nBuy Buff Potions with Gems at POTION MART\nor collect rare glowing drops around town!"
		el.Parent = emptyCard
	end
end

-- 7. RIGHT-SIDE 2 PERMANENT 9-ROBUX GAMEPASS BUTTONS (2x Cash Forever & 2x Gems Forever!)
local rightNav = Instance.new("Frame")
rightNav.Name = "RightPromoNav"; rightNav.AnchorPoint = Vector2.new(1, 0.5); rightNav.Position = UDim2.new(1, -18, 0.52, 0)
rightNav.Size = UDim2.fromOffset(162, 168); rightNav.BackgroundTransparency = 1; rightNav.ZIndex = 30; rightNav.Parent = hud
local rNavLayout = Instance.new("UIListLayout"); rNavLayout.Padding = UDim.new(0, 12); rNavLayout.Parent = rightNav

local gpModal, _, gpTitle, gpBody, setGpOpen = createBluePackModal("TycoonGamepassModal", "VIP Permanent Pass!", 440, 260)
local gpCard = Instance.new("Frame"); gpCard.Size = UDim2.new(1, -24, 1, -24); gpCard.Position = UDim2.new(0, 12, 0, 12); gpCard.BackgroundColor3 = COL_WHITE; gpCard.ZIndex = 52; gpCard.Parent = gpBody
addCorner(gpCard, 12); addStroke(gpCard, 2.5)
local gpIcon = Instance.new("ImageLabel"); gpIcon.AnchorPoint = Vector2.new(0.5, 0); gpIcon.Position = UDim2.new(0.5, 0, 0, 12); gpIcon.Size = UDim2.fromOffset(72, 72)
gpIcon.BackgroundColor3 = Color3.fromRGB(24, 30, 44); gpIcon.ScaleType = Enum.ScaleType.Fit; gpIcon.ZIndex = 53; gpIcon.Parent = gpCard
addCorner(gpIcon, 14); addStroke(gpIcon, 2.5)
local gpDesc = Instance.new("TextLabel"); gpDesc.Size = UDim2.new(1, -24, 0, 62); gpDesc.Position = UDim2.new(0, 12, 0, 92); gpDesc.BackgroundTransparency = 1
gpDesc.Font = Enum.Font.FredokaOne; gpDesc.TextColor3 = COL_DARK_TEXT; gpDesc.TextSize = 18; gpDesc.TextWrapped = true; gpDesc.ZIndex = 53; gpDesc.Parent = gpCard
local gpBuyBtn = Instance.new("TextButton"); gpBuyBtn.AnchorPoint = Vector2.new(0.5, 1); gpBuyBtn.Position = UDim2.new(0.5, 0, 1, -14); gpBuyBtn.Size = UDim2.fromOffset(230, 50)
gpBuyBtn.BackgroundColor3 = COL_LIME; gpBuyBtn.Font = Enum.Font.FredokaOne; gpBuyBtn.TextColor3 = COL_WHITE; gpBuyBtn.TextStrokeColor3 = COL_OUTLINE; gpBuyBtn.TextStrokeTransparency = 0; gpBuyBtn.TextSize = 21; gpBuyBtn.ZIndex = 53; gpBuyBtn.Parent = gpCard
addCorner(gpBuyBtn, 10); addStroke(gpBuyBtn, 2.5)

local selectedGpKey = "Cash2x"
local function openGamepassModal(key: string)
	selectedGpKey = key
	local cfg = (GameConfig.GAMEPASSES :: any)[key]
	local owned = economyState.PermBuffs[key] == true
	gpTitle.Text = cfg.Name .. "!"
	gpIcon.Image = if key == "Cash2x" then "rbxassetid://91327419684177" else "rbxassetid://112606918371001"
	gpDesc.Text = cfg.Desc
	if owned then
		gpBuyBtn.Text = "OWNED ✓ (ACTIVE)"
		gpBuyBtn.BackgroundColor3 = COL_MUTED
	else
		gpBuyBtn.Text = string.format("BUY FOR %d R$", cfg.PriceRobux)
		gpBuyBtn.BackgroundColor3 = cfg.Color
	end
	setGpOpen(true)
end
gpBuyBtn.MouseButton1Click:Connect(function()
	if not economyState.PermBuffs[selectedGpKey] then
		PurchasePermBuff:FireServer(selectedGpKey)
	end
end)

local rightBtns: { [string]: TextButton } = {}
local function makeRightPromoBtn(key: string, labelTop: string, colTop: Color3, colBot: Color3, iconId: string)
	local b = Instance.new("TextButton")
	b.Name = "Promo_" .. key; b.Size = UDim2.new(1, 0, 0, 76); b.BackgroundColor3 = colTop; b.Text = ""; b.ZIndex = 31; b.Parent = rightNav
	addCorner(b, 14); addStroke(b, 3.2)
	local g = Instance.new("UIGradient"); g.Rotation = 90; g.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, colTop), ColorSequenceKeypoint.new(1, colBot) }); g.Parent = b
	local sc = Instance.new("UIScale"); sc.Parent = b
	b.MouseEnter:Connect(function() TweenService:Create(sc, TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.06 }):Play() end)
	b.MouseLeave:Connect(function() TweenService:Create(sc, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play() end)

	local ic = Instance.new("ImageLabel"); ic.AnchorPoint = Vector2.new(0, 0.5); ic.Position = UDim2.new(0, 8, 0.5, 0); ic.Size = UDim2.fromOffset(50, 50)
	ic.BackgroundTransparency = 1; ic.Image = iconId; ic.ScaleType = Enum.ScaleType.Crop; ic.ZIndex = 32; ic.Parent = b
	addCorner(ic, 10); addStroke(ic, 2)

	local t1 = Instance.new("TextLabel"); t1.Size = UDim2.new(1, -66, 0, 26); t1.Position = UDim2.new(0, 62, 0, 8); t1.BackgroundTransparency = 1
	t1.Font = Enum.Font.FredokaOne; t1.Text = labelTop; t1.TextXAlignment = Enum.TextXAlignment.Left; t1.TextColor3 = COL_WHITE; t1.TextStrokeColor3 = COL_OUTLINE; t1.TextStrokeTransparency = 0; t1.TextSize = 18; t1.ZIndex = 32; t1.Parent = b

	local t2 = Instance.new("TextLabel"); t2.Name = "PriceTag"; t2.Size = UDim2.new(1, -68, 0, 24); t2.Position = UDim2.new(0, 62, 0, 38); t2.BackgroundColor3 = Color3.fromRGB(255, 224, 72)
	t2.Font = Enum.Font.GothamBlack; t2.Text = "9 R$ • PERM"; t2.TextColor3 = COL_OUTLINE; t2.TextSize = 12; t2.ZIndex = 32; t2.Parent = b
	addCorner(t2, 6); addStroke(t2, 1.8)

	b.MouseButton1Click:Connect(function() openGamepassModal(key) end)
	rightBtns[key] = b
end

makeRightPromoBtn("Cash2x", "2x CASH", Color3.fromRGB(118, 224, 36), Color3.fromRGB(58, 174, 36), "rbxassetid://91327419684177")
makeRightPromoBtn("Gem2x",  "2x GEMS", Color3.fromRGB(196, 76, 252), Color3.fromRGB(134, 38, 206), "rbxassetid://112606918371001")

local function refreshPermUI()
	for key, b in pairs(rightBtns) do
		local pt = b:FindFirstChild("PriceTag") :: TextLabel?
		if pt then
			if economyState.PermBuffs[key] then
				pt.Text = "OWNED ✓"
				pt.BackgroundColor3 = COL_WHITE
			else
				pt.Text = "9 R$ • PERM"
				pt.BackgroundColor3 = Color3.fromRGB(255, 220, 64)
			end
		end
	end
	if gpModal.Visible then openGamepassModal(selectedGpKey) end
end

shopToBagBtn.MouseButton1Click:Connect(function() renderPotionBag(); setBagOpen(true) end)
task.delay(0.8, function()
	local pb = sideNav:FindFirstChild("PotionsBtn")
	if pb and pb:IsA("TextButton") then
		pb.MouseButton1Click:Connect(function() renderPotionBag(); setBagOpen(not bagModal.Visible) end)
	end
end)

task.spawn(function()
	while true do
		task.wait(1)
		local any = false
		for id, rem in pairs(economyState.ActiveBuffs) do
			if rem > 1 then
				economyState.ActiveBuffs[id] = rem - 1
				any = true
			else
				economyState.ActiveBuffs[id] = nil
				any = true
			end
		end
		if any then
			renderActiveBuffs()
			if bagModal.Visible then renderPotionBag() end
		end
	end
end)

-- Wire City Shop R15 Shopkeeper ProximityPrompt ("POTION MART") to open Potion Shop!
task.spawn(function()
	local map = workspace:WaitForChild("SuburbanMap", 15)
	local env = map and map:WaitForChild("Environment", 10)
	local shop = env and env:WaitForChild("CityShop", 10)
	local counter = shop and shop:WaitForChild("ShopCounter", 10)
	local prompt = counter and counter:WaitForChild("OpenCityShopPrompt", 10)
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.Triggered:Connect(function()
			renderPotionShop()
			setPOpen(true)
		end)
	end
end)

-- Sync Listeners
CurrencyUpdated.OnClientEvent:Connect(function(data: any)
	if typeof(data) ~= "table" then return end
	if data.Cash ~= nil then economyState.Cash = data.Cash end
	if data.Gems ~= nil then economyState.Gems = data.Gems end
	if data.IncomePerSecond ~= nil then economyState.IncomePerSecond = data.IncomePerSecond end
	if data.Rebirths ~= nil then economyState.Rebirths = data.Rebirths end
	if data.IncomeMult ~= nil then economyState.IncomeMult = data.IncomeMult end
	if data.Upgrades ~= nil then economyState.Upgrades = data.Upgrades end
	if data.ActiveBuffs ~= nil then economyState.ActiveBuffs = data.ActiveBuffs; renderActiveBuffs() end
	if data.PotionBag ~= nil then economyState.PotionBag = data.PotionBag end
	if data.PermBuffs ~= nil then economyState.PermBuffs = data.PermBuffs; refreshPermUI() end

	if gemsValueLbl then gemsValueLbl.Text = "💎 " .. GameConfig.FormatGems(economyState.Gems) end
	local topBar = hud:FindFirstChild("TopBar")
	if topBar then
		local cp = topBar:FindFirstChild("CashPill"); local cl = cp and cp:FindFirstChild("ValueLabel") :: TextLabel?
		if cl then cl.Text = GameConfig.FormatCash(economyState.Cash) end
		local ip = topBar:FindFirstChild("IncomePill"); local il = ip and ip:FindFirstChild("ValueLabel") :: TextLabel?
		if il then il.Text = "+" .. GameConfig.FormatCash(economyState.IncomePerSecond) .. "/s" end
	end
	if uModal.Visible then renderUpgrades() end
	if rModal.Visible then renderRebirth() end
	if bModal.Visible then renderBuilding() end
	if pModal.Visible then renderPotionShop() end
	if bagModal.Visible then renderPotionBag() end
end)

TycoonSync.OnClientEvent:Connect(function(data: any)
	if typeof(data) ~= "table" then return end
	tycoonState.OfficeBuilt = data.OfficeBuilt == true
	tycoonState.MaxFloor = data.MaxFloor or 1
	tycoonState.TotalDesks = data.TotalDesks or 0
	tycoonState.TotalEmployees = data.TotalEmployees or 0
	tycoonState.Floors = data.Floors or {}
	if empModal.Visible then renderHireList() end
	if bModal.Visible then renderBuilding() end
end)

-- ============================================================================
-- RESPONSIVE MOBILE / TABLET AUTO-SCALE CONTROLLER
-- Scales HUD & all Modals cleanly on phones (e.g. 812x375) while keeping 1.0x on PC!
-- ============================================================================
local function applyResponsiveMobileScale()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local vp = cam.ViewportSize
	if vp.X <= 0 or vp.Y <= 0 then return end

	-- Use CoreUISafeInsets so iPhone Dynamic Island / Notch & iPad TopBar NEVER clip our HUD!
	pcall(function()
		hud.IgnoreGuiInset = false
		hud.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	end)

	local isPhone = (math.min(vp.X, vp.Y) < 600)
	local isSmall = (vp.Y < 560 or vp.X < 960)
	local smoothScale = math.clamp(math.min(vp.X / 1180, vp.Y / 680), 0.50, 1.0)
	local topScale = math.clamp(math.min(vp.X / 1060, vp.Y / 640), 0.48, 0.96)
	local modalScale = math.clamp(math.min(vp.X / 740, vp.Y / 500), 0.50, 1.0)

	-- TopBar: on Mobile Phone (not iPad) arrange as 2x2 grid at top-center; keep iPad/PC 1x4 horizontal row
	local tb = hud:FindFirstChild("TopBar")
	if tb and tb:IsA("Frame") then
		tb.AnchorPoint = Vector2.new(0.5, 0)
		tb.Position = if isSmall then UDim2.new(0.5, 0, 0, 6) else UDim2.new(0.5, 0, 0, 8)
		tb.AutomaticSize = Enum.AutomaticSize.None
		local oldList = tb:FindFirstChildOfClass("UIListLayout")
		local grid = tb:FindFirstChildOfClass("UIGridLayout")
		if isSmall then
			if oldList then oldList:Destroy() end
			if not grid then
				grid = Instance.new("UIGridLayout")
				grid.SortOrder = Enum.SortOrder.LayoutOrder
				grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
				grid.VerticalAlignment = Enum.VerticalAlignment.Top
				grid.Parent = tb
			end
			grid.CellSize = UDim2.fromOffset(168, 42)
			grid.CellPadding = UDim2.fromOffset(8, 6)
			tb.Size = UDim2.fromOffset(168 * 2 + 12, 42 * 2 + 10)
		else
			if grid then grid:Destroy() end
			if not oldList then
				local l = Instance.new("UIListLayout")
				l.FillDirection = Enum.FillDirection.Horizontal
				l.HorizontalAlignment = Enum.HorizontalAlignment.Center
				l.VerticalAlignment = Enum.VerticalAlignment.Center
				l.Padding = UDim.new(0, 10)
				l.SortOrder = Enum.SortOrder.LayoutOrder
				l.Parent = tb
			end
			tb.Size = UDim2.fromOffset(168 * 4 + 34, 48)
		end
		local tbSc = tb:FindFirstChild("ResponsiveScale") :: UIScale? or Instance.new("UIScale")
		tbSc.Name = "ResponsiveScale"; tbSc.Scale = if isSmall then math.clamp(vp.X / 1180, 0.56, 0.72) else topScale; tbSc.Parent = tb
	end

	-- SideNav: smooth height-aware scale so Bag & Settings NEVER clip off bottom on any aspect ratio!
	local sn = hud:FindFirstChild("SideNav")
	if sn and sn:IsA("Frame") then
		sn.AnchorPoint = Vector2.new(0, 0.5)
		sn.Position = if isSmall then UDim2.new(0, 10, 0.48, 0) else UDim2.new(0, 16, 0.54, 0)
		local snSc = sn:FindFirstChild("ResponsiveScale") :: UIScale? or Instance.new("UIScale")
		snSc.Name = "ResponsiveScale"; snSc.Scale = if isSmall then math.min(smoothScale, 0.56) else smoothScale; snSc.Parent = sn
	end

	-- RightPromoNav: on Mobile Phone (not iPad) shift slightly up below Playtime/Quests/Visit
	local rn = hud:FindFirstChild("RightPromoNav")
	if rn and rn:IsA("Frame") then
		rn.Visible = true
		rn.AnchorPoint = Vector2.new(1, 0.5)
		rn.Position = if isPhone then UDim2.new(1, -10, 0.45, 0) elseif isSmall then UDim2.new(1, -10, 0.36, 0) else UDim2.new(1, -14, 0.48, 0)
		local rnSc = rn:FindFirstChild("ResponsiveScale") :: UIScale? or Instance.new("UIScale")
		rnSc.Name = "ResponsiveScale"; rnSc.Scale = if isSmall then math.min(smoothScale, 0.58) else smoothScale; rnSc.Parent = rn
	end

	-- SprintButton: align vertically DEAD-CENTER with TouchGui JumpButton on mobile/tablet!
	local sb = hud:FindFirstChild("SprintButton")
	if sb and sb:IsA("TextButton") then
		local isTouch = game:GetService("UserInputService").TouchEnabled or isSmall
		if isTouch then
			sb.Size = UDim2.fromOffset(92, 40)
			if string.find(sb.Text, "[Shift]", 1, true) then
				sb.Text = string.gsub(sb.Text, "%s*%[Shift%]", "")
			end
			sb.AnchorPoint = Vector2.new(0.5, 1)
			sb.Position = UDim2.new(0.5, 0, 1, -18)
		else
			sb.AnchorPoint = Vector2.new(1, 1)
			sb.Position = UDim2.new(1, -20, 1, -20)
			sb.Size = UDim2.fromOffset(116, 46)
		end
	end

	-- ActiveBuffsBar & ToastBanner
	for _, name in ipairs({ "ActiveBuffsBar", "ToastBanner" }) do
		local fr = hud:FindFirstChild(name)
		if fr and fr:IsA("GuiObject") then
			local sc = fr:FindFirstChild("ResponsiveScale") :: UIScale? or Instance.new("UIScale")
			sc.Name = "ResponsiveScale"; sc.Scale = smoothScale; sc.Parent = fr
		end
	end
	local ab = hud:FindFirstChild("ActiveBuffsBar")
	if ab and ab:IsA("Frame") then
		ab.Position = if isSmall then UDim2.new(0, 10, 0, 56) else UDim2.new(0, 18, 1, -18)
		ab.AnchorPoint = if isSmall then Vector2.new(0, 0) else Vector2.new(0, 1)
	end

	-- Scale all Modals to fit comfortably inside every screen
	for _, m in ipairs(allModals) do
		local sc = m:FindFirstChild("ResponsiveScale") :: UIScale? or Instance.new("UIScale")
		sc.Name = "ResponsiveScale"; sc.Scale = modalScale; sc.Parent = m
	end
end

task.defer(applyResponsiveMobileScale)
task.delay(0.8, applyResponsiveMobileScale)
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(applyResponsiveMobileScale)
end

task.delay(1.8, applyResponsiveMobileScale)
