--!strict
--[[
	BuildingService.luau
	Personal building plots, sequential floor purchasing, modular vertical building generation,
	and visual employee placement.
	Location: ServerScriptService/Services/BuildingService
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local GameConfig = require(Shared:WaitForChild("GameConfig"))
local FloorConfig = require(Shared:WaitForChild("FloorConfig"))
local RarityConfig = require(Shared:WaitForChild("RarityConfig"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))
local CurrencyService = require(script.Parent:WaitForChild("CurrencyService"))

local BuildingUpdated = Remotes:WaitForChild("BuildingUpdated") :: RemoteEvent
local NotifyPlayer = Remotes:WaitForChild("NotifyPlayer") :: RemoteEvent

local BuildingService = {}

local MAX_PLOTS = 8
local PLOT_SPACING_X = 44
local PLOT_START_X = -((MAX_PLOTS - 1) * PLOT_SPACING_X) / 2
local PLOT_Z = -34

local plotOwners: { [number]: Player? } = {}
local playerPlots: { [Player]: number } = {}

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
	for k, v in pairs(props) do
		(p :: any)[k] = v
	end
	return p
end

local function getPlotOrigin(plotIndex: number): Vector3
	local x = PLOT_START_X + (plotIndex - 1) * PLOT_SPACING_X
	return Vector3.new(x, 0, PLOT_Z)
end

local function countUnlockedFloors(floors: { [number]: any }): number
	local count = 0
	for _ in pairs(floors) do
		count += 1
	end
	return math.max(1, count)
end

local function getDeskXOffsets(maxSlots: number): { number }
	if maxSlots <= 3 then
		return { -8, 0, 8 }
	end
	return { -9, -3, 3, 9 }
end

local function spawnVisualEmployee(floorModel: Model, emp: any, slotIndex: number, deskPos: Vector3)
	local rInfo = RarityConfig.ByName[emp.Rarity] or RarityConfig.Ordered[1]
	local npc = Instance.new("Model")
	npc.Name = "Employee_" .. emp.Uid
	npc.Parent = floorModel

	local body = makePart({
		Name = "Body",
		Size = Vector3.new(1.8, 2.6, 1.1),
		Position = deskPos + Vector3.new(0, 1.3, 1.7),
		Color = rInfo.Color,
		Material = Enum.Material.SmoothPlastic,
		Parent = npc,
	})

	local head = makePart({
		Name = "Head",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.3, 1.3, 1.3),
		Position = body.Position + Vector3.new(0, 2.0, 0),
		Color = Color3.fromRGB(255, 220, 185),
		Material = Enum.Material.SmoothPlastic,
		Parent = npc,
	})

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, 130, 0, 40)
	bb.StudsOffset = Vector3.new(0, 2.2, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 60
	bb.Parent = head

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 0.25
	lbl.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
	lbl.Font = Enum.Font.FredokaOne
	lbl.Text = string.format("%s\n[%s]", emp.DisplayName, emp.Rarity)
	lbl.TextColor3 = rInfo.Color
	lbl.TextScaled = true
	lbl.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = lbl

	npc.PrimaryPart = body
	npc:SetAttribute("SlotIndex", slotIndex)
end

local function buildFloorModel(buildingModel: Model, origin: Vector3, floorNum: number, floorData: any, employees: { [string]: any })
	local existing = buildingModel:FindFirstChild("Floor_" .. tostring(floorNum))
	if existing then
		existing:Destroy()
	end

	local theme = FloorConfig.GetFloor(floorNum)
	if not theme then
		return
	end

	local w = FloorConfig.FLOOR_WIDTH
	local h = FloorConfig.FLOOR_HEIGHT
	local d = FloorConfig.FLOOR_DEPTH
	local baseY = (floorNum - 1) * (h + 1)
	local basePos = origin + Vector3.new(0, baseY, 0)

	local floorModel = Instance.new("Model")
	floorModel.Name = "Floor_" .. tostring(floorNum)
	floorModel.Parent = buildingModel

	-- Floor slab & ceiling slab
	local slab = makePart({
		Name = "FloorSlab",
		Size = Vector3.new(w, 1, d),
		Position = basePos + Vector3.new(0, 0.5, 0),
		Color = theme.FloorColor,
		Material = theme.FloorMaterial,
		Parent = floorModel,
	})
	makePart({
		Name = "CeilingSlab",
		Size = Vector3.new(w + 0.8, 1, d + 0.8),
		Position = basePos + Vector3.new(0, h + 1.5, 0),
		Color = Color3.fromRGB(58, 66, 84),
		Material = Enum.Material.SmoothPlastic,
		Parent = floorModel,
	})

	-- Back, Left, Right walls
	makePart({
		Name = "BackWall",
		Size = Vector3.new(w, h, 1),
		Position = basePos + Vector3.new(0, h / 2 + 1, -d / 2 + 0.5),
		Color = theme.WallColor,
		Material = Enum.Material.SmoothPlastic,
		Parent = floorModel,
	})
	makePart({
		Name = "LeftWall",
		Size = Vector3.new(1, h, d),
		Position = basePos + Vector3.new(-w / 2 + 0.5, h / 2 + 1, 0),
		Color = theme.WallColor,
		Material = Enum.Material.SmoothPlastic,
		Parent = floorModel,
	})
	makePart({
		Name = "RightWall",
		Size = Vector3.new(1, h, d),
		Position = basePos + Vector3.new(w / 2 - 0.5, h / 2 + 1, 0),
		Color = theme.WallColor,
		Material = Enum.Material.SmoothPlastic,
		Parent = floorModel,
	})

	-- Front glass facade with entrance doorway
	local frontZ = basePos.Z + d / 2 - 0.5
	for _, side in ipairs({ -1, 1 }) do
		makePart({
			Name = if side == -1 then "FrontGlassLeft" else "FrontGlassRight",
			Size = Vector3.new(10, h, 0.6),
			Position = Vector3.new(basePos.X + side * 9, basePos.Y + h / 2 + 1, frontZ),
			Color = theme.AccentColor,
			Material = Enum.Material.Glass,
			Transparency = 0.55,
			Parent = floorModel,
		})
	end

	-- Exterior side staircase connecting floors vertically
	makePart({
		Name = "StairConnector",
		Size = Vector3.new(3.5, h + 1, 4),
		Position = basePos + Vector3.new(w / 2 + 2, (h + 1) / 2, 6),
		Color = Color3.fromRGB(82, 92, 112),
		Material = Enum.Material.SmoothPlastic,
		Parent = floorModel,
	})

	-- Floor theme sign
	local signPart = makePart({
		Name = "FloorSign",
		Size = Vector3.new(14, 2.4, 0.6),
		Position = Vector3.new(basePos.X, basePos.Y + h - 0.4, frontZ + 0.4),
		Color = Color3.fromRGB(30, 36, 52),
		Material = Enum.Material.SmoothPlastic,
		Parent = floorModel,
	})
	local sGui = Instance.new("SurfaceGui")
	sGui.Face = Enum.NormalId.Front
	sGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sGui.PixelsPerStud = 36
	sGui.Parent = signPart

	local sLbl = Instance.new("TextLabel")
	sLbl.Size = UDim2.fromScale(1, 1)
	sLbl.BackgroundTransparency = 1
	sLbl.Font = Enum.Font.FredokaOne
	sLbl.Text = string.format("FLOOR %d - %s", floorNum, string.upper(theme.Name))
	sLbl.TextColor3 = theme.AccentColor
	sLbl.TextScaled = true
	sLbl.Parent = sGui

	-- Interior ceiling light
	local lightPart = makePart({
		Name = "CeilingLight",
		Size = Vector3.new(8, 0.3, 3),
		Position = basePos + Vector3.new(0, h + 0.85, 0),
		Color = theme.LightColor,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = floorModel,
	})
	local ptLight = Instance.new("PointLight")
	ptLight.Brightness = 1.5
	ptLight.Range = 36
	ptLight.Color = theme.LightColor
	ptLight.Parent = lightPart

	-- Workstations & visual assigned employees
	local offsets = getDeskXOffsets(theme.MaxSlots)
	local assignedIds: { string } = (floorData and floorData.AssignedEmployeeIds) or {}

	for idx, xOff in ipairs(offsets) do
		local deskPos = basePos + Vector3.new(xOff, 1, -4)
		makePart({
			Name = "Desk_" .. tostring(idx),
			Size = Vector3.new(4.8, 2.4, 2.6),
			Position = deskPos + Vector3.new(0, 1.2, 0),
			Color = theme.AccentColor,
			Material = Enum.Material.SmoothPlastic,
			Parent = floorModel,
		})

		local assignedUid = assignedIds[idx]
		if assignedUid and employees[assignedUid] then
			spawnVisualEmployee(floorModel, employees[assignedUid], idx, deskPos)
		end
	end

	floorModel.PrimaryPart = slab
end

local function syncBuildingToClient(player: Player)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return
	end
	BuildingUpdated:FireClient(player, {
		UnlockedFloors = countUnlockedFloors(profile.Floors),
		Floors = profile.Floors,
		PlotIndex = playerPlots[player],
	})
end

function BuildingService.AssignPlot(player: Player)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return
	end

	local chosenPlot: number? = nil
	for i = 1, MAX_PLOTS do
		if plotOwners[i] == nil then
			chosenPlot = i
			break
		end
	end
	if not chosenPlot then
		warn("[BuildingService] No free building plots available for " .. player.Name)
		return
	end

	plotOwners[chosenPlot] = player
	playerPlots[player] = chosenPlot

	local origin = getPlotOrigin(chosenPlot)
	local buildingModel = Instance.new("Model")
	buildingModel.Name = "Building_" .. tostring(player.UserId)
	buildingModel.Parent = buildingsFolder

	-- Owner nameplate at entrance
	local ownerPad = makePart({
		Name = "PlotPad",
		Size = Vector3.new(FloorConfig.FLOOR_WIDTH + 6, 0.5, FloorConfig.FLOOR_DEPTH + 10),
		Position = origin + Vector3.new(0, 0.25, 3),
		Color = Color3.fromRGB(185, 194, 208),
		Material = Enum.Material.Concrete,
		Parent = buildingModel,
	})

	local unlocked = countUnlockedFloors(profile.Floors)
	for floorNum = 1, unlocked do
		if not profile.Floors[floorNum] then
			local theme = FloorConfig.GetFloor(floorNum)
			profile.Floors[floorNum] = {
				Level = 1,
				Theme = if theme then theme.Name else "Basic Office",
				MaxSlots = if theme then theme.MaxSlots else 3,
				AssignedEmployeeIds = {},
			}
		end
		buildFloorModel(buildingModel, origin, floorNum, profile.Floors[floorNum], profile.Employees)
	end

	buildingModel.PrimaryPart = ownerPad
	syncBuildingToClient(player)
end

function BuildingService.ReleasePlot(player: Player)
	local plotIdx = playerPlots[player]
	if plotIdx then
		plotOwners[plotIdx] = nil
		playerPlots[player] = nil
	end
	if buildingsFolder then
		local b = buildingsFolder:FindFirstChild("Building_" .. tostring(player.UserId))
		if b then
			b:Destroy()
		end
	end
end

function BuildingService.HandleBuyFloor(player: Player)
	local profile = DataManager.GetProfile(player)
	local plotIdx = playerPlots[player]
	if not profile or not plotIdx then
		return
	end

	local nextFloorNum = countUnlockedFloors(profile.Floors) + 1
	local nextTheme = FloorConfig.GetFloor(nextFloorNum)
	if not nextTheme then
		NotifyPlayer:FireClient(player, "You already unlocked all available floors!", "Info")
		return
	end

	if not CurrencyService.CanAfford(player, nextTheme.Price) then
		NotifyPlayer:FireClient(player, "Not enough cash! Need " .. GameConfig.FormatCash(nextTheme.Price), "Error")
		return
	end

	if not CurrencyService.SpendCash(player, nextTheme.Price, "BuyFloor_" .. tostring(nextFloorNum)) then
		return
	end

	profile.Floors[nextFloorNum] = {
		Level = 1,
		Theme = nextTheme.Name,
		MaxSlots = nextTheme.MaxSlots,
		AssignedEmployeeIds = {},
	}

	local buildingModel = buildingsFolder and buildingsFolder:FindFirstChild("Building_" .. tostring(player.UserId))
	if buildingModel and buildingModel:IsA("Model") then
		buildFloorModel(buildingModel, getPlotOrigin(plotIdx), nextFloorNum, profile.Floors[nextFloorNum], profile.Employees)
	end

	NotifyPlayer:FireClient(player, string.format("Unlocked Floor %d: %s!", nextFloorNum, nextTheme.Name), "Success")
	syncBuildingToClient(player)
end

local function isEmployeeAssignedAnywhere(floors: { [number]: any }, employeeUid: string): number?
	for floorNum, fData in pairs(floors) do
		for _, uid in ipairs(fData.AssignedEmployeeIds or {}) do
			if uid == employeeUid then
				return floorNum
			end
		end
	end
	return nil
end

function BuildingService.HandleAssignEmployee(player: Player, floorIndex: any, employeeUid: any)
	if typeof(floorIndex) ~= "number" or typeof(employeeUid) ~= "string" then
		return
	end
	local floorNum = math.floor(floorIndex)
	local profile = DataManager.GetProfile(player)
	local plotIdx = playerPlots[player]
	if not profile or not plotIdx then
		return
	end

	local floorData = profile.Floors[floorNum]
	local theme = FloorConfig.GetFloor(floorNum)
	if not floorData or not theme or not profile.Employees[employeeUid] then
		return
	end

	local alreadyFloor = isEmployeeAssignedAnywhere(profile.Floors, employeeUid)
	if alreadyFloor then
		NotifyPlayer:FireClient(player, string.format("Employee already assigned to Floor %d!", alreadyFloor), "Error")
		return
	end

	if #floorData.AssignedEmployeeIds >= theme.MaxSlots then
		NotifyPlayer:FireClient(player, string.format("Floor %d is full (%d/%d)!", floorNum, theme.MaxSlots, theme.MaxSlots), "Error")
		return
	end

	table.insert(floorData.AssignedEmployeeIds, employeeUid)

	local buildingModel = buildingsFolder and buildingsFolder:FindFirstChild("Building_" .. tostring(player.UserId))
	if buildingModel and buildingModel:IsA("Model") then
		buildFloorModel(buildingModel, getPlotOrigin(plotIdx), floorNum, floorData, profile.Employees)
	end

	syncBuildingToClient(player)
end

function BuildingService.HandleRemoveEmployee(player: Player, floorIndex: any, employeeUid: any)
	if typeof(floorIndex) ~= "number" or typeof(employeeUid) ~= "string" then
		return
	end
	local floorNum = math.floor(floorIndex)
	local profile = DataManager.GetProfile(player)
	local plotIdx = playerPlots[player]
	if not profile or not plotIdx then
		return
	end

	local floorData = profile.Floors[floorNum]
	if not floorData then
		return
	end

	local removed = false
	for idx, uid in ipairs(floorData.AssignedEmployeeIds) do
		if uid == employeeUid then
			table.remove(floorData.AssignedEmployeeIds, idx)
			removed = true
			break
		end
	end
	if not removed then
		return
	end

	local buildingModel = buildingsFolder and buildingsFolder:FindFirstChild("Building_" .. tostring(player.UserId))
	if buildingModel and buildingModel:IsA("Model") then
		buildFloorModel(buildingModel, getPlotOrigin(plotIdx), floorNum, floorData, profile.Employees)
	end

	syncBuildingToClient(player)
end

return BuildingService
