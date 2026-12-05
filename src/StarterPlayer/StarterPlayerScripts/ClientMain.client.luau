--!strict
--[[
	ClientMain.client.lua
	Main client controller for Rolling Simulator (Phase 1: Core Foundation).
	Handles HUD binding, state sync from server, button feedback, and toast notifications.
	Location: StarterPlayer/StarterPlayerScripts/ClientMain
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local GameConfig = require(Shared:WaitForChild("GameConfig"))
local SyncPlayerData = Remotes:WaitForChild("SyncPlayerData") :: RemoteEvent
local RequestDataSync = Remotes:WaitForChild("RequestDataSync") :: RemoteEvent
local CurrencyUpdated = Remotes:WaitForChild("CurrencyUpdated") :: RemoteEvent
local NotifyPlayer = Remotes:WaitForChild("NotifyPlayer") :: RemoteEvent

local hud = playerGui:WaitForChild("RollingSimulatorHUD") :: ScreenGui
local topBar = hud:WaitForChild("TopBar") :: Frame
local cashLabel = (topBar:WaitForChild("CashPill"):WaitForChild("ValueLabel")) :: TextLabel
local incomeLabel = (topBar:WaitForChild("IncomePill"):WaitForChild("ValueLabel")) :: TextLabel
local progressLabel = (topBar:WaitForChild("ProgressPill"):WaitForChild("ValueLabel")) :: TextLabel
local toastBanner = hud:WaitForChild("ToastBanner") :: Frame
local toastMessage = toastBanner:WaitForChild("Message") :: TextLabel
local rollButton = hud:WaitForChild("RollButton") :: TextButton
local sideNav = hud:WaitForChild("SideNav") :: Frame

local toastToken = 0

local function showToast(message: string, kind: string?)
	toastToken += 1
	local currentToken = toastToken

	local stroke = toastBanner:FindFirstChildOfClass("UIStroke")
	if stroke then
		if kind == "Success" then
			stroke.Color = Color3.fromRGB(92, 232, 138)
		elseif kind == "Error" then
			stroke.Color = Color3.fromRGB(255, 92, 108)
		else
			stroke.Color = Color3.fromRGB(92, 200, 255)
		end
	end

	toastMessage.Text = message
	toastBanner.Visible = true
	toastBanner.Position = UDim2.new(0.5, 0, 0, -60)

	TweenService:Create(
		toastBanner,
		TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0.5, 0, 0, 76) }
	):Play()

	task.delay(3, function()
		if currentToken ~= toastToken then
			return
		end
		local outTween = TweenService:Create(
			toastBanner,
			TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Position = UDim2.new(0.5, 0, 0, -60) }
		)
		outTween:Play()
		outTween.Completed:Once(function()
			if currentToken == toastToken then
				toastBanner.Visible = false
			end
		end)
	end)
end

local function updateCurrencyUI(data: any)
	if typeof(data) ~= "table" then
		return
	end
	if data.Cash ~= nil then
		cashLabel.Text = GameConfig.FormatCash(data.Cash)
	end
	if data.IncomePerSecond ~= nil then
		incomeLabel.Text = "+" .. GameConfig.FormatCash(data.IncomePerSecond) .. "/s"
	end
	if data.Level ~= nil or data.Rebirths ~= nil then
		local lv = data.Level or 1
		local rb = data.Rebirths or 0
		progressLabel.Text = string.format("Lv. %d | %d Rebirths", lv, rb)
	end
end

local function bindButtonAnimation(button: TextButton, onClick: () -> ())
	local baseSize = button.Size
	button.MouseButton1Down:Connect(function()
		TweenService:Create(
			button,
			TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = UDim2.new(baseSize.X.Scale, baseSize.X.Offset * 0.94, baseSize.Y.Scale, baseSize.Y.Offset * 0.94) }
		):Play()
	end)
	button.MouseButton1Up:Connect(function()
		TweenService:Create(
			button,
			TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Size = baseSize }
		):Play()
	end)
	button.MouseLeave:Connect(function()
		TweenService:Create(
			button,
			TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = baseSize }
		):Play()
	end)
	button.Activated:Connect(onClick)
end

-- Phase 1 button bindings (will open full menus in Phases 2-4)
bindButtonAnimation(rollButton, function()
	showToast("Employee Rolling unlocks in Phase 2!", "Info")
end)

local navMessages = {
	EmployeesBtn = "Employee Inventory unlocks in Phase 2!",
	BuildingBtn = "Building & Floors unlock in Phase 3!",
	UpgradesBtn = "Upgrades unlock in Phase 4!",
	RebirthBtn = "Rebirth System unlocks in Phase 4!",
	SettingsBtn = "Settings menu ready for Phase 5!",
}

for btnName, msg in pairs(navMessages) do
	local btn = sideNav:FindFirstChild(btnName)
	if btn and btn:IsA("TextButton") then
		bindButtonAnimation(btn, function()
			showToast(msg, "Info")
		end)
	end
end

-- RemoteEvent listeners
SyncPlayerData.OnClientEvent:Connect(function(profile)
	updateCurrencyUI(profile)
end)

CurrencyUpdated.OnClientEvent:Connect(function(payload)
	updateCurrencyUI(payload)
end)

NotifyPlayer.OnClientEvent:Connect(function(message, kind)
	showToast(tostring(message), kind)
end)

-- Request initial snapshot from server
RequestDataSync:FireServer()
print("[RollingSimulator] ClientMain Phase 1 initialized.")
