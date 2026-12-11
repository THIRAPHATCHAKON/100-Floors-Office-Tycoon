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
		row.BackgroundColor3 = if rank == 1 then Color3.fromRGB(56, 48, 24) elseif rank == 2 then Color3.fromRGB(38, 46, 62) elseif rank == 3 then Color3.fromRGB(52, 36, 26) else Color3.fromRGB(26, 34, 52)
		row.Parent = listFrame
		local rc = Instance.new("UICorner"); rc.CornerRadius = UDim.new(0, 10); rc.Parent = row
		local strokeCol = if rank == 1 then Color3.fromRGB(255, 208, 64) elseif rank == 2 then Color3.fromRGB(190, 208, 232) elseif rank == 3 then Color3.fromRGB(218, 138, 76) else Color3.fromRGB(58, 72, 98)
		local rs = Instance.new("UIStroke"); rs.Color = strokeCol; rs.Thickness = if rank <= 3 then 2.5 else 1.5; rs.Parent = row

		local rLbl = Instance.new("TextLabel")
		rLbl.Size = UDim2.new(0, 56, 1, 0); rLbl.Position = UDim2.new(0, 6, 0, 0); rLbl.BackgroundTransparency = 1
		rLbl.Font = Enum.Font.FredokaOne; rLbl.Text = "#" .. tostring(rank); rLbl.TextColor3 = if rank <= 3 then strokeCol else accent; rLbl.TextSize = 24; rLbl.Parent = row

		local nLbl = Instance.new("TextLabel")
		nLbl.Size = UDim2.new(0.50, 0, 1, 0); nLbl.Position = UDim2.new(0, 66, 0, 0); nLbl.BackgroundTransparency = 1
		nLbl.Font = Enum.Font.GothamBold; nLbl.TextXAlignment = Enum.TextXAlignment.Left; nLbl.Text = e.Name; nLbl.TextColor3 = Color3.fromRGB(242, 246, 255); nLbl.TextSize = 20; nLbl.TextTruncate = Enum.TextTruncate.AtEnd; nLbl.Parent = row

		local vLbl = Instance.new("TextLabel")
		vLbl.Size = UDim2.new(0.36, 0, 1, 0); vLbl.Position = UDim2.new(0.61, 0, 0, 0); vLbl.TextScaled = true; vLbl.BackgroundTransparency = 1
		vLbl.Font = Enum.Font.FredokaOne; vLbl.TextXAlignment = Enum.TextXAlignment.Right; vLbl.Text = e.ValueText; vLbl.TextColor3 = if rank == 1 then Color3.fromRGB(255, 224, 92) else accent; vLbl.TextSize = 21; vLbl.Parent = row
	end
end

function LeaderboardService.RefreshAll()
	-- Gather live server player stats (works in Studio + live games!)
	local liveCash, liveReb, liveGems = {}, {}, {}
	for _, p in ipairs(Players:GetPlayers()) do
		local prof = DataManager.GetProfile(p)
		if prof then
			local cashVal = tonumber(prof.Cash) or 0
			local rebVal = tonumber(prof.Rebirths) or 0
			local gemVal = tonumber(prof.Gems) or 0
			table.insert(liveCash, { Name = p.Name, Val = cashVal, ValueText = GameConfig.FormatCash(cashVal) })
			table.insert(liveReb, { Name = p.Name, Val = rebVal, ValueText = tostring(rebVal) .. " Reb" })
			table.insert(liveGems, { Name = p.Name, Val = gemVal, ValueText = GameConfig.FormatNumber(gemVal) .. " Gems" })

			-- Best-effort OrderedDataStore update (safe pcall when Studio API is off)
			pcall(function()
				DataStoreService:GetOrderedDataStore("TopRebirths_v1"):SetAsync(tostring(p.UserId), rebVal)
				DataStoreService:GetOrderedDataStore("TopGems_v1"):SetAsync(tostring(p.UserId), gemVal)
			end)
		end
	end
	table.sort(liveCash, function(a, b) return a.Val > b.Val end)
	table.sort(liveReb, function(a, b) return a.Val > b.Val end)
	table.sort(liveGems, function(a, b) return a.Val > b.Val end)

	local cashList = getBoardGui("Board_TopCash")
	if cashList then renderRows(cashList, liveCash, Color3.fromRGB(72, 232, 126)) end
	local rebList = getBoardGui("Board_TopFloors")
	if rebList then renderRows(rebList, liveReb, Color3.fromRGB(88, 196, 255)) end
	local gemList = getBoardGui("Board_TopRebirths")
	if gemList then renderRows(gemList, liveGems, Color3.fromRGB(216, 124, 255)) end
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
