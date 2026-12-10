--!strict
--[[
	NpcAnimatorClient.client.luau
	Client-side, distance-culled animator for "TypingNPC" and "WavingNPC" models.
	Replaces per-NPC server loops to eliminate server CPU & network CFrame replication lag.
	Location: StarterPlayer/StarterPlayerScripts/NpcAnimatorClient
]]

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local MAX_ANIMATE_DIST = 75
local UPDATE_INTERVAL = 0.066 -- ~15 FPS for subtle desk/wave motion

type TypingEntry = {
	Model: Model,
	Left: Motor6D,
	Right: Motor6D,
	BaseL: CFrame,
	BaseR: CFrame,
	Phase: number,
}

type WavingEntry = {
	Model: Model,
	Right: Motor6D,
	BaseR: CFrame,
}

local typingEntries: { [Model]: TypingEntry } = {}
local wavingEntries: { [Model]: WavingEntry } = {}

local function registerTyping(inst: Instance)
	if not inst:IsA("Model") or typingEntries[inst] then return end
	local leftS: Motor6D?, rightS: Motor6D? = nil, nil
	for _, d in ipairs(inst:GetDescendants()) do
		if d:IsA("Motor6D") then
			if d.Name == "LeftShoulder" then leftS = d
			elseif d.Name == "RightShoulder" then rightS = d end
		end
	end
	if leftS and rightS then
		typingEntries[inst] = {
			Model = inst,
			Left = leftS,
			Right = rightS,
			BaseL = leftS.C0,
			BaseR = rightS.C0,
			Phase = math.random() * 6.28,
		}
	end
end

local function registerWaving(inst: Instance)
	if not inst:IsA("Model") or wavingEntries[inst] then return end
	for _, d in ipairs(inst:GetDescendants()) do
		if d:IsA("Motor6D") and d.Name == "RightShoulder" then
			wavingEntries[inst] = { Model = inst, Right = d, BaseR = d.C0 }
			break
		end
	end
end

for _, inst in ipairs(CollectionService:GetTagged("TypingNPC")) do registerTyping(inst) end
for _, inst in ipairs(CollectionService:GetTagged("WavingNPC")) do registerWaving(inst) end

CollectionService:GetInstanceAddedSignal("TypingNPC"):Connect(registerTyping)
CollectionService:GetInstanceRemovedSignal("TypingNPC"):Connect(function(inst)
	if inst:IsA("Model") then typingEntries[inst] = nil end
end)
CollectionService:GetInstanceAddedSignal("WavingNPC"):Connect(registerWaving)
CollectionService:GetInstanceRemovedSignal("WavingNPC"):Connect(function(inst)
	if inst:IsA("Model") then wavingEntries[inst] = nil end
end)

local acc = 0
local t = 0
RunService.Heartbeat:Connect(function(dt: number)
	acc += dt
	if acc < UPDATE_INTERVAL then return end
	t += acc
	acc = 0

	local cam = workspace.CurrentCamera
	if not cam then return end
	local camPos = cam.CFrame.Position

	for model, e in pairs(typingEntries) do
		if not model.Parent or not e.Left.Parent or not e.Right.Parent then
			typingEntries[model] = nil
			continue
		end
		local pivotPos = model:GetPivot().Position
		if (pivotPos - camPos).Magnitude <= MAX_ANIMATE_DIST then
			local angle = math.sin(t * 7 + e.Phase) * math.rad(14)
			e.Left.C0 = e.BaseL * CFrame.Angles(angle, 0, 0)
			e.Right.C0 = e.BaseR * CFrame.Angles(-angle, 0, 0)
		end
	end

	for model, e in pairs(wavingEntries) do
		if not model.Parent or not e.Right.Parent then
			wavingEntries[model] = nil
			continue
		end
		if (model:GetPivot().Position - camPos).Magnitude <= MAX_ANIMATE_DIST then
			e.Right.C0 = e.BaseR * CFrame.Angles(0, 0, math.rad(135) + math.sin(t * 4) * math.rad(16))
		end
	end
end)
