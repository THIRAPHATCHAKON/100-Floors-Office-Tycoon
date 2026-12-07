--!strict
local Players = game:GetService("Players")
local PlotService = {}
export type PlotConfig = { Index: number, Center: Vector3, Side: "North" | "South", FacingYaw: number }
PlotService.PLOT_WIDTH = 156
PlotService.PLOT_DEPTH = 129
PlotService.Plots = {
	[1] = { Index = 1, Center = Vector3.new(-980, 0, -104), Side = "North", FacingYaw = 0 },
	[2] = { Index = 2, Center = Vector3.new(-370, 0,  104), Side = "South", FacingYaw = 180 },
	[3] = { Index = 3, Center = Vector3.new( 110, 0, -104), Side = "North", FacingYaw = 0 },
	[4] = { Index = 4, Center = Vector3.new( -56, 0, -340), Side = "North", FacingYaw = -90 },
	[5] = { Index = 5, Center = Vector3.new(-600, 0, -476), Side = "North", FacingYaw = 180 },
	[6] = { Index = 6, Center = Vector3.new( 276, 0,  310), Side = "South", FacingYaw = 90 },
	[7] = { Index = 7, Center = Vector3.new( 760, 0,  436), Side = "South", FacingYaw = 0 },
	[8] = { Index = 8, Center = Vector3.new( 964, 0, -340), Side = "North", FacingYaw = -90 },
}
local plotOwners: { [number]: Player? } = {}
local playerPlots: { [Player]: number } = {}

local function updateOwnerSign(plotIndex: number, owner: Player?)
	local mapFolder = workspace:FindFirstChild("SuburbanMap")
	local plotsFolder = mapFolder and mapFolder:FindFirstChild("Plots")
	local plotModel = plotsFolder and plotsFolder:FindFirstChild("Plot_" .. tostring(plotIndex))
	local signPart = plotModel and plotModel:FindFirstChild("OwnerSign")
	local sGui = signPart and signPart:FindFirstChildOfClass("SurfaceGui")
	if not sGui then return end

	local lbl = sGui:FindFirstChildOfClass("TextLabel")
	local avatarImg = sGui:FindFirstChild("OwnerAvatar") :: ImageLabel?
	if not avatarImg then
		local img = Instance.new("ImageLabel")
		img.Name = "OwnerAvatar"
		img.BackgroundColor3 = Color3.fromRGB(44, 52, 72)
		img.BorderSizePixel = 0
		img.Size = UDim2.new(0.28, 0, 0.78, 0)
		img.Position = UDim2.new(0.04, 0, 0.11, 0)
		img.ScaleType = Enum.ScaleType.Fit
		img.Visible = false
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = img
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(110, 240, 150)
		stroke.Thickness = 3
		stroke.Parent = img
		local ar = Instance.new("UIAspectRatioConstraint"); ar.AspectRatio = 1; ar.Parent = img
		img.Parent = sGui
		avatarImg = img
	end

	if owner then
		if lbl then
			lbl.Size = UDim2.new(0.64, 0, 0.84, 0)
			lbl.Position = UDim2.new(0.34, 0, 0.08, 0)
			lbl.Text = string.format("PLOT %d\n%s", plotIndex, owner.DisplayName)
			lbl.TextColor3 = Color3.fromRGB(110, 240, 150)
		end
		if avatarImg then
			avatarImg.Visible = true
			task.spawn(function()
				local ok, content = pcall(function()
					return Players:GetUserThumbnailAsync(owner.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size180x180)
				end)
				if ok and content and avatarImg and avatarImg.Parent then
					avatarImg.Image = content
				end
			end)
		end
	else
		if lbl then
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.Position = UDim2.fromScale(0, 0)
			lbl.Text = string.format("PLOT %d\n[AVAILABLE]", plotIndex)
			lbl.TextColor3 = Color3.fromRGB(255, 224, 130)
		end
		if avatarImg then
			avatarImg.Visible = false
			avatarImg.Image = ""
		end
	end
end

function PlotService.AssignPlot(player: Player): PlotConfig?
	if playerPlots[player] then return PlotService.Plots[playerPlots[player]] end
	for i = 1, #PlotService.Plots do
		if plotOwners[i] == nil then
			plotOwners[i] = player
			playerPlots[player] = i
			updateOwnerSign(i, player)
			return PlotService.Plots[i]
		end
	end
	return nil
end

function PlotService.GetPlayerPlot(player: Player): PlotConfig?
	local idx = playerPlots[player]
	return if idx then PlotService.Plots[idx] else nil
end

function PlotService.ReleasePlot(player: Player)
	local idx = playerPlots[player]
	if idx then
		plotOwners[idx] = nil
		playerPlots[player] = nil
		updateOwnerSign(idx, nil)
	end
end

function PlotService.GetBuildingCFrame(plotIndex: number): CFrame
	local cfg = PlotService.Plots[plotIndex]
	assert(cfg, "[PlotService] Invalid plotIndex: " .. tostring(plotIndex))
	local pCF = CFrame.new(cfg.Center) * CFrame.Angles(0, math.rad(cfg.FacingYaw), 0)
	return pCF * CFrame.new(0, 0, -14)
end

function PlotService.GetSpawnCFrame(plotIndex: number): CFrame
	local cfg = PlotService.Plots[plotIndex]
	assert(cfg, "[PlotService] Invalid plotIndex: " .. tostring(plotIndex))
	local pCF = CFrame.new(cfg.Center) * CFrame.Angles(0, math.rad(cfg.FacingYaw), 0)
	local spawnPos = (pCF * CFrame.new(0, 4, PlotService.PLOT_DEPTH / 2 - 4)).Position
	local lookTarget = (pCF * CFrame.new(0, 4, 0)).Position
	return CFrame.lookAt(spawnPos, lookTarget)
end

return PlotService
