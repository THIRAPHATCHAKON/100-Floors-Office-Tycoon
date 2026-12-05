--!strict
--[[
	MapGenerationService.luau
	Generates the green suburban tycoon valley: realistic lighting & shadows,
	expanded grassy ground, surrounding layered mountains, central asphalt road,
	sidewalks, street lamps, benches, trees/bushes/flowers/rocks, and 8 fenced plots.
	Location: ServerScriptService/Services/MapGenerationService
]]

local Lighting = game:GetService("Lighting")
local PlotService = require(script.Parent:WaitForChild("PlotService"))

local MapGenerationService = {}

local function makePart(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		(p :: any)[k] = v
	end
	return p
end

local function setupRealisticLighting()
	Lighting.GlobalShadows = true
	Lighting.ClockTime = 15.2 -- Warm afternoon sunlight with soft long shadows
	Lighting.Brightness = 2.4
	Lighting.Ambient = Color3.fromRGB(72, 84, 98)
	Lighting.OutdoorAmbient = Color3.fromRGB(118, 134, 152)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 246, 228)
	Lighting.ExposureCompensation = 0.12
	Lighting.EnvironmentDiffuseScale = 0.7
	Lighting.EnvironmentSpecularScale = 0.6

	-- Atmosphere for natural distant mountain haze
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmo.Density = 0.28
	atmo.Offset = 0.25
	atmo.Color = Color3.fromRGB(196, 220, 246)
	atmo.Decay = Color3.fromRGB(142, 174, 212)
	atmo.Glare = 0.22
	atmo.Haze = 1.35
	atmo.Parent = Lighting

	-- Crisp Sky
	local sky = Lighting:FindFirstChildOfClass("Sky") or Instance.new("Sky")
	sky.CelestialBodiesShown = true
	sky.SunAngularSize = 18
	sky.Parent = Lighting

	-- Subtle Bloom, SunRays & ColorCorrection
	local bloom = Lighting:FindFirstChild("SuburbanBloom") :: BloomEffect? or Instance.new("BloomEffect")
	bloom.Name = "SuburbanBloom"
	bloom.Intensity = 0.22
	bloom.Size = 20
	bloom.Threshold = 1.25
	bloom.Parent = Lighting

	local rays = Lighting:FindFirstChild("SuburbanSunRays") :: SunRaysEffect? or Instance.new("SunRaysEffect")
	rays.Name = "SuburbanSunRays"
	rays.Intensity = 0.07
	rays.Spread = 0.55
	rays.Parent = Lighting

	local cc = Lighting:FindFirstChild("SuburbanCC") :: ColorCorrectionEffect? or Instance.new("ColorCorrectionEffect")
	cc.Name = "SuburbanCC"
	cc.Brightness = 0.02
	cc.Contrast = 0.08
	cc.Saturation = 0.1
	cc.Parent = Lighting
end

local function makeTree(parent: Instance, pos: Vector3, scale: number)
	local tree = Instance.new("Model")
	tree.Name = "Tree"
	tree.Parent = parent

	makePart({
		Name = "Trunk",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(6.5 * scale, 1.5 * scale, 1.5 * scale),
		CFrame = CFrame.new(pos + Vector3.new(0, 3.2 * scale, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(112, 74, 48),
		Material = Enum.Material.Wood,
		Parent = tree,
	})
	makePart({
		Name = "Canopy1",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(7.4 * scale, 6.0 * scale, 7.4 * scale),
		Position = pos + Vector3.new(0, 7.4 * scale, 0),
		Color = Color3.fromRGB(64, 152, 70),
		Material = Enum.Material.Grass,
		Parent = tree,
	})
	makePart({
		Name = "Canopy2",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(5.2 * scale, 4.4 * scale, 5.2 * scale),
		Position = pos + Vector3.new(1.2 * scale, 9.8 * scale, -0.8 * scale),
		Color = Color3.fromRGB(84, 178, 86),
		Material = Enum.Material.Grass,
		Parent = tree,
	})
end

local function makeMountainPeak(parent: Instance, pos: Vector3, radiusX: number, height: number, radiusZ: number, yawDeg: number, hasSnowCap: boolean)
	local mtn = Instance.new("Model")
	mtn.Name = "Mountain"
	mtn.Parent = parent

	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)

	-- Green foothill skirt
	makePart({
		Name = "Foothill",
		Size = Vector3.new(radiusX * 1.45, height * 0.32, radiusZ * 1.45),
		CFrame = cf * CFrame.new(0, height * 0.14, 0) * CFrame.Angles(math.rad(4), 0, math.rad(-3)),
		Color = Color3.fromRGB(78, 142, 72),
		Material = Enum.Material.Grass,
		Parent = mtn,
	})

	-- Main rocky mountain body (angled wedge ridge for natural silhouette)
	local ridge1 = Instance.new("WedgePart")
	ridge1.Name = "RockSlopeA"
	ridge1.Anchored = true
	ridge1.Size = Vector3.new(radiusX, height, radiusZ * 0.6)
	ridge1.CFrame = cf * CFrame.new(0, height * 0.48, -radiusZ * 0.25)
	ridge1.Color = Color3.fromRGB(108, 114, 122)
	ridge1.Material = Enum.Material.Slate
	ridge1.Parent = mtn

	local ridge2 = Instance.new("WedgePart")
	ridge2.Name = "RockSlopeB"
	ridge2.Anchored = true
	ridge2.Size = Vector3.new(radiusX, height, radiusZ * 0.6)
	ridge2.CFrame = cf * CFrame.new(0, height * 0.48, radiusZ * 0.25) * CFrame.Angles(0, math.rad(180), 0)
	ridge2.Color = Color3.fromRGB(98, 104, 114)
	ridge2.Material = Enum.Material.Slate
	ridge2.Parent = mtn

	if hasSnowCap then
		local cap = Instance.new("WedgePart")
		cap.Name = "SnowCap"
		cap.Anchored = true
		cap.Size = Vector3.new(radiusX * 0.42, height * 0.24, radiusZ * 0.3)
		cap.CFrame = cf * CFrame.new(0, height * 0.88, 0)
		cap.Color = Color3.fromRGB(238, 244, 252)
		cap.Material = Enum.Material.Snow
		cap.Parent = mtn
	end
end

local function makeBushAndFlowers(parent: Instance, pos: Vector3, flowerColor: Color3)
	makePart({
		Name = "Bush",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(3.2, 2.2, 3.2),
		Position = pos + Vector3.new(0, 1.0, 0),
		Color = Color3.fromRGB(62, 148, 68),
		Material = Enum.Material.Grass,
		CanCollide = false,
		Parent = parent,
	})
	makePart({
		Name = "Flower",
		Size = Vector3.new(0.8, 0.5, 0.8),
		Position = pos + Vector3.new(1.4, 0.4, 1.2),
		Color = flowerColor,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		Parent = parent,
	})
end

local function makeStreetLamp(parent: Instance, pos: Vector3)
	local lamp = Instance.new("Model")
	lamp.Name = "StreetLamp"
	lamp.Parent = parent

	makePart({
		Name = "Pole",
		Size = Vector3.new(0.7, 13, 0.7),
		Position = pos + Vector3.new(0, 6.5, 0),
		Color = Color3.fromRGB(48, 54, 66),
		Material = Enum.Material.Metal,
		Parent = lamp,
	})
	local bulb = makePart({
		Name = "Bulb",
		Size = Vector3.new(1.8, 0.8, 1.8),
		Position = pos + Vector3.new(0, 13.2, 0),
		Color = Color3.fromRGB(255, 240, 186),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = lamp,
	})
	local light = Instance.new("PointLight")
	light.Brightness = 1.2
	light.Range = 28
	light.Color = Color3.fromRGB(255, 236, 178)
	light.Parent = bulb
end

local function makeBench(parent: Instance, pos: Vector3, yawDeg: number)
	local bench = Instance.new("Model")
	bench.Name = "Bench"
	bench.Parent = parent
	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local seat = makePart({
		Name = "Seat",
		Size = Vector3.new(5, 0.4, 1.8),
		CFrame = cf * CFrame.new(0, 1.4, 0),
		Color = Color3.fromRGB(148, 98, 62),
		Material = Enum.Material.Wood,
		Parent = bench,
	})
	makePart({
		Name = "Backrest",
		Size = Vector3.new(5, 1.2, 0.3),
		CFrame = cf * CFrame.new(0, 2.2, -0.75),
		Color = Color3.fromRGB(148, 98, 62),
		Material = Enum.Material.Wood,
		Parent = bench,
	})
	bench.PrimaryPart = seat
end

local function buildPlotFenceAndSign(plotsFolder: Folder, cfg: PlotService.PlotConfig)
	local plotModel = Instance.new("Model")
	plotModel.Name = "Plot_" .. tostring(cfg.Index)
	plotModel.Parent = plotsFolder

	local w, d, c = PlotService.PLOT_WIDTH, PlotService.PLOT_DEPTH, cfg.Center
	local fenceH, fenceColor, gateWidth = 3.2, Color3.fromRGB(245, 245, 248), 14
	local frontSideLen = (w - gateWidth) / 2
	local gateDir = if cfg.Side == "North" then 1 else -1
	local gateZ, backZ = c.Z + gateDir * (d / 2), c.Z - gateDir * (d / 2)

	makePart({ Name = "LawnPad", Size = Vector3.new(w, 0.4, d), Position = c + Vector3.new(0, 0.2, 0), Color = Color3.fromRGB(98, 178, 86), Material = Enum.Material.Grass, Parent = plotModel })
	makePart({ Name = "EntrancePath", Size = Vector3.new(12, 0.25, 22), Position = Vector3.new(c.X, 0.35, gateZ - gateDir * 3), Color = Color3.fromRGB(205, 210, 218), Material = Enum.Material.Concrete, Parent = plotModel })
	makePart({ Name = "BackFence", Size = Vector3.new(w, fenceH, 0.7), Position = Vector3.new(c.X, fenceH / 2 + 0.2, backZ), Color = fenceColor, Material = Enum.Material.Wood, Parent = plotModel })
	makePart({ Name = "LeftFence", Size = Vector3.new(0.7, fenceH, d), Position = Vector3.new(c.X - w / 2, fenceH / 2 + 0.2, c.Z), Color = fenceColor, Material = Enum.Material.Wood, Parent = plotModel })
	makePart({ Name = "RightFence", Size = Vector3.new(0.7, fenceH, d), Position = Vector3.new(c.X + w / 2, fenceH / 2 + 0.2, c.Z), Color = fenceColor, Material = Enum.Material.Wood, Parent = plotModel })
	makePart({ Name = "FrontFenceLeft", Size = Vector3.new(frontSideLen, fenceH, 0.7), Position = Vector3.new(c.X - (gateWidth / 2 + frontSideLen / 2), fenceH / 2 + 0.2, gateZ), Color = fenceColor, Material = Enum.Material.Wood, Parent = plotModel })
	makePart({ Name = "FrontFenceRight", Size = Vector3.new(frontSideLen, fenceH, 0.7), Position = Vector3.new(c.X + (gateWidth / 2 + frontSideLen / 2), fenceH / 2 + 0.2, gateZ), Color = fenceColor, Material = Enum.Material.Wood, Parent = plotModel })

	for _, s in ipairs({ -1, 1 }) do
		makePart({ Name = "GatePillar", Size = Vector3.new(1.6, 5.2, 1.6), Position = Vector3.new(c.X + s * (gateWidth / 2), 2.6, gateZ), Color = Color3.fromRGB(224, 228, 236), Material = Enum.Material.Concrete, Parent = plotModel })
	end

	local signFace = if cfg.Side == "North" then Enum.NormalId.Back else Enum.NormalId.Front
	local signPart = makePart({ Name = "OwnerSign", Size = Vector3.new(9, 4, 0.6), Position = Vector3.new(c.X + gateWidth / 2 + 6, 3.6, gateZ + gateDir * 0.6), Color = Color3.fromRGB(30, 36, 52), Material = Enum.Material.SmoothPlastic, Parent = plotModel })
	makePart({ Name = "SignPost", Size = Vector3.new(0.6, 3.5, 0.6), Position = Vector3.new(signPart.Position.X, 1.75, signPart.Position.Z), Color = Color3.fromRGB(70, 76, 90), Material = Enum.Material.Metal, Parent = plotModel })

	local sGui = Instance.new("SurfaceGui")
	sGui.Face = signFace
	sGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sGui.PixelsPerStud = 36
	sGui.Parent = signPart
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.Text = string.format("PLOT %d\n[AVAILABLE]", cfg.Index)
	lbl.TextColor3 = Color3.fromRGB(255, 224, 130)
	lbl.TextScaled = true
	lbl.Parent = sGui

	makeBushAndFlowers(plotModel, Vector3.new(c.X - w / 2 + 4, 0.4, gateZ - gateDir * 3.5), Color3.fromRGB(255, 118, 152))
	makeBushAndFlowers(plotModel, Vector3.new(c.X + w / 2 - 4, 0.4, gateZ - gateDir * 3.5), Color3.fromRGB(255, 214, 72))
end

local function buildMountainRing(mapFolder: Folder)
	local mtnFolder = Instance.new("Folder")
	mtnFolder.Name = "Mountains"
	mtnFolder.Parent = mapFolder

	-- Massive North & South mountain ranges framing the expanded valley
	local northSouthXs = { -540, -405, -270, -135, 0, 135, 270, 405, 540 }
	for i, x in ipairs(northSouthXs) do
		local hN = 120 + (i % 3) * 42
		local hS = 115 + ((i + 1) % 3) * 45
		makeMountainPeak(mtnFolder, Vector3.new(x, -2, -310 - (i % 2) * 45), 175, hN, 175, (i * 19) % 35 - 17, hN >= 150)
		makeMountainPeak(mtnFolder, Vector3.new(x, -2, 310 + ((i + 1) % 2) * 45), 175, hS, 175, (i * 23) % 35 - 17, hS >= 150)
		-- Second towering distant ridge behind so zero void is ever visible
		makeMountainPeak(mtnFolder, Vector3.new(x + 45, -2, -460), 230, hN + 75, 210, 12, true)
		makeMountainPeak(mtnFolder, Vector3.new(x - 45, -2, 460), 230, hS + 75, 210, -12, true)
	end

	-- Massive East & West mountain ranges closing the ends of the valley
	local eastWestZs = { -280, -140, 0, 140, 280 }
	for i, z in ipairs(eastWestZs) do
		local h = 135 + (i % 3) * 40
		makeMountainPeak(mtnFolder, Vector3.new(-470 - (i % 2) * 40, -2, z), 190, h, 175, 90 + (i * 11) % 20 - 10, h >= 165)
		makeMountainPeak(mtnFolder, Vector3.new(470 + ((i + 1) % 2) * 40, -2, z), 190, h, 175, -90 + (i * 13) % 20 - 10, h >= 165)
		makeMountainPeak(mtnFolder, Vector3.new(-610, -2, z + 35), 230, h + 70, 210, 82, true)
		makeMountainPeak(mtnFolder, Vector3.new(610, -2, z - 35), 230, h + 70, 210, -82, true)
	end
end

function MapGenerationService.GenerateMap(forceRebuild: boolean?)
	setupRealisticLighting()

	local oldMap = workspace:FindFirstChild("Map")
	if oldMap then
		oldMap:Destroy()
	end

	local existing = workspace:FindFirstChild("SuburbanMap")
	if existing then
		if forceRebuild then
			existing:Destroy()
		else
			return
		end
	end

	-- Huge expanded green grassy valley ground (no edge void visible)
	local baseplate = workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		baseplate.Size = Vector3.new(2048, 2, 1600)
		baseplate.Position = Vector3.new(0, -1, 0)
		baseplate.Color = Color3.fromRGB(78, 152, 70)
		baseplate.Material = Enum.Material.Grass
	end

	local mapFolder = Instance.new("Folder")
	mapFolder.Name = "SuburbanMap"

	-- 1. Central Asphalt Road (wide boulevard extending across the valley)
	local roadFolder = Instance.new("Folder")
	roadFolder.Name = "CentralRoad"
	roadFolder.Parent = mapFolder

	local roadLen = 760
	makePart({ Name = "AsphaltRoad", Size = Vector3.new(roadLen, 0.4, 28), Position = Vector3.new(0, 0.2, 0), Color = Color3.fromRGB(50, 54, 62), Material = Enum.Material.Asphalt, Parent = roadFolder })

	for _, zOff in ipairs({ -0.65, 0.65 }) do
		makePart({ Name = "CenterLine", Size = Vector3.new(roadLen - 10, 0.08, 0.5), Position = Vector3.new(0, 0.44, zOff), Color = Color3.fromRGB(246, 202, 62), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = roadFolder })
	end

	for x = -352, 352, 18 do
		for _, zOff in ipairs({ -7.5, 7.5 }) do
			makePart({ Name = "LaneDash", Size = Vector3.new(8, 0.08, 0.45), Position = Vector3.new(x, 0.44, zOff), Color = Color3.fromRGB(240, 244, 248), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = roadFolder })
		end
	end

	-- Wide sidewalks on both sides
	for _, sideZ in ipairs({ -18.5, 18.5 }) do
		makePart({ Name = if sideZ < 0 then "NorthSidewalk" else "SouthSidewalk", Size = Vector3.new(roadLen, 0.65, 9), Position = Vector3.new(0, 0.32, sideZ), Color = Color3.fromRGB(206, 210, 218), Material = Enum.Material.Concrete, Parent = roadFolder })
	end

	-- 2. Street Lamps, Benches, Trees & Foothill Forest
	local decoFolder = Instance.new("Folder")
	decoFolder.Name = "Decorations"
	decoFolder.Parent = mapFolder

	for x = -330, 330, 110 do
		makeStreetLamp(decoFolder, Vector3.new(x, 0.6, -15.2))
		makeStreetLamp(decoFolder, Vector3.new(x, 0.6, 15.2))
		makeBench(decoFolder, Vector3.new(x + 14, 0.6, -20.5), 0)
		makeBench(decoFolder, Vector3.new(x - 14, 0.6, 20.5), 180)
	end

	-- Trees in the wide 46-stud gaps between plots & lush forest perimeter toward mountains
	for _, gx in ipairs({ -330, -220, -110, 0, 110, 220, 330 }) do
		makeTree(decoFolder, Vector3.new(gx, 0, -45), 1.35)
		makeTree(decoFolder, Vector3.new(gx - 8, 0, -78), 1.2)
		makeTree(decoFolder, Vector3.new(gx + 16, 0, -145), 1.65)
		makeTree(decoFolder, Vector3.new(gx, 0, 45), 1.35)
		makeTree(decoFolder, Vector3.new(gx + 8, 0, 78), 1.2)
		makeTree(decoFolder, Vector3.new(gx - 16, 0, 145), 1.65)
		makePart({ Name = "Rock", Size = Vector3.new(4.2, 2.2, 3.4), Position = Vector3.new(gx + 4, 0.8, -32), Color = Color3.fromRGB(126, 132, 140), Material = Enum.Material.Slate, Parent = decoFolder })
	end

	-- 3. Surrounding Layered Mountains
	buildMountainRing(mapFolder)

	-- 4. 8 Fenced Player Plots
	local plotsFolder = Instance.new("Folder")
	plotsFolder.Name = "Plots"
	plotsFolder.Parent = mapFolder
	for i = 1, #PlotService.Plots do
		buildPlotFenceAndSign(plotsFolder, PlotService.Plots[i])
	end

	local spawnLoc = workspace:FindFirstChildOfClass("SpawnLocation")
	if spawnLoc then
		spawnLoc.Position = Vector3.new(0, 1.1, -18.5)
		spawnLoc.Size = Vector3.new(6, 0.6, 6)
		spawnLoc.Color = Color3.fromRGB(64, 156, 255)
		spawnLoc.Material = Enum.Material.SmoothPlastic
	end

	mapFolder.Parent = workspace
end

return MapGenerationService
