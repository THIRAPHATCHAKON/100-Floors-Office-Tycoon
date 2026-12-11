--!strict
local Lighting = game:GetService("Lighting")
local PlotService = require(script.Parent:WaitForChild("PlotService"))
local MapGenerationService = {}

local ROAD_W = 30
local SW_W = 10
local HALF_TOTAL = ROAD_W / 2 + SW_W -- 25 studs from centerline to outer sidewalk edge

local function makePart(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do (p :: any)[k] = v end
	return p
end

local function setupRealisticLighting()
	Lighting.GlobalShadows = true
	Lighting.ClockTime = 10.5
	Lighting.Brightness = 1.65
	Lighting.Ambient = Color3.fromRGB(68, 76, 88)
	Lighting.OutdoorAmbient = Color3.fromRGB(118, 130, 148)
	Lighting.ColorShift_Top = Color3.fromRGB(246, 242, 232)
	Lighting.ExposureCompensation = -0.18
	Lighting.EnvironmentDiffuseScale = 0.55
	Lighting.EnvironmentSpecularScale = 0.45

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmo.Density = 0.24
	atmo.Offset = 0.30
	atmo.Color = Color3.fromRGB(196, 222, 246)
	atmo.Decay = Color3.fromRGB(142, 174, 214)
	atmo.Glare = 0.12
	atmo.Haze = 1.15
	atmo.Parent = Lighting

	local sky = Lighting:FindFirstChildOfClass("Sky") or Instance.new("Sky")
	sky.CelestialBodiesShown = true
	sky.SunAngularSize = 16
	sky.Parent = Lighting

	local bloom = Lighting:FindFirstChild("SuburbanBloom") :: BloomEffect? or Instance.new("BloomEffect")
	bloom.Name = "SuburbanBloom"; bloom.Intensity = 0.04; bloom.Size = 14; bloom.Threshold = 2.2; bloom.Parent = Lighting

	local cc = Lighting:FindFirstChild("RealisticCC") :: ColorCorrectionEffect? or Instance.new("ColorCorrectionEffect")
	cc.Name = "RealisticCC"; cc.Contrast = 0.06; cc.Saturation = 0.08; cc.Brightness = -0.02; cc.Parent = Lighting

	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = 0.52; clouds.Density = 0.65; clouds.Color = Color3.fromRGB(246, 250, 255); clouds.Enabled = true; clouds.Parent = workspace.Terrain
end

-- Clean Road Segment strictly between endpoints (never overlaps intersections!)
local function buildRoadSegment(parent: Instance, x1: number, z1: number, x2: number, z2: number)
	local isNS = math.abs(x2 - x1) < math.abs(z2 - z1)
	local cx, cz = (x1 + x2) / 2, (z1 + z2) / 2
	local length = if isNS then math.abs(z2 - z1) else math.abs(x2 - x1)
	if length < 4 then return end
	local szRoad = if isNS then Vector3.new(ROAD_W, 0.5, length) else Vector3.new(length, 0.5, ROAD_W)

	makePart({ Name = "Asphalt", Size = szRoad, CFrame = CFrame.new(cx, 0.25, cz), Color = Color3.fromRGB(54, 58, 66), Material = Enum.Material.Asphalt, Parent = parent })
	-- Double yellow center lines
	for _, off in ipairs({ -0.55, 0.55 }) do
		local lPos = if isNS then CFrame.new(cx + off, 0.52, cz) else CFrame.new(cx, 0.52, cz + off)
		local lSz = if isNS then Vector3.new(0.32, 0.05, length) else Vector3.new(length, 0.05, 0.32)
		makePart({ Name = "YellowLine", Size = lSz, CFrame = lPos, Color = Color3.fromRGB(242, 198, 48), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = parent })
	end
	-- Dashed white lane dividers
	local dashStep = 26
	local steps = math.floor(length / dashStep)
	for i = 1, steps - 1 do
		local dPos = -length / 2 + i * dashStep
		for _, lane in ipairs({ -7.5, 7.5 }) do
			local cf = if isNS then CFrame.new(cx + lane, 0.52, cz + dPos) else CFrame.new(cx + dPos, 0.52, cz + lane)
			local sz = if isNS then Vector3.new(0.3, 0.05, 9) else Vector3.new(9, 0.05, 0.3)
			makePart({ Name = "WhiteDash", Size = sz, CFrame = cf, Color = Color3.fromRGB(232, 236, 242), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = parent })
		end
	end
	-- Flush concrete sidewalks (Top Y = 0.95)
	for _, side in ipairs({ -1, 1 }) do
		local sOff = side * (ROAD_W / 2 + SW_W / 2)
		local sPos = if isNS then CFrame.new(cx + sOff, 0.475, cz) else CFrame.new(cx, 0.475, cz + sOff)
		local sSz = if isNS then Vector3.new(SW_W, 0.95, length) else Vector3.new(length, 0.95, SW_W)
		makePart({ Name = "Sidewalk", Size = sSz, CFrame = sPos, Color = Color3.fromRGB(205, 210, 218), Material = Enum.Material.Concrete, Parent = parent })
	end
end

-- Clean 50x50 Intersection Node (ZERO sidewalks crossing asphalt + corner curbs + crisp white crosswalks!)
local function buildIntersection(parent: Instance, cx: number, cz: number, openN: boolean, openS: boolean, openW: boolean, openE: boolean)
	-- Central 30x30 asphalt box
	makePart({ Name = "JunctionAsphalt", Size = Vector3.new(ROAD_W, 0.5, ROAD_W), CFrame = CFrame.new(cx, 0.25, cz), Color = Color3.fromRGB(54, 58, 66), Material = Enum.Material.Asphalt, Parent = parent })
	-- 4 Corner 10x10 concrete sidewalk squares (always present at outer corners)
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			makePart({ Name = "CornerCurb", Size = Vector3.new(SW_W, 0.95, SW_W), CFrame = CFrame.new(cx + sx * (ROAD_W / 2 + SW_W / 2), 0.475, cz + sz * (ROAD_W / 2 + SW_W / 2)), Color = Color3.fromRGB(205, 210, 218), Material = Enum.Material.Concrete, Parent = parent })
		end
	end
	-- Each of the 4 cardinal edges (N=-Z, S=+Z, W=-X, E=+X):
	-- If OPEN -> flush 30x10 asphalt bridge + white crosswalk stripes!
	-- If CLOSED -> flush 30x10 concrete sidewalk cap!
	local edges = {
		{ Open = openN, IsNS = true,  OffX = 0, OffZ = -(ROAD_W / 2 + SW_W / 2) },
		{ Open = openS, IsNS = true,  OffX = 0, OffZ =  (ROAD_W / 2 + SW_W / 2) },
		{ Open = openW, IsNS = false, OffX = -(ROAD_W / 2 + SW_W / 2), OffZ = 0 },
		{ Open = openE, IsNS = false, OffX =  (ROAD_W / 2 + SW_W / 2), OffZ = 0 },
	}
	for _, e in ipairs(edges) do
		local sz = if e.IsNS then Vector3.new(ROAD_W, 0.5, SW_W) else Vector3.new(SW_W, 0.5, ROAD_W)
		if e.Open then
			makePart({ Name = "JunctionApron", Size = sz, CFrame = CFrame.new(cx + e.OffX, 0.25, cz + e.OffZ), Color = Color3.fromRGB(54, 58, 66), Material = Enum.Material.Asphalt, Parent = parent })
			-- 5 crisp white crosswalk stripes
			for k = -2, 2 do
				local stripeCF = if e.IsNS
					then CFrame.new(cx + k * 5.2, 0.52, cz + e.OffZ)
					else CFrame.new(cx + e.OffX, 0.52, cz + k * 5.2)
				local stripeSz = if e.IsNS then Vector3.new(2.4, 0.05, 7.2) else Vector3.new(7.2, 0.05, 2.4)
				makePart({ Name = "Crosswalk", Size = stripeSz, CFrame = stripeCF, Color = Color3.fromRGB(238, 242, 248), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = parent })
			end
		else
			local capSz = if e.IsNS then Vector3.new(ROAD_W, 0.95, SW_W) else Vector3.new(SW_W, 0.95, ROAD_W)
			makePart({ Name = "JunctionSidewalkCap", Size = capSz, CFrame = CFrame.new(cx + e.OffX, 0.475, cz + e.OffZ), Color = Color3.fromRGB(205, 210, 218), Material = Enum.Material.Concrete, Parent = parent })
		end
	end
end

-- 24-segment Semicircular Concrete Road Tunnel cleanly carved into WriteVoxels Smooth Terrain!
local function buildRoadTunnel(parent: Instance, centerPos: Vector3, yawDeg: number, length: number)
	local radius = 21.0
	local tunnelCF = CFrame.new(centerPos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local tModel = Instance.new("Model"); tModel.Name = "RoadTunnel"; tModel.Parent = parent

	-- Carve deep, long Air corridor extending 260 studs IN FRONT of the tunnel mouth down to Y = -1 so ZERO Smooth Terrain grass ever covers the road!
	local carveCF = tunnelCF * CFrame.new(0, 2.0, -70) * CFrame.Angles(0, math.rad(90), 0)
	workspace.Terrain:FillCylinder(carveCF, length + 280, radius + 8.0, Enum.Material.Air)
	workspace.Terrain:FillBlock(tunnelCF * CFrame.new(0, 11.5, -70), Vector3.new(radius * 2 + 16, 25, length + 280), Enum.Material.Air)
	-- Clean flush tunnel asphalt floor & sidewalks right through the tunnel mouth!
	makePart({ Name = "TunnelRoadFloor", Size = Vector3.new(ROAD_W, 0.5, length + 120), CFrame = tunnelCF * CFrame.new(0, 0.25, -30), Color = Color3.fromRGB(54, 58, 66), Material = Enum.Material.Asphalt, Parent = tModel })
	for _, off in ipairs({ -0.55, 0.55 }) do
		makePart({ Name = "TunnelYellowLine", Size = Vector3.new(0.32, 0.05, length + 120), CFrame = tunnelCF * CFrame.new(off, 0.52, -30), Color = Color3.fromRGB(242, 198, 48), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = tModel })
	end

	local segs, thick = 24, 2.4
	local segW = (math.pi * radius) / segs + 0.65
	for i = 0, segs - 1 do
		local a = ((i + 0.5) / segs) * math.pi
		local archCF = tunnelCF * CFrame.new(math.cos(a) * radius, math.sin(a) * radius, 0) * CFrame.Angles(0, 0, a - math.pi / 2)
		makePart({ Name = "TunnelArch", Size = Vector3.new(segW, thick, length), CFrame = archCF, Color = Color3.fromRGB(142, 148, 158), Material = Enum.Material.Concrete, Parent = tModel })
	end
	for z = -length / 2 + 18, length / 2 - 18, 30 do
		local strip = makePart({ Name = "TunnelLight", Size = Vector3.new(6.5, 0.4, 2.2), CFrame = tunnelCF * CFrame.new(0, radius - 1.5, z), Color = Color3.fromRGB(238, 246, 255), Material = Enum.Material.Neon, CanCollide = false, Parent = tModel })
		local pt = Instance.new("PointLight"); pt.Brightness = 0.9; pt.Range = 45; pt.Color = Color3.fromRGB(236, 244, 255); pt.Parent = strip
	end
	makePart({ Name = "TunnelEndWall", Size = Vector3.new(radius * 2.2, radius * 1.4, 2), CFrame = tunnelCF * CFrame.new(0, radius * 0.5, length / 2 - 1), Color = Color3.fromRGB(18, 22, 30), Material = Enum.Material.SmoothPlastic, Parent = tModel })
end

-- True Smooth WriteVoxels Asymmetric Ridged Perlin Swiss Alps (ZERO blobby spheres!)
local function buildAlpineStrip(xMin: number, xMax: number, zMin: number, zMax: number, valleyHalfX: number, valleyHalfZ: number)
	local terrain = workspace.Terrain
	local RES = 4
	local TILE = 256 -- 64x64 voxel chunks for ultra-fast smooth writing

	-- Sample exact asymmetric ridged mountain height at world (wx, wz)
	local function sampleHeight(wx: number, wz: number): number
		-- Domain warp so valley coastline & mountain ridges are totally organic & asymmetric!
		local warpX = math.noise(wx / 950, wz / 950, 3.1) * 190
		local warpZ = math.noise(wx / 950, wz / 950, 7.4) * 190
		local dx = math.max(0, math.abs(wx + warpX * 0.55) - valleyHalfX)
		local dz = math.max(0, math.abs(wz + warpZ * 0.55) - valleyHalfZ)
		local edgeDist = math.sqrt(dx * dx + dz * dz)
		if edgeDist <= 2 then return 0 end

		-- Asymmetric directional height bias (taller dramatic peaks in North-West & East!)
		local dirBias = 0.82 + 0.36 * math.noise(wx / 1600, wz / 1600, 11.2)
		-- 3-octave Ridged Perlin Noise for sharp, realistic alpine peaks!
		local n1 = 1 - math.abs(math.noise((wx + warpX) / 680, (wz + warpZ) / 680, 1.37))
		local n2 = 1 - math.abs(math.noise(wx / 310, wz / 310, 5.19))
		local n3 = 1 - math.abs(math.noise(wx / 130, wz / 130, 9.83))
		local ridge = (n1 * n1) * 0.62 + (n2 * n2) * 0.28 + n3 * 0.10

		local ramp = math.clamp(edgeDist / 260, 0, 1)
		local smoothRamp = ramp * ramp * (3 - 2 * ramp) -- smoothstep foothills!
		return (36 + ridge * 390) * smoothRamp * dirBias
	end

	local AIR = Enum.Material.Air
	local GRASS = Enum.Material.Grass
	local ROCK = Enum.Material.Rock
	local SNOW = Enum.Material.Snow

	for tx = xMin, xMax - 1, TILE do
		local txEnd = math.min(xMax, tx + TILE)
		local sx = math.floor((txEnd - tx) / RES)
		for tz = zMin, zMax - 1, TILE do
			local tzEnd = math.min(zMax, tz + TILE)
			local sz = math.floor((tzEnd - tz) / RES)
			if sx <= 0 or sz <= 0 then continue end

			-- Compute heightmap & slope for this tile first
			local heights = table.create(sx)
			local maxH = 0
			for ix = 1, sx do
				local col = table.create(sz)
				local wx = tx + (ix - 0.5) * RES
				for iz = 1, sz do
					local wz = tz + (iz - 0.5) * RES
					local h = sampleHeight(wx, wz)
					col[iz] = h
					if h > maxH then maxH = h end
				end
				heights[ix] = col
			end

			if maxH < 4 then continue end
			local BASE_Y = -12
			local sy = math.clamp(math.ceil((maxH - BASE_Y) / RES) + 2, 6, 128)
			local mats = table.create(sx)
			local occs = table.create(sx)

			for ix = 1, sx do
				local mX = table.create(sy)
				local oX = table.create(sy)
				local col = heights[ix]
				local colL = heights[math.max(1, ix - 1)]
				local colR = heights[math.min(sx, ix + 1)]
				for iy = 1, sy do
					local mY = table.create(sz, AIR)
					local oY = table.create(sz, 0)
					local wy = BASE_Y + (iy - 1) * RES
					for iz = 1, sz do
						local h = col[iz]
						if wy < h then
							local occ = math.clamp((h - wy) / RES, 0, 1)
							oY[iz] = occ
							local slopeX = math.abs(colR[iz] - colL[iz]) / (RES * 2)
							local slopeZ = math.abs(col[math.min(sz, iz + 1)] - col[math.max(1, iz - 1)]) / (RES * 2)
							local slope = math.max(slopeX, slopeZ)
							-- Realistic Swiss Alps biome layering: Snow high peaks, Rock cliffs, Lush Grass foothills!
							if wy > 205 and slope < 1.15 then
								mY[iz] = SNOW
							elseif slope > 0.72 or wy > 155 then
								mY[iz] = ROCK
							else
								mY[iz] = GRASS
							end
						end
					end
					mX[iy] = mY
					oX[iy] = oY
				end
				mats[ix] = mX
				occs[ix] = oX
			end

			local region = Region3.new(Vector3.new(tx, BASE_Y, tz), Vector3.new(tx + sx * RES, BASE_Y + sy * RES, tz + sz * RES))
			terrain:WriteVoxels(region, RES, mats, occs)
		end
	end
end

local function buildStreetLamp(parent: Instance, x: number, z: number, yawDeg: number)
	local cf = CFrame.new(x, 0.95, z) * CFrame.Angles(0, math.rad(yawDeg), 0)
	makePart({ Name = "LampPost", Size = Vector3.new(0.55, 13, 0.55), CFrame = cf * CFrame.new(0, 6.5, 0), Color = Color3.fromRGB(48, 52, 60), Material = Enum.Material.Metal, Parent = parent })
	makePart({ Name = "LampArm", Size = Vector3.new(0.45, 0.45, 3.2), CFrame = cf * CFrame.new(0, 12.85, 1.4), Color = Color3.fromRGB(48, 52, 60), Material = Enum.Material.Metal, Parent = parent })
	local bulb = makePart({ Name = "LampBulb", Size = Vector3.new(0.9, 0.35, 1.8), CFrame = cf * CFrame.new(0, 12.6, 2.4), Color = Color3.fromRGB(255, 242, 206), Material = Enum.Material.Neon, CanCollide = false, Parent = parent })
	local pt = Instance.new("PointLight"); pt.Brightness = 1.15; pt.Range = 52; pt.Color = Color3.fromRGB(255, 236, 196); pt.Parent = bulb
end

local function buildBench(parent: Instance, x: number, z: number, yawDeg: number)
	local cf = CFrame.new(x, 0.95, z) * CFrame.Angles(0, math.rad(yawDeg), 0)
	makePart({ Name = "BenchSeat", Size = Vector3.new(6.2, 0.35, 2.0), CFrame = cf * CFrame.new(0, 1.45, 0), Color = Color3.fromRGB(132, 86, 52), Material = Enum.Material.Wood, Parent = parent })
	makePart({ Name = "BenchBack", Size = Vector3.new(6.2, 1.4, 0.3), CFrame = cf * CFrame.new(0, 2.25, -0.85), Color = Color3.fromRGB(132, 86, 52), Material = Enum.Material.Wood, Parent = parent })
	for _, lx in ipairs({ -2.4, 2.4 }) do
		makePart({ Name = "BenchLeg", Size = Vector3.new(0.35, 1.4, 1.8), CFrame = cf * CFrame.new(lx, 0.7, 0), Color = Color3.fromRGB(44, 48, 56), Material = Enum.Material.Metal, Parent = parent })
	end
end

local function buildPineTree(parent: Instance, x: number, z: number, scale: number)
	makePart({ Name = "PineTrunk", Shape = Enum.PartType.Cylinder, Size = Vector3.new(11 * scale, 1.8 * scale, 1.8 * scale), CFrame = CFrame.new(x, 5.5 * scale, z) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(94, 64, 44), Material = Enum.Material.Wood, Parent = parent })
	for tier = 1, 3 do
		local w = (10.5 - tier * 2.2) * scale
		makePart({ Name = "PineTier", Size = Vector3.new(w, 4.2 * scale, w), CFrame = CFrame.new(x, (3.5 + tier * 2.8) * scale, z) * CFrame.Angles(0, math.rad(tier * 22), 0), Color = Color3.fromRGB(44, 108, 52), Material = Enum.Material.LeafyGrass, CanCollide = false, Parent = parent })
	end
end

local function buildStreetProps(parent: Instance, x: number, z: number)
	-- Red Fire Hydrant + Modern Trash Bin along sidewalks
	makePart({ Name = "Hydrant", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.2, 1.1, 1.1), CFrame = CFrame.new(x, 2.05, z) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(204, 44, 48), Material = Enum.Material.Metal, Parent = parent })
	makePart({ Name = "TrashBin", Size = Vector3.new(1.8, 2.8, 1.8), CFrame = CFrame.new(x + 8, 2.35, z), Color = Color3.fromRGB(58, 66, 78), Material = Enum.Material.Metal, Parent = parent })
end

local function buildTree(parent: Instance, x: number, z: number, scale: number)
	makePart({ Name = "Trunk", Shape = Enum.PartType.Cylinder, Size = Vector3.new(10.5 * scale, 1.9 * scale, 1.9 * scale), CFrame = CFrame.new(x, 5.25 * scale, z) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(108, 76, 52), Material = Enum.Material.Wood, Parent = parent })
	makePart({ Name = "Canopy1", Shape = Enum.PartType.Ball, Size = Vector3.new(11 * scale, 10 * scale, 11 * scale), CFrame = CFrame.new(x, 9.5 * scale, z), Color = Color3.fromRGB(62, 138, 64), Material = Enum.Material.LeafyGrass, CanCollide = false, Parent = parent })
	makePart({ Name = "Canopy2", Shape = Enum.PartType.Ball, Size = Vector3.new(8 * scale, 8 * scale, 8 * scale), CFrame = CFrame.new(x + 2.5 * scale, 12.5 * scale, z - 1.5 * scale), Color = Color3.fromRGB(74, 152, 72), Material = Enum.Material.LeafyGrass, CanCollide = false, Parent = parent })
end

-- Realistic Neighborhood Store ("POTION MART") with stocked retail shelves, POS counter & R15 DummyWorkshop NPC!
-- Decorative Urban Buildings, Cafes & Apartments scattered around town (strictly clear of all 8 plots, CityShop & roads!)
local function buildCityBuildings(parent: Instance)
	-- Roadside structures placed FLUSH against the sidewalk edge (HALF_TOTAL = 25)
	-- Alternating Houses, Gas Stations, and Commercial Buildings!
	local function buildHouse(bm: Model, base: CFrame, w: number, h: number, d: number, col: Color3, roofCol: Color3, label: string)
		-- Driveway & lawn pad flush to sidewalk
		makePart({ Name = "YardPad", Size = Vector3.new(w + 6, 0.35, d + 4), CFrame = base * CFrame.new(0, 0.175, 0), Color = Color3.fromRGB(112, 148, 86), Material = Enum.Material.Grass, Parent = bm })
		makePart({ Name = "Driveway", Size = Vector3.new(12, 0.42, d * 0.55 + 4), CFrame = base * CFrame.new(w * 0.25, 0.21, d * 0.28), Color = Color3.fromRGB(162, 166, 172), Material = Enum.Material.Concrete, Parent = bm })
		-- Main house body
		local bh = h
		makePart({ Name = "Body", Size = Vector3.new(w, bh, d - 6), CFrame = base * CFrame.new(0, bh / 2 + 0.35, -3), Color = col, Material = Enum.Material.SmoothPlastic, Parent = bm })
		-- Pitched roof (2 WedgeParts)
		local roofH = 9
		local w1 = Instance.new("WedgePart"); w1.Name = "RoofF"; w1.Anchored = true; w1.Size = Vector3.new(w + 3, roofH, (d - 4) / 2 + 1)
		w1.CFrame = base * CFrame.new(0, bh + 0.35 + roofH / 2, -3 + (d - 4) / 4) * CFrame.Angles(0, math.pi, 0)
		w1.Color = roofCol; w1.Material = Enum.Material.Slate; w1.Parent = bm
		local w2 = Instance.new("WedgePart"); w2.Name = "RoofB"; w2.Anchored = true; w2.Size = Vector3.new(w + 3, roofH, (d - 4) / 2 + 1)
		w2.CFrame = base * CFrame.new(0, bh + 0.35 + roofH / 2, -3 - (d - 4) / 4)
		w2.Color = roofCol; w2.Material = Enum.Material.Slate; w2.Parent = bm
		-- Chimney
		makePart({ Name = "Chimney", Size = Vector3.new(3.2, 8, 3.2), CFrame = base * CFrame.new(-w * 0.3, bh + roofH - 1, -5), Color = Color3.fromRGB(142, 74, 58), Material = Enum.Material.Brick, Parent = bm })
		-- Garage door (right side)
		makePart({ Name = "GarageDoor", Size = Vector3.new(11, 8.5, 0.4), CFrame = base * CFrame.new(w * 0.25, 4.6, (d - 6) / 2 - 2.85), Color = Color3.fromRGB(238, 236, 230), Material = Enum.Material.Metal, Parent = bm })
		-- Front door & porch awning (left side)
		makePart({ Name = "FrontDoor", Size = Vector3.new(4.2, 7.6, 0.4), CFrame = base * CFrame.new(-w * 0.18, 4.15, (d - 6) / 2 - 2.85), Color = roofCol, Material = Enum.Material.Wood, Parent = bm })
		makePart({ Name = "PorchRoof", Size = Vector3.new(9, 0.7, 4.5), CFrame = base * CFrame.new(-w * 0.18, 8.6, (d - 6) / 2 - 0.8), Color = roofCol, Material = Enum.Material.SmoothPlastic, Parent = bm })
		-- Warm glowing windows
		for _, wx in ipairs({ -w * 0.34, 0.0 }) do
			makePart({ Name = "Window", Size = Vector3.new(5.5, 4.5, 0.35), CFrame = base * CFrame.new(wx, 10.5, (d - 6) / 2 - 2.85), Color = Color3.fromRGB(255, 236, 178), Material = Enum.Material.Neon, Transparency = 0.25, CanCollide = false, Parent = bm })
		end
	end

	local function buildGasStation(bm: Model, base: CFrame, w: number, d: number, accent: Color3, label: string)
		-- Full asphalt forecourt flush to sidewalk
		makePart({ Name = "Forecourt", Size = Vector3.new(w, 0.4, d), CFrame = base * CFrame.new(0, 0.2, 0), Color = Color3.fromRGB(72, 76, 84), Material = Enum.Material.Asphalt, Parent = bm })
		-- Mini Mart building at the back
		local martD = d * 0.36
		makePart({ Name = "MartBody", Size = Vector3.new(w - 6, 13, martD), CFrame = base * CFrame.new(0, 6.9, -d / 2 + martD / 2 + 1), Color = Color3.fromRGB(242, 240, 234), Material = Enum.Material.Concrete, Parent = bm })
		makePart({ Name = "MartStripe", Size = Vector3.new(w - 5.4, 2.2, martD + 0.5), CFrame = base * CFrame.new(0, 12.2, -d / 2 + martD / 2 + 1), Color = accent, Material = Enum.Material.SmoothPlastic, Parent = bm })
		makePart({ Name = "MartGlass", Size = Vector3.new(w * 0.55, 7.5, 0.4), CFrame = base * CFrame.new(0, 4.2, -d / 2 + martD + 1.15), Color = Color3.fromRGB(128, 186, 224), Material = Enum.Material.Glass, Transparency = 0.25, CanCollide = false, Parent = bm })
		-- Canopy roof & 4 columns over fuel pumps
		local canZ = d * 0.14
		makePart({ Name = "CanopyTop", Size = Vector3.new(w - 8, 2.4, d * 0.42), CFrame = base * CFrame.new(0, 15.5, canZ), Color = Color3.fromRGB(246, 246, 248), Material = Enum.Material.SmoothPlastic, Parent = bm })
		makePart({ Name = "CanopyTrim", Size = Vector3.new(w - 7.4, 1.4, d * 0.42 + 0.6), CFrame = base * CFrame.new(0, 15.5, canZ), Color = accent, Material = Enum.Material.SmoothPlastic, Parent = bm })
		for _, px in ipairs({ -(w - 16) / 2, (w - 16) / 2 }) do
			for _, pz in ipairs({ canZ - d * 0.14, canZ + d * 0.14 }) do
				makePart({ Name = "CanopyPillar", Size = Vector3.new(1.8, 14.5, 1.8), CFrame = base * CFrame.new(px, 7.6, pz), Color = Color3.fromRGB(224, 226, 232), Material = Enum.Material.Metal, Parent = bm })
			end
		end
		-- 2 Fuel Pump Islands
		for _, ix in ipairs({ -10, 10 }) do
			makePart({ Name = "PumpIsland", Size = Vector3.new(10, 0.9, 4), CFrame = base * CFrame.new(ix, 0.85, canZ), Color = Color3.fromRGB(190, 194, 200), Material = Enum.Material.Concrete, Parent = bm })
			for _, ox in ipairs({ -2.5, 2.5 }) do
				makePart({ Name = "FuelPump", Size = Vector3.new(2.2, 5.4, 1.8), CFrame = base * CFrame.new(ix + ox, 4.0, canZ), Color = accent, Material = Enum.Material.Metal, Parent = bm })
				makePart({ Name = "PumpScreen", Size = Vector3.new(1.5, 1.2, 1.95), CFrame = base * CFrame.new(ix + ox, 5.2, canZ), Color = Color3.fromRGB(210, 245, 255), Material = Enum.Material.Neon, Parent = bm })
			end
		end
		-- Canopy Sign
		local sign = makePart({ Name = "GasSign", Size = Vector3.new(24, 3.6, 0.7), CFrame = base * CFrame.new(0, 16.0, canZ + d * 0.21 + 0.4), Color = accent, Material = Enum.Material.SmoothPlastic, Parent = bm })
		local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Back; sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; sg.PixelsPerStud = 30; sg.Parent = sign
		local sl = Instance.new("TextLabel"); sl.Size = UDim2.fromScale(1, 1); sl.BackgroundTransparency = 1; sl.Font = Enum.Font.FredokaOne; sl.Text = label; sl.TextColor3 = Color3.new(1, 1, 1); sl.TextScaled = true; sl.Parent = sg
	end

	local function buildTower(bm: Model, base: CFrame, w: number, h: number, d: number, col: Color3, accent: Color3, label: string)
		makePart({ Name = "Apron", Size = Vector3.new(w + 4, 0.35, d + 4), CFrame = base * CFrame.new(0, 0.175, 0), Color = Color3.fromRGB(184, 186, 192), Material = Enum.Material.Concrete, Parent = bm })
		makePart({ Name = "Body", Size = Vector3.new(w, h, d), CFrame = base * CFrame.new(0, h / 2 + 0.35, 0), Color = col, Material = Enum.Material.Concrete, Parent = bm })
		makePart({ Name = "RoofCap", Size = Vector3.new(w + 2, 2.2, d + 2), CFrame = base * CFrame.new(0, h + 1.45, 0), Color = Color3.fromRGB(48, 54, 66), Material = Enum.Material.Concrete, Parent = bm })
		makePart({ Name = "AccentBand", Size = Vector3.new(w + 0.8, 3.2, d + 0.8), CFrame = base * CFrame.new(0, h - 3.6, 0), Color = accent, Material = Enum.Material.SmoothPlastic, Parent = bm })
		local floors = math.max(2, math.floor((h - 10) / 10))
		for fl = 1, floors do
			local wy = 7.5 + (fl - 1) * 10
			for _, sz in ipairs({ -1, 1 }) do
				makePart({ Name = "WinBand", Size = Vector3.new(w - 8, 4.2, 0.35), CFrame = base * CFrame.new(0, wy, sz * (d / 2 + 0.12)), Color = Color3.fromRGB(132, 178, 214), Material = Enum.Material.Glass, Transparency = 0.25, CanCollide = false, Parent = bm })
			end
		end
		makePart({ Name = "LobbyGlass", Size = Vector3.new(12, 9, 0.4), CFrame = base * CFrame.new(0, 4.85, d / 2 + 0.2), Color = Color3.fromRGB(96, 152, 198), Material = Enum.Material.Glass, Transparency = 0.3, CanCollide = false, Parent = bm })
		makePart({ Name = "LobbyAwning", Size = Vector3.new(15, 0.7, 4.2), CFrame = base * CFrame.new(0, 9.8, d / 2 + 2.0), Color = accent, Material = Enum.Material.Metal, Parent = bm })
		local sign = makePart({ Name = "BldSign", Size = Vector3.new(math.min(w - 4, 34), 4.8, 0.8), CFrame = base * CFrame.new(0, h + 4.7, d / 2 - 1), Color = Color3.fromRGB(36, 42, 54), Material = Enum.Material.SmoothPlastic, Parent = bm })
		local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Back; sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; sg.PixelsPerStud = 30; sg.Parent = sign
		local sl = Instance.new("TextLabel"); sl.Size = UDim2.fromScale(1, 1); sl.BackgroundTransparency = 1; sl.Font = Enum.Font.FredokaOne; sl.Text = label; sl.TextColor3 = Color3.new(1, 1, 1); sl.TextScaled = true; sl.Parent = sg
	end

	-- Every structure sits FLUSH against sidewalk edge (HALF_TOTAL = 25 + d/2)
	local specs = {
		-- Main EW Boulevard (Z = 0) -> North side (Z = -(25 + d/2), rotY = 0), South side (Z = +(25 + d/2), rotY = pi)
		{ Kind = "GasStation", Pos = Vector3.new(-740, 0, -(25 + 24)), RotY = 0,          Size = Vector3.new(56, 18, 48), Accent = Color3.fromRGB(224, 62, 54),  Label = "SHELL GAS" },
		{ Kind = "House",      Pos = Vector3.new(-740, 0,  (25 + 20)), RotY = math.pi,    Size = Vector3.new(44, 15, 40), Col = Color3.fromRGB(246, 236, 214), Accent = Color3.fromRGB(168, 72, 58),  Label = "HOME" },
		{ Kind = "Building",   Pos = Vector3.new( 620, 0, -(25 + 22)), RotY = 0,          Size = Vector3.new(60, 56, 44), Col = Color3.fromRGB(204, 196, 188), Accent = Color3.fromRGB(224, 136, 52), Label = "APEX TOWER" },
		{ Kind = "House",      Pos = Vector3.new( 620, 0,  (25 + 20)), RotY = math.pi,    Size = Vector3.new(46, 16, 40), Col = Color3.fromRGB(232, 240, 246), Accent = Color3.fromRGB(54, 108, 164), Label = "HOME" },
		{ Kind = "GasStation", Pos = Vector3.new(1120, 0, -(25 + 24)), RotY = 0,          Size = Vector3.new(58, 18, 48), Accent = Color3.fromRGB(46, 164, 96),  Label = "ECO FUEL" },
		{ Kind = "Building",   Pos = Vector3.new(1120, 0,  (25 + 22)), RotY = math.pi,    Size = Vector3.new(62, 52, 44), Col = Color3.fromRGB(224, 214, 200), Accent = Color3.fromRGB(218, 72, 92),  Label = "GRAND HOTEL" },
		-- North Avenue (X = -160) -> West side (X = -160 - (25 + d/2), rotY = pi/2), East side (X = -160 + (25 + d/2), rotY = -pi/2)
		{ Kind = "House",      Pos = Vector3.new(-160 - (25 + 20), 0, -340), RotY = math.pi / 2,  Size = Vector3.new(44, 15, 40), Col = Color3.fromRGB(244, 228, 206), Accent = Color3.fromRGB(128, 86, 54),  Label = "HOME" },
		{ Kind = "Building",   Pos = Vector3.new(-160 - (25 + 22), 0, -720), RotY = math.pi / 2,  Size = Vector3.new(58, 54, 44), Col = Color3.fromRGB(214, 208, 198), Accent = Color3.fromRGB(64, 146, 224), Label = "ALPINE CONDOS" },
		{ Kind = "House",      Pos = Vector3.new(-160 + (25 + 20), 0, -720), RotY = -math.pi / 2, Size = Vector3.new(46, 16, 40), Col = Color3.fromRGB(238, 244, 232), Accent = Color3.fromRGB(72, 138, 84),  Label = "HOME" },
		-- East Boulevard (X = +380) -> East side (X = 380 + (25 + d/2), rotY = -pi/2)
		{ Kind = "House",      Pos = Vector3.new( 380 + (25 + 20), 0,  310), RotY = -math.pi / 2, Size = Vector3.new(44, 15, 40), Col = Color3.fromRGB(246, 234, 226), Accent = Color3.fromRGB(184, 82, 74),  Label = "HOME" },
		{ Kind = "GasStation", Pos = Vector3.new( 380 + (25 + 24), 0,  700), RotY = -math.pi / 2, Size = Vector3.new(56, 18, 48), Accent = Color3.fromRGB(48, 132, 224), Label = "STAR FUEL" },
		-- SW Spur (X = -580) -> West side (X = -580 - (25 + d/2), rotY = pi/2)
		{ Kind = "Building",   Pos = Vector3.new(-580 - (25 + 22), 0,  310), RotY = math.pi / 2,  Size = Vector3.new(56, 44, 44), Col = Color3.fromRGB(222, 216, 206), Accent = Color3.fromRGB(218, 92, 62),  Label = "WEST BAKERY" },
	}
	for i, sp in ipairs(specs) do
		local bm = Instance.new("Model"); bm.Name = "DecorBuilding_" .. tostring(i); bm.Parent = parent
		local base = CFrame.new(sp.Pos) * CFrame.Angles(0, sp.RotY or 0, 0)
		if sp.Kind == "House" then
			buildHouse(bm, base, sp.Size.X, sp.Size.Y, sp.Size.Z, sp.Col, sp.Accent, sp.Label)
		elseif sp.Kind == "GasStation" then
			buildGasStation(bm, base, sp.Size.X, sp.Size.Z, sp.Accent, sp.Label)
		else
			buildTower(bm, base, sp.Size.X, sp.Size.Y, sp.Size.Z, sp.Col, sp.Accent, sp.Label)
		end
	end
end

local function buildCityShop(parent: Instance)
	local shopModel = Instance.new("Model")
	shopModel.Name = "CityShop"
	shopModel.Parent = parent

	local cf = CFrame.new(-400, 0, -76)
	local sw, sh, sd = 68, 20, 46

	-- Flush concrete plaza meeting Main Highway sidewalk cleanly (Top Y = 0.95)
	makePart({ Name = "ShopPlaza", Size = Vector3.new(sw + 10, 0.95, 29), CFrame = cf * CFrame.new(0, 0.475, sd / 2 + 14.5), Color = Color3.fromRGB(204, 208, 214), Material = Enum.Material.Concrete, Parent = shopModel })
	-- Warm wood-plank retail floor + brick lower exterior + cream plaster upper walls
	makePart({ Name = "ShopFloor", Size = Vector3.new(sw, 1.0, sd), CFrame = cf * CFrame.new(0, 0.5, 0), Color = Color3.fromRGB(196, 174, 148), Material = Enum.Material.WoodPlanks, Parent = shopModel })
	makePart({ Name = "ShopCeiling", Size = Vector3.new(sw + 2, 1.4, sd + 2), CFrame = cf * CFrame.new(0, sh + 1.2, 0), Color = Color3.fromRGB(64, 68, 78), Material = Enum.Material.Concrete, Parent = shopModel })
	makePart({ Name = "ShopBackWall", Size = Vector3.new(sw, sh, 1.2), CFrame = cf * CFrame.new(0, sh / 2 + 1, -sd / 2 + 0.6), Color = Color3.fromRGB(238, 232, 222), Material = Enum.Material.SmoothPlastic, Parent = shopModel })
	makePart({ Name = "ShopLeftWall", Size = Vector3.new(1.2, sh, sd), CFrame = cf * CFrame.new(-sw / 2 + 0.6, sh / 2 + 1, 0), Color = Color3.fromRGB(238, 232, 222), Material = Enum.Material.SmoothPlastic, Parent = shopModel })
	makePart({ Name = "ShopRightWall", Size = Vector3.new(1.2, sh, sd), CFrame = cf * CFrame.new(sw / 2 - 0.6, sh / 2 + 1, 0), Color = Color3.fromRGB(238, 232, 222), Material = Enum.Material.SmoothPlastic, Parent = shopModel })
	-- Realistic brick exterior wainscoting base
	for _, s in ipairs({ -1, 1 }) do
		makePart({ Name = "BrickSide", Size = Vector3.new(1.45, 5.2, sd + 0.4), CFrame = cf * CFrame.new(s * (sw / 2 - 0.5), 3.6, 0), Color = Color3.fromRGB(148, 84, 68), Material = Enum.Material.Brick, Parent = shopModel })
		makePart({ Name = "BrickFront", Size = Vector3.new(25, 4.6, 1.4), CFrame = cf * CFrame.new(s * 21.5, 3.3, sd / 2 - 0.5), Color = Color3.fromRGB(148, 84, 68), Material = Enum.Material.Brick, Parent = shopModel })
		makePart({ Name = "ShopWindow", Size = Vector3.new(23.5, 8.8, 0.3), CFrame = cf * CFrame.new(s * 21.5, 10.0, sd / 2 - 0.5), Color = Color3.fromRGB(156, 198, 224), Material = Enum.Material.Glass, Transparency = 0.55, Parent = shopModel })
		makePart({ Name = "ShopDoorFrame", Size = Vector3.new(1.0, 13.5, 1.2), CFrame = cf * CFrame.new(s * 8.2, 7.8, sd / 2 - 0.5), Color = Color3.fromRGB(58, 44, 36), Material = Enum.Material.Wood, Parent = shopModel })
	end
	makePart({ Name = "ShopFascia", Size = Vector3.new(sw + 1, 5.6, 1.5), CFrame = cf * CFrame.new(0, sh - 1.6, sd / 2 - 0.3), Color = Color3.fromRGB(46, 56, 72), Material = Enum.Material.SmoothPlastic, Parent = shopModel })
	-- Classic Striped Market Awning
	for i = 0, 11 do
		local ax = -sw / 2 + 3 + i * ((sw - 6) / 11)
		local col = if i % 2 == 0 then Color3.fromRGB(214, 58, 66) else Color3.fromRGB(246, 242, 234)
		makePart({ Name = "AwningStripe", Size = Vector3.new(5.4, 0.55, 5.2), CFrame = cf * CFrame.new(ax, 14.4, sd / 2 + 2.4) * CFrame.Angles(math.rad(16), 0, 0), Color = col, Material = Enum.Material.Fabric, Parent = shopModel })
	end
	-- Crisp Storefront Sign ("POTION MART")
	local signBoard = makePart({ Name = "ShopSign", Size = Vector3.new(36, 5.2, 0.8), CFrame = cf * CFrame.new(0, sh - 1.5, sd / 2 + 0.6), Color = Color3.fromRGB(36, 46, 62), Material = Enum.Material.SmoothPlastic, Parent = shopModel })
	local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Back; sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; sg.PixelsPerStud = 36; sg.Parent = signBoard
	local sl = Instance.new("TextLabel"); sl.Size = UDim2.fromScale(1, 1); sl.BackgroundTransparency = 1; sl.Font = Enum.Font.FredokaOne; sl.Text = "POTION MART"; sl.TextColor3 = Color3.fromRGB(255, 224, 96); sl.TextStrokeColor3 = Color3.fromRGB(20, 26, 36); sl.TextStrokeTransparency = 0; sl.TextScaled = true; sl.Parent = sg

	-- Soft interior retail lights (non-blinding!)
	for _, lx in ipairs({ -18, 0, 18 }) do
		local lp = makePart({ Name = "ShopLight", Size = Vector3.new(5, 0.2, 2), CFrame = cf * CFrame.new(lx, sh + 0.3, 0), Color = Color3.fromRGB(242, 236, 224), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = shopModel })
		local pt = Instance.new("PointLight"); pt.Brightness = 0.32; pt.Range = 36; pt.Shadows = false; pt.Color = Color3.fromRGB(255, 244, 220); pt.Parent = lp
	end

	-- Stocked Wooden Grocery/Potion Display Shelves (4 aisles!)
	local itemCols = { Color3.fromRGB(118, 224, 36), Color3.fromRGB(186, 56, 245), Color3.fromRGB(52, 196, 238), Color3.fromRGB(255, 186, 36), Color3.fromRGB(244, 72, 108) }
	for _, sx in ipairs({ -24, -14, 14, 24 }) do
		makePart({ Name = "ShelfUnit", Size = Vector3.new(2.8, 7.2, 16), CFrame = cf * CFrame.new(sx, 4.6, 5), Color = Color3.fromRGB(124, 92, 66), Material = Enum.Material.Wood, Parent = shopModel })
		for row = 1, 3 do
			for k = -2, 2 do
				local col = itemCols[((math.abs(sx) + row + k) % #itemCols) + 1]
				makePart({ Name = "ShelfBottle", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.1, 0.75, 0.75), CFrame = cf * CFrame.new(sx + (if sx < 0 then 1.25 else -1.25), 1.4 + row * 1.9, 5 + k * 2.6) * CFrame.Angles(0, 0, math.rad(90)), Color = col, Material = Enum.Material.Glass, CanCollide = false, Parent = shopModel })
			end
		end
	end
	-- Back-wall Beverage/Potion Cooler Fridge
	makePart({ Name = "CoolerBody", Size = Vector3.new(12, 9.2, 3.2), CFrame = cf * CFrame.new(-22, 5.6, -sd / 2 + 2.8), Color = Color3.fromRGB(228, 232, 238), Material = Enum.Material.Metal, Parent = shopModel })
	makePart({ Name = "CoolerGlass", Size = Vector3.new(10.6, 7.4, 0.25), CFrame = cf * CFrame.new(-22, 5.8, -sd / 2 + 4.45), Color = Color3.fromRGB(156, 212, 242), Material = Enum.Material.Glass, Transparency = 0.4, CanCollide = false, Parent = shopModel })

	-- Realistic Checkout Counter + POS Cash Register + Potion Display!
	local counter = makePart({ Name = "ShopCounter", Size = Vector3.new(20, 3.6, 3.6), CFrame = cf * CFrame.new(4, 2.8, -10), Color = Color3.fromRGB(98, 70, 50), Material = Enum.Material.Wood, Parent = shopModel })
	makePart({ Name = "CounterTop", Size = Vector3.new(20.6, 0.32, 4.0), CFrame = cf * CFrame.new(4, 4.7, -10), Color = Color3.fromRGB(238, 234, 226), Material = Enum.Material.Marble, Parent = shopModel })
	makePart({ Name = "POSBase", Size = Vector3.new(2.2, 0.6, 1.8), CFrame = cf * CFrame.new(10.5, 5.15, -9.8), Color = Color3.fromRGB(36, 40, 48), Material = Enum.Material.SmoothPlastic, Parent = shopModel })
	makePart({ Name = "POSScreen", Size = Vector3.new(2.0, 1.4, 0.2), CFrame = cf * CFrame.new(10.5, 6.1, -9.6) * CFrame.Angles(math.rad(-14), 0, 0), Color = Color3.fromRGB(48, 148, 212), Material = Enum.Material.Neon, CanCollide = false, Parent = shopModel })
	for i = 1, 4 do
		makePart({ Name = "CounterPotion", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.15, 0.8, 0.8), CFrame = cf * CFrame.new(-3.5 + (i - 1) * 3.0, 5.45, -9.5) * CFrame.Angles(0, 0, math.rad(90)), Color = itemCols[i], Material = Enum.Material.Glass, CanCollide = false, Parent = shopModel })
	end

	-- REAL R15 Shopkeeper NPC built via EmployeeRigBuilder (DummyWorkshop / EmployeeModels / Roblox R15)!
	local okRig, npc = pcall(function()
		local rsShared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
		local EmployeeDatabase = require(rsShared:WaitForChild("EmployeeDatabase"))
		local EmployeeRigBuilder = require(rsShared:WaitForChild("EmployeeRigBuilder"))
		local entry = EmployeeDatabase.ById["Executive"] or EmployeeDatabase.Ordered[1]
		return EmployeeRigBuilder.BuildR15(entry, false)
	end)
	if okRig and npc and npc:IsA("Model") then
		npc.Name = "ShopkeeperNPC"
		local hrp = npc:FindFirstChild("HumanoidRootPart") :: BasePart?
		for _, p in ipairs(npc:GetDescendants()) do
			if p:IsA("BasePart") then p.Anchored = true; p.CanCollide = false end
		end
		local hum = npc:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
			local anim = hum:FindFirstChildOfClass("Animator"); if anim then anim:Destroy() end
		end
		local npcCF = cf * CFrame.new(4, 4.1, -13.6) * CFrame.Angles(0, math.pi, 0)
		if hrp then npc.PrimaryPart = hrp; hrp.CFrame = npcCF else npc:PivotTo(npcCF) end
		npc.Parent = shopModel
		local head = npc:FindFirstChild("Head")
		if head then
			local bb = Instance.new("BillboardGui"); bb.Size = UDim2.new(0, 210, 0, 48); bb.StudsOffset = Vector3.new(0, 2.3, 0); bb.MaxDistance = 75; bb.Parent = head
			local nLbl = Instance.new("TextLabel"); nLbl.Size = UDim2.fromScale(1, 1); nLbl.BackgroundColor3 = Color3.fromRGB(36, 178, 234); nLbl.Font = Enum.Font.FredokaOne; nLbl.Text = "Shopkeeper\nGem Buff Potions!"; nLbl.TextColor3 = Color3.fromRGB(255, 255, 255); nLbl.TextStrokeColor3 = Color3.fromRGB(22, 34, 52); nLbl.TextStrokeTransparency = 0; nLbl.TextScaled = true; nLbl.Parent = bb
			local nc = Instance.new("UICorner"); nc.CornerRadius = UDim.new(0, 10); nc.Parent = nLbl
		end
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "OpenCityShopPrompt"
	prompt.ActionText = "Buy Buff Potions"
	prompt.ObjectText = "Potion Mart Shopkeeper"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 16
	prompt.Parent = counter
end

function MapGenerationService.GenerateMap(forceRebuild: boolean?, skipTerrain: boolean?)
	local existing = workspace:FindFirstChild("SuburbanMap")
	if existing and not forceRebuild then return end
	if existing then existing:Destroy() end
	if not skipTerrain then workspace.Terrain:Clear() end

	setupRealisticLighting()

	local mapFolder = Instance.new("Folder"); mapFolder.Name = "SuburbanMap"; mapFolder.Parent = workspace
	local envFolder = Instance.new("Folder"); envFolder.Name = "Environment"; envFolder.Parent = mapFolder
	local roadsFolder = Instance.new("Folder"); roadsFolder.Name = "Roads"; roadsFolder.Parent = mapFolder
	local plotsFolder = Instance.new("Folder"); plotsFolder.Name = "Plots"; plotsFolder.Parent = mapFolder

	-- 1. Valley grass floor strictly inside mountain ring (empty void behind mountains!)
	for gx = -1, 1 do
		for gz = -1, 1 do
			makePart({ Name = "ValleyFloor", Size = Vector3.new(1240, 2, 1020), CFrame = CFrame.new(gx * 1240, -1.0, gz * 1020), Color = Color3.fromRGB(92, 134, 62), Material = Enum.Material.Grass, Parent = envFolder })
		end
	end
	-- 4 Tall Invisible Mountain Barriers along the foothills so players cannot leave the valley!
	makePart({ Name = "MountainBarrierN", Size = Vector3.new(3600, 1800, 12), CFrame = CFrame.new(0, 900, -1060), Transparency = 1, CanCollide = true, Parent = envFolder })
	makePart({ Name = "MountainBarrierS", Size = Vector3.new(3600, 1800, 12), CFrame = CFrame.new(0, 900,  1060), Transparency = 1, CanCollide = true, Parent = envFolder })
	makePart({ Name = "MountainBarrierW", Size = Vector3.new(12, 1800, 3000), CFrame = CFrame.new(-1380, 900, 0), Transparency = 1, CanCollide = true, Parent = envFolder })
	makePart({ Name = "MountainBarrierE", Size = Vector3.new(12, 1800, 3000), CFrame = CFrame.new( 1380, 900, 0), Transparency = 1, CanCollide = true, Parent = envFolder })

	-- 2. Smooth Asymmetric WriteVoxels Swiss Alps Perimeter (2.5x wider valley: [-1440..1440] x [-1120..1120])
	if not skipTerrain then
		local vX, vZ = 1360, 1040
		local band = 448
		buildAlpineStrip(-vX - band, vX + band, -vZ - band, -vZ + 128, vX, vZ)
		buildAlpineStrip(-vX - band, vX + band,  vZ - 128,   vZ + band, vX, vZ)
		buildAlpineStrip(-vX - band, -vX + 128, -vZ + 128,   vZ - 128, vX, vZ)
		buildAlpineStrip( vX - 128,   vX + band, -vZ + 128,   vZ - 128, vX, vZ)
	end -- East Ridge

	-- 3. Clean Zero-Overlap Node-and-Edge Asymmetric Road Network!
	-- Intersections (N, S, W, E open flags):
	buildIntersection(roadsFolder, -580,    0, false, true,  true, true)  -- J_W (T-South)
	buildIntersection(roadsFolder, -160,    0, true,  false, true, true)  -- J_C (T-North)
	buildIntersection(roadsFolder,  380,    0, true,  true,  true, true)  -- J_E (4-Way)
	buildIntersection(roadsFolder,  860,    0, true,  false, true, true)  -- J_NE (T-North)
	buildIntersection(roadsFolder, -160, -580, true,  true,  true, false) -- J_NW (T-West)
	buildIntersection(roadsFolder,  380,  540, true,  true,  false, true) -- J_SE (T-East)

	local H = HALF_TOTAL -- 25 studs clearance from every intersection center!
	-- Main Highway E-W segments (cleanly stopping at every intersection edge!)
	buildRoadSegment(roadsFolder, -1620, 0, -580 - H, 0)
	buildRoadSegment(roadsFolder, -580 + H, 0, -160 - H, 0)
	buildRoadSegment(roadsFolder, -160 + H, 0,  380 - H, 0)
	buildRoadSegment(roadsFolder,  380 + H, 0,  860 - H, 0)
	buildRoadSegment(roadsFolder,  860 + H, 0, 1620, 0)

	-- Asymmetric North-West Boulevard (X = -160) + West Side Spur (Z = -520)
	buildRoadSegment(roadsFolder, -160, -H, -160, -580 + H)
	buildRoadSegment(roadsFolder, -160, -580 - H, -160, -1340)
	buildRoadSegment(roadsFolder, -160 - H, -580, -960, -580)

	-- Asymmetric South-East Avenue (X = +380) + East Side Spur (Z = +480) + Short North Extension
	buildRoadSegment(roadsFolder, 380, H, 380, 540 - H)
	buildRoadSegment(roadsFolder, 380, 540 + H, 380, 1340)
	buildRoadSegment(roadsFolder, 380 + H, 540, 1080, 540)
	buildRoadSegment(roadsFolder, 380, -H, 380, -440)

	-- Asymmetric NE Spur (X = +820) & SW Spur (X = -580)
	buildRoadSegment(roadsFolder,  860, -H,  860, -600)
	buildRoadSegment(roadsFolder, -580,  H, -580,  460)

	-- 4. Semicircular Concrete Road Tunnels cleanly carved into the smooth WriteVoxels Alps!
	buildRoadTunnel(roadsFolder, Vector3.new(-1470, 0, 0), -90, 220)
	buildRoadTunnel(roadsFolder, Vector3.new( 1470, 0, 0),  90, 220)
	buildRoadTunnel(roadsFolder, Vector3.new( -160, 0, -1160), 180, 220)
	buildRoadTunnel(roadsFolder, Vector3.new(  380, 0,  1160),   0, 220)

	-- 4.5 Iconic City Shop in town center
	buildCityShop(envFolder)
	buildCityBuildings(envFolder)
	-- 3D Global Leaderboard Plaza (Detailed Monument Boards with pedestals, neon trims, canopy, crowns & dark-glass UI)
	local lbPlaza = Instance.new("Model"); lbPlaza.Name = "GlobalLeaderboards"; lbPlaza.Parent = envFolder
	local plazaCenter = Vector3.new(-318, 0, -36)
	makePart({ Name = "PlazaBase", Size = Vector3.new(68, 0.7, 24), CFrame = CFrame.new(plazaCenter + Vector3.new(0, 0.35, 0)), Color = Color3.fromRGB(228, 224, 214), Material = Enum.Material.Marble, Parent = lbPlaza })
	makePart({ Name = "PlazaTrim", Size = Vector3.new(69.2, 0.45, 25.2), CFrame = CFrame.new(plazaCenter + Vector3.new(0, 0.225, 0)), Color = Color3.fromRGB(72, 78, 92), Material = Enum.Material.Concrete, Parent = lbPlaza })
	local boards = {
		{ Name = "Board_TopCash",     Title = "TOP CASH",     Sub = "RICHEST TYCOONS",  X = -21.5, Col = Color3.fromRGB(46, 204, 102), Accent = Color3.fromRGB(255, 212, 72) },
		{ Name = "Board_TopFloors",   Title = "TOP REBIRTHS", Sub = "PRESTIGE MASTERS", X = 0,     Col = Color3.fromRGB(48, 158, 245), Accent = Color3.fromRGB(112, 228, 255) },
		{ Name = "Board_TopRebirths", Title = "TOP GEMS",     Sub = "GEM COLLECTORS",   X = 21.5,  Col = Color3.fromRGB(174, 78, 245), Accent = Color3.fromRGB(255, 132, 224) },
	}
	for _, b in ipairs(boards) do
		local bm = Instance.new("Model"); bm.Name = b.Name; bm.Parent = lbPlaza
		local bx = plazaCenter.X + b.X
		local bz = plazaCenter.Z - 4
		local darkMetal = Color3.fromRGB(32, 36, 46)
		local lightMetal = Color3.fromRGB(64, 72, 88)

		-- Stepped Marble & Metal Pedestal Base
		makePart({ Name = "PedestalBottom", Size = Vector3.new(21.4, 1.4, 4.2), CFrame = CFrame.new(bx, 1.4, bz), Color = Color3.fromRGB(48, 54, 66), Material = Enum.Material.Concrete, Parent = bm })
		makePart({ Name = "PedestalTop", Size = Vector3.new(19.8, 0.7, 3.2), CFrame = CFrame.new(bx, 2.45, bz), Color = Color3.fromRGB(230, 234, 242), Material = Enum.Material.Marble, Parent = bm })
		makePart({ Name = "PedestalGlow", Size = Vector3.new(19.9, 0.22, 3.35), CFrame = CFrame.new(bx, 2.1, bz), Color = b.Col, Material = Enum.Material.Neon, CanCollide = false, Parent = bm })

		-- Sculpted Metallic Twin Pillars with Base Plinths, Capitals & Glowing Neon Edge Strips
		for _, side in ipairs({ -1, 1 }) do
			local px = bx + side * 9.5
			makePart({ Name = "PillarPlinth", Size = Vector3.new(2.2, 1.8, 2.4), CFrame = CFrame.new(px, 3.6, bz), Color = lightMetal, Material = Enum.Material.Metal, Parent = bm })
			makePart({ Name = "Post", Size = Vector3.new(1.5, 16.5, 1.8), CFrame = CFrame.new(px, 11.4, bz), Color = darkMetal, Material = Enum.Material.Metal, Parent = bm })
			makePart({ Name = "PillarCap", Size = Vector3.new(2.1, 0.9, 2.3), CFrame = CFrame.new(px, 19.3, bz), Color = lightMetal, Material = Enum.Material.Metal, Parent = bm })
			makePart({ Name = "NeonEdge", Size = Vector3.new(0.24, 15.2, 0.24), CFrame = CFrame.new(px - side * 0.78, 11.5, bz + 0.86), Color = b.Col, Material = Enum.Material.Neon, CanCollide = false, Parent = bm })
		end

		-- Recessed Dark Bezel Frame + Bottom Ledge + Display Panel
		makePart({ Name = "ScreenBackFrame", Size = Vector3.new(18.6, 14.6, 1.25), CFrame = CFrame.new(bx, 11.6, bz - 0.1), Color = Color3.fromRGB(22, 26, 36), Material = Enum.Material.Metal, Parent = bm })
		makePart({ Name = "BottomLedge", Size = Vector3.new(19.2, 0.65, 2.2), CFrame = CFrame.new(bx, 4.15, bz + 0.35), Color = lightMetal, Material = Enum.Material.Metal, Parent = bm })
		local panel = makePart({ Name = "Screen", Size = Vector3.new(17.6, 13.6, 0.35), CFrame = CFrame.new(bx, 11.6, bz + 0.45), Color = Color3.fromRGB(16, 22, 34), Material = Enum.Material.SmoothPlastic, Parent = bm })

		-- Architectural Canopy Header + Glowing Trim + 3D Golden Trophy Emblem on Top
		makePart({ Name = "HeaderBar", Size = Vector3.new(21.2, 2.2, 2.4), CFrame = CFrame.new(bx, 20.5, bz + 0.15), Color = darkMetal, Material = Enum.Material.Metal, Parent = bm })
		makePart({ Name = "HeaderAccent", Size = Vector3.new(20.6, 0.45, 2.55), CFrame = CFrame.new(bx, 19.55, bz + 0.2), Color = b.Col, Material = Enum.Material.Neon, CanCollide = false, Parent = bm })
		makePart({ Name = "CanopyCap", Size = Vector3.new(22.2, 0.6, 3.2), CFrame = CFrame.new(bx, 21.85, bz + 0.4), Color = lightMetal, Material = Enum.Material.Metal, Parent = bm })

		-- 3D Trophy/Crown Centerpiece
		makePart({ Name = "EmblemBase", Size = Vector3.new(4.4, 0.7, 1.4), CFrame = CFrame.new(bx, 22.45, bz + 0.3), Color = darkMetal, Material = Enum.Material.Metal, Parent = bm })
		makePart({ Name = "EmblemGlow", Size = Vector3.new(2.2, 2.2, 0.55), CFrame = CFrame.new(bx, 23.7, bz + 0.3) * CFrame.Angles(0, 0, math.rad(45)), Color = b.Accent, Material = Enum.Material.Neon, CanCollide = false, Parent = bm })

		-- Dual Overhead Spotlights shining onto the display
		for _, sx in ipairs({ -5.5, 5.5 }) do
			makePart({ Name = "LightArm", Size = Vector3.new(0.35, 0.35, 2.0), CFrame = CFrame.new(bx + sx, 21.1, bz + 1.8), Color = darkMetal, Material = Enum.Material.Metal, Parent = bm })
			local lamp = makePart({ Name = "SpotBulb", Size = Vector3.new(1.4, 0.35, 0.9), CFrame = CFrame.new(bx + sx, 20.85, bz + 2.65), Color = Color3.fromRGB(255, 246, 214), Material = Enum.Material.Neon, CanCollide = false, Parent = bm })
			local pt = Instance.new("PointLight"); pt.Brightness = 0.85; pt.Range = 18; pt.Color = Color3.fromRGB(255, 244, 212); pt.Parent = lamp
		end

		-- Polished Dark-Glass SurfaceGui
		local sg = Instance.new("SurfaceGui")
		sg.Face = Enum.NormalId.Back
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 34
		sg.LightInfluence = 0
		sg.Brightness = 1.15
		sg.Parent = panel

		local bgFrame = Instance.new("Frame")
		bgFrame.Size = UDim2.fromScale(1, 1)
		bgFrame.BackgroundColor3 = Color3.fromRGB(16, 22, 36)
		bgFrame.BorderSizePixel = 0
		bgFrame.Parent = sg
		local bgGrad = Instance.new("UIGradient")
		bgGrad.Rotation = 90
		bgGrad.Color = ColorSequence.new(Color3.fromRGB(24, 34, 54), Color3.fromRGB(12, 16, 26))
		bgGrad.Parent = bgFrame

		local headerBox = Instance.new("Frame")
		headerBox.Size = UDim2.new(1, -16, 0, 68)
		headerBox.Position = UDim2.new(0, 8, 0, 8)
		headerBox.BackgroundColor3 = b.Col
		headerBox.Parent = bgFrame
		local hc = Instance.new("UICorner"); hc.CornerRadius = UDim.new(0, 12); hc.Parent = headerBox
		local hGrad = Instance.new("UIGradient"); hGrad.Rotation = 90; hGrad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(205, 215, 230)); hGrad.Parent = headerBox

		local title = Instance.new("TextLabel")
		title.Size = UDim2.new(1, -16, 0, 38); title.Position = UDim2.new(0, 8, 0, 4); title.BackgroundTransparency = 1
		title.Font = Enum.Font.FredokaOne; title.Text = b.Title; title.TextColor3 = Color3.new(1, 1, 1); title.TextStrokeTransparency = 0.3; title.TextSize = 34; title.Parent = headerBox

		local subLbl = Instance.new("TextLabel")
		subLbl.Size = UDim2.new(1, -16, 0, 20); subLbl.Position = UDim2.new(0, 8, 0, 42); subLbl.BackgroundTransparency = 1
		subLbl.Font = Enum.Font.GothamBold; subLbl.Text = b.Sub; subLbl.TextColor3 = Color3.fromRGB(240, 248, 255); subLbl.TextTransparency = 0.15; subLbl.TextSize = 14; subLbl.Parent = headerBox

		local colHeader = Instance.new("TextLabel")
		colHeader.Size = UDim2.new(1, -28, 0, 22); colHeader.Position = UDim2.new(0, 14, 0, 82); colHeader.BackgroundTransparency = 1
		colHeader.Font = Enum.Font.GothamBold; colHeader.Text = "RANK          PLAYER                                     SCORE"
		colHeader.TextColor3 = Color3.fromRGB(148, 166, 194); colHeader.TextSize = 14; colHeader.TextXAlignment = Enum.TextXAlignment.Left; colHeader.Parent = bgFrame

		local lf = Instance.new("ScrollingFrame")
		lf.Name = "ListFrame"
		lf.Size = UDim2.new(1, -20, 1, -114)
		lf.Position = UDim2.new(0, 10, 0, 106)
		lf.BackgroundTransparency = 1
		lf.BorderSizePixel = 0
		lf.ScrollBarThickness = 4
		lf.Parent = sg
		local lay = Instance.new("UIListLayout"); lay.Padding = UDim.new(0, 7); lay.HorizontalAlignment = Enum.HorizontalAlignment.Center; lay.Parent = lf
	end

	-- 5. 8 Organically Scattered Player Plots (synced 1:1 with PlotService.Plots!)
	local pw, pd = PlotService.PLOT_WIDTH, PlotService.PLOT_DEPTH
	for idx, plotCfg in pairs(PlotService.Plots) do
		local pModel = Instance.new("Model"); pModel.Name = "Plot_" .. tostring(idx); pModel.Parent = plotsFolder
		local pCF = CFrame.new(plotCfg.Center) * CFrame.Angles(0, math.rad(plotCfg.FacingYaw), 0)
		makePart({ Name = "PlotGround", Size = Vector3.new(pw, 0.5, pd), CFrame = pCF * CFrame.new(0, 0.25, 0), Color = Color3.fromRGB(84, 150, 74), Material = Enum.Material.Grass, Parent = pModel })
		makePart({ Name = "EntrancePath", Size = Vector3.new(20, 0.95, 16), CFrame = pCF * CFrame.new(0, 0.475, pd / 2 + 8), Color = Color3.fromRGB(205, 210, 218), Material = Enum.Material.Concrete, Parent = pModel })

		local wallCol = Color3.fromRGB(238, 240, 244)
		makePart({ Name = "BackWall", Size = Vector3.new(pw, 4.2, 1.5), CFrame = pCF * CFrame.new(0, 2.1, -pd / 2), Color = wallCol, Material = Enum.Material.Concrete, Parent = pModel })
		makePart({ Name = "LeftWall", Size = Vector3.new(1.5, 4.2, pd), CFrame = pCF * CFrame.new(-pw / 2, 2.1, 0), Color = wallCol, Material = Enum.Material.Concrete, Parent = pModel })
		makePart({ Name = "RightWall", Size = Vector3.new(1.5, 4.2, pd), CFrame = pCF * CFrame.new(pw / 2, 2.1, 0), Color = wallCol, Material = Enum.Material.Concrete, Parent = pModel })
		local frontSeg = (pw - 20) / 2
		makePart({ Name = "FrontWallL", Size = Vector3.new(frontSeg, 4.2, 1.5), CFrame = pCF * CFrame.new(-pw / 2 + frontSeg / 2, 2.1, pd / 2), Color = wallCol, Material = Enum.Material.Concrete, Parent = pModel })
		makePart({ Name = "FrontWallR", Size = Vector3.new(frontSeg, 4.2, 1.5), CFrame = pCF * CFrame.new(pw / 2 - frontSeg / 2, 2.1, pd / 2), Color = wallCol, Material = Enum.Material.Concrete, Parent = pModel })

		local sign = makePart({ Name = "OwnerSign", Size = Vector3.new(12, 6, 0.6), CFrame = pCF * CFrame.new(16, 5.2, pd / 2 + 1.5), Color = Color3.fromRGB(36, 42, 54), Material = Enum.Material.SmoothPlastic, Parent = pModel })
		local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Back; sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; sg.PixelsPerStud = 36; sg.Parent = sign
		local lbl = Instance.new("TextLabel"); lbl.Name = "OwnerLabel"; lbl.Size = UDim2.fromScale(1, 1); lbl.BackgroundTransparency = 1; lbl.Font = Enum.Font.FredokaOne; lbl.Text = "Available Plot #" .. tostring(idx); lbl.TextColor3 = Color3.fromRGB(255, 255, 255); lbl.TextScaled = true; lbl.Parent = sg
	end

	-- 6. Streetlamps, Benches & Lush Scattered Trees across the expanded 2.5x valley
	for lx = -1320, 1320, 88 do
		if math.abs(lx + 580) > 36 and math.abs(lx + 160) > 36 and math.abs(lx - 380) > 36 and math.abs(lx - 860) > 36 then
			buildStreetLamp(envFolder, lx, -21, 0)
			buildStreetLamp(envFolder, lx,  21, 180)
			if math.abs(lx) % 176 == 0 then
				buildBench(envFolder, lx + 24, -22, 0)
				buildBench(envFolder, lx - 24,  22, 180)
				buildStreetProps(envFolder, lx + 40, -21)
				buildStreetProps(envFolder, lx - 40,  21)
			end
		end
	end
	-- Streetlamps along NW Boulevard (X=-160) & SE Avenue (X=+380) & Side Spurs!
	for lz = -1040, -90, 95 do
		if math.abs(lz + 580) > 36 then
			buildStreetLamp(envFolder, -181, lz, 90)
			buildStreetLamp(envFolder, -139, lz, -90)
		end
	end
	for lz = 90, 1040, 95 do
		if math.abs(lz - 540) > 36 then
			buildStreetLamp(envFolder, 359, lz, 90)
			buildStreetLamp(envFolder, 401, lz, -90)
		end
	end
	for lx = -900, -240, 110 do
		buildStreetLamp(envFolder, lx, -601, 0)
		buildStreetLamp(envFolder, lx, -559, 180)
	end
	for lx = 460, 1020, 110 do
		buildStreetLamp(envFolder, lx, 519, 0)
		buildStreetLamp(envFolder, lx, 561, 180)
	end
	-- SW Spur lamps (X = -580, Z = 60..440)
	for lz = 70, 440, 88 do
		buildStreetLamp(envFolder, -601, lz, 90)
		buildStreetLamp(envFolder, -559, lz, -90)
	end
	-- NE Spur lamps (X = +860, Z = -580..-70)
	for lz = -560, -70, 88 do
		buildStreetLamp(envFolder, 839, lz, 90)
		buildStreetLamp(envFolder, 881, lz, -90)
	end
	-- North Extension lamps (X = +380, Z = -420..-70)
	for lz = -410, -70, 88 do
		buildStreetLamp(envFolder, 359, lz, 90)
		buildStreetLamp(envFolder, 401, lz, -90)
	end
	local treeRng = Random.new(2027)
	for _ = 1, 120 do
		local tx = treeRng:NextNumber(-1220, 1220)
		local tz = treeRng:NextNumber(-920, 920)
		local clear = math.abs(tz) > 42 and math.abs(tx + 580) > 42 and math.abs(tx + 160) > 42 and math.abs(tx - 380) > 42 and math.abs(tx - 820) > 42
			and not (math.abs(tz + 520) < 42 and tx < -140 and tx > -840)
			and not (math.abs(tz - 480) < 42 and tx > 360 and tx < 980)
			and not (math.abs(tx + 400) < 52 and math.abs(tz + 76) < 42)
		if clear then
			for _, pc in pairs(PlotService.Plots) do
				if math.abs(tx - pc.Center.X) < 96 and math.abs(tz - pc.Center.Z) < 88 then clear = false; break end
			end
		end
		if clear then if treeRng:NextNumber() < 0.5 then buildPineTree(envFolder, tx, tz, treeRng:NextNumber(1.0, 1.6)) else buildTree(envFolder, tx, tz, treeRng:NextNumber(0.95, 1.5)) end end
	end
end

return MapGenerationService
