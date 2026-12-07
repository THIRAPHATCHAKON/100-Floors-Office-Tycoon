--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local EmployeeDatabase = require(Shared:WaitForChild("EmployeeDatabase"))
local RarityConfig = require(Shared:WaitForChild("RarityConfig"))

local EmployeeRigBuilder = {}

local CATALOG_OUTFITS: { [string]: { Shirt: number?, Pants: number?, Hair: string?, Hat: string?, FaceAcc: string? } } = {
	intern = { Shirt = 144076358, Pants = 144076760, Hair = "63690008" },
	coffee_runner = { Shirt = 382537569, Pants = 144076760, Hair = "62234425", Hat = "1028606" },
	janitor = { Shirt = 144076358, Pants = 382538295, Hair = "62234425", Hat = "1028606" },
	worker = { Shirt = 382537950, Pants = 382538295, Hair = "63690008" },
	cashier = { Shirt = 382537569, Pants = 382538059, Hair = "376524487" },
	receptionist = { Shirt = 382537569, Pants = 382538059, Hair = "451220849", FaceAcc = "11748356" },
	mail_clerk = { Shirt = 144076358, Pants = 382538295, Hair = "62234425", Hat = "1028606" },
	chef = { Shirt = 382537950, Pants = 382538295, Hair = "63690008", Hat = "1029025" },
	doctor = { Shirt = 382537950, Pants = 382538059, Hair = "62234425", FaceAcc = "11748356" },
	engineer = { Shirt = 144076358, Pants = 382538295, Hair = "63690008", Hat = "1028718" },
	programmer = { Shirt = 144076358, Pants = 144076760, Hair = "376524487", FaceAcc = "11748356" },
	manager = { Shirt = 382537950, Pants = 382538295, Hair = "62234425", FaceAcc = "1028859" },
	scientist = { Shirt = 382537950, Pants = 382538295, Hair = "376526673", FaceAcc = "11748356" },
	ceo = { Shirt = 382537950, Pants = 382538295, Hair = "376524487", Hat = "108149175", FaceAcc = "1028859" },
}

function EmployeeRigBuilder.BuildR15(empData: any, anchored: boolean?): Model
	local empId = empData.Id or empData.TemplateId or "worker"
	local dbEntry = EmployeeDatabase.ById[empId] or EmployeeDatabase.List[1]
	local rig: Model? = nil

	-- Priority 1: Custom R15 model from ReplicatedStorage.EmployeeModels OR Workspace.DummyWorkshop.Dummies
	local customFolder = ReplicatedStorage:FindFirstChild("EmployeeModels")
	if customFolder then
		local customTemplate = customFolder:FindFirstChild(dbEntry.Id) or customFolder:FindFirstChild(dbEntry.Name)
		if customTemplate and customTemplate:IsA("Model") then
			rig = customTemplate:Clone()
		end
	end
	if not rig then
		local dw = workspace:FindFirstChild("DummyWorkshop")
		local dummies = dw and dw:FindFirstChild("Dummies")
		if dummies then
			local dwTemplate = dummies:FindFirstChild(dbEntry.Id) or dummies:FindFirstChild(dbEntry.Name)
			if dwTemplate and dwTemplate:IsA("Model") then
				rig = dwTemplate:Clone()
			end
		end
	end

	-- Priority 2: Optional UserId set on EmployeeDatabase entry
	if not rig and typeof((dbEntry :: any).UserId) == "number" then
		local ok, userRig = pcall(function()
			return Players:CreateHumanoidModelFromUserId((dbEntry :: any).UserId)
		end)
		if ok and userRig then
			rig = userRig
		end
	end

	-- Priority 3: Official Roblox Catalog HumanoidDescription fallback
	if not rig then
		local skin = dbEntry.Skin or {}
		local rInfo = RarityConfig.ByName[empData.Rarity or dbEntry.Rarity] or RarityConfig.Ordered[1]
		local outfit = CATALOG_OUTFITS[dbEntry.Id] or CATALOG_OUTFITS.worker
		local skinColor = skin.SkinColor or Color3.fromRGB(246, 206, 176)

		local desc = Instance.new("HumanoidDescription")
		desc.HeadColor = skinColor
		desc.LeftArmColor = skinColor
		desc.RightArmColor = skinColor
		desc.TorsoColor = skin.TorsoColor or rInfo.Color
		desc.LeftLegColor = skin.LegsColor or Color3.fromRGB(36, 40, 48)
		desc.RightLegColor = skin.LegsColor or Color3.fromRGB(36, 40, 48)
		if outfit.Shirt then desc.Shirt = outfit.Shirt end
		if outfit.Pants then desc.Pants = outfit.Pants end
		if outfit.Hair then desc.HairAccessory = outfit.Hair end
		if outfit.Hat then desc.HatAccessory = outfit.Hat end
		if outfit.FaceAcc then desc.FaceAccessory = outfit.FaceAcc end

		local ok, catRig = pcall(function()
			return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
		end)
		if ok and catRig then
			rig = catRig
		else
			local fallbackDesc = Instance.new("HumanoidDescription")
			fallbackDesc.HeadColor = skinColor
			fallbackDesc.TorsoColor = skin.TorsoColor or rInfo.Color
			rig = Players:CreateHumanoidModelFromDescription(fallbackDesc, Enum.HumanoidRigType.R15)
		end
	end

	local finalRig = rig :: Model
	finalRig.Name = "Employee_" .. tostring(empData.Uid or dbEntry.Id)
	local isAnchored = if anchored == nil then true else anchored
	for _, d in ipairs(finalRig:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = isAnchored
			d.CanCollide = false
		elseif d:IsA("BaseScript") then
			d:Destroy()
		end
	end
	return finalRig
end

function EmployeeRigBuilder.RenderInViewport(viewport: ViewportFrame, empData: any)
	viewport:ClearAllChildren()
	local world = Instance.new("WorldModel")
	world.Parent = viewport
	local rig = EmployeeRigBuilder.BuildR15(empData, true)
	rig:PivotTo(CFrame.new(0, 0, 0) * CFrame.Angles(0, math.rad(164), 0))
	rig.Parent = world

	local head = rig:FindFirstChild("Head") :: BasePart?
	local focusPos = if head then head.Position - Vector3.new(0, 0.85, 0) else Vector3.new(0, 3.5, 0)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 35
	cam.CFrame = CFrame.lookAt(focusPos + Vector3.new(0.95, 0.45, 6.6), focusPos)
	cam.Parent = viewport
	viewport.CurrentCamera = cam
	viewport.Ambient = Color3.fromRGB(220, 226, 240)
	viewport.LightColor = Color3.fromRGB(255, 252, 244)
	viewport.LightDirection = Vector3.new(-0.6, -0.8, -1.2)
end

return EmployeeRigBuilder
