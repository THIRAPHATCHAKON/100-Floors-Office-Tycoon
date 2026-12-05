--!strict
--[[
	EmployeeDatabase.luau
	Modular database of rollable employees across all 7 rarities and professions.
	Location: ReplicatedStorage/Shared/EmployeeDatabase
]]

local EmployeeDatabase = {}

export type EmployeeTemplate = {
	TemplateId: string,
	DisplayName: string,
	Profession: string,
	Rarity: string,
	BaseIncome: number,
	ModelRef: string,
	IconText: string,
}

EmployeeDatabase.List = {
	-- Common (50%)
	{ TemplateId = "emp_worker_01", DisplayName = "Office Intern", Profession = "Worker", Rarity = "Common", BaseIncome = 2, ModelRef = "WorkerModel", IconText = "WK" },
	{ TemplateId = "emp_cashier_01", DisplayName = "Front Cashier", Profession = "Cashier", Rarity = "Common", BaseIncome = 3, ModelRef = "CashierModel", IconText = "CS" },

	-- Uncommon (25%)
	{ TemplateId = "emp_chef_01", DisplayName = "Pantry Chef", Profession = "Chef", Rarity = "Uncommon", BaseIncome = 7, ModelRef = "ChefModel", IconText = "CF" },
	{ TemplateId = "emp_worker_02", DisplayName = "Senior Clerk", Profession = "Worker", Rarity = "Uncommon", BaseIncome = 9, ModelRef = "WorkerModel", IconText = "WK" },

	-- Rare (15%)
	{ TemplateId = "emp_engineer_01", DisplayName = "Systems Engineer", Profession = "Engineer", Rarity = "Rare", BaseIncome = 20, ModelRef = "EngineerModel", IconText = "EN" },
	{ TemplateId = "emp_programmer_01", DisplayName = "Fullstack Coder", Profession = "Programmer", Rarity = "Rare", BaseIncome = 25, ModelRef = "ProgrammerModel", IconText = "PR" },

	-- Epic (7%)
	{ TemplateId = "emp_doctor_01", DisplayName = "Company Doctor", Profession = "Doctor", Rarity = "Epic", BaseIncome = 65, ModelRef = "DoctorModel", IconText = "DR" },
	{ TemplateId = "emp_manager_01", DisplayName = "Floor Manager", Profession = "Manager", Rarity = "Epic", BaseIncome = 80, ModelRef = "ManagerModel", IconText = "MG" },

	-- Legendary (2.5%)
	{ TemplateId = "emp_scientist_01", DisplayName = "Lead Scientist", Profession = "Scientist", Rarity = "Legendary", BaseIncome = 220, ModelRef = "ScientistModel", IconText = "SC" },
	{ TemplateId = "emp_programmer_02", DisplayName = "AI Architect", Profession = "Programmer", Rarity = "Legendary", BaseIncome = 260, ModelRef = "ProgrammerModel", IconText = "AI" },

	-- Mythic (0.45%)
	{ TemplateId = "emp_ceo_01", DisplayName = "Executive CEO", Profession = "CEO", Rarity = "Mythic", BaseIncome = 900, ModelRef = "CEOModel", IconText = "CEO" },

	-- Secret (0.05%)
	{ TemplateId = "emp_secret_01", DisplayName = "Quantum Founder", Profession = "CEO", Rarity = "Secret", BaseIncome = 4500, ModelRef = "SecretFounderModel", IconText = "???" },
} :: { EmployeeTemplate }

EmployeeDatabase.ById = {} :: { [string]: EmployeeTemplate }
EmployeeDatabase.ByRarity = {} :: { [string]: { EmployeeTemplate } }

for _, emp in ipairs(EmployeeDatabase.List) do
	EmployeeDatabase.ById[emp.TemplateId] = emp
	if not EmployeeDatabase.ByRarity[emp.Rarity] then
		EmployeeDatabase.ByRarity[emp.Rarity] = {}
	end
	table.insert(EmployeeDatabase.ByRarity[emp.Rarity], emp)
end

local rng = Random.new()

function EmployeeDatabase.GetRandomByRarity(rarityName: string): EmployeeTemplate
	local pool = EmployeeDatabase.ByRarity[rarityName]
	assert(pool and #pool > 0, "[EmployeeDatabase] No employees configured for rarity: " .. tostring(rarityName))
	return pool[rng:NextInteger(1, #pool)]
end

return EmployeeDatabase
