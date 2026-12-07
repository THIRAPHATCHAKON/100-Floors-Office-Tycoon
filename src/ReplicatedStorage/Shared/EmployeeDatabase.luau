--!strict
local GameConfig = require(script.Parent:WaitForChild("GameConfig"))

export type EmployeeEntry = {
	Id: string,
	Name: string,
	Rarity: string,
	UnlockFloor: number,
	HireCost: number,
	GemCost: number,
	BaseIncome: number,
	Hireable: boolean,
	MaxCount: number?,
	Icon: string?,
	ShirtColor: Color3,
	PantsColor: Color3,
}

local function calcIncomeForFloor(f: number, mult: number): number
	if f <= 1 then return math.floor(5 * mult) end
	local nextCost = GameConfig.GetFloorCost(math.min(f + 1, GameConfig.MAX_FLOORS))
	local sec = GameConfig.GetTargetSeconds(f)
	return math.max(1, math.floor((nextCost / (6 * sec)) * mult))
end

local function calcHireCostForFloor(f: number, mult: number): number
	if f <= 1 then return math.floor(100 * mult) end
	return math.max(100, math.floor(GameConfig.GetFloorCost(f) * 0.22 * mult))
end

local Ordered: { EmployeeEntry } = {
	{ Id = "Apprentice",     Name = "Apprentice",     Rarity = "Common",    UnlockFloor = 1,   HireCost = 100,                            GemCost = 0,      BaseIncome = 5,                                Hireable = true, Icon = "rbxassetid://91304686804037", ShirtColor = Color3.fromRGB(165, 178, 196), PantsColor = Color3.fromRGB(54, 60, 72) },
	{ Id = "Trainee",        Name = "Trainee",        Rarity = "Common",    UnlockFloor = 1,   HireCost = 280,                            GemCost = 0,      BaseIncome = 15,                               Hireable = true, Icon = "rbxassetid://135808440591911", ShirtColor = Color3.fromRGB(96, 168, 232),  PantsColor = Color3.fromRGB(44, 52, 66) },
	{ Id = "Junior",         Name = "Junior",         Rarity = "Uncommon",  UnlockFloor = 5,   HireCost = calcHireCostForFloor(5, 1.0),   GemCost = 5,      BaseIncome = calcIncomeForFloor(5, 1.0),       Hireable = true, Icon = "rbxassetid://78439152361475", ShirtColor = Color3.fromRGB(74, 198, 126),  PantsColor = Color3.fromRGB(40, 48, 60) },
	{ Id = "Staff",          Name = "Staff", Icon = "rbxassetid://76434313235563",          Rarity = "Rare",      UnlockFloor = 12,  HireCost = calcHireCostForFloor(12, 1.0),  GemCost = 25,     BaseIncome = calcIncomeForFloor(12, 1.0),      Hireable = true, ShirtColor = Color3.fromRGB(64, 146, 242),  PantsColor = Color3.fromRGB(36, 42, 54) },
	{ Id = "Senior Staff",   Name = "Senior Staff",   Rarity = "Rare",      UnlockFloor = 22,  HireCost = calcHireCostForFloor(22, 1.0),  GemCost = 100,    BaseIncome = calcIncomeForFloor(22, 1.0),      Hireable = true, Icon = "rbxassetid://104225183250138",  ShirtColor = Color3.fromRGB(122, 102, 236), PantsColor = Color3.fromRGB(34, 38, 50) },
	{ Id = "Supervisor",     Name = "Supervisor", Icon = "rbxassetid://127452527903925",     Rarity = "Epic",      UnlockFloor = 34,  HireCost = calcHireCostForFloor(34, 1.0),  GemCost = 400,    BaseIncome = calcIncomeForFloor(34, 1.0),      Hireable = true, ShirtColor = Color3.fromRGB(178, 86, 244),  PantsColor = Color3.fromRGB(32, 36, 48) },
	{ Id = "Senior Manager", Name = "Senior Manager", Icon = "rbxassetid://98923207087625", Rarity = "Epic",      UnlockFloor = 48,  HireCost = calcHireCostForFloor(48, 1.0),  GemCost = 1500,   BaseIncome = calcIncomeForFloor(48, 1.0),      Hireable = true, ShirtColor = Color3.fromRGB(238, 152, 42),  PantsColor = Color3.fromRGB(30, 34, 44) },
	{ Id = "Director",       Name = "Director", Icon = "rbxassetid://79724633123828",       Rarity = "Legendary", UnlockFloor = 63,  HireCost = calcHireCostForFloor(63, 1.0),  GemCost = 6000,   BaseIncome = calcIncomeForFloor(63, 1.0),      Hireable = true, ShirtColor = Color3.fromRGB(244, 198, 48),  PantsColor = Color3.fromRGB(28, 30, 40) },
	{ Id = "Executive",      Name = "Executive", Icon = "rbxassetid://140222238034314",      Rarity = "Mythic",    UnlockFloor = 80,  HireCost = calcHireCostForFloor(80, 1.0),  GemCost = 25000,  BaseIncome = calcIncomeForFloor(80, 1.0),      Hireable = true, ShirtColor = Color3.fromRGB(242, 72, 118),  PantsColor = Color3.fromRGB(24, 26, 36) },
	{ Id = "CEO",            Name = "CEO", Icon = "rbxassetid://131956839784987",            Rarity = "Secret",    UnlockFloor = 100, HireCost = calcHireCostForFloor(100, 0.5), GemCost = 100000, BaseIncome = calcIncomeForFloor(100, 15.0),    Hireable = true, MaxCount = 1, ShirtColor = Color3.fromRGB(34, 38, 48), PantsColor = Color3.fromRGB(20, 22, 30) },
}

local ById: { [string]: EmployeeEntry } = {}
for _, emp in ipairs(Ordered) do
	ById[emp.Id] = emp
end

return {
	Ordered = Ordered,
	HireableList = Ordered,
	ById = ById,
}
