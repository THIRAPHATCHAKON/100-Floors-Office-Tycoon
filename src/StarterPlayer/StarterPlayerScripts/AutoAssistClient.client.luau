--!strict
--[[
	AutoAssistClient.client.luau
	Compact bottom-right Auto-Build & Auto-Hire Best toggles (unlocked at Rebirth 8).
	Location: StarterPlayer/StarterPlayerScripts/AutoAssistClient
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local MIN_REBIRTHS = 8

local lp = Players.LocalPlayer
local playerGui = lp:WaitForChild("PlayerGui")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RequestAutoAction = Remotes:WaitForChild("RequestAutoAction") :: RemoteEvent
local SyncPlayerData = Remotes:WaitForChild("SyncPlayerData") :: RemoteEvent
local CurrencyUpdated = Remotes:WaitForChild("CurrencyUpdated") :: RemoteEvent

local hud = playerGui:WaitForChild("RollingSimulatorHUD") :: ScreenGui

local dock = Instance.new("Frame")
dock.Name = "AutoAssistDock"
dock.AnchorPoint = Vector2.new(1, 1)
dock.Position = UDim2.new(1, -16, 1, -18)
dock.Size = UDim2.fromOffset(172, 86)
dock.BackgroundTransparency = 1
dock.ZIndex = 12
dock.Parent = hud

local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Vertical
layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
layout.VerticalAlignment = Enum.VerticalAlignment.Bottom
layout.Padding = UDim.new(0, 8)
layout.Parent = dock

local currentRebirths = 0
local refreshers: { () -> () } = {}

local function makeToggle(name: string, label: string, onColor: Color3, onToggle: (boolean) -> ()): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Size = UDim2.fromOffset(168, 38)
	btn.BackgroundColor3 = Color3.fromRGB(46, 52, 66)
	btn.Font = Enum.Font.FredokaOne
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.TextSize = 14
	btn.AutoButtonColor = false
	btn.ZIndex = 13
	btn.Parent = dock
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 12); c.Parent = btn
	local s = Instance.new("UIStroke"); s.Color = Color3.fromRGB(22, 28, 40); s.Thickness = 2.5; s.Parent = btn

	local active = false
	local function refresh()
		if currentRebirths < MIN_REBIRTHS then
			if active then
				active = false
				onToggle(false)
			end
			btn.Text = string.format("LOCKED %s (Reb %d)", label, MIN_REBIRTHS)
			btn.BackgroundColor3 = Color3.fromRGB(46, 52, 66)
			btn.TextColor3 = Color3.fromRGB(185, 194, 210)
		else
			btn.Text = label .. (if active then ": ON" else ": OFF")
			btn.BackgroundColor3 = if active then onColor else Color3.fromRGB(54, 62, 78)
			btn.TextColor3 = Color3.fromRGB(255, 255, 255)
		end
	end
	table.insert(refreshers, refresh)
	refresh()

	btn.Activated:Connect(function()
		if currentRebirths < MIN_REBIRTHS then
			RequestAutoAction:FireServer("AutoBuild") -- triggers server toast
			return
		end
		active = not active
		refresh()
		if SoundService:GetAttribute("SfxEnabled") ~= false then
			local click = Instance.new("Sound")
			click.SoundId = "rbxassetid://9125402735"
			click.Volume = 0.3
			click.PlaybackSpeed = if active then 1.25 else 0.9
			click.Parent = SoundService
			click:Play()
			game:GetService("Debris"):AddItem(click, 1)
		end
		onToggle(active)
	end)
	return btn
end

local autoBuildOn = false
local autoHireOn = false

makeToggle("AutoBuildBtn", "AUTO BUILD", Color3.fromRGB(46, 196, 108), function(on)
	autoBuildOn = on
	if on then
		task.spawn(function()
			while autoBuildOn do
				RequestAutoAction:FireServer("AutoBuild")
				task.wait(1.1)
			end
		end)
	end
end)

makeToggle("AutoHireBtn", "AUTO HIRE", Color3.fromRGB(52, 152, 240), function(on)
	autoHireOn = on
	if on then
		task.spawn(function()
			while autoHireOn do
				RequestAutoAction:FireServer("AutoHireBest")
				task.wait(1.6)
			end
		end)
	end
end)

local function updateRebirths(data: any)
	if typeof(data) == "table" and typeof(data.Rebirths) == "number" then
		currentRebirths = data.Rebirths
		for _, fn in ipairs(refreshers) do fn() end
	end
end

SyncPlayerData.OnClientEvent:Connect(updateRebirths)
CurrencyUpdated.OnClientEvent:Connect(updateRebirths)
