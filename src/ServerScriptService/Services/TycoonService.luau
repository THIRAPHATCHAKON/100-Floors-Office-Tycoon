--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local GameConfig = require(Shared:WaitForChild("GameConfig"))
local FloorConfig = require(Shared:WaitForChild("FloorConfig"))
local RarityConfig = require(Shared:WaitForChild("RarityConfig"))
local EmployeeDatabase = require(Shared:WaitForChild("EmployeeDatabase"))
local EmployeeRigBuilder = require(Shared:WaitForChild("EmployeeRigBuilder"))

local CurrencyService = require(script.Parent:WaitForChild("CurrencyService"))
local PlotService = require(script.Parent:WaitForChild("PlotService"))

local NotifyPlayer = Remotes:WaitForChild("NotifyPlayer") :: RemoteEvent
local function getOrCreateRemote(name: string): RemoteEvent
	local e = Remotes:FindFirstChild(name)
	if e and e:IsA("RemoteEvent") then return e end
	local re = Instance.new("RemoteEvent")
	re.Name = name
	re.Parent = Remotes
	return re
end
local TycoonSync = getOrCreateRemote("TycoonSync")
local ElevatorUI = getOrCreateRemote("ElevatorUI")

local TycoonService = {}

export type TycoonPlayerState = {
	PlotIndex: number,
	OfficeBuilt: boolean,
	MaxFloor: number,
	FloorDesksBuilt: { [number]: { [number]: boolean } },
	FloorEmployees: { [number]: { [number]: string? } },
	FloorDecorBuilt: { [number]: boolean },
	FloorDeskCFs: { [number]: { [number]: CFrame } },
	RootModel: Model,
}

local playerStates: { [Player]: TycoonPlayerState } = {}
local padDebounce: { [Player]: number } = {}

-- 8 Distinct Interior Themes for Floors 2..49 (plus Luxury Penthouse for Floor 50!)
local FLOOR_THEMES = {
	{ Name = "Modern Walnut",   FloorCol = Color3.fromRGB(92, 68, 50),   FloorMat = Enum.Material.WoodPlanks,    WallCol = Color3.fromRGB(168, 174, 178), RugCol = Color3.fromRGB(76, 82, 94),   Accent = Color3.fromRGB(64, 152, 242), DecorStyle = 1 },
	{ Name = "Tech Cyber Lab",  FloorCol = Color3.fromRGB(58, 64, 76),   FloorMat = Enum.Material.SmoothPlastic, WallCol = Color3.fromRGB(196, 206, 218), RugCol = Color3.fromRGB(46, 134, 198), Accent = Color3.fromRGB(52, 214, 242), DecorStyle = 2 },
	{ Name = "Nordic Oak",      FloorCol = Color3.fromRGB(168, 134, 96), FloorMat = Enum.Material.WoodPlanks,    WallCol = Color3.fromRGB(224, 222, 214), RugCol = Color3.fromRGB(84, 128, 102), Accent = Color3.fromRGB(88, 186, 118), DecorStyle = 3 },
	{ Name = "Creative Studio", FloorCol = Color3.fromRGB(118, 86, 66),  FloorMat = Enum.Material.Wood,          WallCol = Color3.fromRGB(232, 226, 216), RugCol = Color3.fromRGB(218, 146, 58), Accent = Color3.fromRGB(246, 172, 52), DecorStyle = 4 },
	{ Name = "Executive Slate", FloorCol = Color3.fromRGB(68, 72, 82),   FloorMat = Enum.Material.Marble,        WallCol = Color3.fromRGB(184, 190, 202), RugCol = Color3.fromRGB(98, 76, 148),  Accent = Color3.fromRGB(168, 96, 242), DecorStyle = 5 },
	{ Name = "Zen Bamboo",      FloorCol = Color3.fromRGB(154, 128, 84), FloorMat = Enum.Material.WoodPlanks,    WallCol = Color3.fromRGB(216, 224, 212), RugCol = Color3.fromRGB(68, 118, 82),  Accent = Color3.fromRGB(102, 204, 126), DecorStyle = 6 },
	{ Name = "Ruby Lounge",     FloorCol = Color3.fromRGB(82, 58, 52),   FloorMat = Enum.Material.WoodPlanks,    WallCol = Color3.fromRGB(204, 194, 196), RugCol = Color3.fromRGB(148, 56, 76),  Accent = Color3.fromRGB(238, 76, 108), DecorStyle = 7 },
	{ Name = "Skyline Marble",  FloorCol = Color3.fromRGB(204, 210, 218),FloorMat = Enum.Material.Marble,        WallCol = Color3.fromRGB(178, 194, 212), RugCol = Color3.fromRGB(52, 92, 138),  Accent = Color3.fromRGB(72, 178, 248), DecorStyle = 8 },
}

local F1_DESK_POS = {
	{ Pos = Vector3.new(-34, 1, -12), Yaw = 0 },
	{ Pos = Vector3.new(-34, 1,  12), Yaw = 180 },
	{ Pos = Vector3.new( 34, 1, -12), Yaw = 0 },
	{ Pos = Vector3.new( 34, 1,  12), Yaw = 180 },
}

-- 8 Strictly Verified Zero-Overlap Desk Zones (clear of Elevator, Boardroom Z=-27, Reception Z=+29, Lounge X=-55, Cafe X=+56!)
local UPPER_DESK_CANDIDATES = {
	{ Pos = Vector3.new(-36, 1, -14), Yaw = 0 },
	{ Pos = Vector3.new(-36, 1,   2), Yaw = 180 },
	{ Pos = Vector3.new(-36, 1,  18), Yaw = 0 },
	{ Pos = Vector3.new(-16, 1,   4), Yaw = 180 },
	{ Pos = Vector3.new( 16, 1,   4), Yaw = 180 },
	{ Pos = Vector3.new( 36, 1, -14), Yaw = 0 },
	{ Pos = Vector3.new( 36, 1,   2), Yaw = 180 },
	{ Pos = Vector3.new( 36, 1,  18), Yaw = 0 },
}

local function getFloorCF(baseCF: CFrame, floorNum: number): CFrame
	local floorY = (floorNum - 1) * (FloorConfig.FLOOR_HEIGHT + 1)
	return baseCF * CFrame.new(0, floorY, 0)
end

local function generateFloorDeskCFs(baseCF: CFrame, floorNum: number, plotIndex: number): { [number]: CFrame }
	local fCF = getFloorCF(baseCF, floorNum)
	local result: { [number]: CFrame } = {}
	if floorNum == 1 then
		for i, d in ipairs(F1_DESK_POS) do
			result[i] = fCF * CFrame.new(d.Pos) * CFrame.Angles(0, math.rad(d.Yaw), 0)
		end
	elseif floorNum == GameConfig.MAX_FLOORS then
		-- Floor 50: Single Grand CEO Executive Desk centered!
		result[1] = fCF * CFrame.new(0, 1, -8)
	else
		-- Deterministic Fisher-Yates shuffle of 9 safe zones -> pick 6 random desks per floor!
		local rng = Random.new(floorNum * 131 + plotIndex * 17)
		local indices = { 1, 2, 3, 4, 5, 6, 7, 8 }
		for i = #indices, 2, -1 do
			local j = rng:NextInteger(1, i)
			indices[i], indices[j] = indices[j], indices[i]
		end
		for slot = 1, 6 do
			local cand = UPPER_DESK_CANDIDATES[indices[slot]]
			local jitterX = rng:NextNumber(-0.8, 0.8)
			local jitterZ = rng:NextNumber(-0.8, 0.8)
			result[slot] = fCF * CFrame.new(cand.Pos + Vector3.new(jitterX, 0, jitterZ)) * CFrame.Angles(0, math.rad(cand.Yaw), 0)
		end
	end
	return result
end

local function animateBuildParts(container: Instance)
	local records = {}
	for _, d in ipairs(container:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(records, {
				Part = d,
				TargetCF = d.CFrame,
				TargetSize = d.Size,
				TargetTrans = d.Transparency,
				TargetCollide = d.CanCollide,
			})
			d.CanCollide = false
			d.Transparency = 1
			d.Size = d.Size * 0.2
			d.CFrame = d.CFrame * CFrame.new(0, 6.5, 0)
		end
	end
	task.spawn(function()
		for _, rec in ipairs(records) do
			local p = rec.Part
			if not p or not p.Parent then continue end
			TweenService:Create(p, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				CFrame = rec.TargetCF,
				Size = rec.TargetSize,
				Transparency = rec.TargetTrans,
			}):Play()
			task.wait(0.03)
		end
		task.wait(0.32)
		for _, rec in ipairs(records) do
			local p = rec.Part
			if p and p.Parent then p.CanCollide = rec.TargetCollide end
		end
	end)
end

local function makePart(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do (p :: any)[k] = v end
	return p
end

local function countEmployees(st: TycoonPlayerState): (number, number)
	local totalEmps, totalDesks = 0, 0
	for f = 1, st.MaxFloor do
		local desks = st.FloorDesksBuilt[f]
		local emps = st.FloorEmployees[f]
		local maxSlots = if f == 1 then 4 elseif f == GameConfig.MAX_FLOORS then 1 else 6
		for s = 1, maxSlots do
			if desks and desks[s] then totalDesks += 1 end
			if emps and emps[s] then totalEmps += 1 end
		end
	end
	return totalEmps, totalDesks
end

function TycoonService.RecalculateIncome(player: Player)
	local st = playerStates[player]
	if not st then return end
	local baseTotal = 0
	for f = 1, st.MaxFloor do
		local emps = st.FloorEmployees[f]
		if emps then
			for _, empId in pairs(emps) do
				if empId then
					local entry = EmployeeDatabase.ById[empId]
					if entry then
						baseTotal += entry.BaseIncome * GameConfig.GetFloorEquipmentBonus(f, entry.UnlockFloor)
					end
				end
			end
		end
	end
	local mult = CurrencyService.GetIncomeMultiplier(player)
	CurrencyService.SetIncomePerSecond(player, math.floor(baseTotal * mult))
end

local function syncToClient(player: Player)
	local st = playerStates[player]
	if not st then return end
	local totalEmps, totalDesks = countEmployees(st)
	-- Serialize dense per-floor tables cleanly using string keys for RemoteEvent safety
	local floorsData: { [string]: any } = {}
	for f = 1, st.MaxFloor do
		local maxSlots = if f == 1 then 4 elseif f == GameConfig.MAX_FLOORS then 1 else 6
		local builtArr = {}
		local empArr = {}
		for s = 1, maxSlots do
			builtArr[s] = (st.FloorDesksBuilt[f] and st.FloorDesksBuilt[f][s]) == true
			empArr[s] = (st.FloorEmployees[f] and st.FloorEmployees[f][s]) or ""
		end
		floorsData[tostring(f)] = {
			DesksBuilt = builtArr,
			Employees = empArr,
			DecorBuilt = st.FloorDecorBuilt[f] == true,
			MaxSlots = maxSlots,
		}
	end
	TycoonSync:FireClient(player, {
		PlotIndex = st.PlotIndex,
		OfficeBuilt = st.OfficeBuilt,
		MaxFloor = st.MaxFloor,
		TotalDesks = totalDesks,
		TotalEmployees = totalEmps,
		Floors = floorsData,
	})
end

local activeBuyPads: { [Player]: { [Model]: { Cost: number, Label: string, TryBuy: () -> boolean } } } = {}

local function createBuyPad(parent: Instance, padCF: CFrame, labelText: string, cost: number, owner: Player, onBought: () -> ())
	local padModel = Instance.new("Model")
	padModel.Name = "BuyPad_" .. labelText
	padModel.Parent = parent

	local padW, padD, auraH = 6.8, 6.8, 2.4
	local glowColor = Color3.fromRGB(116, 255, 162)
	local borderT = 0.22

	local pad = makePart({
		Name = "Pad", Size = Vector3.new(padW, 0.12, padD), CFrame = padCF,
		Color = glowColor, Material = Enum.Material.Neon, Transparency = 0.84, CanCollide = false, Parent = padModel,
	})
	for _, b in ipairs({
		{ Vector3.new(padW + borderT, 0.12, borderT), CFrame.new(0, 0.02, -padD / 2) },
		{ Vector3.new(padW + borderT, 0.12, borderT), CFrame.new(0, 0.02, padD / 2) },
		{ Vector3.new(borderT, 0.12, padD), CFrame.new(-padW / 2, 0.02, 0) },
		{ Vector3.new(borderT, 0.12, padD), CFrame.new(padW / 2, 0.02, 0) },
	}) do
		makePart({ Name = "AuraBorder", Size = b[1], CFrame = padCF * b[2], Color = glowColor, Material = Enum.Material.Neon, Transparency = 0.12, CanCollide = false, Parent = padModel })
	end
	local function addPadAuraWall(sz: Vector3, cf: CFrame, faces: { Enum.NormalId })
		local wall = makePart({ Name = "AuraWall", Size = sz, CFrame = cf, Transparency = 1, CanCollide = false, CastShadow = false, Parent = padModel })
		for _, face in ipairs(faces) do
			local sg = Instance.new("SurfaceGui")
			sg.Face = face; sg.LightInfluence = 0; sg.Brightness = 1.5; sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; sg.PixelsPerStud = 20; sg.Parent = wall
			local fr = Instance.new("Frame"); fr.Size = UDim2.fromScale(1, 1); fr.BackgroundColor3 = glowColor; fr.BorderSizePixel = 0; fr.Parent = sg
			local grad = Instance.new("UIGradient"); grad.Rotation = -90
			grad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.38), NumberSequenceKeypoint.new(0.45, 0.74), NumberSequenceKeypoint.new(1, 1) })
			grad.Parent = fr
		end
	end
	addPadAuraWall(Vector3.new(padW, auraH, 0.06), padCF * CFrame.new(0, auraH / 2, -padD / 2), { Enum.NormalId.Front, Enum.NormalId.Back })
	addPadAuraWall(Vector3.new(padW, auraH, 0.06), padCF * CFrame.new(0, auraH / 2, padD / 2), { Enum.NormalId.Front, Enum.NormalId.Back })
	addPadAuraWall(Vector3.new(0.06, auraH, padD), padCF * CFrame.new(-padW / 2, auraH / 2, 0), { Enum.NormalId.Left, Enum.NormalId.Right })
	addPadAuraWall(Vector3.new(0.06, auraH, padD), padCF * CFrame.new(padW / 2, auraH / 2, 0), { Enum.NormalId.Left, Enum.NormalId.Right })

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, 195, 0, 52); bb.StudsOffset = Vector3.new(0, 3.6, 0); bb.MaxDistance = 75; bb.AlwaysOnTop = true; bb.Parent = pad
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1); lbl.BackgroundColor3 = Color3.fromRGB(22, 26, 36); lbl.BackgroundTransparency = 0.25
	lbl.Font = Enum.Font.GothamMedium; lbl.TextColor3 = Color3.fromRGB(218, 255, 228); lbl.TextSize = 17; lbl.TextWrapped = true
	lbl.Text = string.format("%s\n%s", labelText, if cost == 0 then "FREE" else GameConfig.FormatCash(cost))
	lbl.Parent = bb
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 10); c.Parent = lbl
	local s = Instance.new("UIStroke"); s.Color = Color3.fromRGB(116, 255, 162); s.Thickness = 1.5; s.Transparency = 0.25; s.Parent = lbl

	local bought = false
	local function tryPurchase(silentIfBroke: boolean?): boolean
		if bought or not padModel.Parent then return false end
		if cost > 0 then
			if not CurrencyService.CanAfford(owner, cost) then
				if not silentIfBroke then
					NotifyPlayer:FireClient(owner, "Need " .. GameConfig.FormatCash(cost) .. " for " .. labelText, "Error")
				end
				return false
			end
			if not CurrencyService.SpendCash(owner, cost, "TycoonBuy_" .. labelText) then return false end
		end
		bought = true
		if activeBuyPads[owner] then activeBuyPads[owner][padModel] = nil end
		padModel:Destroy()
		onBought()
		NotifyPlayer:FireClient(owner, "Built " .. labelText .. "!", "Success")
		syncToClient(owner)
		return true
	end

	if not activeBuyPads[owner] then activeBuyPads[owner] = {} end
	activeBuyPads[owner][padModel] = { Cost = cost, Label = labelText, TryBuy = function() return tryPurchase(true) end }
	padModel.Destroying:Connect(function()
		if activeBuyPads[owner] then activeBuyPads[owner][padModel] = nil end
	end)

	pad.Touched:Connect(function(hit: BasePart)
		if bought then return end
		local char = hit.Parent
		if not char then return end
		local plr = Players:GetPlayerFromCharacter(char)
		if plr ~= owner then return end
		local now = os.clock()
		if padDebounce[owner] and (now - padDebounce[owner]) < 0.6 then return end
		padDebounce[owner] = now
		tryPurchase(false)
	end)
end

local function buildWorkstation(parent: Instance, deskCF: CFrame, name: string, isBoss: boolean, isCEO: boolean?)
	local deskModel = Instance.new("Model")
	deskModel.Name = name
	deskModel.Parent = parent
	local dw = if isCEO then 11.0 elseif isBoss then 9.2 else 7.2
	local dd = if isCEO then 4.4 elseif isBoss then 3.8 else 3.2
	local topCol = if isCEO then Color3.fromRGB(48, 38, 32) else Color3.fromRGB(236, 238, 242)
	local topMat = if isCEO then Enum.Material.Marble else Enum.Material.SmoothPlastic
	makePart({ Name = "TableTop", Size = Vector3.new(dw, 0.3, dd), CFrame = deskCF * CFrame.new(0, 2.6, 0), Color = topCol, Material = topMat, Parent = deskModel })
	if isCEO then
		makePart({ Name = "GoldTrim", Size = Vector3.new(dw + 0.16, 0.12, dd + 0.16), CFrame = deskCF * CFrame.new(0, 2.52, 0), Color = Color3.fromRGB(238, 192, 68), Material = Enum.Material.Metal, Parent = deskModel })
	end
	makePart({ Name = "DrawerCab", Size = Vector3.new(1.8, 2.45, dd - 0.3), CFrame = deskCF * CFrame.new(dw / 2 - 1.0, 1.225, 0), Color = Color3.fromRGB(184, 188, 196), Material = Enum.Material.SmoothPlastic, Parent = deskModel })
	for _, zOff in ipairs({ -dd / 2 + 0.35, dd / 2 - 0.35 }) do
		makePart({ Name = "Leg", Size = Vector3.new(0.24, 2.5, 0.24), CFrame = deskCF * CFrame.new(-dw / 2 + 0.4, 1.25, zOff), Color = if isCEO then Color3.fromRGB(238, 192, 68) else Color3.fromRGB(118, 124, 134), Material = Enum.Material.Metal, Parent = deskModel })
	end
	makePart({ Name = "PCTower", Size = Vector3.new(0.85, 1.75, 1.85), CFrame = deskCF * CFrame.new(-dw / 2 + 0.9, 3.6, -0.35), Color = Color3.fromRGB(28, 30, 36), Material = Enum.Material.SmoothPlastic, Parent = deskModel })
	local monXs = if (isBoss or isCEO) then { -2.2, 0, 2.2 } else { -1.1, 1.1 }
	for i, mx in ipairs(monXs) do
		local yaw = if (isBoss or isCEO) and i == 1 then math.rad(14) elseif (isBoss or isCEO) and i == 3 then math.rad(-14) else 0
		local monCF = deskCF * CFrame.new(mx, 3.85, -0.55) * CFrame.Angles(0, yaw, 0)
		makePart({ Name = "MonitorBezel", Size = Vector3.new(2.05, 1.35, 0.14), CFrame = monCF, Color = Color3.fromRGB(24, 26, 32), Material = Enum.Material.SmoothPlastic, Parent = deskModel })
		makePart({ Name = "MonitorScreen", Size = Vector3.new(1.9, 1.2, 0.05), CFrame = monCF * CFrame.new(0, 0, 0.07), Color = if isCEO then Color3.fromRGB(238, 188, 56) else Color3.fromRGB(36, 78, 96), Material = Enum.Material.Neon, CanCollide = false, Parent = deskModel })
		makePart({ Name = "MonitorStand", Size = Vector3.new(0.24, 0.65, 0.24), CFrame = deskCF * CFrame.new(mx, 3.05, -0.65), Color = Color3.fromRGB(40, 44, 52), Material = Enum.Material.Metal, Parent = deskModel })
	end
	makePart({ Name = "Keyboard", Size = Vector3.new(1.8, 0.1, 0.65), CFrame = deskCF * CFrame.new(0, 2.8, 0.65), Color = Color3.fromRGB(36, 38, 44), Material = Enum.Material.SmoothPlastic, Parent = deskModel })
	makePart({ Name = "MousePad", Size = Vector3.new(1.1, 0.04, 0.9), CFrame = deskCF * CFrame.new(1.55, 2.76, 0.65), Color = Color3.fromRGB(46, 52, 64), Material = Enum.Material.Fabric, CanCollide = false, Parent = deskModel })
	makePart({ Name = "Mouse", Size = Vector3.new(0.28, 0.14, 0.42), CFrame = deskCF * CFrame.new(1.55, 2.84, 0.65), Color = Color3.fromRGB(30, 34, 42), Material = Enum.Material.SmoothPlastic, Parent = deskModel })
	makePart({ Name = "DeskMug", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.45, 0.38, 0.38), CFrame = deskCF * CFrame.new(dw / 2 - 0.85, 2.96, 0.75) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(245, 245, 250), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = deskModel })
	makePart({ Name = "LampBase", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.14, 0.7, 0.7), CFrame = deskCF * CFrame.new(dw / 2 - 0.8, 2.82, -0.75) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(38, 42, 50), Material = Enum.Material.Metal, CanCollide = false, Parent = deskModel })
	makePart({ Name = "LampGlow", Size = Vector3.new(0.55, 0.18, 0.35), CFrame = deskCF * CFrame.new(dw / 2 - 1.15, 4.12, -0.75), Color = Color3.fromRGB(255, 240, 196), Material = Enum.Material.Neon, CanCollide = false, Parent = deskModel })

	local chairCF = deskCF * CFrame.new(0, 0, dd / 2 + 1.55)
	if isBoss then
		local seat = Instance.new("Seat")
		seat.Name = "BossChairSeat"; seat.Anchored = true; seat.Size = Vector3.new(2.6, 0.35, 2.4)
		seat.CFrame = chairCF * CFrame.new(0, 1.65, 0); seat.Color = Color3.fromRGB(38, 42, 50); seat.Material = Enum.Material.SmoothPlastic; seat.Parent = deskModel
		local zoneW, zoneD = dw + 3.2, dd + 4.8
		local zoneCF = deskCF * CFrame.new(0, 0.06, 1.35)
		local glowColor = Color3.fromRGB(116, 255, 162)
		makePart({ Name = "WorkZoneFill", Size = Vector3.new(zoneW, 0.05, zoneD), CFrame = zoneCF, Color = glowColor, Material = Enum.Material.Neon, Transparency = 0.86, CanCollide = false, Parent = deskModel })
		for _, b in ipairs({
			{ Vector3.new(zoneW, 0.12, 0.24), CFrame.new(0, 0.04, -zoneD / 2) },
			{ Vector3.new(zoneW, 0.12, 0.24), CFrame.new(0, 0.04, zoneD / 2) },
			{ Vector3.new(0.24, 0.12, zoneD), CFrame.new(-zoneW / 2, 0.04, 0) },
			{ Vector3.new(0.24, 0.12, zoneD), CFrame.new(zoneW / 2, 0.04, 0) },
		}) do
			makePart({ Name = "WorkZoneBorder", Size = b[1], CFrame = zoneCF * b[2], Color = glowColor, Material = Enum.Material.Neon, Transparency = 0.1, CanCollide = false, Parent = deskModel })
		end
	else
		makePart({ Name = "ChairSeat", Size = Vector3.new(2.55, 0.35, 2.35), CFrame = chairCF * CFrame.new(0, 1.65, 0), Color = if isCEO then Color3.fromRGB(110, 32, 42) else Color3.fromRGB(44, 48, 56), Material = Enum.Material.SmoothPlastic, Parent = deskModel })
	end
	makePart({ Name = "ChairBack", Size = Vector3.new(2.55, 2.75, 0.32), CFrame = chairCF * CFrame.new(0, 3.05, 1.08), Color = if isCEO then Color3.fromRGB(96, 28, 38) else Color3.fromRGB(38, 42, 50), Material = Enum.Material.SmoothPlastic, Parent = deskModel })
	makePart({ Name = "ChairHeadrest", Size = Vector3.new(1.45, 0.65, 0.28), CFrame = chairCF * CFrame.new(0, 4.65, 1.08), Color = Color3.fromRGB(48, 54, 64), Material = Enum.Material.Fabric, Parent = deskModel })
	for _, sx in ipairs({ -1.42, 1.42 }) do
		makePart({ Name = "ChairArm", Size = Vector3.new(0.24, 0.22, 1.65), CFrame = chairCF * CFrame.new(sx, 2.45, 0.15), Color = Color3.fromRGB(46, 50, 58), Material = Enum.Material.Metal, Parent = deskModel })
		makePart({ Name = "ChairArmPost", Size = Vector3.new(0.2, 0.78, 0.2), CFrame = chairCF * CFrame.new(sx, 2.02, 0.4), Color = Color3.fromRGB(54, 58, 66), Material = Enum.Material.Metal, Parent = deskModel })
	end
	makePart({ Name = "ChairPost", Size = Vector3.new(0.34, 1.55, 0.34), CFrame = chairCF * CFrame.new(0, 0.78, 0), Color = Color3.fromRGB(54, 58, 66), Material = Enum.Material.Metal, Parent = deskModel })
	makePart({ Name = "ChairBaseX", Size = Vector3.new(2.4, 0.18, 0.26), CFrame = chairCF * CFrame.new(0, 0.12, 0), Color = Color3.fromRGB(46, 50, 58), Material = Enum.Material.Metal, Parent = deskModel })
	makePart({ Name = "ChairBaseZ", Size = Vector3.new(0.26, 0.18, 2.4), CFrame = chairCF * CFrame.new(0, 0.12, 0), Color = Color3.fromRGB(46, 50, 58), Material = Enum.Material.Metal, Parent = deskModel })
end

local function spawnSeatedEmployee(parent: Instance, empId: string, floorNum: number, slot: number, deskCF: CFrame)
	local keyName = string.format("DeskEmployee_F%d_S%d", floorNum, slot)
	local old = parent:FindFirstChild(keyName)
	if old then old:Destroy() end
	local entry = EmployeeDatabase.ById[empId]
	if not entry then return end
	local rInfo = RarityConfig.ByName[entry.Rarity] or RarityConfig.Ordered[1]
	local npc = EmployeeRigBuilder.BuildR15(entry, false)
	npc.Name = keyName
	local hrp = npc:FindFirstChild("HumanoidRootPart") :: BasePart?
	for _, p in ipairs(npc:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Anchored = (p == hrp)
			p.CanCollide = false
		end
	end
	local hum = npc:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		-- Convert AnimationConstraint rigs (DummyWorkshop) into Motor6D joints!
		local toConvert = {}
		for _, d in ipairs(npc:GetDescendants()) do
			if d:IsA("AnimationConstraint") then table.insert(toConvert, d)
			elseif d:IsA("BallSocketConstraint") then d:Destroy() end
		end
		for _, ac in ipairs(toConvert) do
			local a0, a1 = ac.Attachment0, ac.Attachment1
			if a0 and a1 and a0.Parent and a1.Parent and a0.Parent:IsA("BasePart") and a1.Parent:IsA("BasePart") then
				local m = Instance.new("Motor6D")
				m.Name = ac.Name; m.Part0 = a0.Parent; m.Part1 = a1.Parent
				m.C0 = a0.CFrame; m.C1 = a1.CFrame; m.Parent = a1.Parent
			end
			ac:Destroy()
		end
		local anim = hum:FindFirstChildOfClass("Animator")
		if anim then anim:Destroy() end
		hum.AutomaticScalingEnabled = false
		hum.EvaluateStateMachine = false
		hum.PlatformStand = true
		hum.Sit = true
	end
	local zOff = if floorNum == GameConfig.MAX_FLOORS then 3.85 else 3.25
	if hrp then
		npc.PrimaryPart = hrp
		hrp.CFrame = deskCF * CFrame.new(0, 2.95, zOff)
	else
		npc:PivotTo(deskCF * CFrame.new(0, 2.95, zOff))
	end
	npc.Parent = parent

	local poseAngles: { [string]: CFrame } = {
		LeftHip = CFrame.Angles(math.rad(88), 0, 0),
		RightHip = CFrame.Angles(math.rad(88), 0, 0),
		LeftKnee = CFrame.Angles(math.rad(-88), 0, 0),
		RightKnee = CFrame.Angles(math.rad(-88), 0, 0),
		LeftShoulder = CFrame.Angles(math.rad(55), 0, math.rad(-10)),
		RightShoulder = CFrame.Angles(math.rad(55), 0, math.rad(10)),
		LeftElbow = CFrame.Angles(math.rad(32), 0, 0),
		RightElbow = CFrame.Angles(math.rad(32), 0, 0),
	}
	task.spawn(function()
		task.wait(0.1)
		if not npc.Parent then return end
		for _, d in ipairs(npc:GetDescendants()) do
			if d:IsA("Motor6D") and poseAngles[d.Name] then
				d.C0 = d.C0 * poseAngles[d.Name]
			end
		end
		-- Tag for distance-culled client-side typing animation (eliminates per-NPC server replication lag!)
		game:GetService("CollectionService"):AddTag(npc, "TypingNPC")
	end)

	local head = npc:FindFirstChild("Head") :: BasePart?
	if head then
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.new(0, 150, 0, 44); bb.StudsOffset = Vector3.new(0, 2.4, 0); bb.MaxDistance = 65; bb.Parent = head
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1); lbl.BackgroundColor3 = Color3.fromRGB(20, 24, 34); lbl.BackgroundTransparency = 0.2
		lbl.Font = Enum.Font.GothamBold; lbl.TextColor3 = rInfo.Color; lbl.TextScaled = true
		local effInc = math.floor(entry.BaseIncome * GameConfig.GetFloorEquipmentBonus(floorNum, entry.UnlockFloor))
		lbl.Text = string.format("%s\n+%s/s", entry.Name, GameConfig.FormatCash(effInc))
		lbl.Parent = bb
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = lbl
	end
end

local function spawnWorkingElevator(root: Instance, floorCF: CFrame, owner: Player, currentFloor: number)
	local w, d = FloorConfig.FLOOR_WIDTH, FloorConfig.FLOOR_DEPTH
	local elevX = -w / 2 + 9.5
	local elevCF = floorCF * CFrame.new(elevX, 1, -d / 2 + 1.55)
	local elevModel = Instance.new("Model")
	elevModel.Name = "Elevator_F" .. tostring(currentFloor)
	elevModel.Parent = root

	local frame = makePart({ Name = "ElevatorFrame", Size = Vector3.new(6.8, 9.4, 0.9), CFrame = elevCF * CFrame.new(0, 4.7, 0), Color = Color3.fromRGB(48, 54, 66), Material = Enum.Material.Metal, Parent = elevModel })
	makePart({ Name = "DoorL", Size = Vector3.new(2.7, 8.2, 0.25), CFrame = elevCF * CFrame.new(-1.42, 4.1, 0.35), Color = Color3.fromRGB(162, 174, 188), Material = Enum.Material.Metal, Parent = elevModel })
	makePart({ Name = "DoorR", Size = Vector3.new(2.7, 8.2, 0.25), CFrame = elevCF * CFrame.new(1.42, 4.1, 0.35), Color = Color3.fromRGB(162, 174, 188), Material = Enum.Material.Metal, Parent = elevModel })
	local ind = makePart({ Name = "FloorInd", Size = Vector3.new(2.2, 0.6, 0.25), CFrame = elevCF * CFrame.new(0, 8.9, 0.45), Color = Color3.fromRGB(64, 218, 134), Material = Enum.Material.Neon, CanCollide = false, Parent = elevModel })
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Select Floor"; prompt.ObjectText = "Elevator (F" .. tostring(currentFloor) .. ")"; prompt.HoldDuration = 0; prompt.MaxActivationDistance = 12; prompt.Parent = frame
	prompt.Triggered:Connect(function(plr: Player)
		local st = playerStates[owner]
		local maxF = if st then st.MaxFloor else 1
		ElevatorUI:FireClient(plr, maxF, currentFloor)
	end)
	local _ = ind
end

function TycoonService.HandleElevatorTeleport(player: Player, floorNum: any)
	if typeof(floorNum) ~= "number" then return end
	local f = math.floor(floorNum)
	local st = playerStates[player]
	if not st or not st.OfficeBuilt then return end
	if f < 1 or f > st.MaxFloor then return end
	local baseCF = PlotService.GetBuildingCFrame(st.PlotIndex)
	local w, d = FloorConfig.FLOOR_WIDTH, FloorConfig.FLOOR_DEPTH
	local elevX = -w / 2 + 9.5
	local floorY = (f - 1) * (FloorConfig.FLOOR_HEIGHT + 1)
	local targetCF = baseCF * CFrame.new(elevX, floorY + 4, -d / 2 + 7)
	local char = player.Character
	if char then char:PivotTo(targetCF) end
end

local function buildFloor1Shell(root: Instance, baseCF: CFrame)
	local w, h, d = FloorConfig.FLOOR_WIDTH, FloorConfig.FLOOR_HEIGHT, FloorConfig.FLOOR_DEPTH
	local concreteColor = Color3.fromRGB(136, 142, 152)
	local frameBlack = Color3.fromRGB(24, 26, 30)
	local glassTint = Color3.fromRGB(128, 152, 174)
	local frontZ = d / 2 - 0.5

	makePart({ Name = "FloorSlab", Size = Vector3.new(w, 1, d), CFrame = baseCF * CFrame.new(0, 0.5, 0), Color = Color3.fromRGB(92, 68, 50), Material = Enum.Material.WoodPlanks, Parent = root })
	makePart({ Name = "CeilingSlab", Size = Vector3.new(w + 4.4, 1.4, d + 1.2), CFrame = baseCF * CFrame.new(0, h + 1.5, 0), Color = concreteColor, Material = Enum.Material.Concrete, Parent = root })
	makePart({ Name = "WoodCeiling", Size = Vector3.new(w - 1, 0.4, d - 1), CFrame = baseCF * CFrame.new(0, h + 0.65, 0), Color = Color3.fromRGB(86, 62, 46), Material = Enum.Material.WoodPlanks, Parent = root })
	makePart({ Name = "BackWall", Size = Vector3.new(w, h, 1), CFrame = baseCF * CFrame.new(0, h / 2 + 1, -d / 2 + 0.5), Color = Color3.fromRGB(168, 174, 178), Material = Enum.Material.SmoothPlastic, Parent = root })
	makePart({ Name = "LeftWall", Size = Vector3.new(1, h, d), CFrame = baseCF * CFrame.new(-w / 2 + 0.5, h / 2 + 1, 0), Color = Color3.fromRGB(168, 174, 178), Material = Enum.Material.SmoothPlastic, Parent = root })
	makePart({ Name = "RightWall", Size = Vector3.new(1, h, d), CFrame = baseCF * CFrame.new(w / 2 - 0.5, h / 2 + 1, 0), Color = Color3.fromRGB(168, 174, 178), Material = Enum.Material.SmoothPlastic, Parent = root })
	for _, s in ipairs({ -1, 1 }) do
		makePart({ Name = "OuterPillar", Size = Vector3.new(2.4, h + 2.2, d + 1.0), CFrame = baseCF * CFrame.new(s * (w / 2 + 1.1), (h + 2.2) / 2, 0), Color = concreteColor, Material = Enum.Material.Concrete, Parent = root })
	end
	local doorW, doorH = 14, 11.2
	local sideW = (w - doorW) / 2
	local sideBays = 5
	local sideBayW = sideW / sideBays
	makePart({ Name = "FacadeTopBar", Size = Vector3.new(w, 0.85, 0.95), CFrame = baseCF * CFrame.new(0, h + 0.7, frontZ), Color = frameBlack, Material = Enum.Material.Metal, Parent = root })
	-- Horizontal aluminum transom mullions across the glass curtain wall for realistic skyscraper architecture!
	makePart({ Name = "FacadeTransomMid", Size = Vector3.new(w, 0.35, 0.7), CFrame = baseCF * CFrame.new(0, h * 0.58 + 1, frontZ), Color = frameBlack, Material = Enum.Material.Metal, CanCollide = false, Parent = root })
	makePart({ Name = "RoofAccentLED", Size = Vector3.new(w + 2, 0.22, 0.25), CFrame = baseCF * CFrame.new(0, h + 0.82, frontZ + 0.65), Color = Color3.fromRGB(255, 240, 206), Material = Enum.Material.Neon, CanCollide = false, Parent = root })
	for _, s in ipairs({ -1, 1 }) do
		for i = 0, sideBays do
			makePart({ Name = "Mullion", Size = Vector3.new(0.65, h, 0.9), CFrame = baseCF * CFrame.new(s * (doorW / 2 + i * sideBayW), h / 2 + 1, frontZ), Color = frameBlack, Material = Enum.Material.Metal, Parent = root })
		end
		for b = 1, sideBays do
			makePart({ Name = "GlassPane", Size = Vector3.new(sideBayW - 0.55, h - 0.6, 0.28), CFrame = baseCF * CFrame.new(s * (doorW / 2 + (b - 0.5) * sideBayW), h / 2 + 1, frontZ), Color = glassTint, Material = Enum.Material.Glass, Transparency = 0.62, Parent = root })
		end
		-- Modern Sleek Dark-Slate Planter Box + Trimmed Boxwood Hedges + Architectural Pillar Uplights
		local planterX = s * (doorW / 2 + sideW / 2)
		makePart({ Name = "PlanterBox", Size = Vector3.new(sideW - 2.0, 1.5, 3.0), CFrame = baseCF * CFrame.new(planterX, 1.7, frontZ + 2.0), Color = Color3.fromRGB(46, 50, 58), Material = Enum.Material.Concrete, Parent = root })
		makePart({ Name = "PlanterTrim", Size = Vector3.new(sideW - 1.8, 0.2, 3.2), CFrame = baseCF * CFrame.new(planterX, 2.5, frontZ + 2.0), Color = Color3.fromRGB(210, 214, 220), Material = Enum.Material.Marble, CanCollide = false, Parent = root })
		makePart({ Name = "TrimmedHedge", Size = Vector3.new(sideW - 3.6, 1.55, 2.0), CFrame = baseCF * CFrame.new(planterX, 3.25, frontZ + 2.0), Color = Color3.fromRGB(58, 122, 58), Material = Enum.Material.LeafyGrass, CanCollide = false, Parent = root })
		local sconce = makePart({ Name = "PillarLight", Size = Vector3.new(0.7, 3.4, 0.3), CFrame = baseCF * CFrame.new(s * (w / 2 + 1.1), 10.5, frontZ + 1.1), Color = Color3.fromRGB(255, 238, 196), Material = Enum.Material.Neon, CanCollide = false, Parent = root })
		local spt = Instance.new("PointLight"); spt.Brightness = 1.2; spt.Range = 32; spt.Color = Color3.fromRGB(255, 236, 192); spt.Parent = sconce
		makePart({ Name = "GlassDoor", Size = Vector3.new(doorW / 2 - 0.4, doorH, 0.24), CFrame = baseCF * CFrame.new(s * (doorW / 4), 1 + doorH / 2, frontZ), Color = Color3.fromRGB(168, 204, 224), Material = Enum.Material.Glass, Transparency = 0.72, CanCollide = false, Parent = root })
		makePart({ Name = "DoorHandle", Size = Vector3.new(0.22, 3.2, 0.32), CFrame = baseCF * CFrame.new(s * 0.85, 5.4, frontZ + 0.3), Color = Color3.fromRGB(224, 228, 236), Material = Enum.Material.Metal, CanCollide = false, Parent = root })
		makePart({ Name = "WallAC", Size = Vector3.new(1.2, 1.6, 5.8), CFrame = baseCF * CFrame.new(s * (w / 2 - 1.6), h - 2.6, -14), Color = Color3.fromRGB(238, 242, 248), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = root })
	end
	makePart({ Name = "DoorAwning", Size = Vector3.new(doorW + 4.4, 0.6, 5.2), CFrame = baseCF * CFrame.new(0, 1 + doorH + 0.45, frontZ + 2.6), Color = Color3.fromRGB(42, 46, 54), Material = Enum.Material.Metal, Parent = root })
	makePart({ Name = "AwningLED", Size = Vector3.new(doorW + 3.6, 0.16, 0.25), CFrame = baseCF * CFrame.new(0, 1 + doorH + 0.12, frontZ + 5.1), Color = Color3.fromRGB(255, 244, 214), Material = Enum.Material.Neon, CanCollide = false, Parent = root })
	makePart({ Name = "WelcomeMat", Size = Vector3.new(doorW - 0.8, 0.08, 4.6), CFrame = baseCF * CFrame.new(0, 0.99, frontZ + 2.8), Color = Color3.fromRGB(46, 50, 58), Material = Enum.Material.Fabric, CanCollide = false, Parent = root })
	local bannerPart = makePart({ Name = "OfficeBanner", Size = Vector3.new(w, 3.4, 0.8), CFrame = baseCF * CFrame.new(0, h - 0.5, frontZ + 0.55), Color = Color3.fromRGB(42, 48, 58), Material = Enum.Material.SmoothPlastic, Parent = root })
	local bGui = Instance.new("SurfaceGui"); bGui.Face = Enum.NormalId.Back; bGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; bGui.PixelsPerStud = 36; bGui.Parent = bannerPart
	local bLbl = Instance.new("TextLabel"); bLbl.Size = UDim2.new(0.9, 0, 0.82, 0); bLbl.Position = UDim2.new(0.05, 0, 0.09, 0); bLbl.BackgroundTransparency = 1; bLbl.Font = Enum.Font.GothamBlack; bLbl.Text = "OFFICE HQ"; bLbl.TextColor3 = Color3.fromRGB(242, 246, 252); bLbl.TextScaled = true; bLbl.Parent = bGui

	-- FULL MODERN CORPORATE STONE PLAZA covering the entire front courtyard (ZERO grass in front of building!)
	makePart({ Name = "FrontStonePlaza", Size = Vector3.new(152, 0.95, 39), CFrame = baseCF * CFrame.new(0, 0.475, frontZ + 19.5), Color = Color3.fromRGB(204, 208, 214), Material = Enum.Material.Concrete, Parent = root })
	-- Subtle dark architectural paver runner leading straight to the entrance doors
	makePart({ Name = "CenterPaverRunner", Size = Vector3.new(18, 0.06, 39), CFrame = baseCF * CFrame.new(0, 0.97, frontZ + 19.5), Color = Color3.fromRGB(168, 174, 184), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = root })
	for _, sx in ipairs({ -9.2, 9.2 }) do
		makePart({ Name = "RunnerTrim", Size = Vector3.new(0.45, 0.08, 39), CFrame = baseCF * CFrame.new(sx, 0.98, frontZ + 19.5), Color = Color3.fromRGB(62, 68, 78), Material = Enum.Material.Concrete, CanCollide = false, Parent = root })
	end
	-- Soft, realistic balanced architectural ceiling lights (3 diffusers, ZERO white blowout!)
	for _, lx in ipairs({ -36, 0, 36 }) do
		local lp = makePart({ Name = "CeilingLight", Size = Vector3.new(6.5, 0.22, 2.2), CFrame = baseCF * CFrame.new(lx, h + 0.4, 0), Color = Color3.fromRGB(238, 232, 220), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = root })
		local pt = Instance.new("PointLight"); pt.Brightness = 0.24; pt.Range = 46; pt.Shadows = false; pt.Color = Color3.fromRGB(255, 242, 218); pt.Parent = lp
	end
	buildWorkstation(root, baseCF * CFrame.new(0, 1, -d / 2 + 10.5), "BossDesk", true, false)
	for i = -9, 9 do
		makePart({ Name = "BossWallSlat", Size = Vector3.new(0.5, h - 1.5, 0.3), CFrame = baseCF * CFrame.new(i * 1.25, h / 2 + 1, -d / 2 + 1.15), Color = Color3.fromRGB(112, 82, 58), Material = Enum.Material.Wood, CanCollide = false, Parent = root })
	end
end

-- Procedural Upper Floor Shell (Floors 2..50) with unique theme per floor!
local function buildUpperFloorShell(root: Instance, fCF: CFrame, floorNum: number)
	local w, h, d = FloorConfig.FLOOR_WIDTH, FloorConfig.FLOOR_HEIGHT, FloorConfig.FLOOR_DEPTH
	local isCEO = (floorNum == GameConfig.MAX_FLOORS)
	local theme = FLOOR_THEMES[((floorNum - 2) % #FLOOR_THEMES) + 1]
	local floorCol = if isCEO then Color3.fromRGB(38, 36, 42) else theme.FloorCol
	local floorMat = if isCEO then Enum.Material.Marble else theme.FloorMat
	local wallCol = if isCEO then Color3.fromRGB(48, 44, 52) else theme.WallCol
	local concreteColor = if isCEO then Color3.fromRGB(218, 178, 68) else Color3.fromRGB(136, 142, 152)
	local frameBlack = Color3.fromRGB(24, 26, 30)
	local glassTint = if isCEO then Color3.fromRGB(242, 214, 142) else Color3.fromRGB(128, 152, 174)
	local frontZ = d / 2 - 0.5

	makePart({ Name = "Slab", Size = Vector3.new(w, 1, d), CFrame = fCF * CFrame.new(0, 0.5, 0), Color = floorCol, Material = floorMat, Parent = root })
	makePart({ Name = "Ceiling", Size = Vector3.new(w + 4.4, 1.4, d + 1.2), CFrame = fCF * CFrame.new(0, h + 1.5, 0), Color = concreteColor, Material = Enum.Material.Concrete, Parent = root })
	makePart({ Name = "BackWall", Size = Vector3.new(w, h, 1), CFrame = fCF * CFrame.new(0, h / 2 + 1, -d / 2 + 0.5), Color = wallCol, Material = Enum.Material.SmoothPlastic, Parent = root })
	makePart({ Name = "LeftWall", Size = Vector3.new(1, h, d), CFrame = fCF * CFrame.new(-w / 2 + 0.5, h / 2 + 1, 0), Color = wallCol, Material = Enum.Material.SmoothPlastic, Parent = root })
	makePart({ Name = "RightWall", Size = Vector3.new(1, h, d), CFrame = fCF * CFrame.new(w / 2 - 0.5, h / 2 + 1, 0), Color = wallCol, Material = Enum.Material.SmoothPlastic, Parent = root })
	for _, s in ipairs({ -1, 1 }) do
		makePart({ Name = "Pillar", Size = Vector3.new(2.4, h + 2.2, d + 1.0), CFrame = fCF * CFrame.new(s * (w / 2 + 1.1), (h + 2.2) / 2, 0), Color = concreteColor, Material = Enum.Material.Concrete, Parent = root })
	end
	local bays = 8
	local bayW = w / bays
	for i = 0, bays do
		makePart({ Name = "Mullion", Size = Vector3.new(0.55, h, 0.8), CFrame = fCF * CFrame.new(-w / 2 + i * bayW, h / 2 + 1, frontZ), Color = frameBlack, Material = Enum.Material.Metal, Parent = root })
	end
	for b = 1, bays do
		makePart({ Name = "Glass", Size = Vector3.new(bayW - 0.5, h - 0.6, 0.28), CFrame = fCF * CFrame.new(-w / 2 + (b - 0.5) * bayW, h / 2 + 1, frontZ), Color = glassTint, Material = Enum.Material.Glass, Transparency = 0.56, Parent = root })
	end
	makePart({ Name = "UpperTransom", Size = Vector3.new(w, 0.35, 0.7), CFrame = fCF * CFrame.new(0, h * 0.55 + 1, frontZ), Color = frameBlack, Material = Enum.Material.Metal, CanCollide = false, Parent = root })
	for _, lx in ipairs({ -34, 0, 34 }) do
		local lp = makePart({ Name = "Light", Size = Vector3.new(6.0, 0.22, 2.2), CFrame = fCF * CFrame.new(lx, h + 0.4, 0), Color = if isCEO then Color3.fromRGB(246, 224, 168) else Color3.fromRGB(238, 232, 220), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = root })
		local pt = Instance.new("PointLight"); pt.Brightness = 0.24; pt.Range = 46; pt.Shadows = false; pt.Color = Color3.fromRGB(255, 242, 218); pt.Parent = lp
	end
end

-- Unique Buyable Decor per floor theme!
local function buildThemedFloorDecor(root: Instance, fCF: CFrame, floorNum: number)
	local w, h, d = FloorConfig.FLOOR_WIDTH, FloorConfig.FLOOR_HEIGHT, FloorConfig.FLOOR_DEPTH
	local isCEO = (floorNum == GameConfig.MAX_FLOORS)
	local theme = FLOOR_THEMES[((floorNum - 2) % #FLOOR_THEMES) + 1]
	local rugCol = if isCEO then Color3.fromRGB(132, 34, 48) else theme.RugCol
	local accent = if isCEO then Color3.fromRGB(244, 198, 68) else theme.Accent

	-- Architectural ceiling beams, baseboards, wide center rug & 4 hanging pendant lights
	for _, bx in ipairs({ -44, -18, 18, 44 }) do
		makePart({ Name = "CeilingBeam", Size = Vector3.new(1.3, 0.9, d - 1.2), CFrame = fCF * CFrame.new(bx, h + 0.2, 0), Color = Color3.fromRGB(64, 44, 32), Material = Enum.Material.Wood, CanCollide = false, Parent = root })
	end
	makePart({ Name = "RugTrim", Size = Vector3.new(18.5, 0.06, 46), CFrame = fCF * CFrame.new(0, 1.03, 4), Color = Color3.fromRGB(48, 52, 62), Material = Enum.Material.Fabric, CanCollide = false, Parent = root })
	makePart({ Name = "Rug", Size = Vector3.new(17.0, 0.08, 44.5), CFrame = fCF * CFrame.new(0, 1.05, 4), Color = rugCol, Material = Enum.Material.Fabric, CanCollide = false, Parent = root })
	for _, pz in ipairs({ -16, -2, 12, 26 }) do
		makePart({ Name = "PendantRod", Size = Vector3.new(0.16, 3.6, 0.16), CFrame = fCF * CFrame.new(0, h - 1.4, pz), Color = Color3.fromRGB(32, 36, 44), Material = Enum.Material.Metal, CanCollide = false, Parent = root })
		makePart({ Name = "PendantShade", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.0, 2.5, 2.5), CFrame = fCF * CFrame.new(0, h - 3.3, pz) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(44, 48, 56), Material = Enum.Material.Metal, CanCollide = false, Parent = root })
		makePart({ Name = "PendantBulb", Shape = Enum.PartType.Ball, Size = Vector3.new(1.0, 1.0, 1.0), CFrame = fCF * CFrame.new(0, h - 3.8, pz), Color = Color3.fromRGB(255, 238, 198), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = root })
	end
	local signPart = makePart({ Name = "FloorSign", Size = Vector3.new(22, 3.2, 0.35), CFrame = fCF * CFrame.new(0, 14.0, -d / 2 + 1.2), Color = Color3.fromRGB(36, 42, 54), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = root })
	local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Back; sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; sg.PixelsPerStud = 36; sg.Parent = signPart
	local sl = Instance.new("TextLabel"); sl.Size = UDim2.fromScale(1, 1); sl.BackgroundTransparency = 1; sl.Font = Enum.Font.GothamBlack
	sl.Text = if isCEO then "FLOOR 100 • CEO PENTHOUSE" else string.format("FLOOR %d • %s", floorNum, string.upper(theme.Name))
	sl.TextColor3 = accent; sl.TextScaled = true; sl.Parent = sg

	-- Left Wall: Plush Lounge Sofa + Throw Pillows + Glass Coffee Table + 3 Gallery Artworks!
	local sofaCF = fCF * CFrame.new(-w / 2 + 3.6, 1, 8) * CFrame.Angles(0, math.rad(90), 0)
	makePart({ Name = "LoungeSofaBase", Size = Vector3.new(14, 1.1, 3.4), CFrame = sofaCF * CFrame.new(0, 0.95, 0), Color = Color3.fromRGB(236, 232, 224), Material = Enum.Material.Fabric, Parent = root })
	makePart({ Name = "LoungeSofaBack", Size = Vector3.new(14, 2.5, 0.75), CFrame = sofaCF * CFrame.new(0, 2.25, -1.35), Color = Color3.fromRGB(228, 224, 216), Material = Enum.Material.Fabric, Parent = root })
	for _, s in ipairs({ -1, 1 }) do
		makePart({ Name = "ThrowPillow", Size = Vector3.new(1.5, 1.3, 0.6), CFrame = sofaCF * CFrame.new(s * 5.0, 2.2, -0.7) * CFrame.Angles(math.rad(-14), math.rad(s * 18), 0), Color = accent, Material = Enum.Material.Fabric, CanCollide = false, Parent = root })
	end
	makePart({ Name = "CoffeeTableTop", Size = Vector3.new(3.4, 0.18, 7.6), CFrame = fCF * CFrame.new(-w / 2 + 8.6, 2.3, 8), Color = Color3.fromRGB(168, 198, 216), Material = Enum.Material.Glass, Transparency = 0.4, Parent = root })
	makePart({ Name = "VasePlant", Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.4, 1.4), CFrame = fCF * CFrame.new(-w / 2 + 8.6, 3.3, 8), Color = Color3.fromRGB(70, 154, 72), Material = Enum.Material.LeafyGrass, CanCollide = false, Parent = root })
	local artColors = { Color3.fromRGB(68, 134, 96), accent, Color3.fromRGB(72, 122, 176) }
	for i, c in ipairs(artColors) do
		local az = 2.0 + (i - 1) * 5.6
		makePart({ Name = "ArtFrame", Size = Vector3.new(0.28, 4.8, 4.2), CFrame = fCF * CFrame.new(-w / 2 + 1.15, 10.2, az), Color = Color3.fromRGB(44, 34, 28), Material = Enum.Material.Wood, CanCollide = false, Parent = root })
		makePart({ Name = "ArtCanvas", Size = Vector3.new(0.16, 4.1, 3.5), CFrame = fCF * CFrame.new(-w / 2 + 1.28, 10.2, az), Color = c, Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = root })
	end

	-- Right Wall (Zero-Overlap Zone): Coffee Bar at Z=-4 (Z:-10..+2), Water Cooler at Z=-24, Bookshelf & Printer on Back-Right!
	local barCF = fCF * CFrame.new(w / 2 - 3.2, 1, -4) * CFrame.Angles(0, math.rad(-90), 0)
	makePart({ Name = "CoffeeCounter", Size = Vector3.new(12, 3.3, 3.0), CFrame = barCF * CFrame.new(0, 1.65, 0), Color = Color3.fromRGB(72, 54, 42), Material = Enum.Material.Wood, Parent = root })
	makePart({ Name = "CoffeeCounterTop", Size = Vector3.new(12.4, 0.3, 3.3), CFrame = barCF * CFrame.new(0, 3.4, 0), Color = Color3.fromRGB(238, 234, 226), Material = Enum.Material.Marble, Parent = root })
	makePart({ Name = "EspressoMachine", Size = Vector3.new(2.2, 1.9, 1.8), CFrame = barCF * CFrame.new(-2.4, 4.5, -0.3), Color = Color3.fromRGB(46, 50, 58), Material = Enum.Material.Metal, Parent = root })
	for _, cx in ipairs({ 0.8, 1.8, 2.8, 3.8 }) do
		makePart({ Name = "CoffeeCup", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.55, 0.42, 0.42), CFrame = barCF * CFrame.new(cx, 3.8, 0.2) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(244, 246, 250), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = root })
	end
	makePart({ Name = "WaterCoolerBody", Size = Vector3.new(2.0, 3.8, 2.0), CFrame = fCF * CFrame.new(w / 2 - 3.4, 2.9, -24), Color = Color3.fromRGB(234, 238, 244), Material = Enum.Material.SmoothPlastic, Parent = root })
	makePart({ Name = "WaterJug", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.2, 1.6, 1.6), CFrame = fCF * CFrame.new(w / 2 - 3.4, 5.8, -24) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(98, 182, 242), Material = Enum.Material.Glass, Transparency = 0.35, Parent = root })
	-- Back-Right: 3-tier Bookshelf with colorful binders + Multi-function Printer
	local shelfX = w / 2 - 22
	makePart({ Name = "FilingShelf", Size = Vector3.new(10, 7.6, 2.2), CFrame = fCF * CFrame.new(shelfX, 4.8, -d / 2 + 2.2), Color = Color3.fromRGB(52, 56, 66), Material = Enum.Material.Wood, Parent = root })
	for row = 1, 3 do
		for b = 1, 7 do
			local bCol = if (b + row) % 3 == 0 then Color3.fromRGB(224, 228, 234) elseif (b + row) % 3 == 1 then Color3.fromRGB(204, 168, 104) else accent
			makePart({ Name = "Binder", Size = Vector3.new(0.65, 1.6, 1.4), CFrame = fCF * CFrame.new(shelfX - 4.0 + b * 1.0, 1.2 + row * 2.0, -d / 2 + 2.5), Color = bCol, Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = root })
		end
	end
	makePart({ Name = "PrinterBase", Size = Vector3.new(3.6, 3.8, 3.0), CFrame = fCF * CFrame.new(w / 2 - 11, 2.9, -d / 2 + 2.8), Color = Color3.fromRGB(224, 228, 234), Material = Enum.Material.SmoothPlastic, Parent = root })
	makePart({ Name = "PrinterTop", Size = Vector3.new(3.8, 0.7, 3.1), CFrame = fCF * CFrame.new(w / 2 - 11, 5.1, -d / 2 + 2.8), Color = Color3.fromRGB(68, 74, 86), Material = Enum.Material.SmoothPlastic, Parent = root })
	-- Back-Right-Mid KPI Whiteboard (cleanly clear of center TV/BossDesk!)
	makePart({ Name = "WhiteboardFrame", Size = Vector3.new(9.5, 5.0, 0.3), CFrame = fCF * CFrame.new(w / 2 - 36, 9.5, -d / 2 + 1.2), Color = Color3.fromRGB(62, 68, 78), Material = Enum.Material.Metal, CanCollide = false, Parent = root })
	makePart({ Name = "WhiteboardFace", Size = Vector3.new(8.8, 4.3, 0.16), CFrame = fCF * CFrame.new(w / 2 - 36, 9.5, -d / 2 + 1.34), Color = Color3.fromRGB(246, 248, 252), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = root })

	-- Theme-specific centerpiece + 4 corner potted ficus trees
	if isCEO then
		for _, sx in ipairs({ -22, 22 }) do
			makePart({ Name = "GoldColumn", Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, 2.8, 2.8), CFrame = fCF * CFrame.new(sx, h / 2 + 1, -d / 2 + 8) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(238, 192, 68), Material = Enum.Material.Metal, Parent = root })
		end
		makePart({ Name = "PenthouseSofa", Size = Vector3.new(18, 1.5, 3.8), CFrame = fCF * CFrame.new(0, 1.75, 22), Color = Color3.fromRGB(132, 34, 48), Material = Enum.Material.Fabric, Parent = root })
	elseif theme.DecorStyle % 3 == 2 then
		for i = 0, 3 do
			makePart({ Name = "ServerRack", Size = Vector3.new(3.0, 8.2, 2.8), CFrame = fCF * CFrame.new(-16 + i * 4.2, 5.1, -d / 2 + 3.0), Color = Color3.fromRGB(30, 34, 42), Material = Enum.Material.Metal, Parent = root })
			makePart({ Name = "ServerLED", Size = Vector3.new(2.4, 0.28, 0.12), CFrame = fCF * CFrame.new(-16 + i * 4.2, 7.2, -d / 2 + 4.45), Color = accent, Material = Enum.Material.Neon, CanCollide = false, Parent = root })
		end
	elseif theme.DecorStyle % 3 == 0 then
		makePart({ Name = "ZenPlanter", Size = Vector3.new(14, 1.6, 3.8), CFrame = fCF * CFrame.new(0, 1.8, -d / 2 + 4.2), Color = Color3.fromRGB(118, 92, 68), Material = Enum.Material.Wood, Parent = root })
		for _, gx in ipairs({ -4.5, 0, 4.5 }) do
			makePart({ Name = "ZenBush", Shape = Enum.PartType.Ball, Size = Vector3.new(3.4, 3.4, 3.4), CFrame = fCF * CFrame.new(gx, 3.8, -d / 2 + 4.2), Color = Color3.fromRGB(64, 152, 72), Material = Enum.Material.LeafyGrass, CanCollide = false, Parent = root })
		end
	end
	for _, pPos in ipairs({
		Vector3.new(-w / 2 + 3.5, 1, -d / 2 + 3.5),
		Vector3.new( w / 2 - 3.5, 1, -d / 2 + 3.5),
		Vector3.new(-w / 2 + 3.5, 1,  d / 2 - 4.5),
		Vector3.new( w / 2 - 3.5, 1,  d / 2 - 4.5),
	}) do
		makePart({ Name = "Pot", Size = Vector3.new(2.4, 2.6, 2.4), CFrame = fCF * CFrame.new(pPos + Vector3.new(0, 1.3, 0)), Color = Color3.fromRGB(48, 52, 60), Material = Enum.Material.SmoothPlastic, Parent = root })
		makePart({ Name = "Plant", Shape = Enum.PartType.Ball, Size = Vector3.new(3.8, 3.8, 3.8), CFrame = fCF * CFrame.new(pPos + Vector3.new(0, 4.0, 0)), Color = Color3.fromRGB(64, 146, 66), Material = Enum.Material.LeafyGrass, CanCollide = false, Parent = root })
	end
end

-- Buyable Exterior Decor #1: Sleek Modern Architectural Reflecting Pool, Granite Waterfall & Courtyard Benches!
local function buildExteriorFountain(root: Instance, baseCF: CFrame)
	local d = FloorConfig.FLOOR_DEPTH
	local fCF = baseCF * CFrame.new(-38, 0.95, d / 2 + 19)
	-- Dark-slate architectural reflecting pool basin with translucent glass water & granite waterfall monolith
	makePart({ Name = "PoolBorder", Size = Vector3.new(26, 1.35, 16), CFrame = fCF * CFrame.new(0, 0.675, 0), Color = Color3.fromRGB(52, 56, 66), Material = Enum.Material.Slate, Parent = root })
	makePart({ Name = "PoolRim", Size = Vector3.new(26.4, 0.22, 16.4), CFrame = fCF * CFrame.new(0, 1.38, 0), Color = Color3.fromRGB(224, 226, 230), Material = Enum.Material.Marble, CanCollide = false, Parent = root })
	makePart({ Name = "PoolWater", Size = Vector3.new(23.6, 0.9, 13.6), CFrame = fCF * CFrame.new(0, 0.98, 0), Color = Color3.fromRGB(48, 146, 198), Material = Enum.Material.Glass, Transparency = 0.35, CanCollide = false, Parent = root })
	makePart({ Name = "PoolFloorLED", Size = Vector3.new(22.4, 0.1, 0.45), CFrame = fCF * CFrame.new(0, 0.56, 0), Color = Color3.fromRGB(124, 226, 255), Material = Enum.Material.Neon, CanCollide = false, Parent = root })
	-- Tiered dark granite waterfall wall + glistening water sheet
	makePart({ Name = "WaterfallWall", Size = Vector3.new(12, 6.2, 1.4), CFrame = fCF * CFrame.new(0, 3.8, -5.2), Color = Color3.fromRGB(44, 48, 56), Material = Enum.Material.Slate, Parent = root })
	makePart({ Name = "WaterfallSheet", Size = Vector3.new(9.6, 5.2, 0.25), CFrame = fCF * CFrame.new(0, 3.4, -4.4), Color = Color3.fromRGB(152, 224, 252), Material = Enum.Material.Glass, Transparency = 0.28, CanCollide = false, Parent = root })
	-- Architectural dark-wood benches, manicured boxwood planters & sleek L-shaped LED courtyard lamps!
	for _, s in ipairs({ -1, 1 }) do
		makePart({ Name = "PlanterCube", Size = Vector3.new(6.5, 2.2, 6.5), CFrame = fCF * CFrame.new(s * 18.5, 1.1, -3.5), Color = Color3.fromRGB(54, 58, 66), Material = Enum.Material.Concrete, Parent = root })
		makePart({ Name = "BoxwoodCube", Size = Vector3.new(5.4, 2.2, 5.4), CFrame = fCF * CFrame.new(s * 18.5, 3.1, -3.5), Color = Color3.fromRGB(56, 122, 56), Material = Enum.Material.LeafyGrass, CanCollide = false, Parent = root })
		makePart({ Name = "CourtBenchSeat", Size = Vector3.new(8.2, 0.4, 2.4), CFrame = fCF * CFrame.new(s * 7.2, 1.55, 10.6), Color = Color3.fromRGB(116, 82, 56), Material = Enum.Material.Wood, Parent = root })
		makePart({ Name = "CourtBenchBase", Size = Vector3.new(7.4, 1.35, 1.8), CFrame = fCF * CFrame.new(s * 7.2, 0.68, 10.6), Color = Color3.fromRGB(42, 46, 54), Material = Enum.Material.Metal, Parent = root })
		makePart({ Name = "ModernLampPost", Size = Vector3.new(0.45, 9.5, 0.45), CFrame = fCF * CFrame.new(s * 18.5, 4.75, 8.5), Color = Color3.fromRGB(36, 40, 48), Material = Enum.Material.Metal, Parent = root })
		local head = makePart({ Name = "ModernLampBar", Size = Vector3.new(2.8, 0.35, 0.6), CFrame = fCF * CFrame.new(s * 17.2, 9.4, 8.5), Color = Color3.fromRGB(255, 242, 206), Material = Enum.Material.Neon, CanCollide = false, Parent = root })
		local pt = Instance.new("PointLight"); pt.Brightness = 0.85; pt.Range = 28; pt.Color = Color3.fromRGB(255, 238, 198); pt.Parent = head
	end
end

-- Buyable Exterior Decor #2: Architectural VIP Driveway & Sculpted Metallic Luxury Sports Coupe!
local function buildExteriorParking(root: Instance, baseCF: CFrame)
	local d = FloorConfig.FLOOR_DEPTH
	local pCF = baseCF * CFrame.new(38, 0.95, d / 2 + 19)
	-- Recessed dark-charcoal architectural paver bay with crisp marble curbing
	makePart({ Name = "ParkingPad", Size = Vector3.new(34, 0.14, 22), CFrame = pCF * CFrame.new(0, 0.07, 0), Color = Color3.fromRGB(56, 60, 70), Material = Enum.Material.Concrete, Parent = root })
	makePart({ Name = "ParkingTrim", Size = Vector3.new(35.2, 0.22, 0.6), CFrame = pCF * CFrame.new(0, 0.11, -11.2), Color = Color3.fromRGB(224, 226, 230), Material = Enum.Material.Marble, Parent = root })
	for _, lx in ipairs({ -15, 0, 15 }) do
		makePart({ Name = "ParkStripe", Size = Vector3.new(0.4, 0.04, 18.5), CFrame = pCF * CFrame.new(lx, 0.16, 0), Color = Color3.fromRGB(240, 244, 248), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = root })
	end
	for _, sx in ipairs({ -7.5, 7.5 }) do
		makePart({ Name = "WheelStop", Size = Vector3.new(8.5, 0.45, 0.75), CFrame = pCF * CFrame.new(sx, 0.36, -8.2), Color = Color3.fromRGB(230, 232, 236), Material = Enum.Material.Concrete, Parent = root })
	end
	-- Sleek vertical illuminated VIP Pylon Sign
	local pylon = makePart({ Name = "VIPPylon", Size = Vector3.new(3.8, 7.5, 0.6), CFrame = pCF * CFrame.new(19.5, 3.75, -8), Color = Color3.fromRGB(36, 40, 50), Material = Enum.Material.Metal, Parent = root })
	local pg = Instance.new("SurfaceGui"); pg.Face = Enum.NormalId.Back; pg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; pg.PixelsPerStud = 36; pg.Parent = pylon
	local pl = Instance.new("TextLabel"); pl.Size = UDim2.fromScale(1, 1); pl.BackgroundTransparency = 1; pl.Font = Enum.Font.GothamBlack; pl.Text = "VIP\nPARKING"; pl.TextColor3 = Color3.fromRGB(244, 198, 68); pl.TextScaled = true; pl.Parent = pg

	-- Sculpted Metallic Midnight-Silver Executive Sports Coupe in Bay 1!
	local carCF = pCF * CFrame.new(-7.5, 0.18, 0.5)
	local bodyCol = Color3.fromRGB(204, 38, 56)
	makePart({ Name = "CarChassis", Size = Vector3.new(6.8, 1.35, 14.4), CFrame = carCF * CFrame.new(0, 1.35, 0), Color = bodyCol, Material = Enum.Material.SmoothPlastic, Parent = root })
	makePart({ Name = "CarHood", Size = Vector3.new(6.4, 0.55, 5.4), CFrame = carCF * CFrame.new(0, 2.05, -4.2) * CFrame.Angles(math.rad(-6), 0, 0), Color = bodyCol, Material = Enum.Material.SmoothPlastic, Parent = root })
	makePart({ Name = "CarGrille", Size = Vector3.new(4.2, 0.65, 0.25), CFrame = carCF * CFrame.new(0, 1.25, -7.22), Color = Color3.fromRGB(24, 26, 32), Material = Enum.Material.Metal, Parent = root })
	makePart({ Name = "CarCabin", Size = Vector3.new(5.6, 1.5, 6.2), CFrame = carCF * CFrame.new(0, 2.75, 0.9), Color = Color3.fromRGB(26, 34, 48), Material = Enum.Material.Glass, Transparency = 0.22, Parent = root })
	makePart({ Name = "CarRoof", Size = Vector3.new(5.2, 0.25, 4.2), CFrame = carCF * CFrame.new(0, 3.55, 1.1), Color = bodyCol, Material = Enum.Material.SmoothPlastic, Parent = root })
	makePart({ Name = "CarSpoiler", Size = Vector3.new(6.4, 0.2, 1.0), CFrame = carCF * CFrame.new(0, 2.75, 6.6), Color = Color3.fromRGB(28, 32, 38), Material = Enum.Material.Metal, Parent = root })
	for _, sx in ipairs({ -2.4, 2.4 }) do
		makePart({ Name = "SideMirror", Size = Vector3.new(0.85, 0.35, 0.55), CFrame = carCF * CFrame.new(sx * 1.48, 2.3, -1.3), Color = bodyCol, Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = root })
		makePart({ Name = "Headlight", Size = Vector3.new(1.5, 0.35, 0.2), CFrame = carCF * CFrame.new(sx, 1.72, -7.22), Color = Color3.fromRGB(255, 250, 232), Material = Enum.Material.Neon, CanCollide = false, Parent = root })
		makePart({ Name = "Taillight", Size = Vector3.new(1.8, 0.35, 0.2), CFrame = carCF * CFrame.new(sx, 1.78,  7.22), Color = Color3.fromRGB(255, 44, 44), Material = Enum.Material.Neon, CanCollide = false, Parent = root })
		for _, sz in ipairs({ -4.5, 4.5 }) do
			makePart({ Name = "CarTire", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.05, 2.5, 2.5), CFrame = carCF * CFrame.new(sx * 1.42, 1.25, sz), Color = Color3.fromRGB(24, 26, 30), Material = Enum.Material.Rubber, Parent = root })
			makePart({ Name = "CarRim", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.12, 1.5, 1.5), CFrame = carCF * CFrame.new(sx * 1.42, 1.25, sz), Color = Color3.fromRGB(214, 220, 228), Material = Enum.Material.Metal, CanCollide = false, Parent = root })
		end
	end
end

-- Ultra-Detailed Zero-Overlap Interior Decor Set B: Center-Front Reception + Back-Center Boardroom (on upper floors!) + Right-Wall Bistro!
local function buildConferenceAndBistro(root: Instance, fCF: CFrame, accent: Color3, isFloor1: boolean?)
	local w, d = FloorConfig.FLOOR_WIDTH, FloorConfig.FLOOR_DEPTH
	-- Two-Tone Walnut & Marble Reception Desk cleanly centered near Front Entrance (X=0, Z=+29 — ZERO overlap with desks!)
	local recCF = fCF * CFrame.new(0, 1, d / 2 - 11)
	makePart({ Name = "ReceptionWalnut", Size = Vector3.new(14, 3.6, 3.6), CFrame = recCF * CFrame.new(0, 1.8, 0), Color = Color3.fromRGB(96, 68, 48), Material = Enum.Material.Wood, Parent = root })
	makePart({ Name = "ReceptionMarble", Size = Vector3.new(14.4, 0.32, 4.0), CFrame = recCF * CFrame.new(0, 3.72, 0), Color = Color3.fromRGB(244, 242, 238), Material = Enum.Material.Marble, Parent = root })
	makePart({ Name = "ReceptionFront", Size = Vector3.new(12.2, 2.4, 0.25), CFrame = recCF * CFrame.new(0, 1.9, 1.85), Color = Color3.fromRGB(244, 242, 238), Material = Enum.Material.Marble, CanCollide = false, Parent = root })
	makePart({ Name = "ReceptionLED", Size = Vector3.new(12.2, 0.22, 0.16), CFrame = recCF * CFrame.new(0, 0.65, 1.9), Color = accent, Material = Enum.Material.Neon, CanCollide = false, Parent = root })
	for _, mx in ipairs({ -1.6, 1.6 }) do
		makePart({ Name = "RecMonitor", Size = Vector3.new(2.2, 1.35, 0.14), CFrame = recCF * CFrame.new(mx, 4.75, -0.5), Color = Color3.fromRGB(36, 92, 128), Material = Enum.Material.Neon, CanCollide = false, Parent = root })
	end
	makePart({ Name = "RecPlantPot", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.8, 0.9, 0.9), CFrame = recCF * CFrame.new(5.5, 4.25, 0.4) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(238, 236, 230), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = root })
	makePart({ Name = "RecPlantLeaf", Shape = Enum.PartType.Ball, Size = Vector3.new(1.5, 1.5, 1.5), CFrame = recCF * CFrame.new(5.5, 5.1, 0.4), Color = Color3.fromRGB(64, 152, 68), Material = Enum.Material.LeafyGrass, CanCollide = false, Parent = root })

	-- Executive Boardroom Conference Table cleanly in Back-Center (X=0, Z=-27) ONLY on Floors 2..99 (never collides with F1 BossDesk or any Work Desks!)
	if not isFloor1 then
		local confCF = fCF * CFrame.new(0, 1, -d / 2 + 13)
		makePart({ Name = "ConfTableTop", Size = Vector3.new(16, 0.34, 6.8), CFrame = confCF * CFrame.new(0, 2.7, 0), Color = Color3.fromRGB(82, 56, 40), Material = Enum.Material.Wood, Parent = root })
		makePart({ Name = "ConfCableTray", Size = Vector3.new(10, 0.08, 0.9), CFrame = confCF * CFrame.new(0, 2.89, 0), Color = Color3.fromRGB(162, 168, 178), Material = Enum.Material.Metal, CanCollide = false, Parent = root })
		for _, lx in ipairs({ -6.0, 6.0 }) do
			makePart({ Name = "ConfLeg", Size = Vector3.new(0.8, 2.6, 4.2), CFrame = confCF * CFrame.new(lx, 1.3, 0), Color = Color3.fromRGB(46, 50, 58), Material = Enum.Material.Metal, Parent = root })
		end
		for _, cx in ipairs({ -4.8, 0, 4.8 }) do
			for _, sz in ipairs({ -1, 1 }) do
				makePart({ Name = "ConfChairSeat", Size = Vector3.new(2.2, 0.34, 2.1), CFrame = confCF * CFrame.new(cx, 1.65, sz * 4.5), Color = Color3.fromRGB(44, 48, 58), Material = Enum.Material.SmoothPlastic, Parent = root })
				makePart({ Name = "ConfChairBack", Size = Vector3.new(2.2, 2.5, 0.3), CFrame = confCF * CFrame.new(cx, 3.0, sz * 5.45), Color = Color3.fromRGB(36, 40, 48), Material = Enum.Material.SmoothPlastic, Parent = root })
				makePart({ Name = "LaptopBase", Size = Vector3.new(1.5, 0.08, 1.1), CFrame = confCF * CFrame.new(cx, 2.9, sz * 2.1), Color = Color3.fromRGB(188, 194, 204), Material = Enum.Material.Metal, CanCollide = false, Parent = root })
				makePart({ Name = "LaptopLid", Size = Vector3.new(1.5, 0.95, 0.08), CFrame = confCF * CFrame.new(cx, 3.35, sz * 1.55) * CFrame.Angles(math.rad(-sz * 16), 0, 0), Color = Color3.fromRGB(42, 112, 168), Material = Enum.Material.Neon, CanCollide = false, Parent = root })
			end
		end
		-- Huge 4K Wall Presentation Display cleanly centered on BACK WALL (X=0, Z=-38.8 — ZERO overlap with Fridge!)
		local tvFrame = makePart({ Name = "BoardroomTV", Size = Vector3.new(13.0, 6.8, 0.45), CFrame = fCF * CFrame.new(0, 8.8, -d / 2 + 1.3), Color = Color3.fromRGB(24, 26, 32), Material = Enum.Material.Metal, CanCollide = false, Parent = root })
		local tvGui = Instance.new("SurfaceGui"); tvGui.Face = Enum.NormalId.Back; tvGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; tvGui.PixelsPerStud = 36; tvGui.Parent = tvFrame
		local tvBg = Instance.new("Frame"); tvBg.Size = UDim2.fromScale(1, 1); tvBg.BackgroundColor3 = Color3.fromRGB(22, 32, 48); tvBg.Parent = tvGui
		local tvT = Instance.new("TextLabel"); tvT.Size = UDim2.new(1, 0, 0.25, 0); tvT.BackgroundTransparency = 1; tvT.Font = Enum.Font.GothamBlack; tvT.Text = "OFFICE HQ • QUARTERLY REVENUE"; tvT.TextColor3 = Color3.fromRGB(244, 248, 255); tvT.TextScaled = true; tvT.Parent = tvBg
		for bi, bh in ipairs({ 0.25, 0.42, 0.58, 0.72, 0.86 }) do
			local bar = Instance.new("Frame"); bar.Size = UDim2.new(0.12, 0, bh * 0.65, 0); bar.Position = UDim2.new(0.1 + (bi - 1) * 0.17, 0, 0.92 - bh * 0.65, 0)
			bar.BackgroundColor3 = if bi == 5 then Color3.fromRGB(118, 224, 36) else accent; bar.BorderSizePixel = 0; bar.Parent = tvBg
		end
	end

	-- Cleanly spaced Right-Wall Bistro (Bakery at Z=+10, Drink Fridge at Z=+21, Bar Stools at Z=-7.5/-4/-0.5 — ZERO overlap!)
	makePart({ Name = "BakeryCase", Size = Vector3.new(3.4, 2.6, 5.8), CFrame = fCF * CFrame.new(w / 2 - 3.2, 4.7, 10), Color = Color3.fromRGB(196, 224, 242), Material = Enum.Material.Glass, Transparency = 0.42, Parent = root })
	for _, pz in ipairs({ 8.2, 10.0, 11.8 }) do
		makePart({ Name = "Pastry", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.65, 1.15, 1.15), CFrame = fCF * CFrame.new(w / 2 - 3.2, 4.1, pz) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(242, 168, 92), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = root })
	end
	makePart({ Name = "DrinkFridge", Size = Vector3.new(3.4, 8.2, 4.8), CFrame = fCF * CFrame.new(w / 2 - 3.0, 5.1, 21), Color = Color3.fromRGB(186, 194, 204), Material = Enum.Material.Metal, Parent = root })
	makePart({ Name = "FridgeGlass", Size = Vector3.new(0.2, 6.8, 3.8), CFrame = fCF * CFrame.new(w / 2 - 4.75, 5.2, 21), Color = Color3.fromRGB(132, 214, 248), Material = Enum.Material.Glass, Transparency = 0.35, CanCollide = false, Parent = root })
	for _, sz in ipairs({ -7.5, -4.0, -0.5 }) do
		makePart({ Name = "BarStoolTop", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.32, 1.6, 1.6), CFrame = fCF * CFrame.new(w / 2 - 7.8, 3.2, sz) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(48, 52, 62), Material = Enum.Material.SmoothPlastic, Parent = root })
		makePart({ Name = "BarStoolPost", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.2, 0.25, 0.25), CFrame = fCF * CFrame.new(w / 2 - 7.8, 2.0, sz) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(168, 174, 184), Material = Enum.Material.Metal, Parent = root })
	end
end

-- Spawn a dynamic upper floor (2..100) + its buyable desks + 2 buyable decor sets + next floor pad!
local function spawnUpperFloor(player: Player, st: TycoonPlayerState, baseCF: CFrame, floorNum: number)
	st.MaxFloor = math.max(st.MaxFloor, floorNum)
	local fCF = getFloorCF(baseCF, floorNum)
	local isCEO = (floorNum == GameConfig.MAX_FLOORS)
	local maxSlots = if isCEO then 1 else 6
	st.FloorDesksBuilt[floorNum] = {}
	st.FloorEmployees[floorNum] = {}
	st.FloorDecorBuilt[floorNum] = false
	st.FloorDeskCFs[floorNum] = generateFloorDeskCFs(baseCF, floorNum, st.PlotIndex)

	local fFolder = Instance.new("Folder")
	fFolder.Name = "FloorShell_" .. tostring(floorNum)
	fFolder.Parent = st.RootModel
	buildUpperFloorShell(fFolder, fCF, floorNum)
	animateBuildParts(fFolder)

	-- Elevator on this floor (and on Floor 1 when Floor 2 is first built!)
	if floorNum == 2 then
		spawnWorkingElevator(st.RootModel, baseCF, player, 1)
	end
	spawnWorkingElevator(st.RootModel, fCF, player, floorNum)

	-- 2 Buyable Floor Decor Pads on every upper floor (Lounge & Cafe + Conference & Bistro!)
	local d = FloorConfig.FLOOR_DEPTH
	local theme = FLOOR_THEMES[((floorNum - 2) % #FLOOR_THEMES) + 1]
	createBuyPad(st.RootModel, fCF * CFrame.new(-10, 1.2, -d / 2 + 10), string.format("F%d Lounge & Cafe", floorNum), GameConfig.GetDecorCost(floorNum), player, function()
		st.FloorDecorBuilt[floorNum] = true
		local decF = Instance.new("Folder"); decF.Name = "FloorDecorA_" .. tostring(floorNum); decF.Parent = st.RootModel
		buildThemedFloorDecor(decF, fCF, floorNum)
		animateBuildParts(decF)
	end)
	createBuyPad(st.RootModel, fCF * CFrame.new(10, 1.2, -d / 2 + 10), string.format("F%d Conference & Bistro", floorNum), math.floor(GameConfig.GetDecorCost(floorNum) * 1.25), player, function()
		local decF = Instance.new("Folder"); decF.Name = "FloorDecorB_" .. tostring(floorNum); decF.Parent = st.RootModel
		buildConferenceAndBistro(decF, fCF, theme.Accent, isCEO)
		animateBuildParts(decF)
	end)

	-- Buyable Work Desks (6 randomized desks on F2..F49, 1 Grand CEO Desk on F50)
	for slot = 1, maxSlots do
		local deskCF = st.FloorDeskCFs[floorNum][slot]
		local padLabel = if isCEO then "F100 CEO Executive Desk" else string.format("F%d Desk %d", floorNum, slot)
		createBuyPad(st.RootModel, deskCF * CFrame.new(0, 0.25, 0), padLabel, GameConfig.GetDeskCost(floorNum, slot), player, function()
			st.FloorDesksBuilt[floorNum][slot] = true
			local df = Instance.new("Folder")
			df.Name = string.format("DeskWrap_F%d_S%d", floorNum, slot)
			df.Parent = st.RootModel
			buildWorkstation(df, deskCF, string.format("Desk_F%d_S%d", floorNum, slot), false, isCEO)
			animateBuildParts(df)
		end)
	end

	-- Next Floor Buy Pad (up to Floor 50!)
	if floorNum < GameConfig.MAX_FLOORS then
		local nextF = floorNum + 1
		local w = FloorConfig.FLOOR_WIDTH
		local elevX = -w / 2 + 9.5
		createBuyPad(st.RootModel, fCF * CFrame.new(elevX + 9, 1.2, -d / 2 + 6), string.format("Build Floor %d", nextF), GameConfig.GetFloorCost(nextF), player, function()
			spawnUpperFloor(player, st, baseCF, nextF)
		end)
	end
end

function TycoonService.SetupPlayerPlot(player: Player)
	local plot = PlotService.AssignPlot(player)
	if not plot then return end
	local buildingsFolder = workspace:FindFirstChild("PlayerBuildings") or (function()
		local f = Instance.new("Folder"); f.Name = "PlayerBuildings"; f.Parent = workspace; return f
	end)()
	local old = buildingsFolder:FindFirstChild("Tycoon_" .. tostring(player.UserId))
	if old then old:Destroy() end

	local root = Instance.new("Model")
	root.Name = "Tycoon_" .. tostring(player.UserId)
	root.Parent = buildingsFolder

	local baseCF = PlotService.GetBuildingCFrame(plot.Index)
	local state: TycoonPlayerState = {
		PlotIndex = plot.Index,
		OfficeBuilt = false,
		MaxFloor = 1,
		FloorDesksBuilt = { [1] = { false, false, false, false } },
		FloorEmployees = { [1] = {} },
		FloorDecorBuilt = { [1] = false },
		FloorDeskCFs = { [1] = generateFloorDeskCFs(baseCF, 1, plot.Index) },
		RootModel = root,
	}
	playerStates[player] = state

	createBuyPad(root, baseCF * CFrame.new(0, 0.55, 42), "Build Office Floor 1", 0, player, function()
		state.OfficeBuilt = true
		local shellFolder = Instance.new("Folder")
		shellFolder.Name = "OfficeShell"
		shellFolder.Parent = root
		buildFloor1Shell(shellFolder, baseCF)
		animateBuildParts(shellFolder)

		local w, d = FloorConfig.FLOOR_WIDTH, FloorConfig.FLOOR_DEPTH
		-- 2 Buyable Interior Decor Sets on Floor 1 (super detailed!)
		createBuyPad(root, baseCF * CFrame.new(-w / 2 + 12, 1.2, 24), "F1 Lounge & Cafe", 300, player, function()
			state.FloorDecorBuilt[1] = true
			local f = Instance.new("Folder"); f.Name = "FloorDecorA_1"; f.Parent = root
			buildThemedFloorDecor(f, baseCF, 2)
			animateBuildParts(f)
		end)
		createBuyPad(root, baseCF * CFrame.new(w / 2 - 12, 1.2, 24), "F1 Reception & Bistro", 550, player, function()
			local f = Instance.new("Folder"); f.Name = "FloorDecorB_1"; f.Parent = root
			buildConferenceAndBistro(f, baseCF, Color3.fromRGB(64, 152, 242), true)
			animateBuildParts(f)
		end)
		-- 2 Buyable Exterior Decor Sets sitting cleanly on the new Stone Plaza (Y = 1.05)!
		createBuyPad(root, baseCF * CFrame.new(-38, 1.05, d / 2 + 19), "Reflecting Pool Courtyard", 400, player, function()
			local f = Instance.new("Folder"); f.Name = "ExteriorDecor_Fountain"; f.Parent = root
			buildExteriorFountain(f, baseCF)
			animateBuildParts(f)
		end)
		createBuyPad(root, baseCF * CFrame.new(38, 1.05, d / 2 + 19), "VIP Parking & Sports Coupe", 900, player, function()
			local f = Instance.new("Folder"); f.Name = "ExteriorDecor_Parking"; f.Parent = root
			buildExteriorParking(f, baseCF)
			animateBuildParts(f)
		end)

		for slot = 1, 4 do
			local deskCF = state.FloorDeskCFs[1][slot]
			createBuyPad(root, deskCF * CFrame.new(0, 0.25, 0), "Work Desk " .. tostring(slot), GameConfig.GetDeskCost(1, slot), player, function()
				state.FloorDesksBuilt[1][slot] = true
				local df = Instance.new("Folder"); df.Name = "DeskWrap_F1_S" .. tostring(slot); df.Parent = root
				buildWorkstation(df, deskCF, "Desk_F1_S" .. tostring(slot), false, false)
				animateBuildParts(df)
			end)
		end

		local elevX = -w / 2 + 9.5
		createBuyPad(root, baseCF * CFrame.new(elevX, 1.2, -d / 2 + 6), "Build Floor 2 + Elevator", GameConfig.GetFloorCost(2), player, function()
			spawnUpperFloor(player, state, baseCF, 2)
		end)
	end)

	TycoonService.RecalculateIncome(player)
	syncToClient(player)
end

function TycoonService.ResetForRebirth(player: Player)
	TycoonService.SetupPlayerPlot(player)
end

function TycoonService.HandleHireEmployee(player: Player, floorNum: any, deskSlot: any, empId: any)
	if typeof(floorNum) ~= "number" or typeof(deskSlot) ~= "number" or typeof(empId) ~= "string" then return end
	local f = math.floor(floorNum)
	local s = math.floor(deskSlot)
	local st = playerStates[player]
	if not st or not st.OfficeBuilt or f < 1 or f > st.MaxFloor then return end
	if not st.FloorDesksBuilt[f] or not st.FloorDesksBuilt[f][s] then
		NotifyPlayer:FireClient(player, string.format("Build Floor %d Desk %d first!", f, s), "Error")
		return
	end

	if empId == "FIRE" then
		if not st.FloorEmployees[f][s] then return end
		local oldNpc = st.RootModel:FindFirstChild(string.format("DeskEmployee_F%d_S%d", f, s))
		if oldNpc then oldNpc:Destroy() end
		st.FloorEmployees[f][s] = nil
		TycoonService.RecalculateIncome(player)
		syncToClient(player)
		NotifyPlayer:FireClient(player, string.format("Fired employee from F%d Desk %d!", f, s), "Info")
		return
	end

	local entry = EmployeeDatabase.ById[empId]
	if not entry or not entry.Hireable then
		NotifyPlayer:FireClient(player, "Invalid employee!", "Error")
		return
	end
	if st.MaxFloor < entry.UnlockFloor then
		NotifyPlayer:FireClient(player, string.format("Unlock Floor %d to hire %s!", entry.UnlockFloor, entry.Name), "Error")
		return
	end
	-- Floor 50 CEO rules: CEO can ONLY be hired on Floor 50, and max 1 CEO!
	if entry.Id == "CEO" and f ~= GameConfig.MAX_FLOORS then
		NotifyPlayer:FireClient(player, "CEO can only be hired on Floor 100 Penthouse!", "Error")
		return
	end
	if f == GameConfig.MAX_FLOORS and entry.Id ~= "CEO" then
		NotifyPlayer:FireClient(player, "Floor 100 Penthouse is exclusively for the CEO!", "Error")
		return
	end
	if entry.MaxCount then
		local existingCount = 0
		for fi = 1, st.MaxFloor do
			local emps = st.FloorEmployees[fi]
			if emps then
				for si, eid in pairs(emps) do
					if eid == entry.Id and not (fi == f and si == s) then existingCount += 1 end
				end
			end
		end
		if existingCount >= entry.MaxCount then
			NotifyPlayer:FireClient(player, string.format("You can only hire %d %s!", entry.MaxCount, entry.Name), "Error")
			return
		end
	end

	if not CurrencyService.CanAfford(player, entry.HireCost) then
		NotifyPlayer:FireClient(player, "Need " .. GameConfig.FormatCash(entry.HireCost) .. "!", "Error")
		return
	end
	if not CurrencyService.CanAffordGems(player, entry.GemCost) then
		NotifyPlayer:FireClient(player, "Need " .. GameConfig.FormatGems(entry.GemCost) .. " Gems!", "Error")
		return
	end
	if not CurrencyService.SpendCash(player, entry.HireCost, "Hire_" .. entry.Id) then return end
	if entry.GemCost > 0 and not CurrencyService.SpendGems(player, entry.GemCost) then return end

	st.FloorEmployees[f][s] = entry.Id
	spawnSeatedEmployee(st.RootModel, entry.Id, f, s, st.FloorDeskCFs[f][s])
	TycoonService.RecalculateIncome(player)
	syncToClient(player)
	NotifyPlayer:FireClient(player, string.format("Hired %s on F%d Desk %d!", entry.Name, f, s), "Success")
end

-- Random Gem Drop Loop from working employees!
function TycoonService.StartGemDropLoop()
	task.spawn(function()
		while true do
			task.wait(6)
			for player, st in pairs(playerStates) do
				if not player.Parent then continue end
				local empCount = countEmployees(st)
				if empCount > 0 then
					local chance = math.min(0.95, CurrencyService.GetGemChance(player) + math.min(0.25, empCount * 0.015))
					if math.random() <= chance then
						local yield = CurrencyService.GetGemYield(player, st.MaxFloor)
						CurrencyService.AddGems(player, yield)
					end
				end
			end
		end
	end)
end

function TycoonService.HandleAutoBuyNext(player: Player): boolean
	local pads = activeBuyPads[player]
	if not pads then return false end
	local bestEntry: { Cost: number, Label: string, TryBuy: () -> boolean }? = nil
	for padModel, info in pairs(pads) do
		if not padModel.Parent then
			pads[padModel] = nil
		elseif info.Cost == 0 or CurrencyService.CanAfford(player, info.Cost) then
			if not bestEntry or info.Cost < bestEntry.Cost then
				bestEntry = info
			end
		end
	end
	if bestEntry then
		return bestEntry.TryBuy()
	end
	return false
end

function TycoonService.HandleAutoHireBest(player: Player): boolean
	local st = playerStates[player]
	if not st or not st.OfficeBuilt then return false end
	for f = 1, st.MaxFloor do
		local desks = st.FloorDesksBuilt[f]
		local emps = st.FloorEmployees[f]
		if desks and emps then
			for s, built in pairs(desks) do
				if built and not emps[s] then
					-- Pick highest-income affordable employee for this floor
					local bestEmp: any = nil
					for _, entry in ipairs(EmployeeDatabase.Ordered) do
						if not entry.Hireable or st.MaxFloor < entry.UnlockFloor then continue end
						if entry.Id == "CEO" and f ~= GameConfig.MAX_FLOORS then continue end
						if f == GameConfig.MAX_FLOORS and entry.Id ~= "CEO" then continue end
						if not CurrencyService.CanAfford(player, entry.HireCost) then continue end
						if entry.GemCost > 0 and not CurrencyService.CanAffordGems(player, entry.GemCost) then continue end
						if not bestEmp or entry.BaseIncome > bestEmp.BaseIncome then
							bestEmp = entry
						end
					end
					if bestEmp then
						TycoonService.HandleHireEmployee(player, f, s, bestEmp.Id)
						return true
					end
				end
			end
		end
	end
	return false
end

function TycoonService.CleanupPlayer(player: Player)
	activeBuyPads[player] = nil
	local st = playerStates[player]
	if st and st.RootModel then st.RootModel:Destroy() end
	playerStates[player] = nil
	padDebounce[player] = nil
end

return TycoonService
