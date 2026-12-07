--!strict
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Services = script.Parent
local DataManager = require(Services:WaitForChild("DataManager"))
local GameConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("GameConfig"))

local LeaderboardService = {}

local function getBoardGui(boardName: string): ScrollingFrame?
	local map = workspace:FindFirstChild("SuburbanMap")
	local env = map and map:FindFirstChild("Environment")
	local plaza = env and env:FindFirstChild("GlobalLeaderboards")
	local board = plaza and plaza:FindFirstChild(boardName)
	local sg = board and board:FindFirstChildWhichIsA("SurfaceGui", true)
	return sg and (sg:FindFirstChild("ListFrame") :: ScrollingFrame?)
end

local function renderRows(listFrame: ScrollingFrame, entries: { { Name: string, ValueText: string } }, accent: Color3)
	for _, c in ipairs(listFrame:GetChildren()) do
		if c:IsA("Frame") then c:Destroy() end
	end
	for rank, e in ipairs(entries) do
		if rank > 10 then break end
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -8, 0, 44)
		row.BackgroundColor3 = if rank == 1 then Color3.fromRGB(255, 242, 198) elseif rank == 2 then Color3.fromRGB(240, 242, 246) elseif rank == 3 then Color3.fromRGB(246, 228, 210) else Color3.fromRGB(252, 248, 240)
		row.Parent = listFrame
		local rc = Instance.new("UICorner"); rc.CornerRadius = UDim.new(0, 8); rc.Parent = row
		local rs = Instance.new("UIStroke"); rs.Color = Color3.fromRGB(74, 62, 50); rs.Thickness = 2; rs.Parent = row

		local rLbl = Instance.new("TextLabel")
		rLbl.Size = UDim2.new(0, 56, 1, 0); rLbl.Position = UDim2.new(0, 6, 0, 0); rLbl.BackgroundTransparency = 1
		rLbl.Font = Enum.Font.FredokaOne; rLbl.Text = "#" .. tostring(rank); rLbl.TextColor3 = accent; rLbl.TextSize = 24; rLbl.Parent = row

		local nLbl = Instance.new("TextLabel")
		nLbl.Size = UDim2.new(0.52, 0, 1, 0); nLbl.Position = UDim2.new(0, 66, 0, 0); nLbl.BackgroundTransparency = 1
		nLbl.Font = Enum.Font.GothamBold; nLbl.TextXAlignment = Enum.TextXAlignment.Left; nLbl.Text = e.Name; nLbl.TextColor3 = Color3.fromRGB(42, 34, 28); nLbl.TextSize = 20; nLbl.TextTruncate = Enum.TextTruncate.AtEnd; nLbl.Parent = row

		local vLbl = Instance.new("TextLabel")
		vLbl.Size = UDim2.new(0.36, 0, 1, 0); vLbl.Position = UDim2.new(0.60, 0, 0, 0); vLbl.TextScaled = true; vLbl.BackgroundTransparency = 1
		vLbl.Font = Enum.Font.FredokaOne; vLbl.TextXAlignment = Enum.TextXAlignment.Right; vLbl.Text = e.ValueText; vLbl.TextColor3 = accent; vLbl.TextSize = 21; vLbl.Parent = row
	end
end

function LeaderboardService.RefreshAll()
	-- Gather live server player stats (works in Studio + live games!)
	local liveCash, liveFloors, liveReb = {}, {}, {}
	for _, p in ipairs(Players:GetPlayers()) do
		local prof = DataManager.GetProfile(p)
		if prof then
			local cashVal = tonumber(prof.Cash) or 0
			local floorVal = (prof.Tycoon and prof.Tycoon.MaxFloor) or 1
			local rebVal = tonumber(prof.Rebirths) or 0
			table.insert(liveCash, { Name = p.Name, Val = cashVal, ValueText = GameConfig.FormatCash(cashVal) })
			table.insert(liveFloors, { Name = p.Name, Val = floorVal, ValueText = "Floor " .. tostring(floorVal) })
			table.insert(liveReb, { Name = p.Name, Val = rebVal, ValueText = tostring(rebVal) .. " Reb" })

			-- Best-effort OrderedDataStore update (safe pcall when Studio API is off)
			pcall(function()
				DataStoreService:GetOrderedDataStore("TopFloors_v1"):SetAsync(tostring(p.UserId), floorVal)
				DataStoreService:GetOrderedDataStore("TopRebirths_v1"):SetAsync(tostring(p.UserId), rebVal)
			end)
		end
	end
	table.sort(liveCash, function(a, b) return a.Val > b.Val end)
	table.sort(liveFloors, function(a, b) return a.Val > b.Val end)
	table.sort(liveReb, function(a, b) return a.Val > b.Val end)

	local cashList = getBoardGui("Board_TopCash")
	if cashList then renderRows(cashList, liveCash, Color3.fromRGB(28, 146, 74)) end
	local floorList = getBoardGui("Board_TopFloors")
	if floorList then renderRows(floorList, liveFloors, Color3.fromRGB(38, 122, 206)) end
	local rebList = getBoardGui("Board_TopRebirths")
	if rebList then renderRows(rebList, liveReb, Color3.fromRGB(168, 72, 224)) end
end

function LeaderboardService.Start()
	task.spawn(function()
		task.wait(3)
		while true do
			pcall(LeaderboardService.RefreshAll)
			task.wait(30)
		end
	end)
end

return LeaderboardService
