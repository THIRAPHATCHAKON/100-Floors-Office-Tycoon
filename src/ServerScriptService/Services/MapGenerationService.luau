--!strict
--[[
	MapGenerationService.luau
	Generates the green suburban tycoon district: central asphalt road, sidewalks,
	street lamps, benches, low-poly trees/bushes/flowers/rocks, and 8 fenced plots.
	Location: ServerScriptService/Services/MapGenerationService
]]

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

local function makeTree(parent: Instance, pos: Vector3, scale: number)
	local tree = Instance.new("Model")
	tree.Name = "Tree"
	tree.Parent = parent

	makePart({
		Name = "Trunk",
		Size = Vector3.new(1.6 * scale, 6 * scale, 1.6 * scale),
		Position = pos + Vector3.new(0, 3 * scale, 0),
		Color = Color3.fromRGB(116, 78, 52),
		Material = Enum.Material.Wood,
		Parent = tree,
	})
	makePart({
		Name = "Canopy1",
		Size = Vector3.new(6.5 * scale, 5 * scale, 6.5 * scale),
		Position = pos + Vector3.new(0, 7.2 * scale, 0),
		Color = Color3.fromRGB(72, 168, 78),
		Material = Enum.Material.SmoothPlastic,
		Parent = tree,
	})
	makePart({
		Name = "Canopy2",
		Size = Vector3.new(4.5 * scale, 3.5 * scale, 4.5 * scale),
		Position = pos + Vector3.new(0, 10.2 * scale, 0),
		Color = Color3.fromRGB(92, 192, 96),
		Material = Enum.Material.SmoothPlastic,
		Parent = tree,
	})
end

local function makeBushAndFlowers(parent: Instance, pos: Vector3, flowerColor: Color3)
	makePart({
		Name = "Bush",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(3.2, 2.2, 3.2),
		Position = pos + Vector3.new(0, 1.0, 0),
		Color = Color3.fromRGB(66, 156, 74),
		Material = Enum.Material.SmoothPlastic,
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
		Color = Color3.fromRGB(52, 58, 70),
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
		Color = Color3.fromRGB(154, 104, 68),
		Material = Enum.Material.Wood,
		Parent = bench,
	})
	makePart({
		Name = "Backrest",
		Size = Vector3.new(5, 1.2, 0.3),
		CFrame = cf * CFrame.new(0, 2.2, -0.75),
		Color = Color3.fromRGB(154, 104, 68),
		Material = Enum.Material.Wood,
		Parent = bench,
	})
	bench.PrimaryPart = seat
end

local function buildPlotFenceAndSign(plotsFolder: Folder, cfg: PlotService.PlotConfig)
	local plotModel = Instance.new("Model")
	plotModel.Name = "Plot_" .. tostring(cfg.Index)
	plotModel.Parent = plotsFolder

	local w = PlotService.PLOT_WIDTH
	local d = PlotService.PLOT_DEPTH
	local c = cfg.Center
	local fenceH = 3.2
	local fenceColor = Color3.fromRGB(245, 245, 248)
	local gateWidth = 14
	local frontSideLen = (w - gateWidth) / 2

	-- Lush plot lawn pad
	makePart({
		Name = "LawnPad",
		Size = Vector3.new(w, 0.4, d),
		Position = c + Vector3.new(0, 0.2, 0),
		Color = Color3.fromRGB(108, 194, 96),
		Material = Enum.Material.Grass,
		Parent = plotModel,
	})

	-- Driveway leading from road sidewalk into the gate
	local gateDir = if cfg.Side == "North" then 1 else -1
	local gateZ = c.Z + gateDir * (d / 2)
	local backZ = c.Z - gateDir * (d / 2)

	makePart({
		Name = "EntrancePath",
		Size = Vector3.new(10, 0.25, 14),
		Position = Vector3.new(c.X, 0.35, gateZ - gateDir * 5),
		Color = Color3.fromRGB(205, 210, 218),
		Material = Enum.Material.Concrete,
		Parent = plotModel,
	})

	-- Back, Left, Right perimeter fences
	makePart({ Name = "BackFence", Size = Vector3.new(w, fenceH, 0.7), Position = Vector3.new(c.X, fenceH / 2 + 0.2, backZ), Color = fenceColor, Material = Enum.Material.Wood, Parent = plotModel })
	makePart({ Name = "LeftFence", Size = Vector3.new(0.7, fenceH, d), Position = Vector3.new(c.X - w / 2, fenceH / 2 + 0.2, c.Z), Color = fenceColor, Material = Enum.Material.Wood, Parent = plotModel })
	makePart({ Name = "RightFence", Size = Vector3.new(0.7, fenceH, d), Position = Vector3.new(c.X + w / 2, fenceH / 2 + 0.2, c.Z), Color = fenceColor, Material = Enum.Material.Wood, Parent = plotModel })

	-- Front fence with wide open entrance gate facing road
	makePart({ Name = "FrontFenceLeft", Size = Vector3.new(frontSideLen, fenceH, 0.7), Position = Vector3.new(c.X - (gateWidth / 2 + frontSideLen / 2), fenceH / 2 + 0.2, gateZ), Color = fenceColor, Material = Enum.Material.Wood, Parent = plotModel })
	makePart({ Name = "FrontFenceRight", Size = Vector3.new(frontSideLen, fenceH, 0.7), Position = Vector3.new(c.X + (gateWidth / 2 + frontSideLen / 2), fenceH / 2 + 0.2, gateZ), Color = fenceColor, Material = Enum.Material.Wood, Parent = plotModel })

	-- Gate pillars
	for _, s in ipairs({ -1, 1 }) do
		makePart({
			Name = "GatePillar",
			Size = Vector3.new(1.6, 5.2, 1.6),
			Position = Vector3.new(c.X + s * (gateWidth / 2), 2.6, gateZ),
			Color = Color3.fromRGB(224, 228, 236),
			Material = Enum.Material.SmoothPlastic,
			Parent = plotModel,
		})
	end

	-- Visible Plot Owner Sign facing the road
	local signFace = if cfg.Side == "North" then Enum.NormalId.Back else Enum.NormalId.Front
	local signPart = makePart({
		Name = "OwnerSign",
		Size = Vector3.new(9, 4, 0.6),
		Position = Vector3.new(c.X + gateWidth / 2 + 6, 3.6, gateZ + gateDir * 0.6),
		Color = Color3.fromRGB(30, 36, 52),
		Material = Enum.Material.SmoothPlastic,
		Parent = plotModel,
	})
	makePart({
		Name = "SignPost",
		Size = Vector3.new(0.6, 3.5, 0.6),
		Position = Vector3.new(signPart.Position.X, 1.75, signPart.Position.Z),
		Color = Color3.fromRGB(70, 76, 90),
		Material = Enum.Material.Metal,
		Parent = plotModel,
	})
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

	-- Plot corner landscaping (inside fence, clear of building)
	makeBushAndFlowers(plotModel, Vector3.new(c.X - w / 2 + 4, 0.4, gateZ - gateDir * 3.5), Color3.fromRGB(255, 118, 152))
	makeBushAndFlowers(plotModel, Vector3.new(c.X + w / 2 - 4, 0.4, gateZ - gateDir * 3.5), Color3.fromRGB(255, 214, 72))
end

function MapGenerationService.GenerateMap()
	-- Clean up legacy Phase 1 map if present
	local oldMap = workspace:FindFirstChild("Map")
	if oldMap then
		oldMap:Destroy()
	end

	local existing = workspace:FindFirstChild("SuburbanMap")
	if existing then
		return -- Already generated
	end

	-- Hide/recolor default Baseplate into lush green terrain
	local baseplate = workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		baseplate.Size = Vector3.new(520, 2, 340)
		baseplate.Position = Vector3.new(0, -1, 0)
		baseplate.Color = Color3.fromRGB(86, 168, 78)
		baseplate.Material = Enum.Material.Grass
	end

	local mapFolder = Instance.new("Folder")
	mapFolder.Name = "SuburbanMap"

	-- 1. Central Asphalt Road (wide enough for future vehicles)
	local roadFolder = Instance.new("Folder")
	roadFolder.Name = "CentralRoad"
	roadFolder.Parent = mapFolder

	local roadLen = 300
	makePart({
		Name = "AsphaltRoad",
		Size = Vector3.new(roadLen, 0.4, 24),
		Position = Vector3.new(0, 0.2, 0),
		Color = Color3.fromRGB(54, 58, 66),
		Material = Enum.Material.Asphalt,
		Parent = roadFolder,
	})

	-- Double yellow center lines
	for _, zOff in ipairs({ -0.6, 0.6 }) do
		makePart({
			Name = "CenterLine",
			Size = Vector3.new(roadLen - 6, 0.08, 0.45),
			Position = Vector3.new(0, 0.44, zOff),
			Color = Color3.fromRGB(246, 202, 62),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			Parent = roadFolder,
		})
	end

	-- Dashed white lane markings
	for x = -132, 132, 16 do
		for _, zOff in ipairs({ -6.5, 6.5 }) do
			makePart({
				Name = "LaneDash",
				Size = Vector3.new(7, 0.08, 0.4),
				Position = Vector3.new(x, 0.44, zOff),
				Color = Color3.fromRGB(240, 244, 248),
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
				Parent = roadFolder,
			})
		end
	end

	-- Sidewalks on both sides of the road
	for _, sideZ in ipairs({ -15.5, 15.5 }) do
		makePart({
			Name = if sideZ < 0 then "NorthSidewalk" else "SouthSidewalk",
			Size = Vector3.new(roadLen, 0.65, 7),
			Position = Vector3.new(0, 0.32, sideZ),
			Color = Color3.fromRGB(210, 214, 222),
			Material = Enum.Material.Concrete,
			Parent = roadFolder,
		})
	end

	-- 2. Street Lamps, Benches & Roadside Trees/Rocks
	local decoFolder = Instance.new("Folder")
	decoFolder.Name = "Decorations"
	decoFolder.Parent = mapFolder

	for x = -128, 128, 64 do
		makeStreetLamp(decoFolder, Vector3.new(x, 0.6, -13.2))
		makeStreetLamp(decoFolder, Vector3.new(x, 0.6, 13.2))
		makeBench(decoFolder, Vector3.new(x + 12, 0.6, -16.8), 0)
		makeBench(decoFolder, Vector3.new(x - 12, 0.6, 16.8), 180)
	end

	-- Trees between plots & around outer suburban perimeter
	local gapXs = { -134, -64, 0, 64, 134 }
	for _, gx in ipairs(gapXs) do
		makeTree(decoFolder, Vector3.new(gx, 0, -34), 1.15)
		makeTree(decoFolder, Vector3.new(gx, 0, -58), 1.0)
		makeTree(decoFolder, Vector3.new(gx, 0, 34), 1.15)
		makeTree(decoFolder, Vector3.new(gx, 0, 58), 1.0)
		makePart({
			Name = "Rock",
			Size = Vector3.new(3.2, 1.8, 2.6),
			Position = Vector3.new(gx + 2.5, 0.7, -24),
			Color = Color3.fromRGB(132, 138, 146),
			Material = Enum.Material.Slate,
			Parent = decoFolder,
		})
	end

	-- 3. Generate all 8 Fenced Player Plots
	local plotsFolder = Instance.new("Folder")
	plotsFolder.Name = "Plots"
	plotsFolder.Parent = mapFolder

	for i = 1, #PlotService.Plots do
		buildPlotFenceAndSign(plotsFolder, PlotService.Plots[i])
	end

	-- Reposition SpawnLocation on the central north sidewalk facing the district
	local spawnLoc = workspace:FindFirstChildOfClass("SpawnLocation")
	if spawnLoc then
		spawnLoc.Position = Vector3.new(0, 1.1, -15.5)
		spawnLoc.Size = Vector3.new(6, 0.6, 6)
		spawnLoc.Color = Color3.fromRGB(64, 156, 255)
		spawnLoc.Material = Enum.Material.SmoothPlastic
	end

	mapFolder.Parent = workspace
end

return MapGenerationService
