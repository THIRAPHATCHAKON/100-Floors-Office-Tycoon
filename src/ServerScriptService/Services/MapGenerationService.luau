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

	-- Root base + textured wood trunk + two angled branches
	makePart({
		Name = "RootBase",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.6 * scale, 2.3 * scale, 2.3 * scale),
		CFrame = CFrame.new(pos + Vector3.new(0, 0.8 * scale, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(98, 64, 42),
		Material = Enum.Material.Wood,
		Parent = tree,
	})
	makePart({
		Name = "Trunk",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(7.2 * scale, 1.5 * scale, 1.5 * scale),
		CFrame = CFrame.new(pos + Vector3.new(0, 3.6 * scale, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(112, 74, 48),
		Material = Enum.Material.Wood,
		Parent = tree,
	})
	makePart({
		Name = "BranchL",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(3.4 * scale, 0.7 * scale, 0.7 * scale),
		CFrame = CFrame.new(pos + Vector3.new(-1.3 * scale, 6.0 * scale, 0.4 * scale)) * CFrame.Angles(0, math.rad(20), math.rad(50)),
		Color = Color3.fromRGB(108, 70, 44),
		Material = Enum.Material.Wood,
		Parent = tree,
	})
	makePart({
		Name = "BranchR",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(3.2 * scale, 0.65 * scale, 0.65 * scale),
		CFrame = CFrame.new(pos + Vector3.new(1.2 * scale, 5.8 * scale, -0.5 * scale)) * CFrame.Angles(0, math.rad(-25), math.rad(-48)),
		Color = Color3.fromRGB(108, 70, 44),
		Material = Enum.Material.Wood,
		Parent = tree,
	})

	-- Multi-cluster LeafyGrass foliage with varied natural greens
	local clusters = {
		{ Offset = Vector3.new(0, 8.2, 0), Size = Vector3.new(8.2, 6.4, 8.2), Color = Color3.fromRGB(60, 148, 66) },
		{ Offset = Vector3.new(-2.4, 7.6, 1.2), Size = Vector3.new(5.8, 4.8, 5.8), Color = Color3.fromRGB(72, 162, 74) },
		{ Offset = Vector3.new(2.3, 7.8, -1.3), Size = Vector3.new(5.6, 4.6, 5.6), Color = Color3.fromRGB(54, 138, 62) },
		{ Offset = Vector3.new(0.4, 10.6, -0.4), Size = Vector3.new(5.6, 4.4, 5.6), Color = Color3.fromRGB(84, 178, 82) },
	}
	for idx, c in ipairs(clusters) do
		makePart({
			Name = "Canopy" .. tostring(idx),
			Shape = Enum.PartType.Ball,
			Size = c.Size * scale,
			Position = pos + c.Offset * scale,
			Color = c.Color,
			Material = Enum.Material.LeafyGrass,
			Parent = tree,
		})
	end
end

local function makeMountainPeak(parent: Instance, pos: Vector3, radiusX: number, height: number, radiusZ: number, yawDeg: number, _hasSnowCap: boolean)
	local mtn = Instance.new("Model")
	mtn.Name = "GreenHill"
	mtn.Parent = parent

	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)

	-- Wide soft green foothill base
	makePart({
		Name = "Foothill",
		Size = Vector3.new(radiusX * 1.5, height * 0.4, radiusZ * 1.5),
		CFrame = cf * CFrame.new(0, height * 0.16, 0),
		Color = Color3.fromRGB(76, 146, 68),
		Material = Enum.Material.Grass,
		Parent = mtn,
	})

	-- Low, gentle green mountain slopes
	local ridge1 = Instance.new("WedgePart")
	ridge1.Name = "GreenSlopeA"
	ridge1.Anchored = true
	ridge1.Size = Vector3.new(radiusX, height, radiusZ * 0.65)
	ridge1.CFrame = cf * CFrame.new(0, height * 0.45, -radiusZ * 0.28)
	ridge1.Color = Color3.fromRGB(82, 154, 74)
	ridge1.Material = Enum.Material.Grass
	ridge1.Parent = mtn

	local ridge2 = Instance.new("WedgePart")
	ridge2.Name = "GreenSlopeB"
	ridge2.Anchored = true
	ridge2.Size = Vector3.new(radiusX, height, radiusZ * 0.65)
	ridge2.CFrame = cf * CFrame.new(0, height * 0.45, radiusZ * 0.28) * CFrame.Angles(0, math.rad(180), 0)
	ridge2.Color = Color3.fromRGB(70, 138, 66)
	ridge2.Material = Enum.Material.Grass
	ridge2.Parent = mtn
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

local function makeStreetLamp(parent: Instance, pos: Vector3, faceRoadSign: number)
	local lamp = Instance.new("Model")
	lamp.Name = "StreetLamp"
	lamp.Parent = parent

	local darkMetal = Color3.fromRGB(44, 50, 62)
	-- Grounded cast-iron pedestal base (sits flush on sidewalk Y = 0.95)
	makePart({
		Name = "Base",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.4, 1.5, 1.5),
		CFrame = CFrame.new(pos + Vector3.new(0, 0.7, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = darkMetal,
		Material = Enum.Material.Metal,
		Parent = lamp,
	})
	-- Slim round metal pole
	makePart({
		Name = "Pole",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(13.5, 0.55, 0.55),
		CFrame = CFrame.new(pos + Vector3.new(0, 7.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = darkMetal,
		Material = Enum.Material.Metal,
		Parent = lamp,
	})
	-- Overhang arm extending toward the road
	local armZ = faceRoadSign * 2.2
	makePart({
		Name = "Arm",
		Size = Vector3.new(0.4, 0.4, 4.4),
		Position = pos + Vector3.new(0, 13.7, armZ),
		Color = darkMetal,
		Material = Enum.Material.Metal,
		Parent = lamp,
	})
	-- Sleek lamp head housing
	makePart({
		Name = "Housing",
		Size = Vector3.new(1.5, 0.45, 2.4),
		Position = pos + Vector3.new(0, 13.85, faceRoadSign * 3.8),
		Color = Color3.fromRGB(56, 62, 74),
		Material = Enum.Material.Metal,
		Parent = lamp,
	})
	-- Warm recessed glowing lens underneath
	local bulb = makePart({
		Name = "Bulb",
		Size = Vector3.new(1.1, 0.2, 1.8),
		Position = pos + Vector3.new(0, 13.55, faceRoadSign * 3.8),
		Color = Color3.fromRGB(255, 240, 192),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = lamp,
	})
	local light = Instance.new("PointLight")
	light.Brightness = 1.3
	light.Range = 32
	light.Color = Color3.fromRGB(255, 236, 182)
	light.Parent = bulb
end

local function makeBench(parent: Instance, pos: Vector3, yawDeg: number)
	local bench = Instance.new("Model")
	bench.Name = "Bench"
	bench.Parent = parent
	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local woodColor = Color3.fromRGB(148, 96, 58)
	local legColor = Color3.fromRGB(46, 52, 64)

	-- Grounded metal legs & armrests (sit flush on sidewalk Y = 0.95)
	for _, xOff in ipairs({ -2.1, 2.1 }) do
		makePart({ Name = "LegFront", Size = Vector3.new(0.28, 1.35, 0.28), CFrame = cf * CFrame.new(xOff, 0.675, 0.65), Color = legColor, Material = Enum.Material.Metal, Parent = bench })
		makePart({ Name = "LegBack", Size = Vector3.new(0.28, 2.4, 0.28), CFrame = cf * CFrame.new(xOff, 1.2, -0.7), Color = legColor, Material = Enum.Material.Metal, Parent = bench })
		makePart({ Name = "Armrest", Size = Vector3.new(0.32, 0.18, 1.55), CFrame = cf * CFrame.new(xOff, 1.85, 0), Color = legColor, Material = Enum.Material.Metal, Parent = bench })
	end
	-- Wood seat & angled backrest
	local seat = makePart({ Name = "Seat", Size = Vector3.new(4.8, 0.26, 1.55), CFrame = cf * CFrame.new(0, 1.32, 0.05), Color = woodColor, Material = Enum.Material.Wood, Parent = bench })
	makePart({ Name = "Backrest", Size = Vector3.new(4.8, 1.0, 0.22), CFrame = cf * CFrame.new(0, 2.05, -0.68) * CFrame.Angles(math.rad(-10), 0, 0), Color = woodColor, Material = Enum.Material.Wood, Parent = bench })
	bench.PrimaryPart = seat
end

local function makeRockCluster(parent: Instance, pos: Vector3)
	local cluster = Instance.new("Model")
	cluster.Name = "RockCluster"
	cluster.Parent = parent
	makePart({ Name = "RockMain", Shape = Enum.PartType.Ball, Size = Vector3.new(4.2, 2.4, 3.6), CFrame = CFrame.new(pos + Vector3.new(0, 0.8, 0)) * CFrame.Angles(0, math.rad(25), math.rad(8)), Color = Color3.fromRGB(122, 128, 136), Material = Enum.Material.Slate, Parent = cluster })
	makePart({ Name = "RockSide", Shape = Enum.PartType.Ball, Size = Vector3.new(2.6, 1.6, 2.4), CFrame = CFrame.new(pos + Vector3.new(2.1, 0.5, 0.9)) * CFrame.Angles(0, math.rad(-35), math.rad(-10)), Color = Color3.fromRGB(108, 114, 122), Material = Enum.Material.Slate, Parent = cluster })
	makePart({ Name = "RockSmall", Shape = Enum.PartType.Ball, Size = Vector3.new(1.7, 1.1, 1.5), CFrame = CFrame.new(pos + Vector3.new(-1.8, 0.35, 1.2)), Color = Color3.fromRGB(134, 140, 148), Material = Enum.Material.Slate, Parent = cluster })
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

	-- Modern grey concrete building lot pad (clean business-district surface instead of green)
	makePart({ Name = "PlotPad", Size = Vector3.new(w, 0.55, d), Position = c + Vector3.new(0, 0.25, 0), Color = Color3.fromRGB(168, 174, 184), Material = Enum.Material.Concrete, Parent = plotModel })
	makePart({ Name = "PlotBorder", Size = Vector3.new(w + 1.4, 0.42, d + 1.4), Position = c + Vector3.new(0, 0.18, 0), Color = Color3.fromRGB(130, 136, 148), Material = Enum.Material.Concrete, Parent = plotModel })
	makePart({ Name = "EntrancePath", Size = Vector3.new(14, 0.55, 24), Position = Vector3.new(c.X, 0.28, gateZ + gateDir * 3), Color = Color3.fromRGB(186, 192, 202), Material = Enum.Material.Concrete, Parent = plotModel })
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

	-- Distant, low, lush green rolling mountain ranges far on the horizon
	local northSouthXs = { -780, -585, -390, -195, 0, 195, 390, 585, 780 }
	for i, x in ipairs(northSouthXs) do
		local hN = 44 + (i % 3) * 14
		local hS = 42 + ((i + 1) % 3) * 15
		makeMountainPeak(mtnFolder, Vector3.new(x, -2, -590 - (i % 2) * 55), 240, hN, 220, (i * 19) % 30 - 15, false)
		makeMountainPeak(mtnFolder, Vector3.new(x, -2, 590 + ((i + 1) % 2) * 55), 240, hS, 220, (i * 23) % 30 - 15, false)
		-- Second gentle green ridge behind near map boundary
		makeMountainPeak(mtnFolder, Vector3.new(x + 70, -2, -790), 290, hN + 22, 260, 10, false)
		makeMountainPeak(mtnFolder, Vector3.new(x - 70, -2, 790), 290, hS + 22, 260, -10, false)
	end

	-- Distant East & West green rolling hills
	local eastWestZs = { -520, -260, 0, 260, 520 }
	for i, z in ipairs(eastWestZs) do
		local h = 48 + (i % 3) * 14
		makeMountainPeak(mtnFolder, Vector3.new(-740 - (i % 2) * 50, -2, z), 260, h, 240, 90 + (i * 11) % 18 - 9, false)
		makeMountainPeak(mtnFolder, Vector3.new(740 + ((i + 1) % 2) * 50, -2, z), 260, h, 240, -90 + (i * 13) % 18 - 9, false)
		makeMountainPeak(mtnFolder, Vector3.new(-900, -2, z + 50), 300, h + 20, 270, 84, false)
		makeMountainPeak(mtnFolder, Vector3.new(900, -2, z - 50), 300, h + 20, 270, -84, false)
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

	-- Small, isolated 1-voxel grass tufts scattered cleanly across the LeafyGrass valley
	-- Placed at Y = -4.2 (height 4) so Roblox's 4-stud Terrain voxel top sits flush at Y = -0.09 (strictly below the road!)
	local terrain = workspace.Terrain
	terrain:Clear()
	terrain:FillBlock(CFrame.new(0, -4.2, 0), Vector3.new(2048, 4, 2048), Enum.Material.LeafyGrass)

	local rng = Random.new(2026)
	for gx = -860, 860, 32 do
		for gz = -780, 780, 32 do
			if rng:NextNumber() > 0.42 then
				continue
			end
			-- Snap to 4-stud voxel grid so every tuft stays a tiny isolated 4x4 clump
			local px = math.floor((gx + rng:NextNumber(-10, 10)) / 4) * 4 + 2
			local pz = math.floor((gz + rng:NextNumber(-10, 10)) / 4) * 4 + 2

			if math.abs(pz) < 30 then
				continue
			end
			local insidePlot = false
			for i = 1, #PlotService.Plots do
				local c = PlotService.Plots[i].Center
				if math.abs(px - c.X) < (PlotService.PLOT_WIDTH / 2 + 8) and math.abs(pz - c.Z) < (PlotService.PLOT_DEPTH / 2 + 8) then
					insidePlot = true
					break
				end
			end
			if not insidePlot then
				terrain:FillBlock(CFrame.new(px, -4.2, pz), Vector3.new(4, 4, 4), Enum.Material.Grass)
			end
		end
	end

	-- Keep Concrete terrain flush at Y = -0.09 underneath the asphalt road (AsphaltRoad sits cleanly above at Y = 0.65)
	terrain:FillBlock(CFrame.new(0, -4.2, 0), Vector3.new(1056, 4, 50), Enum.Material.Concrete)

	pcall(function()
		(terrain :: any).Decoration = true
		(terrain :: any).GrassLength = 0.28
		terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(76, 148, 68))
		terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(82, 158, 72))
	end)

	local baseplate = workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		baseplate.Size = Vector3.new(2048, 2, 2048)
		baseplate.Position = Vector3.new(0, -3.5, 0)
		baseplate.Color = Color3.fromRGB(78, 152, 70)
		baseplate.Material = Enum.Material.Grass
	end

	local mapFolder = Instance.new("Folder")
	mapFolder.Name = "SuburbanMap"

	-- 1. Central Asphalt Road spanning all distant plots cleanly
	local roadFolder = Instance.new("Folder")
	roadFolder.Name = "CentralRoad"
	roadFolder.Parent = mapFolder

	local roadLen = 1040
	makePart({ Name = "AsphaltRoad", Size = Vector3.new(roadLen, 0.8, 28), Position = Vector3.new(0, 0.25, 0), Color = Color3.fromRGB(48, 52, 60), Material = Enum.Material.Asphalt, Parent = roadFolder })

	for _, zOff in ipairs({ -0.65, 0.65 }) do
		makePart({ Name = "CenterLine", Size = Vector3.new(roadLen - 10, 0.08, 0.5), Position = Vector3.new(0, 0.68, zOff), Color = Color3.fromRGB(246, 202, 62), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = roadFolder })
	end

	for x = -486, 486, 18 do
		for _, zOff in ipairs({ -7.5, 7.5 }) do
			makePart({ Name = "LaneDash", Size = Vector3.new(8, 0.08, 0.45), Position = Vector3.new(x, 0.68, zOff), Color = Color3.fromRGB(240, 244, 248), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = roadFolder })
		end
	end

	-- Raised sidewalks with crisp curbs on both sides (top at Y = 0.95)
	for _, sideZ in ipairs({ -18.5, 18.5 }) do
		makePart({ Name = if sideZ < 0 then "NorthSidewalk" else "SouthSidewalk", Size = Vector3.new(roadLen, 1.0, 9), Position = Vector3.new(0, 0.45, sideZ), Color = Color3.fromRGB(206, 210, 218), Material = Enum.Material.Concrete, Parent = roadFolder })
		local curbZ = if sideZ < 0 then -14.1 else 14.1
		makePart({ Name = if sideZ < 0 then "NorthCurb" else "SouthCurb", Size = Vector3.new(roadLen, 1.08, 0.6), Position = Vector3.new(0, 0.49, curbZ), Color = Color3.fromRGB(178, 184, 194), Material = Enum.Material.Concrete, Parent = roadFolder })
	end

	-- 2. Street Lamps, Benches, Trees in the huge 112-stud gaps between plots
	local decoFolder = Instance.new("Folder")
	decoFolder.Name = "Decorations"
	decoFolder.Parent = mapFolder

	for x = -450, 450, 90 do
		makeStreetLamp(decoFolder, Vector3.new(x, 0.95, -15.2), 1)
		makeStreetLamp(decoFolder, Vector3.new(x, 0.95, 15.2), -1)
		if x % 180 == 0 then
			makeBench(decoFolder, Vector3.new(x + 14, 0.95, -20.5), 0)
			makeBench(decoFolder, Vector3.new(x - 14, 0.95, 20.5), 180)
		end
	end

	for _, gx in ipairs({ -360, -180, 0, 180, 360 }) do
		makeTree(decoFolder, Vector3.new(gx - 18, 0, -48), 1.35)
		makeTree(decoFolder, Vector3.new(gx + 18, 0, -68), 1.25)
		makeTree(decoFolder, Vector3.new(gx, 0, -180), 1.6)
		makeTree(decoFolder, Vector3.new(gx + 18, 0, 48), 1.35)
		makeTree(decoFolder, Vector3.new(gx - 18, 0, 68), 1.25)
		makeTree(decoFolder, Vector3.new(gx, 0, 180), 1.6)
		makeRockCluster(decoFolder, Vector3.new(gx + 4, 0, -36))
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
		spawnLoc.Position = Vector3.new(0, 1.25, -18.5)
		spawnLoc.Size = Vector3.new(6, 0.6, 6)
		spawnLoc.Color = Color3.fromRGB(64, 156, 255)
		spawnLoc.Material = Enum.Material.SmoothPlastic
	end

	mapFolder.Parent = workspace
end

return MapGenerationService
