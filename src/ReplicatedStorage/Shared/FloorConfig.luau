--!strict
--[[
	FloorConfig.luau
	Configurable floor progression, pricing, slot limits, and visual themes.
	Location: ReplicatedStorage/Shared/FloorConfig
]]

local FloorConfig = {}

export type FloorTheme = {
	FloorNumber: number,
	Name: string,
	Price: number,
	MaxSlots: number,
	FloorColor: Color3,
	FloorMaterial: Enum.Material,
	WallColor: Color3,
	AccentColor: Color3,
	LightColor: Color3,
}

FloorConfig.FLOOR_WIDTH = 28
FloorConfig.FLOOR_HEIGHT = 12
FloorConfig.FLOOR_DEPTH = 24

FloorConfig.Floors = {
	[1] = {
		FloorNumber = 1,
		Name = "Basic Office",
		Price = 0,
		MaxSlots = 3,
		FloorColor = Color3.fromRGB(235, 228, 212),
		FloorMaterial = Enum.Material.WoodPlanks,
		WallColor = Color3.fromRGB(242, 245, 250),
		AccentColor = Color3.fromRGB(255, 210, 80),
		LightColor = Color3.fromRGB(255, 244, 214),
	},
	[2] = {
		FloorNumber = 2,
		Name = "Restaurant",
		Price = 500,
		MaxSlots = 3,
		FloorColor = Color3.fromRGB(196, 118, 86),
		FloorMaterial = Enum.Material.Brick,
		WallColor = Color3.fromRGB(255, 240, 218),
		AccentColor = Color3.fromRGB(255, 132, 64),
		LightColor = Color3.fromRGB(255, 224, 182),
	},
	[3] = {
		FloorNumber = 3,
		Name = "Hospital",
		Price = 2000,
		MaxSlots = 3,
		FloorColor = Color3.fromRGB(224, 244, 246),
		FloorMaterial = Enum.Material.SmoothPlastic,
		WallColor = Color3.fromRGB(244, 252, 255),
		AccentColor = Color3.fromRGB(64, 210, 190),
		LightColor = Color3.fromRGB(235, 252, 255),
	},
	[4] = {
		FloorNumber = 4,
		Name = "Technology Company",
		Price = 10000,
		MaxSlots = 4,
		FloorColor = Color3.fromRGB(48, 56, 74),
		FloorMaterial = Enum.Material.Metal,
		WallColor = Color3.fromRGB(68, 78, 98),
		AccentColor = Color3.fromRGB(64, 168, 255),
		LightColor = Color3.fromRGB(190, 226, 255),
	},
	[5] = {
		FloorNumber = 5,
		Name = "Research Laboratory",
		Price = 50000,
		MaxSlots = 4,
		FloorColor = Color3.fromRGB(38, 42, 62),
		FloorMaterial = Enum.Material.DiamondPlate,
		WallColor = Color3.fromRGB(54, 58, 84),
		AccentColor = Color3.fromRGB(178, 92, 255),
		LightColor = Color3.fromRGB(224, 200, 255),
	},
} :: { [number]: FloorTheme }

function FloorConfig.GetFloor(floorNumber: number): FloorTheme?
	return FloorConfig.Floors[floorNumber]
end

function FloorConfig.GetMaxFloors(): number
	return #FloorConfig.Floors
end

return FloorConfig
