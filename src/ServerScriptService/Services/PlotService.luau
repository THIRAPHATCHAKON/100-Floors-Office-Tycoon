--!strict
--[[
	PlotService.luau
	Server-authoritative plot ownership, boundary coordinates, and owner sign updates
	for the 8 symmetrical suburban plots (Plots 1-4 North, Plots 5-8 South).
	Location: ServerScriptService/Services/PlotService
]]

local PlotService = {}

export type PlotConfig = {
	Index: number,
	Center: Vector3,
	Side: "North" | "South",
	FacingYaw: number, -- 0 = faces +Z (South/road), 180 = faces -Z (North/road)
}

PlotService.PLOT_WIDTH = 64
PlotService.PLOT_DEPTH = 58

local PLOT_X_POSITIONS = { -165, -55, 55, 165 }
local NORTH_Z = -58
local SOUTH_Z = 58

PlotService.Plots = {} :: { [number]: PlotConfig }

-- Plots 1-4: North (Left) side of Central Road, facing South (+Z) toward road
for i = 1, 4 do
	PlotService.Plots[i] = {
		Index = i,
		Center = Vector3.new(PLOT_X_POSITIONS[i], 0, NORTH_Z),
		Side = "North",
		FacingYaw = 0,
	}
end

-- Plots 5-8: South (Right) side of Central Road, facing North (-Z) toward road
for i = 1, 4 do
	PlotService.Plots[i + 4] = {
		Index = i + 4,
		Center = Vector3.new(PLOT_X_POSITIONS[i], 0, SOUTH_Z),
		Side = "South",
		FacingYaw = 180,
	}
end

local plotOwners: { [number]: Player? } = {}
local playerPlots: { [Player]: number } = {}

local function updateOwnerSign(plotIndex: number, ownerName: string?)
	local mapFolder = workspace:FindFirstChild("SuburbanMap")
	if not mapFolder then
		return
	end
	local plotsFolder = mapFolder:FindFirstChild("Plots")
	if not plotsFolder then
		return
	end
	local plotModel = plotsFolder:FindFirstChild("Plot_" .. tostring(plotIndex))
	if not plotModel then
		return
	end
	local signPart = plotModel:FindFirstChild("OwnerSign")
	if not signPart then
		return
	end
	local sGui = signPart:FindFirstChildOfClass("SurfaceGui")
	local lbl = sGui and sGui:FindFirstChildOfClass("TextLabel")
	if lbl then
		if ownerName then
			lbl.Text = string.format("PLOT %d\n%s's Office", plotIndex, ownerName)
			lbl.TextColor3 = Color3.fromRGB(110, 240, 150)
		else
			lbl.Text = string.format("PLOT %d\n[AVAILABLE]", plotIndex)
			lbl.TextColor3 = Color3.fromRGB(255, 224, 130)
		end
	end
end

function PlotService.AssignPlot(player: Player): PlotConfig?
	if playerPlots[player] then
		return PlotService.Plots[playerPlots[player]]
	end

	for i = 1, #PlotService.Plots do
		if plotOwners[i] == nil then
			plotOwners[i] = player
			playerPlots[player] = i
			updateOwnerSign(i, player.DisplayName)
			return PlotService.Plots[i]
		end
	end

	warn("[PlotService] No free plots available for " .. player.Name)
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
	-- Slightly recessed from the entrance gate so there is a front yard
	local zOffset = if cfg.Side == "North" then -4 else 4
	local pos = cfg.Center + Vector3.new(0, 0, zOffset)
	return CFrame.new(pos) * CFrame.Angles(0, math.rad(cfg.FacingYaw), 0)
end

return PlotService
