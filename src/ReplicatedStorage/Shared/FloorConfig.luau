--!strict
local FloorConfig = {
	MAX_FLOORS = 100,
	FLOOR_WIDTH = 128,
	FLOOR_HEIGHT = 20,
	FLOOR_DEPTH = 80,
	BASE_FLOOR_COST = 500,
	COST_GROWTH = 2.2,
}

local THEMES = {
	{
		Name = "Startup Office",
		FloorColor = Color3.fromRGB(92, 68, 50),
		FloorMaterial = Enum.Material.WoodPlanks,
		WallColor = Color3.fromRGB(168, 174, 178),
		AccentColor = Color3.fromRGB(72, 156, 255),
		LightColor = Color3.fromRGB(255, 240, 212),
	},
	{
		Name = "Tech Hub",
		FloorColor = Color3.fromRGB(122, 132, 148),
		FloorMaterial = Enum.Material.Concrete,
		WallColor = Color3.fromRGB(152, 162, 178),
		AccentColor = Color3.fromRGB(92, 214, 158),
		LightColor = Color3.fromRGB(220, 240, 255),
	},
	{
		Name = "Executive Suite",
		FloorColor = Color3.fromRGB(134, 104, 76),
		FloorMaterial = Enum.Material.WoodPlanks,
		WallColor = Color3.fromRGB(178, 170, 158),
		AccentColor = Color3.fromRGB(255, 196, 54),
		LightColor = Color3.fromRGB(255, 236, 196),
	},
	{
		Name = "Penthouse HQ",
		FloorColor = Color3.fromRGB(64, 70, 86),
		FloorMaterial = Enum.Material.Marble,
		WallColor = Color3.fromRGB(142, 148, 164),
		AccentColor = Color3.fromRGB(184, 96, 255),
		LightColor = Color3.fromRGB(238, 224, 255),
	},
}

function FloorConfig.GetFloorCost(floorIndex: number): number
	if floorIndex <= 1 then return 0 end
	return math.floor(FloorConfig.BASE_FLOOR_COST * (FloorConfig.COST_GROWTH ^ (floorIndex - 2)))
end

function FloorConfig.GetMaxSlots(_floorIndex: number): number
	return 4
end

function FloorConfig.GetTheme(floorIndex: number): string
	return THEMES[((floorIndex - 1) % #THEMES) + 1].Name
end

function FloorConfig.GetFloor(floorIndex: number)
	if floorIndex < 1 or floorIndex > FloorConfig.MAX_FLOORS then
		return nil
	end
	local t = THEMES[((floorIndex - 1) % #THEMES) + 1]
	return {
		Floor = floorIndex,
		Name = t.Name,
		Cost = FloorConfig.GetFloorCost(floorIndex),
		MaxSlots = FloorConfig.GetMaxSlots(floorIndex),
		FloorColor = t.FloorColor,
		FloorMaterial = t.FloorMaterial,
		WallColor = t.WallColor,
		AccentColor = t.AccentColor,
		LightColor = t.LightColor,
	}
end

return FloorConfig
