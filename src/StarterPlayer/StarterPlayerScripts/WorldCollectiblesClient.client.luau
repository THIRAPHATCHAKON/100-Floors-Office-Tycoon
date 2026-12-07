--!strict
-- Rare Client-Only 3D World Collectibles! Only 3 active across the map, respawning every 55-75 seconds!
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local localPlayer = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local ClaimWorldPickup = Remotes:WaitForChild("ClaimWorldPickup") :: RemoteEvent

local folder = Instance.new("Folder")
folder.Name = "ClientWorldPickups"
folder.Parent = workspace

local SPAWN_POINTS = {
	Vector3.new(-720, 3.4,  20), Vector3.new(-520, 3.4, -20), Vector3.new(-300, 3.4,  20),
	Vector3.new(-100, 3.4, -20), Vector3.new(  80, 3.4,  20), Vector3.new( 260, 3.4, -20),
	Vector3.new( 520, 3.4,  20), Vector3.new( 720, 3.4, -20), Vector3.new( 980, 3.4,  20),
	Vector3.new(-180, 3.4, -220), Vector3.new(-140, 3.4, -460), Vector3.new(-420, 3.4, -560),
	Vector3.new( 360, 3.4,  200), Vector3.new( 400, 3.4,  460), Vector3.new( 640, 3.4,  520),
	Vector3.new( 840, 3.4, -240), Vector3.new(-560, 3.4,  240), Vector3.new(-400, 3.4,  -30),
}

local activePickups: { { Model: Model, Parts: { { P: BasePart, Off: CFrame } }, BasePos: Vector3, Kind: string, Phase: number, ExpiresAt: number, Busy: boolean } } = {}

local function addSubPart(parent: Instance, props: { [string]: any }, off: CFrame, list: { { P: BasePart, Off: CFrame } }): Part
	local p = Instance.new("Part")
	p.Anchored = true; p.CanCollide = false; p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do (p :: any)[k] = v end
	p.Parent = parent
	table.insert(list, { P = p, Off = off })
	return p
end

local function spawnRare3DPickup(pos: Vector3)
	local roll = math.random(1, 100)
	local kind, col, labelText = "Potion", Color3.fromRGB(52, 214, 248), "Mystery Potion!"
	if roll > 52 and roll <= 86 then
		kind, col, labelText = "Gem", Color3.fromRGB(186, 56, 245), "Rare Gem Crystal!"
	elseif roll > 86 then
		kind, col, labelText = "Cash", Color3.fromRGB(118, 224, 36), "Golden Cash Chest!"
	end

	local m = Instance.new("Model"); m.Name = "ClientPickup_" .. kind; m.Parent = folder
	local parts: { { P: BasePart, Off: CFrame } } = {}
	local anchor: Part

	if kind == "Potion" then
		-- Detailed 3D Potion Flask: Glass belly + Glowing Inner Elixir + Slim Neck + Rim + Cork Stopper!
		anchor = addSubPart(m, { Name = "BellyGlass", Shape = Enum.PartType.Ball, Size = Vector3.new(2.2, 2.2, 2.2), Color = Color3.fromRGB(224, 246, 255), Material = Enum.Material.Glass, Transparency = 0.45 }, CFrame.new(0, 0, 0), parts)
		addSubPart(m, { Name = "LiquidCore", Shape = Enum.PartType.Ball, Size = Vector3.new(1.75, 1.75, 1.75), Color = col, Material = Enum.Material.Neon }, CFrame.new(0, -0.1, 0), parts)
		addSubPart(m, { Name = "FlaskNeck", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.1, 0.75, 0.75), Color = Color3.fromRGB(224, 246, 255), Material = Enum.Material.Glass, Transparency = 0.4 }, CFrame.new(0, 1.35, 0) * CFrame.Angles(0, 0, math.rad(90)), parts)
		addSubPart(m, { Name = "FlaskRim", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.24, 1.05, 1.05), Color = Color3.fromRGB(246, 204, 72), Material = Enum.Material.Metal }, CFrame.new(0, 1.85, 0) * CFrame.Angles(0, 0, math.rad(90)), parts)
		addSubPart(m, { Name = "Cork", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.55, 0.65, 0.65), Color = Color3.fromRGB(168, 122, 76), Material = Enum.Material.Wood }, CFrame.new(0, 2.15, 0) * CFrame.Angles(0, 0, math.rad(90)), parts)
	elseif kind == "Gem" then
		-- Detailed 3D Crystal Cluster: Main Tall Faceted Spire + 2 Angled Side Shards!
		anchor = addSubPart(m, { Name = "MainCrystal", Size = Vector3.new(1.3, 2.8, 1.3), Color = col, Material = Enum.Material.Neon }, CFrame.Angles(0, math.rad(45), 0), parts)
		addSubPart(m, { Name = "ShardL", Size = Vector3.new(0.85, 1.9, 0.85), Color = Color3.fromRGB(226, 122, 255), Material = Enum.Material.Glass, Transparency = 0.2 }, CFrame.new(-0.9, -0.3, 0.2) * CFrame.Angles(0, 0, math.rad(28)), parts)
		addSubPart(m, { Name = "ShardR", Size = Vector3.new(0.85, 1.7, 0.85), Color = Color3.fromRGB(142, 42, 224), Material = Enum.Material.Glass, Transparency = 0.2 }, CFrame.new(0.85, -0.35, -0.25) * CFrame.Angles(0, 0, math.rad(-26)), parts)
	else
		-- Detailed 3D Golden Cash Treasure Crate!
		anchor = addSubPart(m, { Name = "ChestBody", Size = Vector3.new(2.6, 1.5, 1.8), Color = Color3.fromRGB(122, 78, 44), Material = Enum.Material.Wood }, CFrame.new(0, 0, 0), parts)
		addSubPart(m, { Name = "ChestTrim", Size = Vector3.new(2.74, 0.28, 1.94), Color = Color3.fromRGB(246, 202, 54), Material = Enum.Material.Metal }, CFrame.new(0, 0.55, 0), parts)
		addSubPart(m, { Name = "CashStack", Size = Vector3.new(2.1, 0.65, 1.3), Color = col, Material = Enum.Material.Neon }, CFrame.new(0, 0.95, 0), parts)
	end

	-- Soft Sparkle Particles + Ground Glow Ring
	local em = Instance.new("ParticleEmitter")
	em.Color = ColorSequence.new(col); em.LightEmission = 0.9; em.Rate = 6; em.Lifetime = NumberRange.new(0.8, 1.4)
	em.Speed = NumberRange.new(1.0, 2.2); em.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.28), NumberSequenceKeypoint.new(1, 0) })
	em.Parent = anchor

	-- Full 3D Rising Gradient Aura Box under every collectible (matching Boss Desk & Tycoon Pad 3D Aura!)
	local auraW, auraH = 4.6, 3.2
	local auraBaseCF = CFrame.new(pos.X, 1.02, pos.Z)
	local borderT = 0.16
	for _, b in ipairs({
		{ Vector3.new(auraW + borderT, 0.1, borderT), CFrame.new(0, 0.02, -auraW / 2) },
		{ Vector3.new(auraW + borderT, 0.1, borderT), CFrame.new(0, 0.02,  auraW / 2) },
		{ Vector3.new(borderT, 0.1, auraW), CFrame.new(-auraW / 2, 0.02, 0) },
		{ Vector3.new(borderT, 0.1, auraW), CFrame.new( auraW / 2, 0.02, 0) },
	}) do
		local bp = Instance.new("Part")
		bp.Name = "AuraBorder"; bp.Anchored = true; bp.CanCollide = false; bp.Material = Enum.Material.Neon; bp.Color = col; bp.Transparency = 0.15
		bp.Size = b[1]; bp.CFrame = auraBaseCF * b[2]; bp.Parent = m
	end
	local function addAuraWall(sz: Vector3, cf: CFrame, faces: { Enum.NormalId })
		local w = Instance.new("Part")
		w.Name = "AuraWall"; w.Anchored = true; w.CanCollide = false; w.CastShadow = false; w.Transparency = 1
		w.Size = sz; w.CFrame = cf; w.Parent = m
		for _, face in ipairs(faces) do
			local sg = Instance.new("SurfaceGui")
			sg.Face = face; sg.LightInfluence = 0; sg.Brightness = 1.6; sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; sg.PixelsPerStud = 20; sg.Parent = w
			local fr = Instance.new("Frame"); fr.Size = UDim2.fromScale(1, 1); fr.BackgroundColor3 = col; fr.BorderSizePixel = 0; fr.Parent = sg
			local gr = Instance.new("UIGradient"); gr.Rotation = -90
			gr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.32), NumberSequenceKeypoint.new(0.45, 0.72), NumberSequenceKeypoint.new(1, 1) })
			gr.Parent = fr
		end
	end
	addAuraWall(Vector3.new(auraW, auraH, 0.06), auraBaseCF * CFrame.new(0, auraH / 2, -auraW / 2), { Enum.NormalId.Front, Enum.NormalId.Back })
	addAuraWall(Vector3.new(auraW, auraH, 0.06), auraBaseCF * CFrame.new(0, auraH / 2,  auraW / 2), { Enum.NormalId.Front, Enum.NormalId.Back })
	addAuraWall(Vector3.new(0.06, auraH, auraW), auraBaseCF * CFrame.new(-auraW / 2, auraH / 2, 0), { Enum.NormalId.Left, Enum.NormalId.Right })
	addAuraWall(Vector3.new(0.06, auraH, auraW), auraBaseCF * CFrame.new( auraW / 2, auraH / 2, 0), { Enum.NormalId.Left, Enum.NormalId.Right })

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, 160, 0, 34); bb.StudsOffset = Vector3.new(0, 3.2, 0); bb.MaxDistance = 135; bb.AlwaysOnTop = true; bb.Parent = anchor
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1); lbl.BackgroundColor3 = Color3.fromRGB(22, 30, 44); lbl.BackgroundTransparency = 0.22
	lbl.Font = Enum.Font.FredokaOne; lbl.Text = labelText; lbl.TextColor3 = col; lbl.TextSize = 15; lbl.Parent = bb
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = lbl

	-- Hidden despawn lifetime (65-95s) — vanishes automatically without showing any timer!
	table.insert(activePickups, { Model = m, Parts = parts, BasePos = pos, Kind = kind, Phase = math.random() * 6.28, ExpiresAt = os.clock() + math.random(65, 95), Busy = false })
end

-- Spawn ONLY 3 rare collectibles across the entire town at once!
for i = 1, 3 do
	local idx = math.random(1, #SPAWN_POINTS)
	spawnRare3DPickup(SPAWN_POINTS[idx] + Vector3.new(math.random(-12, 12), 0, math.random(-8, 8)))
end

local t = 0
RunService.RenderStepped:Connect(function(dt: number)
	t += dt
	local char = localPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local pPos = hrp and hrp.Position

	for i = #activePickups, 1, -1 do
		local item = activePickups[i]
		if not item.Model.Parent then table.remove(activePickups, i); continue end
		local bobY = math.sin(t * 2.5 + item.Phase) * 0.55
		local rootCF = CFrame.new(item.BasePos + Vector3.new(0, bobY, 0)) * CFrame.Angles(0, t * 1.4 + item.Phase, 0)
		for _, sub in ipairs(item.Parts) do
			if sub.P.Parent then sub.P.CFrame = rootCF * sub.Off end
		end
		-- Auto-despawn silently when hidden lifetime expires, then respawn elsewhere later
		if not item.Busy and os.clock() >= item.ExpiresAt then
			item.Busy = true
			item.Model:Destroy()
			table.remove(activePickups, i)
			task.delay(math.random(40, 65), function()
				local rp = SPAWN_POINTS[math.random(1, #SPAWN_POINTS)]
				spawnRare3DPickup(rp + Vector3.new(math.random(-14, 14), 0, math.random(-10, 10)))
			end)
			continue
		end
		if pPos and not item.Busy and (pPos - item.BasePos).Magnitude < 5.5 then
			item.Busy = true
			local kind = item.Kind
			item.Model:Destroy()
			table.remove(activePickups, i)
			ClaimWorldPickup:FireServer(kind)
			-- Rare respawn: 55 to 75 seconds later!
			task.delay(math.random(55, 75), function()
				local rp = SPAWN_POINTS[math.random(1, #SPAWN_POINTS)]
				spawnRare3DPickup(rp + Vector3.new(math.random(-14, 14), 0, math.random(-10, 10)))
			end)
		end
	end
end)
