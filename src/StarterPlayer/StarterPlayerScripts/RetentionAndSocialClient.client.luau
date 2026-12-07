--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local lp = Players.LocalPlayer
local pg = lp:WaitForChild("PlayerGui")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local RetentionSync = Remotes:WaitForChild("RetentionSync") :: RemoteEvent
local RetentionAction = Remotes:WaitForChild("RetentionAction") :: RemoteEvent

local hud = pg:WaitForChild("RollingSimulatorHUD") :: ScreenGui

local COL_CREAM = Color3.fromRGB(252, 248, 240)
local COL_CREAM_BOT = Color3.fromRGB(242, 234, 218)
local COL_OUTLINE = Color3.fromRGB(74, 62, 50)
local COL_DARK = Color3.fromRGB(58, 46, 36)
local COL_LIME = Color3.fromRGB(118, 224, 36)
local COL_GOLD = Color3.fromRGB(248, 192, 42)
local COL_PURPLE = Color3.fromRGB(168, 76, 238)
local COL_BLUE = Color3.fromRGB(52, 152, 232)
local COL_RED = Color3.fromRGB(244, 62, 108)
local COL_MUTED = Color3.fromRGB(178, 184, 192)

local function addCorner(p: GuiObject, r: number) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r); c.Parent = p end
local function addStroke(p: GuiObject, t: number) local s = Instance.new("UIStroke"); s.Color = COL_OUTLINE; s.Thickness = t; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = p end
local function addGrad(p: GuiObject) local g = Instance.new("UIGradient"); g.Rotation = 90; g.Color = ColorSequence.new(Color3.fromRGB(255, 253, 248), COL_CREAM_BOT); g.Parent = p end
local function addPad(p: GuiObject, top: number, bot: number, l: number, r: number)
	local pad = Instance.new("UIPadding"); pad.PaddingTop = UDim.new(0, top); pad.PaddingBottom = UDim.new(0, bot); pad.PaddingLeft = UDim.new(0, l); pad.PaddingRight = UDim.new(0, r); pad.Parent = p
end

local PLAYTIME_CFG = {
	{ Id = 1, Secs = 120,  Label = "2 Min",   Desc = "30s Cash Boost" },
	{ Id = 2, Secs = 300,  Label = "5 Min",   Desc = "+15 Gems" },
	{ Id = 3, Secs = 600,  Label = "10 Min",  Desc = "1x Speed Potion" },
	{ Id = 4, Secs = 900,  Label = "15 Min",  Desc = "+40 Gems" },
	{ Id = 5, Secs = 1500, Label = "25 Min",  Desc = "1x 2x Cash Potion" },
	{ Id = 6, Secs = 2400, Label = "40 Min",  Desc = "+100 Gems" },
	{ Id = 7, Secs = 3600, Label = "1 Hour",  Desc = "1x 2x Gem Potion" },
	{ Id = 8, Secs = 5400, Label = "1.5 Hr",  Desc = "+250 Gems" },
	{ Id = 9, Secs = 7200, Label = "2 Hours", Desc = "1x Mega Elixir!" },
}
local DAILY_CFG = {
	{ Day = 1, Desc = "$5,000 Cash" },
	{ Day = 2, Desc = "+25 Gems" },
	{ Day = 3, Desc = "Speed Potion" },
	{ Day = 4, Desc = "+60 Gems" },
	{ Day = 5, Desc = "2x Cash Potion" },
	{ Day = 6, Desc = "+120 Gems" },
	{ Day = 7, Desc = "+250 Gems!" },
}
local QUESTS_CFG = {
	{ Id = "D_Floors3",   Tab = "Daily",   Title = "Build 3 Floors",         Goal = 3,   Reward = "+25 Gems" },
	{ Id = "D_Hire3",     Tab = "Daily",   Title = "Hire 3 Employees",       Goal = 3,   Reward = "+20 Gems" },
	{ Id = "D_Pickups3",  Tab = "Daily",   Title = "Collect 3 World Drops",  Goal = 3,   Reward = "+30 Gems" },
	{ Id = "W_Floors15",  Tab = "Weekly",  Title = "Reach Floor 15",         Goal = 15,  Reward = "+100 Gems" },
	{ Id = "W_Upgrades5", Tab = "Weekly",  Title = "Buy 5 Upgrades",         Goal = 5,   Reward = "+80 Gems" },
	{ Id = "W_Rebirth2",  Tab = "Weekly",  Title = "Complete 2 Rebirths",    Goal = 2,   Reward = "+120 Gems" },
	{ Id = "M_Floors50",  Tab = "Monthly", Title = "Reach Floor 50",         Goal = 50,  Reward = "+350 Gems" },
	{ Id = "M_Floors100", Tab = "Monthly", Title = "Reach Floor 100 (CEO!)", Goal = 100, Reward = "+800 Gems" },
	{ Id = "M_Rebirth10", Tab = "Monthly", Title = "Complete 10 Rebirths",   Goal = 10,  Reward = "+500 Gems" },
}

local state: any = { SessionSecs = 0, ClaimedPlaytime = {}, CanClaimDaily = false, DailyDay = 1, Quests = {}, OfflineCash = 0 }
local localSyncTime = os.clock()
local activeQuestTab = "Daily"
local didAutoOpenPlaytime = false

local function getSessionSecs(): number
	return (state.SessionSecs or 0) + math.floor(os.clock() - localSyncTime)
end

-- Top-Right Dock: Daily | Quests | Visit
local dock = Instance.new("Frame")
dock.Name = "RetentionDock"; dock.AnchorPoint = Vector2.new(1, 0); dock.Position = UDim2.new(1, -16, 0, 64)
dock.Size = UDim2.fromOffset(276, 42); dock.BackgroundTransparency = 1; dock.ZIndex = 20; dock.Parent = hud
local dLay = Instance.new("UIListLayout"); dLay.FillDirection = Enum.FillDirection.Horizontal; dLay.Padding = UDim.new(0, 8); dLay.HorizontalAlignment = Enum.HorizontalAlignment.Right; dLay.Parent = dock

local function makeDockBtn(text: string, bgCol: Color3): (TextButton, Frame)
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(86, 38); b.BackgroundColor3 = bgCol; b.Font = Enum.Font.FredokaOne; b.Text = text
	b.TextColor3 = Color3.new(1, 1, 1); b.TextStrokeColor3 = COL_OUTLINE; b.TextStrokeTransparency = 0.2; b.TextSize = 16; b.ZIndex = 21; b.Parent = dock
	addCorner(b, 12); addStroke(b, 2.6)
	local dot = Instance.new("Frame"); dot.Name = "AlertDot"; dot.AnchorPoint = Vector2.new(1, 0); dot.Position = UDim2.new(1, 3, 0, -3)
	dot.Size = UDim2.fromOffset(14, 14); dot.BackgroundColor3 = COL_RED; dot.Visible = false; dot.ZIndex = 22; dot.Parent = b
	addCorner(dot, 99); addStroke(dot, 2)
	return b, dot
end

local dailyBtn, dailyDot = makeDockBtn("Daily", COL_GOLD); dailyBtn.Visible = false
local questsBtn, questsDot = makeDockBtn("Quests", COL_PURPLE)
local visitBtn, _ = makeDockBtn("Visit", COL_BLUE)

-- NEW: Dedicated PLAYTIME ("สะสมเวลา") Button on the RIGHT side near the Gamepass buttons!
local playtimeSide = Instance.new("Frame")
playtimeSide.Name = "PlaytimeSideBtn"; playtimeSide.AnchorPoint = Vector2.new(1, 0); playtimeSide.Position = UDim2.new(1, -16, 0, 112)
playtimeSide.Size = UDim2.fromOffset(148, 56); playtimeSide.BackgroundColor3 = COL_CREAM; playtimeSide.ZIndex = 21; playtimeSide.Parent = hud
addCorner(playtimeSide, 14); addStroke(playtimeSide, 3.0); addGrad(playtimeSide)

local ptBtn = Instance.new("TextButton")
ptBtn.Size = UDim2.fromScale(1, 1); ptBtn.BackgroundTransparency = 1; ptBtn.Text = ""; ptBtn.ZIndex = 22; ptBtn.Parent = playtimeSide

local ptIcon = Instance.new("Frame"); ptIcon.AnchorPoint = Vector2.new(0, 0.5); ptIcon.Position = UDim2.new(0, 8, 0.5, 0); ptIcon.Size = UDim2.fromOffset(38, 38); ptIcon.BackgroundColor3 = COL_GOLD; ptIcon.ZIndex = 22; ptIcon.Parent = playtimeSide
addCorner(ptIcon, 99); addStroke(ptIcon, 2.2)
local ptGlyph = Instance.new("TextLabel"); ptGlyph.Size = UDim2.fromScale(1, 1); ptGlyph.BackgroundTransparency = 1; ptGlyph.Font = Enum.Font.FredokaOne; ptGlyph.Text = "⏱"; ptGlyph.TextSize = 20; ptGlyph.ZIndex = 23; ptGlyph.Parent = ptIcon

local ptTitle = Instance.new("TextLabel"); ptTitle.Position = UDim2.new(0, 52, 0, 6); ptTitle.Size = UDim2.new(1, -58, 0, 22); ptTitle.BackgroundTransparency = 1; ptTitle.Font = Enum.Font.FredokaOne; ptTitle.TextXAlignment = Enum.TextXAlignment.Left; ptTitle.TextColor3 = COL_DARK; ptTitle.TextSize = 16; ptTitle.Text = "Playtime"; ptTitle.ZIndex = 22; ptTitle.Parent = playtimeSide
local ptTimerLbl = Instance.new("TextLabel"); ptTimerLbl.Position = UDim2.new(0, 52, 0, 28); ptTimerLbl.Size = UDim2.new(1, -58, 0, 20); ptTimerLbl.BackgroundTransparency = 1; ptTimerLbl.Font = Enum.Font.GothamBlack; ptTimerLbl.TextXAlignment = Enum.TextXAlignment.Left; ptTimerLbl.TextColor3 = Color3.fromRGB(36, 142, 68); ptTimerLbl.TextSize = 14; ptTimerLbl.Text = "00:00"; ptTimerLbl.ZIndex = 22; ptTimerLbl.Parent = playtimeSide

local ptDot = Instance.new("Frame"); ptDot.AnchorPoint = Vector2.new(1, 0); ptDot.Position = UDim2.new(1, 4, 0, -4); ptDot.Size = UDim2.fromOffset(16, 16); ptDot.BackgroundColor3 = COL_RED; ptDot.Visible = false; ptDot.ZIndex = 24; ptDot.Parent = playtimeSide
addCorner(ptDot, 99); addStroke(ptDot, 2)

local modals: { Frame } = {}
local function makeModal(name: string, titleText: string, w: number, h: number)
	local wrap = Instance.new("Frame")
	wrap.Name = name; wrap.AnchorPoint = Vector2.new(0.5, 0.5); wrap.Position = UDim2.fromScale(0.5, 0.5)
	wrap.Size = UDim2.fromOffset(w, h + 55); wrap.BackgroundTransparency = 1; wrap.Visible = false; wrap.ZIndex = 60; wrap.Parent = hud
	table.insert(modals, wrap)

	local hdr = Instance.new("Frame"); hdr.Size = UDim2.new(1, 0, 0, 48); hdr.BackgroundColor3 = COL_CREAM; hdr.ZIndex = 61; hdr.Parent = wrap
	addCorner(hdr, 12); addStroke(hdr, 3.2); addGrad(hdr)
	local ttl = Instance.new("TextLabel"); ttl.Size = UDim2.new(1, -60, 1, 0); ttl.Position = UDim2.new(0, 16, 0, 0); ttl.BackgroundTransparency = 1
	ttl.Font = Enum.Font.FredokaOne; ttl.Text = titleText; ttl.TextXAlignment = Enum.TextXAlignment.Left; ttl.TextColor3 = COL_DARK; ttl.TextSize = 24; ttl.ZIndex = 62; ttl.Parent = hdr
	local cls = Instance.new("TextButton"); cls.AnchorPoint = Vector2.new(1, 0.5); cls.Position = UDim2.new(1, -8, 0.5, 0); cls.Size = UDim2.fromOffset(34, 34)
	cls.BackgroundColor3 = COL_RED; cls.Font = Enum.Font.FredokaOne; cls.Text = "X"; cls.TextColor3 = Color3.new(1, 1, 1); cls.TextSize = 20; cls.ZIndex = 63; cls.Parent = hdr
	addCorner(cls, 8); addStroke(cls, 2.4)

	local body = Instance.new("Frame"); body.Size = UDim2.new(1, 0, 0, h); body.Position = UDim2.new(0, 0, 0, 55); body.BackgroundColor3 = COL_CREAM; body.ZIndex = 61; body.Parent = wrap
	addCorner(body, 12); addStroke(body, 3.2); addGrad(body)

	cls.MouseButton1Click:Connect(function() wrap.Visible = false end)
	return wrap, body
end

local function openOnly(target: Frame)
	for _, m in ipairs(modals) do m.Visible = (m == target) end
end

-- 1. DEDICATED PLAYTIME GIFTS MODAL (3x2 Square Grid with Reward Icons!)
local PLAYTIME_ICONS = {
	[1] = "rbxassetid://91327419684177",  -- Cash Boost
	[2] = "rbxassetid://112606918371001", -- +15 Gems
	[3] = "rbxassetid://135834504829911", -- Speed Potion
	[4] = "rbxassetid://112606918371001", -- +40 Gems
	[5] = "rbxassetid://139912431565606", -- 2x Cash Potion
	[6] = "rbxassetid://112606918371001", -- +100 Gems
	[7] = "rbxassetid://76823057353676",  -- 2x Gem Potion
	[8] = "rbxassetid://112606918371001", -- +250 Gems
	[9] = "rbxassetid://139779355619544", -- Mega Elixir!
}
local ptModal, ptBody = makeModal("RetentionPlaytimeModal", "Playtime Rewards!", 560, 400)
local ptHeaderBar = Instance.new("TextLabel"); ptHeaderBar.Size = UDim2.new(1, -24, 0, 30); ptHeaderBar.Position = UDim2.new(0, 12, 0, 8); ptHeaderBar.BackgroundTransparency = 1; ptHeaderBar.Font = Enum.Font.FredokaOne; ptHeaderBar.TextColor3 = COL_DARK; ptHeaderBar.TextSize = 18; ptHeaderBar.Text = "Session Playtime: 00:00"; ptHeaderBar.ZIndex = 62; ptHeaderBar.Parent = ptBody
local pScroll = Instance.new("ScrollingFrame"); pScroll.Size = UDim2.new(1, -16, 1, -46); pScroll.Position = UDim2.new(0, 8, 0, 40); pScroll.BackgroundTransparency = 1; pScroll.BorderSizePixel = 0; pScroll.ScrollBarThickness = 6; pScroll.ClipsDescendants = true; pScroll.ZIndex = 62; pScroll.Parent = ptBody
addPad(pScroll, 8, 12, 8, 8)
local pGrid = Instance.new("UIGridLayout")
pGrid.CellSize = UDim2.fromOffset(156, 156)
pGrid.CellPadding = UDim2.fromOffset(14, 14)
pGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
pGrid.SortOrder = Enum.SortOrder.LayoutOrder
pGrid.Parent = pScroll

local function renderPlaytime()
	for _, c in ipairs(pScroll:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
	local secs = getSessionSecs()
	ptHeaderBar.Text = string.format("Session Playtime: %02d:%02d", math.floor(secs / 60), secs % 60)
	for i, g in ipairs(PLAYTIME_CFG) do
		local claimed = state.ClaimedPlaytime and state.ClaimedPlaytime[g.Id] == true
		local ready = (not claimed) and (secs >= g.Secs)
		local rem = math.max(0, g.Secs - secs)

		local card = Instance.new("Frame")
		card.LayoutOrder = i
		card.BackgroundColor3 = if ready then Color3.fromRGB(242, 255, 232) elseif claimed then Color3.fromRGB(238, 236, 230) else Color3.new(1, 1, 1)
		card.ZIndex = 63; card.Parent = pScroll
		addCorner(card, 14); addStroke(card, 2.6)

		-- Top time badge
		local topLbl = Instance.new("TextLabel")
		topLbl.Size = UDim2.new(1, -12, 0, 22); topLbl.Position = UDim2.new(0, 6, 0, 6); topLbl.BackgroundTransparency = 1
		topLbl.Font = Enum.Font.FredokaOne; topLbl.TextColor3 = COL_DARK; topLbl.TextSize = 15; topLbl.Text = g.Label; topLbl.ZIndex = 64; topLbl.Parent = card

		-- Center Reward Icon
		local ico = Instance.new("ImageLabel")
		ico.AnchorPoint = Vector2.new(0.5, 0); ico.Position = UDim2.new(0.5, 0, 0, 28); ico.Size = UDim2.fromOffset(60, 60)
		ico.BackgroundTransparency = 1; ico.Image = PLAYTIME_ICONS[g.Id] or "rbxassetid://91327419684177"; ico.ScaleType = Enum.ScaleType.Fit; ico.ZIndex = 64; ico.Parent = card
		addCorner(ico, 10)

		-- Reward Description
		local desc = Instance.new("TextLabel")
		desc.Size = UDim2.new(1, -12, 0, 20); desc.Position = UDim2.new(0, 6, 0, 92); desc.BackgroundTransparency = 1
		desc.Font = Enum.Font.GothamBold; desc.TextColor3 = COL_DARK; desc.TextSize = 12; desc.Text = g.Desc; desc.TextTruncate = Enum.TextTruncate.AtEnd; desc.ZIndex = 64; desc.Parent = card

		-- Bottom Claim / Timer Button
		local b = Instance.new("TextButton")
		b.AnchorPoint = Vector2.new(0.5, 1); b.Position = UDim2.new(0.5, 0, 1, -8); b.Size = UDim2.new(1, -18, 0, 32)
		b.BackgroundColor3 = if ready then COL_LIME elseif claimed then COL_MUTED else COL_GOLD
		b.Font = Enum.Font.FredokaOne; b.Text = if claimed then "DONE" elseif ready then "CLAIM!" else string.format("%d:%02d", math.floor(rem / 60), rem % 60)
		b.TextColor3 = Color3.new(1, 1, 1); b.TextSize = 15; b.ZIndex = 65; b.Parent = card
		addCorner(b, 9); addStroke(b, 2.0)
		b.MouseButton1Click:Connect(function() if ready then RetentionAction:FireServer("ClaimPlaytime", g.Id) end end)
	end
	local rows = math.ceil(#PLAYTIME_CFG / 3)
	pScroll.CanvasSize = UDim2.new(0, 0, 0, rows * 170 + 20)
end

-- 2. DAILY 7-DAY REWARDS MODAL
local dailyModal, dailyBody = makeModal("RetentionGiftsModal", "7-Day Daily Rewards!", 560, 360)
local gScroll = Instance.new("ScrollingFrame"); gScroll.Size = UDim2.new(1, -16, 1, -16); gScroll.Position = UDim2.new(0, 8, 0, 8); gScroll.BackgroundTransparency = 1; gScroll.BorderSizePixel = 0; gScroll.ScrollBarThickness = 6; gScroll.ClipsDescendants = true; gScroll.ZIndex = 62; gScroll.Parent = dailyBody
addPad(gScroll, 8, 10, 6, 12)
local gLay = Instance.new("UIListLayout"); gLay.Padding = UDim.new(0, 8); gLay.HorizontalAlignment = Enum.HorizontalAlignment.Center; gLay.Parent = gScroll

local function renderDaily()
	for _, c in ipairs(gScroll:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
	local curDay = state.DailyDay or 1
	for _, d in ipairs(DAILY_CFG) do
		local isToday = (d.Day == curDay)
		local isPast = (d.Day < curDay)
		local canClaim = isToday and state.CanClaimDaily == true
		local row = Instance.new("Frame"); row.Size = UDim2.new(1, -8, 0, 58); row.BackgroundColor3 = if isToday then Color3.fromRGB(255, 246, 214) else Color3.new(1, 1, 1); row.ZIndex = 63; row.Parent = gScroll
		addCorner(row, 10); addStroke(row, 2.2)
		local l = Instance.new("TextLabel"); l.Size = UDim2.new(1, -150, 1, 0); l.Position = UDim2.new(0, 14, 0, 0); l.BackgroundTransparency = 1; l.Font = Enum.Font.FredokaOne; l.TextXAlignment = Enum.TextXAlignment.Left; l.TextColor3 = COL_DARK; l.TextSize = 18; l.Text = string.format("Day %d: %s", d.Day, d.Desc); l.ZIndex = 64; l.Parent = row
		local b = Instance.new("TextButton"); b.AnchorPoint = Vector2.new(1, 0.5); b.Position = UDim2.new(1, -10, 0.5, 0); b.Size = UDim2.fromOffset(124, 36); b.BackgroundColor3 = if canClaim then COL_LIME else COL_MUTED; b.Font = Enum.Font.FredokaOne; b.Text = if canClaim then "CLAIM!" elseif isPast or (isToday and not state.CanClaimDaily) then "CLAIMED" else "LOCKED"; b.TextColor3 = Color3.new(1, 1, 1); b.TextSize = 15; b.ZIndex = 64; b.Parent = row
		addCorner(b, 9); addStroke(b, 2.2)
		b.MouseButton1Click:Connect(function() if canClaim then RetentionAction:FireServer("ClaimDaily") end end)
	end
	gScroll.CanvasSize = UDim2.new(0, 0, 0, #DAILY_CFG * 66 + 20)
end

-- 3. 3-TAB QUESTS MODAL (Daily | Weekly | Monthly)
local questsModal, questsBody = makeModal("RetentionQuestsModal", "Quests!", 560, 380)
local tabBar = Instance.new("Frame"); tabBar.Size = UDim2.new(1, -24, 0, 40); tabBar.Position = UDim2.new(0, 12, 0, 10); tabBar.BackgroundTransparency = 1; tabBar.ZIndex = 62; tabBar.Parent = questsBody
local tabLay = Instance.new("UIListLayout"); tabLay.FillDirection = Enum.FillDirection.Horizontal; tabLay.Padding = UDim.new(0, 8); tabLay.HorizontalAlignment = Enum.HorizontalAlignment.Center; tabLay.Parent = tabBar

local tabBtns: { [string]: TextButton } = {}
local qScroll = Instance.new("ScrollingFrame"); qScroll.Size = UDim2.new(1, -16, 1, -60); qScroll.Position = UDim2.new(0, 8, 0, 54); qScroll.BackgroundTransparency = 1; qScroll.BorderSizePixel = 0; qScroll.ScrollBarThickness = 6; qScroll.ClipsDescendants = true; qScroll.ZIndex = 62; qScroll.Parent = questsBody
addPad(qScroll, 6, 10, 6, 12)
local qLay = Instance.new("UIListLayout"); qLay.Padding = UDim.new(0, 8); qLay.HorizontalAlignment = Enum.HorizontalAlignment.Center; qLay.Parent = qScroll

local function renderQuests()
	for tName, btn in pairs(tabBtns) do
		btn.BackgroundColor3 = if tName == activeQuestTab then COL_PURPLE else Color3.new(1, 1, 1)
		btn.TextColor3 = if tName == activeQuestTab then Color3.new(1, 1, 1) else COL_DARK
	end
	for _, c in ipairs(qScroll:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
	local count = 0
	for _, q in ipairs(QUESTS_CFG) do
		if q.Tab == activeQuestTab then
			count += 1
			local prog = state.Quests and state.Quests[q.Id] or { Current = 0, Claimed = false }
			local cur = math.min(prog.Current or 0, q.Goal)
			local ready = (not prog.Claimed) and (cur >= q.Goal)
			local row = Instance.new("Frame"); row.Size = UDim2.new(1, -8, 0, 70); row.BackgroundColor3 = Color3.new(1, 1, 1); row.ZIndex = 63; row.Parent = qScroll
			addCorner(row, 10); addStroke(row, 2.2)
			local l = Instance.new("TextLabel"); l.Size = UDim2.new(1, -150, 0, 28); l.Position = UDim2.new(0, 14, 0, 8); l.BackgroundTransparency = 1; l.Font = Enum.Font.FredokaOne; l.TextXAlignment = Enum.TextXAlignment.Left; l.TextColor3 = COL_DARK; l.TextSize = 18; l.Text = string.format("%s (%d/%d)", q.Title, cur, q.Goal); l.ZIndex = 64; l.Parent = row
			local r = Instance.new("TextLabel"); r.Size = UDim2.new(1, -150, 0, 22); r.Position = UDim2.new(0, 14, 0, 38); r.BackgroundTransparency = 1; r.Font = Enum.Font.GothamBold; r.TextXAlignment = Enum.TextXAlignment.Left; r.TextColor3 = COL_PURPLE; r.TextSize = 14; r.Text = "Reward: " .. q.Reward; r.ZIndex = 64; r.Parent = row
			local b = Instance.new("TextButton"); b.AnchorPoint = Vector2.new(1, 0.5); b.Position = UDim2.new(1, -10, 0.5, 0); b.Size = UDim2.fromOffset(124, 40); b.BackgroundColor3 = if ready then COL_LIME else COL_MUTED; b.Font = Enum.Font.FredokaOne; b.Text = if prog.Claimed then "DONE" elseif ready then "CLAIM!" else "IN PROGRESS"; b.TextColor3 = Color3.new(1, 1, 1); b.TextSize = 15; b.ZIndex = 64; b.Parent = row
			addCorner(b, 9); addStroke(b, 2.2)
			b.MouseButton1Click:Connect(function() if ready then RetentionAction:FireServer("ClaimQuest", q.Id) end end)
		end
	end
	qScroll.CanvasSize = UDim2.new(0, 0, 0, count * 78 + 20)
end

for _, tName in ipairs({ "Daily", "Weekly", "Monthly" }) do
	local tb = Instance.new("TextButton")
	tb.Size = UDim2.fromOffset(166, 36); tb.Font = Enum.Font.FredokaOne; tb.Text = tName; tb.TextSize = 17; tb.ZIndex = 63; tb.Parent = tabBar
	addCorner(tb, 10); addStroke(tb, 2.2)
	tabBtns[tName] = tb
	tb.MouseButton1Click:Connect(function() activeQuestTab = tName; renderQuests() end)
end

-- 4. VISIT MODAL
local visitModal, visitBody = makeModal("RetentionVisitModal", "Visit Player's Tower!", 480, 320)
local vScroll = Instance.new("ScrollingFrame"); vScroll.Size = UDim2.new(1, -16, 1, -16); vScroll.Position = UDim2.new(0, 8, 0, 8); vScroll.BackgroundTransparency = 1; vScroll.BorderSizePixel = 0; vScroll.ScrollBarThickness = 6; vScroll.ClipsDescendants = true; vScroll.ZIndex = 62; vScroll.Parent = visitBody
addPad(vScroll, 8, 10, 6, 12)
local vLay = Instance.new("UIListLayout"); vLay.Padding = UDim.new(0, 8); vLay.HorizontalAlignment = Enum.HorizontalAlignment.Center; vLay.Parent = vScroll

local function renderVisit()
	for _, c in ipairs(vScroll:GetChildren()) do if c:IsA("Frame") then c:Destroy() end end
	local plrs = Players:GetPlayers()
	for _, p in ipairs(plrs) do
		local row = Instance.new("Frame"); row.Size = UDim2.new(1, -8, 0, 56); row.BackgroundColor3 = Color3.new(1, 1, 1); row.ZIndex = 63; row.Parent = vScroll
		addCorner(row, 10); addStroke(row, 2.2)
		local l = Instance.new("TextLabel"); l.Size = UDim2.new(1, -140, 1, 0); l.Position = UDim2.new(0, 14, 0, 0); l.BackgroundTransparency = 1; l.Font = Enum.Font.FredokaOne; l.TextXAlignment = Enum.TextXAlignment.Left; l.TextColor3 = COL_DARK; l.TextSize = 18; l.Text = p.Name .. (if p == lp then " (You)" else ""); l.ZIndex = 64; l.Parent = row
		local b = Instance.new("TextButton"); b.AnchorPoint = Vector2.new(1, 0.5); b.Position = UDim2.new(1, -10, 0.5, 0); b.Size = UDim2.fromOffset(110, 36); b.BackgroundColor3 = COL_BLUE; b.Font = Enum.Font.FredokaOne; b.Text = "VISIT"; b.TextColor3 = Color3.new(1, 1, 1); b.TextSize = 16; b.ZIndex = 64; b.Parent = row
		addCorner(b, 8); addStroke(b, 2.2)
		b.MouseButton1Click:Connect(function() RetentionAction:FireServer("VisitTower", p.UserId); visitModal.Visible = false end)
	end
	vScroll.CanvasSize = UDim2.new(0, 0, 0, #plrs * 64 + 20)
end

-- 5. OFFLINE EARNINGS MODAL
local offModal, offBody = makeModal("OfflineEarningsModal", "Welcome Back!", 440, 210)
local offTxt = Instance.new("TextLabel"); offTxt.Size = UDim2.new(1, -24, 0, 110); offTxt.Position = UDim2.new(0, 12, 0, 12); offTxt.BackgroundTransparency = 1; offTxt.Font = Enum.Font.FredokaOne; offTxt.TextColor3 = COL_DARK; offTxt.TextSize = 22; offTxt.TextWrapped = true; offTxt.ZIndex = 62; offTxt.Parent = offBody
local offBtn = Instance.new("TextButton"); offBtn.AnchorPoint = Vector2.new(0.5, 1); offBtn.Position = UDim2.new(0.5, 0, 1, -16); offBtn.Size = UDim2.fromOffset(200, 48); offBtn.BackgroundColor3 = COL_LIME; offBtn.Font = Enum.Font.FredokaOne; offBtn.Text = "CLAIM!"; offBtn.TextColor3 = Color3.new(1, 1, 1); offBtn.TextSize = 22; offBtn.ZIndex = 63; offBtn.Parent = offBody
addCorner(offBtn, 10); addStroke(offBtn, 2.5)
offBtn.MouseButton1Click:Connect(function() RetentionAction:FireServer("ClaimOffline"); offModal.Visible = false end)

local function updateLiveTimers()
	local secs = getSessionSecs()
	ptTimerLbl.Text = string.format("%02d:%02d", math.floor(secs / 60), secs % 60)

	local hasPt = false
	for _, g in ipairs(PLAYTIME_CFG) do
		if (not (state.ClaimedPlaytime and state.ClaimedPlaytime[g.Id])) and secs >= g.Secs then hasPt = true break end
	end
	ptDot.Visible = hasPt
	dailyDot.Visible = (state.CanClaimDaily == true)

	local hasQuest = false
	for _, q in ipairs(QUESTS_CFG) do
		local p = state.Quests and state.Quests[q.Id]
		if p and (not p.Claimed) and (p.Current or 0) >= q.Goal then hasQuest = true break end
	end
	questsDot.Visible = hasQuest
end

ptBtn.MouseButton1Click:Connect(function() openOnly(ptModal); renderPlaytime() end)
dailyBtn.MouseButton1Click:Connect(function() openOnly(dailyModal); renderDaily() end)
questsBtn.MouseButton1Click:Connect(function() openOnly(questsModal); renderQuests() end)
visitBtn.MouseButton1Click:Connect(function() openOnly(visitModal); renderVisit() end)

RetentionSync.OnClientEvent:Connect(function(newState)
	if type(newState) ~= "table" then return end
	state = newState
	localSyncTime = os.clock()
	updateLiveTimers()
	if ptModal.Visible then renderPlaytime() end
	if dailyModal.Visible then renderDaily() end
	if questsModal.Visible then renderQuests() end
	if (state.OfflineCash or 0) > 0 then
		offTxt.Text = "While you were away, your office earned:\n+" .. GameConfig.FormatCash(state.OfflineCash)
		openOnly(offModal)
	elseif not didAutoOpenPlaytime then
		didAutoOpenPlaytime = true
		openOnly(ptModal)
		renderPlaytime()
	end
end)

task.spawn(function()
	while true do
		task.wait(1)
		updateLiveTimers()
		if ptModal.Visible then renderPlaytime() end
	end
end)

-- Responsive Mobile Scaling
local function applyMobileScale()
	local cam = workspace.CurrentCamera
	if not cam then return end
	local vp = cam.ViewportSize
	local isPhone = (math.min(vp.X, vp.Y) < 600)
	local isSmall = (vp.Y < 560 or vp.X < 960)
	local dSc = dock:FindFirstChild("ResponsiveScale") :: UIScale? or Instance.new("UIScale")
	dSc.Name = "ResponsiveScale"; dSc.Scale = if isSmall then 0.72 else 1.0; dSc.Parent = dock
	dock.Position = if isPhone then UDim2.new(1, -10, 0.14, 0) elseif isSmall then UDim2.new(1, -10, 0, 6) else UDim2.new(1, -16, 0, 64)

	local pSc = playtimeSide:FindFirstChild("ResponsiveScale") :: UIScale? or Instance.new("UIScale")
	pSc.Name = "ResponsiveScale"; pSc.Scale = if isSmall then 0.58 else 1.0; pSc.Parent = playtimeSide
	playtimeSide.AnchorPoint = Vector2.new(1, 0); playtimeSide.Position = if isPhone then UDim2.new(1, -154, 0.13, 0) elseif isSmall then UDim2.new(1, -154, 0, 4) else UDim2.new(1, -16, 0, 112)

	for _, m in ipairs(modals) do
		local sc = m:FindFirstChild("ResponsiveScale") :: UIScale? or Instance.new("UIScale")
		sc.Name = "ResponsiveScale"; sc.Scale = if isSmall then math.clamp(math.min(vp.X / 760, vp.Y / 500), 0.52, 0.88) else 1.0; sc.Parent = m
	end
end
task.defer(applyMobileScale)
if workspace.CurrentCamera then workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(applyMobileScale) end
