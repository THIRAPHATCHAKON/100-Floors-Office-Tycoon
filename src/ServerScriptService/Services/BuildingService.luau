--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local GameConfig = require(Shared:WaitForChild("GameConfig"))
local FloorConfig = require(Shared:WaitForChild("FloorConfig"))
local RarityConfig = require(Shared:WaitForChild("RarityConfig"))
local EmployeeRigBuilder = require(Shared:WaitForChild("EmployeeRigBuilder"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))
local CurrencyService = require(script.Parent:WaitForChild("CurrencyService"))
local PlotService = require(script.Parent:WaitForChild("PlotService"))
local IncomeService = require(script.Parent:WaitForChild("IncomeService"))

local BuildingUpdated = Remotes:WaitForChild("BuildingUpdated") :: RemoteEvent
local NotifyPlayer = Remotes:WaitForChild("NotifyPlayer") :: RemoteEvent

local BuildingService = {}
local buildingsFolder = workspace:FindFirstChild("PlayerBuildings") :: Folder?
if not buildingsFolder then
	local f = Instance.new("Folder")
	f.Name = "PlayerBuildings"
	f.Parent = workspace
	buildingsFolder = f
end

local function makePart(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do (p :: any)[k] = v end
	return p
end

local function countUnlockedFloors(floors: { [number]: any }): number
	local count = 0
	for _ in pairs(floors) do count += 1 end
	return math.max(1, count)
end

local function buildWorkstation(parent: Instance, deskCF: CFrame, name: string, isBoss: boolean)
	local deskModel = Instance.new("Model")
	deskModel.Name = name
	deskModel.Parent = parent
	local dw = if isBoss then 9.2 else 7.2
	local dd = if isBoss then 3.8 else 3.2
	-- Sleek white tabletop + grey legs & side drawer cabinet
	makePart({ Name = "TableTop", Size = Vector3.new(dw, 0.28, dd), CFrame = deskCF * CFrame.new(0, 2.6, 0), Color = Color3.fromRGB(236, 238, 242), Material = Enum.Material.SmoothPlastic, Parent = deskModel })
	makePart({ Name = "DrawerCab", Size = Vector3.new(1.8, 2.45, dd - 0.3), CFrame = deskCF * CFrame.new(dw / 2 - 1.0, 1.225, 0), Color = Color3.fromRGB(184, 188, 196), Material = Enum.Material.SmoothPlastic, Parent = deskModel })
	for _, zOff in ipairs({ -dd / 2 + 0.35, dd / 2 - 0.35 }) do
		makePart({ Name = "Leg", Size = Vector3.new(0.22, 2.5, 0.22), CFrame = deskCF * CFrame.new(-dw / 2 + 0.4, 1.25, zOff), Color = Color3.fromRGB(118, 124, 134), Material = Enum.Material.Metal, Parent = deskModel })
	end
	-- Black PC tower on left side of desk
	makePart({ Name = "PCTower", Size = Vector3.new(0.85, 1.75, 1.85), CFrame = deskCF * CFrame.new(-dw / 2 + 0.9, 3.6, -0.35), Color = Color3.fromRGB(28, 30, 36), Material = Enum.Material.SmoothPlastic, Parent = deskModel })
	-- Monitors (3 for Boss, 2 for Employees) + keyboard
	local monXs = if isBoss then { -2.2, 0, 2.2 } else { -1.1, 1.1 }
	for i, mx in ipairs(monXs) do
		local yaw = if isBoss and i == 1 then math.rad(14) elseif isBoss and i == 3 then math.rad(-14) else 0
		local monCF = deskCF * CFrame.new(mx, 3.85, -0.55) * CFrame.Angles(0, yaw, 0)
		makePart({ Name = "MonitorBezel", Size = Vector3.new(2.05, 1.35, 0.14), CFrame = monCF, Color = Color3.fromRGB(24, 26, 32), Material = Enum.Material.SmoothPlastic, Parent = deskModel })
		makePart({ Name = "MonitorScreen", Size = Vector3.new(1.9, 1.2, 0.05), CFrame = monCF * CFrame.new(0, 0, 0.07), Color = Color3.fromRGB(36, 78, 96), Material = Enum.Material.Neon, CanCollide = false, Parent = deskModel })
		makePart({ Name = "MonitorStand", Size = Vector3.new(0.24, 0.65, 0.24), CFrame = deskCF * CFrame.new(mx, 3.05, -0.65), Color = Color3.fromRGB(40, 44, 52), Material = Enum.Material.Metal, Parent = deskModel })
	end
	makePart({ Name = "Keyboard", Size = Vector3.new(1.8, 0.1, 0.65), CFrame = deskCF * CFrame.new(0, 2.8, 0.65), Color = Color3.fromRGB(36, 38, 44), Material = Enum.Material.SmoothPlastic, Parent = deskModel })
	-- Coffee mug + sleek desk lamp
	makePart({ Name = "CoffeeMug", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.45, 0.36, 0.36), CFrame = deskCF * CFrame.new(dw / 2 - 1.1, 2.96, 0.7) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(48, 56, 72), Material = Enum.Material.SmoothPlastic, Parent = deskModel })
	makePart({ Name = "LampBase", Size = Vector3.new(0.6, 0.12, 0.6), CFrame = deskCF * CFrame.new(dw / 2 - 0.8, 2.8, -0.7), Color = Color3.fromRGB(42, 46, 54), Material = Enum.Material.Metal, Parent = deskModel })
	makePart({ Name = "LampStem", Size = Vector3.new(0.12, 1.5, 0.12), CFrame = deskCF * CFrame.new(dw / 2 - 0.8, 3.55, -0.7), Color = Color3.fromRGB(168, 174, 184), Material = Enum.Material.Metal, Parent = deskModel })
	makePart({ Name = "LampHead", Size = Vector3.new(0.75, 0.22, 0.45), CFrame = deskCF * CFrame.new(dw / 2 - 1.0, 4.25, -0.65) * CFrame.Angles(0, 0, math.rad(15)), Color = Color3.fromRGB(42, 46, 54), Material = Enum.Material.Metal, Parent = deskModel })
	-- Swivel office chair (playable Seat for Boss desk)
	local chairCF = deskCF * CFrame.new(0, 0, dd / 2 + 1.45)
	if isBoss then
		local seat = Instance.new("Seat")
		seat.Name = "BossChairSeat"
		seat.Anchored = true
		seat.Size = Vector3.new(2.1, 0.35, 2.0)
		-- Face -Z (directly toward the 3 monitors & keyboard, back against ChairBack)
		seat.CFrame = chairCF * CFrame.new(0, 1.65, 0)
		seat.Color = Color3.fromRGB(38, 42, 50)
		seat.Material = Enum.Material.SmoothPlastic
		seat.Parent = deskModel

		-- 3D Rectangular Glowing Light-Green Aura around the Boss Desk
		local zoneW, zoneD, auraH = dw + 3.2, dd + 4.8, 2.8
		local zoneCF = deskCF * CFrame.new(0, 0.06, 1.35)
		local glowColor = Color3.fromRGB(116, 255, 162)
		local borderT = 0.24
		local fillPad = makePart({ Name = "WorkZoneFill", Size = Vector3.new(zoneW, 0.05, zoneD), CFrame = zoneCF, Color = glowColor, Material = Enum.Material.Neon, Transparency = 0.86, CanCollide = false, Parent = deskModel })

		local function addAuraWall(wallName: string, wallSize: Vector3, wallCF: CFrame, faces: { Enum.NormalId })
			local wall = makePart({ Name = wallName, Size = wallSize, CFrame = wallCF, Transparency = 1, CanCollide = false, CastShadow = false, Parent = deskModel })
			for _, face in ipairs(faces) do
				local sg = Instance.new("SurfaceGui")
				sg.Face = face
				sg.LightInfluence = 0
				sg.Brightness = 1.6
				sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
				sg.PixelsPerStud = 20
				sg.Parent = wall
				local fr = Instance.new("Frame")
				fr.Size = UDim2.fromScale(1, 1)
				fr.BackgroundColor3 = glowColor
				fr.BorderSizePixel = 0
				fr.Parent = sg
				local grad = Instance.new("UIGradient")
				grad.Rotation = -90
				grad.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.35),
					NumberSequenceKeypoint.new(0.45, 0.72),
					NumberSequenceKeypoint.new(1, 1),
				})
				grad.Parent = fr
			end
		end

		-- Base neon border + 4 rising 3D gradient aura walls
		makePart({ Name = "WorkZoneBorderN", Size = Vector3.new(zoneW + borderT, 0.12, borderT), CFrame = zoneCF * CFrame.new(0, 0.04, -zoneD / 2), Color = glowColor, Material = Enum.Material.Neon, Transparency = 0.1, CanCollide = false, Parent = deskModel })
		makePart({ Name = "WorkZoneBorderS", Size = Vector3.new(zoneW + borderT, 0.12, borderT), CFrame = zoneCF * CFrame.new(0, 0.04, zoneD / 2), Color = glowColor, Material = Enum.Material.Neon, Transparency = 0.1, CanCollide = false, Parent = deskModel })
		makePart({ Name = "WorkZoneBorderW", Size = Vector3.new(borderT, 0.12, zoneD), CFrame = zoneCF * CFrame.new(-zoneW / 2, 0.04, 0), Color = glowColor, Material = Enum.Material.Neon, Transparency = 0.1, CanCollide = false, Parent = deskModel })
		makePart({ Name = "WorkZoneBorderE", Size = Vector3.new(borderT, 0.12, zoneD), CFrame = zoneCF * CFrame.new(zoneW / 2, 0.04, 0), Color = glowColor, Material = Enum.Material.Neon, Transparency = 0.1, CanCollide = false, Parent = deskModel })

		addAuraWall("WorkZoneAuraN", Vector3.new(zoneW, auraH, 0.06), zoneCF * CFrame.new(0, auraH / 2, -zoneD / 2), { Enum.NormalId.Front, Enum.NormalId.Back })
		addAuraWall("WorkZoneAuraS", Vector3.new(zoneW, auraH, 0.06), zoneCF * CFrame.new(0, auraH / 2, zoneD / 2), { Enum.NormalId.Front, Enum.NormalId.Back })
		addAuraWall("WorkZoneAuraW", Vector3.new(0.06, auraH, zoneD), zoneCF * CFrame.new(-zoneW / 2, auraH / 2, 0), { Enum.NormalId.Left, Enum.NormalId.Right })
		addAuraWall("WorkZoneAuraE", Vector3.new(0.06, auraH, zoneD), zoneCF * CFrame.new(zoneW / 2, auraH / 2, 0), { Enum.NormalId.Left, Enum.NormalId.Right })

		-- Gently rising glowing green aura sparkles
		local emitter = Instance.new("ParticleEmitter")
		emitter.Name = "WorkZoneSparkles"
		emitter.Color = ColorSequence.new(glowColor)
		emitter.LightEmission = 1
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.5, 0.18), NumberSequenceKeypoint.new(1, 0) })
		emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		emitter.Lifetime = NumberRange.new(1.2, 2.0)
		emitter.Rate = 16
		emitter.Speed = NumberRange.new(1.2, 2.4)
		emitter.EmissionDirection = Enum.NormalId.Top
		emitter.Parent = fillPad
	else
		makePart({ Name = "ChairSeat", Size = Vector3.new(1.9, 0.3, 1.8), CFrame = chairCF * CFrame.new(0, 1.6, 0), Color = Color3.fromRGB(44, 48, 56), Material = Enum.Material.SmoothPlastic, Parent = deskModel })
	end
	makePart({ Name = "ChairBack", Size = Vector3.new(1.9, 2.2, 0.28), CFrame = chairCF * CFrame.new(0, 2.8, 0.85), Color = Color3.fromRGB(38, 42, 50), Material = Enum.Material.SmoothPlastic, Parent = deskModel })
	makePart({ Name = "ChairPost", Size = Vector3.new(0.32, 1.5, 0.32), CFrame = chairCF * CFrame.new(0, 0.75, 0), Color = Color3.fromRGB(54, 58, 66), Material = Enum.Material.Metal, Parent = deskModel })
end

local function buildOfficeDecor(floorModel: Model, floorCF: CFrame, w: number, h: number, d: number)
	-- Matching dark walnut wood ceiling panels + architectural wood beams
	makePart({ Name = "WoodCeiling", Size = Vector3.new(w - 1, 0.4, d - 1), CFrame = floorCF * CFrame.new(0, h + 0.65, 0), Color = Color3.fromRGB(86, 62, 46), Material = Enum.Material.WoodPlanks, Parent = floorModel })
	for _, bx in ipairs({ -16, 0, 16 }) do
		makePart({ Name = "CeilingBeam", Size = Vector3.new(0.9, 0.7, d - 1.2), CFrame = floorCF * CFrame.new(bx, h + 0.25, 0), Color = Color3.fromRGB(64, 44, 32), Material = Enum.Material.Wood, Parent = floorModel })
	end
	-- Crisp dark wall baseboards along back, left & right walls
	makePart({ Name = "BaseboardBack", Size = Vector3.new(w - 1, 0.65, 0.25), CFrame = floorCF * CFrame.new(0, 1.32, -d / 2 + 1.12), Color = Color3.fromRGB(58, 62, 70), Material = Enum.Material.SmoothPlastic, Parent = floorModel })
	makePart({ Name = "BaseboardLeft", Size = Vector3.new(0.25, 0.65, d - 1), CFrame = floorCF * CFrame.new(-w / 2 + 1.12, 1.32, 0), Color = Color3.fromRGB(58, 62, 70), Material = Enum.Material.SmoothPlastic, Parent = floorModel })
	makePart({ Name = "BaseboardRight", Size = Vector3.new(0.25, 0.65, d - 1), CFrame = floorCF * CFrame.new(w / 2 - 1.12, 1.32, 0), Color = Color3.fromRGB(58, 62, 70), Material = Enum.Material.SmoothPlastic, Parent = floorModel })

	-- Modern woven center aisle rug leading toward Boss Desk
	makePart({ Name = "CenterRug", Size = Vector3.new(11, 0.08, 19), CFrame = floorCF * CFrame.new(0, 1.04, 3.5), Color = Color3.fromRGB(72, 78, 88), Material = Enum.Material.Fabric, CanCollide = false, Parent = floorModel })
	makePart({ Name = "CenterRugTrim", Size = Vector3.new(11.6, 0.06, 19.6), CFrame = floorCF * CFrame.new(0, 1.03, 3.5), Color = Color3.fromRGB(52, 56, 64), Material = Enum.Material.Fabric, CanCollide = false, Parent = floorModel })

	-- Glass coffee table + mini plant in front of the white sofa
	makePart({ Name = "CoffeeTableTop", Size = Vector3.new(2.6, 0.14, 5.2), CFrame = floorCF * CFrame.new(-w / 2 + 6.6, 2.25, 5.5), Color = Color3.fromRGB(168, 196, 212), Material = Enum.Material.Glass, Transparency = 0.45, Parent = floorModel })
	for _, zOff in ipairs({ -2.2, 2.2 }) do
		makePart({ Name = "CoffeeTableLeg", Size = Vector3.new(2.2, 1.2, 0.18), CFrame = floorCF * CFrame.new(-w / 2 + 6.6, 1.6, 5.5 + zOff), Color = Color3.fromRGB(48, 52, 60), Material = Enum.Material.Metal, Parent = floorModel })
	end
	makePart({ Name = "MiniVase", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.7, 0.55, 0.55), CFrame = floorCF * CFrame.new(-w / 2 + 6.6, 2.68, 5.5) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(232, 236, 240), Material = Enum.Material.SmoothPlastic, Parent = floorModel })
	makePart({ Name = "MiniPlant", Shape = Enum.PartType.Ball, Size = Vector3.new(1.0, 1.0, 1.0), CFrame = floorCF * CFrame.new(-w / 2 + 6.6, 3.3, 5.5), Color = Color3.fromRGB(72, 152, 74), Material = Enum.Material.LeafyGrass, CanCollide = false, Parent = floorModel })

	-- Tall corner indoor ficus plants
	for _, pPos in ipairs({ Vector3.new(w / 2 - 2.6, 1, -d / 2 + 2.6), Vector3.new(-w / 2 + 2.6, 1, -d / 2 + 2.6) }) do
		makePart({ Name = "CornerPot", Size = Vector3.new(1.8, 2.0, 1.8), CFrame = floorCF * CFrame.new(pPos + Vector3.new(0, 1.0, 0)), Color = Color3.fromRGB(58, 62, 70), Material = Enum.Material.SmoothPlastic, Parent = floorModel })
		makePart({ Name = "CornerPlant", Shape = Enum.PartType.Ball, Size = Vector3.new(2.6, 3.8, 2.6), CFrame = floorCF * CFrame.new(pPos + Vector3.new(0, 3.6, 0)), Color = Color3.fromRGB(68, 142, 66), Material = Enum.Material.LeafyGrass, CanCollide = false, Parent = floorModel })
	end

	-- White tufted lounge sofa against left wall + 3 framed wall art panels above it
	local sofaCF = floorCF * CFrame.new(-w / 2 + 2.8, 1, 5.5) * CFrame.Angles(0, math.rad(90), 0)
	local sofaSeat = Instance.new("Seat")
	sofaSeat.Name = "LoungeSofa"
	sofaSeat.Anchored = true
	sofaSeat.Size = Vector3.new(10.5, 1.1, 3.0)
	sofaSeat.CFrame = sofaCF * CFrame.new(0, 0.9, 0)
	sofaSeat.Color = Color3.fromRGB(224, 226, 230)
	sofaSeat.Material = Enum.Material.Fabric
	sofaSeat.Parent = floorModel
	makePart({ Name = "SofaBack", Size = Vector3.new(10.5, 2.2, 0.65), CFrame = sofaCF * CFrame.new(0, 2.1, -1.2), Color = Color3.fromRGB(218, 220, 226), Material = Enum.Material.Fabric, Parent = floorModel })
	for _, s in ipairs({ -1, 1 }) do
		makePart({ Name = "SofaArm", Size = Vector3.new(0.65, 1.8, 3.0), CFrame = sofaCF * CFrame.new(s * 5.0, 1.5, 0), Color = Color3.fromRGB(218, 220, 226), Material = Enum.Material.Fabric, Parent = floorModel })
	end
	local artColors = { Color3.fromRGB(68, 128, 86), Color3.fromRGB(214, 152, 74), Color3.fromRGB(76, 146, 98) }
	for i, c in ipairs(artColors) do
		makePart({ Name = "WallArt_" .. tostring(i), Size = Vector3.new(0.2, 3.4, 2.8), CFrame = floorCF * CFrame.new(-w / 2 + 1.15, 7.6, 1.8 + (i - 1) * 3.4), Color = c, Material = Enum.Material.SmoothPlastic, Parent = floorModel })
	end

	-- Water cooler near back-left
	local wcX = -w / 2 + 11.5
	makePart({ Name = "WaterCoolerBody", Size = Vector3.new(1.7, 3.4, 1.7), CFrame = floorCF * CFrame.new(wcX, 2.7, -d / 2 + 2.2), Color = Color3.fromRGB(226, 230, 236), Material = Enum.Material.SmoothPlastic, Parent = floorModel })
	makePart({ Name = "WaterJug", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.0, 1.45, 1.45), CFrame = floorCF * CFrame.new(wcX, 5.3, -d / 2 + 2.2) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(98, 178, 236), Material = Enum.Material.Glass, Transparency = 0.35, Parent = floorModel })

	-- Dark-grey filing bookshelf + office printer against back-right wall
	local shelfX = w / 2 - 14.5
	makePart({ Name = "FilingShelf", Size = Vector3.new(6.8, 5.8, 1.8), CFrame = floorCF * CFrame.new(shelfX, 3.9, -d / 2 + 2.0), Color = Color3.fromRGB(48, 52, 60), Material = Enum.Material.SmoothPlastic, Parent = floorModel })
	for row = 1, 2 do
		for b = 1, 5 do
			makePart({ Name = "Binder", Size = Vector3.new(0.55, 1.4, 1.2), CFrame = floorCF * CFrame.new(shelfX - 2.6 + b * 0.9, 1.8 + row * 1.9, -d / 2 + 2.2), Color = if (b + row) % 2 == 0 then Color3.fromRGB(224, 226, 230) else Color3.fromRGB(196, 170, 118), Material = Enum.Material.SmoothPlastic, Parent = floorModel })
		end
	end
	local prX = w / 2 - 7.8
	makePart({ Name = "PrinterBase", Size = Vector3.new(2.8, 3.4, 2.6), CFrame = floorCF * CFrame.new(prX, 2.7, -d / 2 + 2.5), Color = Color3.fromRGB(216, 220, 226), Material = Enum.Material.SmoothPlastic, Parent = floorModel })
	makePart({ Name = "PrinterTop", Size = Vector3.new(3.0, 0.7, 2.7), CFrame = floorCF * CFrame.new(prX, 4.75, -d / 2 + 2.5), Color = Color3.fromRGB(72, 78, 88), Material = Enum.Material.SmoothPlastic, Parent = floorModel })
end

local function spawnVisualEmployee(floorModel: Model, emp: any, slotIndex: number, deskCF: CFrame)
	local rInfo = RarityConfig.ByName[emp.Rarity] or RarityConfig.Ordered[1]
	local npc = EmployeeRigBuilder.BuildR15(emp, false)
	npc.Name = "Employee_" .. emp.Uid
	local hrp = npc:FindFirstChild("HumanoidRootPart") :: BasePart?
	if hrp then hrp.Anchored = true end

	-- Hide default Humanoid name/health bar & disable standing physics so sitting pose stays locked
	local hum = npc:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.PlatformStand = true
		hum.Sit = true
	end

	-- Pose R15 Motor6D joints into a real seated position (bent knees on chair + hands over keyboard)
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
	local leftShoulder: Motor6D? = nil
	local rightShoulder: Motor6D? = nil
	local baseLeftC0: CFrame? = nil
	local baseRightC0: CFrame? = nil
	for _, d in ipairs(npc:GetDescendants()) do
		if d:IsA("Motor6D") and poseAngles[d.Name] then
			d.C0 = d.C0 * poseAngles[d.Name]
			if d.Name == "LeftShoulder" then
				leftShoulder = d
				baseLeftC0 = d.C0
			elseif d.Name == "RightShoulder" then
				rightShoulder = d
				baseRightC0 = d.C0
			end
		end
	end

	npc:PivotTo(deskCF * CFrame.new(0, 2.55, 2.65))
	npc.Parent = floorModel

	-- Gentle alternating typing hand animation while working at the desk
	if leftShoulder and rightShoulder and baseLeftC0 and baseRightC0 then
		task.spawn(function()
			local t = slotIndex * 1.3
			while npc.Parent and leftShoulder.Parent and rightShoulder.Parent do
				t += 0.08
				local swingL = math.sin(t * 7) * math.rad(14)
				local swingR = math.sin(t * 7 + math.pi) * math.rad(14)
				leftShoulder.C0 = baseLeftC0 * CFrame.Angles(swingL, 0, 0)
				rightShoulder.C0 = baseRightC0 * CFrame.Angles(swingR, 0, 0)
				task.wait(0.05)
			end
		end)
	end

	local head = npc:FindFirstChild("Head") :: BasePart?
	if head then
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.new(0, 150, 0, 46)
		bb.StudsOffset = Vector3.new(0, 2.4, 0)
		bb.MaxDistance = 65
		bb.Parent = head
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 0.22
		lbl.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
		lbl.Font = Enum.Font.GothamBold
		lbl.Text = string.format("%s\n+%s/s", emp.DisplayName or emp.Name or emp.Profession, GameConfig.FormatCash(emp.BaseIncome or 0))
		lbl.TextColor3 = rInfo.Color
		lbl.TextScaled = true
		lbl.Parent = bb
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = lbl
	end
	npc:SetAttribute("SlotIndex", slotIndex)
end

local function buildFloorModel(buildingModel: Model, baseCF: CFrame, floorNum: number, floorData: any, employees: { [string]: any })
	local existing = buildingModel:FindFirstChild("Floor_" .. tostring(floorNum))
	if existing then existing:Destroy() end
	local theme = FloorConfig.GetFloor(floorNum)
	if not theme then return end
	local w, h, d = FloorConfig.FLOOR_WIDTH, FloorConfig.FLOOR_HEIGHT, FloorConfig.FLOOR_DEPTH
	local floorCF = baseCF * CFrame.new(0, (floorNum - 1) * (h + 1), 0)
	local floorModel = Instance.new("Model")
	floorModel.Name = "Floor_" .. tostring(floorNum)
	floorModel.Parent = buildingModel

	local concreteColor = Color3.fromRGB(136, 142, 152)
	local frameBlack = Color3.fromRGB(24, 26, 30)
	local glassTint = Color3.fromRGB(128, 152, 174)
	local frontZ = d / 2 - 0.5

	-- Floor slab, ceiling slab & sleek modern light-grey concrete shell
	local slab = makePart({ Name = "FloorSlab", Size = Vector3.new(w, 1, d), CFrame = floorCF * CFrame.new(0, 0.5, 0), Color = theme.FloorColor, Material = theme.FloorMaterial, Parent = floorModel })
	makePart({ Name = "CeilingSlab", Size = Vector3.new(w + 4.4, 1.4, d + 1.2), CFrame = floorCF * CFrame.new(0, h + 1.5, 0), Color = concreteColor, Material = Enum.Material.Concrete, Parent = floorModel })
	makePart({ Name = "BackWall", Size = Vector3.new(w, h, 1), CFrame = floorCF * CFrame.new(0, h / 2 + 1, -d / 2 + 0.5), Color = theme.WallColor, Material = Enum.Material.SmoothPlastic, Parent = floorModel })
	makePart({ Name = "LeftWall", Size = Vector3.new(1, h, d), CFrame = floorCF * CFrame.new(-w / 2 + 0.5, h / 2 + 1, 0), Color = theme.WallColor, Material = Enum.Material.SmoothPlastic, Parent = floorModel })
	makePart({ Name = "RightWall", Size = Vector3.new(1, h, d), CFrame = floorCF * CFrame.new(w / 2 - 0.5, h / 2 + 1, 0), Color = theme.WallColor, Material = Enum.Material.SmoothPlastic, Parent = floorModel })

	-- Outer architectural concrete side pillars framing the glass facade
	for _, s in ipairs({ -1, 1 }) do
		makePart({ Name = if s < 0 then "OuterPillarLeft" else "OuterPillarRight", Size = Vector3.new(2.4, h + 2.2, d + 1.0), CFrame = floorCF * CFrame.new(s * (w / 2 + 1.1), (h + 2.2) / 2, 0), Color = concreteColor, Material = Enum.Material.Concrete, Parent = floorModel })
	end

	-- Full-width black-framed curtain wall glass facade (symmetrical with centered double entrance door on Floor 1)
	makePart({ Name = "FacadeTopBar", Size = Vector3.new(w, 0.65, 0.7), CFrame = floorCF * CFrame.new(0, h + 0.7, frontZ), Color = frameBlack, Material = Enum.Material.Metal, Parent = floorModel })
	makePart({ Name = "FacadeBottomBar", Size = Vector3.new(w, 0.55, 0.7), CFrame = floorCF * CFrame.new(0, 1.25, frontZ), Color = frameBlack, Material = Enum.Material.Metal, CanCollide = false, Parent = floorModel })

	if floorNum == 1 then
		local doorW = 10
		local doorH = 8.8
		local sideW = (w - doorW) / 2 -- 22 studs on each side
		local sideBays = 3
		local sideBayW = sideW / sideBays

		-- Left & Right symmetrical glass windows + black mullions
		for _, s in ipairs({ -1, 1 }) do
			for i = 0, sideBays do
				local mx = s * (doorW / 2 + i * sideBayW)
				makePart({ Name = "Mullion", Size = Vector3.new(0.55, h, 0.75), CFrame = floorCF * CFrame.new(mx, h / 2 + 1, frontZ), Color = frameBlack, Material = Enum.Material.Metal, Parent = floorModel })
			end
			for b = 1, sideBays do
				local bx = s * (doorW / 2 + (b - 0.5) * sideBayW)
				makePart({ Name = "GlassPane", Size = Vector3.new(sideBayW - 0.5, h - 0.6, 0.28), CFrame = floorCF * CFrame.new(bx, h / 2 + 1, frontZ), Color = glassTint, Material = Enum.Material.Glass, Transparency = 0.58, Parent = floorModel })
			end
			-- Symmetrical planter boxes + neat shrubs on both left & right of entrance
			local planterX = s * (doorW / 2 + sideW / 2)
			makePart({ Name = "PlanterBox", Size = Vector3.new(sideW - 1.2, 1.2, 2.2), CFrame = floorCF * CFrame.new(planterX, 0.6, frontZ + 1.4), Color = Color3.fromRGB(52, 56, 64), Material = Enum.Material.Concrete, Parent = floorModel })
			for p = 1, 4 do
				local sx = s * (doorW / 2 + 1.0 + (p - 0.5) * ((sideW - 2.0) / 4))
				makePart({ Name = "PlanterShrub", Shape = Enum.PartType.Ball, Size = Vector3.new(2.3, 2.1, 2.1), CFrame = floorCF * CFrame.new(sx, 1.85, frontZ + 1.4), Color = Color3.fromRGB(64, 134, 62), Material = Enum.Material.LeafyGrass, CanCollide = false, Parent = floorModel })
			end
		end

		-- Centered double glass entrance doors (10 studs wide = two 5-stud leaves)
		local transomH = h - doorH - 0.5
		makePart({ Name = "DoorTransomGlass", Size = Vector3.new(doorW - 0.5, transomH, 0.28), CFrame = floorCF * CFrame.new(0, 1 + doorH + 0.5 + transomH / 2, frontZ), Color = glassTint, Material = Enum.Material.Glass, Transparency = 0.58, Parent = floorModel })
		makePart({ Name = "DoorHeaderBar", Size = Vector3.new(doorW + 0.6, 0.65, 0.9), CFrame = floorCF * CFrame.new(0, 1 + doorH + 0.25, frontZ), Color = frameBlack, Material = Enum.Material.Metal, Parent = floorModel })
		makePart({ Name = "DoorAwning", Size = Vector3.new(doorW + 2.4, 0.45, 3.4), CFrame = floorCF * CFrame.new(0, 1 + doorH + 0.35, frontZ + 1.8), Color = Color3.fromRGB(48, 52, 60), Material = Enum.Material.Metal, Parent = floorModel })
		for _, s in ipairs({ -1, 1 }) do
			local leafX = s * (doorW / 4)
			makePart({ Name = "GlassDoor", Size = Vector3.new(doorW / 2 - 0.4, doorH, 0.24), CFrame = floorCF * CFrame.new(leafX, 1 + doorH / 2, frontZ), Color = Color3.fromRGB(162, 194, 214), Material = Enum.Material.Glass, Transparency = 0.7, CanCollide = false, Parent = floorModel })
			local hx = s * 0.75
			makePart({ Name = "DoorHandleOut", Size = Vector3.new(0.22, 2.6, 0.3), CFrame = floorCF * CFrame.new(hx, 4.8, frontZ + 0.28), Color = Color3.fromRGB(224, 228, 234), Material = Enum.Material.Metal, CanCollide = false, Parent = floorModel })
			makePart({ Name = "DoorHandleIn", Size = Vector3.new(0.22, 2.6, 0.3), CFrame = floorCF * CFrame.new(hx, 4.8, frontZ - 0.28), Color = Color3.fromRGB(224, 228, 234), Material = Enum.Material.Metal, CanCollide = false, Parent = floorModel })
		end
		makePart({ Name = "WelcomeMat", Size = Vector3.new(doorW - 0.8, 0.12, 3.6), CFrame = floorCF * CFrame.new(0, 0.48, frontZ + 2.4), Color = Color3.fromRGB(46, 50, 58), Material = Enum.Material.Fabric, CanCollide = false, Parent = floorModel })
		makePart({ Name = "EntryApron", Size = Vector3.new(w + 4.4, 0.35, 6), CFrame = floorCF * CFrame.new(0, 0.25, frontZ + 3.2), Color = Color3.fromRGB(78, 84, 94), Material = Enum.Material.Concrete, Parent = floorModel })
	else
		local bays = 6
		local bayW = w / bays
		for i = 0, bays do
			local mx = -w / 2 + i * bayW
			makePart({ Name = "Mullion_" .. tostring(i), Size = Vector3.new(0.55, h, 0.75), CFrame = floorCF * CFrame.new(mx, h / 2 + 1, frontZ), Color = frameBlack, Material = Enum.Material.Metal, Parent = floorModel })
		end
		for b = 1, bays do
			local bx = -w / 2 + (b - 0.5) * bayW
			makePart({ Name = "GlassPane_" .. tostring(b), Size = Vector3.new(bayW - 0.5, h - 0.6, 0.28), CFrame = floorCF * CFrame.new(bx, h / 2 + 1, frontZ), Color = glassTint, Material = Enum.Material.Glass, Transparency = 0.58, Parent = floorModel })
		end
	end

	-- Full-width sleek dark-grey fascia banner cleanly spanning between the outer pillars
	local bannerPart = makePart({
		Name = "FloorSign",
		Size = Vector3.new(w, 2.8, 0.7),
		CFrame = floorCF * CFrame.new(0, h - 0.3, frontZ + 0.55),
		Color = Color3.fromRGB(58, 64, 74),
		Material = Enum.Material.SmoothPlastic,
		Parent = floorModel,
	})
	local sGui = Instance.new("SurfaceGui")
	sGui.Face = Enum.NormalId.Back
	sGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sGui.PixelsPerStud = 36
	sGui.Parent = bannerPart
	local sLbl = Instance.new("TextLabel")
	sLbl.Size = UDim2.new(0.92, 0, 0.82, 0)
	sLbl.Position = UDim2.new(0.04, 0, 0.09, 0)
	sLbl.BackgroundTransparency = 1
	sLbl.Font = Enum.Font.GothamBold
	sLbl.Text = if floorNum == 1 then string.format("%s", string.upper(theme.Name)) else string.format("FLOOR %d • %s", floorNum, string.upper(theme.Name))
	sLbl.TextColor3 = Color3.fromRGB(224, 228, 236)
	sLbl.TextScaled = true
	sLbl.Parent = sGui

	-- Interior details: modern stainless elevator + dark-wood ceiling, sofa, water cooler, bookshelf & printer
	local elevX = -w / 2 + 5.5
	makePart({ Name = "ElevatorFrame", Size = Vector3.new(6.2, 9.2, 0.8), CFrame = floorCF * CFrame.new(elevX, 5.6, -d / 2 + 1.3), Color = Color3.fromRGB(116, 122, 134), Material = Enum.Material.Metal, Parent = floorModel })
	makePart({ Name = "ElevatorDoorL", Size = Vector3.new(2.5, 8.2, 0.4), CFrame = floorCF * CFrame.new(elevX - 1.35, 5.1, -d / 2 + 1.75), Color = Color3.fromRGB(174, 180, 190), Material = Enum.Material.Metal, Parent = floorModel })
	makePart({ Name = "ElevatorDoorR", Size = Vector3.new(2.5, 8.2, 0.4), CFrame = floorCF * CFrame.new(elevX + 1.35, 5.1, -d / 2 + 1.75), Color = Color3.fromRGB(174, 180, 190), Material = Enum.Material.Metal, Parent = floorModel })
	buildOfficeDecor(floorModel, floorCF, w, h, d)

	-- Soft warm ceiling downlights
	for _, lx in ipairs({ -15, 0, 15 }) do
		local lightPart = makePart({ Name = "CeilingLight", Size = Vector3.new(4, 0.2, 2.2), CFrame = floorCF * CFrame.new(lx, h + 0.42, 0), Color = Color3.fromRGB(230, 224, 210), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = floorModel })
		local ptLight = Instance.new("PointLight")
		ptLight.Brightness = 0.48
		ptLight.Range = 36
		ptLight.Color = theme.LightColor
		ptLight.Parent = lightPart
	end

	-- 5 Workstations total: 1 Boss Desk (Player's own desk, 3 monitors + Seat) + 4 Employee Desks (2 monitors each)
	buildWorkstation(floorModel, floorCF * CFrame.new(0, 1, -d / 2 + 7.5), "BossDesk", true)

	local empDeskPositions = {
		Vector3.new(-13.5, 1, -2.5),
		Vector3.new(13.5, 1, -2.5),
		Vector3.new(-13.5, 1, 7.5),
		Vector3.new(13.5, 1, 7.5),
	}
	local assignedIds: { string } = (floorData and floorData.AssignedEmployeeIds) or {}
	for idx = 1, math.min(theme.MaxSlots, #empDeskPositions) do
		local deskCF = floorCF * CFrame.new(empDeskPositions[idx])
		buildWorkstation(floorModel, deskCF, "Desk_" .. tostring(idx), false)
		local assignedUid = assignedIds[idx]
		if assignedUid and employees[assignedUid] then spawnVisualEmployee(floorModel, employees[assignedUid], idx, deskCF) end
	end
	floorModel.PrimaryPart = slab
end

local function syncBuildingToClient(player: Player)
	local profile = DataManager.GetProfile(player)
	local plot = PlotService.GetPlayerPlot(player)
	if not profile then return end
	BuildingUpdated:FireClient(player, { UnlockedFloors = countUnlockedFloors(profile.Floors), Floors = profile.Floors, PlotIndex = if plot then plot.Index else nil })
end

function BuildingService.AssignPlot(player: Player)
	local profile = DataManager.GetProfile(player)
	if not profile then return end
	local plot = PlotService.AssignPlot(player)
	if not plot then return end
	local baseCF = PlotService.GetBuildingCFrame(plot.Index)
	local buildingModel = Instance.new("Model")
	buildingModel.Name = "Building_" .. tostring(player.UserId)
	buildingModel.Parent = buildingsFolder
	local unlocked = countUnlockedFloors(profile.Floors)
	for floorNum = 1, unlocked do
		if not profile.Floors[floorNum] then
			local theme = FloorConfig.GetFloor(floorNum)
			profile.Floors[floorNum] = { Level = 1, Theme = if theme then theme.Name else "Basic Office", MaxSlots = if theme then theme.MaxSlots else 3, AssignedEmployeeIds = {} }
		end
		buildFloorModel(buildingModel, baseCF, floorNum, profile.Floors[floorNum], profile.Employees)
	end
	syncBuildingToClient(player)
end

function BuildingService.ReleasePlot(player: Player)
	PlotService.ReleasePlot(player)
	if buildingsFolder then
		local b = buildingsFolder:FindFirstChild("Building_" .. tostring(player.UserId))
		if b then b:Destroy() end
	end
end

function BuildingService.HandleBuyFloor(player: Player)
	local profile = DataManager.GetProfile(player)
	local plot = PlotService.GetPlayerPlot(player)
	if not profile or not plot then return end
	local nextFloorNum = countUnlockedFloors(profile.Floors) + 1
	local nextTheme = FloorConfig.GetFloor(nextFloorNum)
	if not nextTheme then NotifyPlayer:FireClient(player, "You already unlocked all available floors!", "Info") return end
	if not CurrencyService.CanAfford(player, nextTheme.Price) then NotifyPlayer:FireClient(player, "Not enough cash! Need " .. GameConfig.FormatCash(nextTheme.Price), "Error") return end
	if not CurrencyService.SpendCash(player, nextTheme.Price, "BuyFloor_" .. tostring(nextFloorNum)) then return end
	profile.Floors[nextFloorNum] = { Level = 1, Theme = nextTheme.Name, MaxSlots = nextTheme.MaxSlots, AssignedEmployeeIds = {} }
	local buildingModel = buildingsFolder and buildingsFolder:FindFirstChild("Building_" .. tostring(player.UserId))
	if buildingModel and buildingModel:IsA("Model") then
		buildFloorModel(buildingModel, PlotService.GetBuildingCFrame(plot.Index), nextFloorNum, profile.Floors[nextFloorNum], profile.Employees)
	end
	IncomeService.RecalculateIncome(player)
	NotifyPlayer:FireClient(player, string.format("Unlocked Floor %d: %s!", nextFloorNum, nextTheme.Name), "Success")
	syncBuildingToClient(player)
end

local function isEmployeeAssignedAnywhere(floors: { [number]: any }, employeeUid: string): number?
	for floorNum, fData in pairs(floors) do
		for _, uid in ipairs(fData.AssignedEmployeeIds or {}) do
			if uid == employeeUid then return floorNum end
		end
	end
	return nil
end

function BuildingService.HandleAssignEmployee(player: Player, floorIndex: any, employeeUid: any)
	if typeof(floorIndex) ~= "number" or typeof(employeeUid) ~= "string" then return end
	local floorNum = math.floor(floorIndex)
	local profile = DataManager.GetProfile(player)
	local plot = PlotService.GetPlayerPlot(player)
	if not profile or not plot then return end
	local floorData = profile.Floors[floorNum]
	local theme = FloorConfig.GetFloor(floorNum)
	if not floorData or not theme or not profile.Employees[employeeUid] then return end
	local alreadyFloor = isEmployeeAssignedAnywhere(profile.Floors, employeeUid)
	if alreadyFloor then NotifyPlayer:FireClient(player, string.format("Employee already assigned to Floor %d!", alreadyFloor), "Error") return end
	if #floorData.AssignedEmployeeIds >= theme.MaxSlots then NotifyPlayer:FireClient(player, string.format("Floor %d is full (%d/%d)!", floorNum, theme.MaxSlots, theme.MaxSlots), "Error") return end
	table.insert(floorData.AssignedEmployeeIds, employeeUid)
	local buildingModel = buildingsFolder and buildingsFolder:FindFirstChild("Building_" .. tostring(player.UserId))
	if buildingModel and buildingModel:IsA("Model") then
		buildFloorModel(buildingModel, PlotService.GetBuildingCFrame(plot.Index), floorNum, floorData, profile.Employees)
	end
	IncomeService.RecalculateIncome(player)
	syncBuildingToClient(player)
end

function BuildingService.HandleRemoveEmployee(player: Player, floorIndex: any, employeeUid: any)
	if typeof(floorIndex) ~= "number" or typeof(employeeUid) ~= "string" then return end
	local floorNum = math.floor(floorIndex)
	local profile = DataManager.GetProfile(player)
	local plot = PlotService.GetPlayerPlot(player)
	if not profile or not plot then return end
	local floorData = profile.Floors[floorNum]
	if not floorData then return end
	local removed = false
	for idx, uid in ipairs(floorData.AssignedEmployeeIds) do
		if uid == employeeUid then table.remove(floorData.AssignedEmployeeIds, idx) removed = true break end
	end
	if not removed then return end
	local buildingModel = buildingsFolder and buildingsFolder:FindFirstChild("Building_" .. tostring(player.UserId))
	if buildingModel and buildingModel:IsA("Model") then
		buildFloorModel(buildingModel, PlotService.GetBuildingCFrame(plot.Index), floorNum, floorData, profile.Employees)
	end
	IncomeService.RecalculateIncome(player)
	syncBuildingToClient(player)
end

return BuildingService
