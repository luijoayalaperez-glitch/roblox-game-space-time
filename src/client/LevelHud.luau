--!strict
-- Tower HUD: floor number, rooms cleared, goats left, health, floor timer,
-- banners, the fade between floors, and the results screen at the top.
-- It reads the attributes and events that server/Levels.luau sends.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)

local L = Config.Levels

local LevelHud = {}

local AMBER = Color3.fromRGB(255, 196, 64)
local GREEN = Color3.fromRGB(80, 230, 120)
local WHITE = Color3.fromRGB(235, 235, 235)

local function label(parent: Instance, name: string, props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.TextColor3 = WHITE
	l.Font = Enum.Font.GothamBold
	l.TextSize = 16
	l.TextXAlignment = Enum.TextXAlignment.Left
	for key, value in props do
		(l :: any)[key] = value
	end
	l.Parent = parent
	return l
end

local function formatTime(seconds: number): string
	seconds = math.max(0, seconds)
	local minutes = math.floor(seconds / 60)
	local rest = seconds - minutes * 60
	return string.format("%d:%04.1f", minutes, rest)
end

local function attr(name: string, default: any): any
	local value = ReplicatedStorage:GetAttribute(name)
	if value == nil then
		return default
	end
	return value
end

local function tween(instance: Instance, seconds: number, goal: { [string]: any }): Tween
	local t = TweenService:Create(instance, TweenInfo.new(seconds, Enum.EasingStyle.Quad), goal)
	t:Play()
	return t
end

function LevelHud.start()
	if L.Mode == "Sandbox" then
		return
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "FloorbreakTower"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- Top left: where you are and what's left.
	local panel = Instance.new("Frame")
	panel.Name = "FloorPanel"
	panel.Position = UDim2.fromOffset(18, 64)
	panel.Size = UDim2.fromOffset(260, 118)
	panel.BackgroundTransparency = 1
	panel.Parent = gui

	local floorLabel = label(panel, "Floor", {
		Size = UDim2.new(1, 0, 0, 30),
		Font = Enum.Font.GothamBlack,
		TextSize = 26,
	})
	local themeLabel = label(panel, "Theme", {
		Position = UDim2.fromOffset(0, 30),
		Size = UDim2.new(1, 0, 0, 16),
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextTransparency = 0.35,
	})
	local roomsLabel = label(panel, "Rooms", {
		Position = UDim2.fromOffset(0, 52),
		Size = UDim2.new(1, 0, 0, 20),
		TextSize = 17,
	})
	local enemiesLabel = label(panel, "Enemies", {
		Position = UDim2.fromOffset(0, 74),
		Size = UDim2.new(1, 0, 0, 20),
		TextSize = 17,
	})
	local goalLabel = label(panel, "Goal", {
		Position = UDim2.fromOffset(0, 96),
		Size = UDim2.new(1, 0, 0, 18),
		Font = Enum.Font.Gotham,
		TextSize = 14,
	})

	-- Top right: floor timer.
	local timerLabel = label(gui, "Timer", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -18, 0, 64),
		Size = UDim2.fromOffset(160, 30),
		Font = Enum.Font.GothamBlack,
		TextSize = 26,
		TextXAlignment = Enum.TextXAlignment.Right,
	})

	-- Middle of the screen: short banners.
	local banner = label(gui, "Banner", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.3),
		Size = UDim2.fromOffset(600, 40),
		Font = Enum.Font.GothamBlack,
		TextSize = 30,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	})
	local bannerId = 0
	local function showBanner(text: string, color: Color3, hold: number)
		bannerId += 1
		local id = bannerId
		banner.Text = text
		banner.TextColor3 = color
		banner.TextTransparency = 1
		banner.TextStrokeTransparency = 1
		tween(banner, 0.15, { TextTransparency = 0, TextStrokeTransparency = 0.6 })
		task.delay(hold, function()
			if id == bannerId then
				tween(banner, 0.5, { TextTransparency = 1, TextStrokeTransparency = 1 })
			end
		end)
	end

	-- Full screen black for floor changes, with the floor title on top.
	local fade = Instance.new("Frame")
	fade.Name = "Fade"
	fade.Size = UDim2.fromScale(1, 1)
	fade.BackgroundColor3 = Color3.new(0, 0, 0)
	fade.BackgroundTransparency = 1
	fade.BorderSizePixel = 0
	fade.ZIndex = 10
	fade.Parent = gui

	local title = label(gui, "Title", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(600, 70),
		Font = Enum.Font.GothamBlack,
		TextSize = 60,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTransparency = 1,
		ZIndex = 11,
	})
	local subtitle = label(gui, "Subtitle", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.45, 50),
		Size = UDim2.fromOffset(600, 24),
		Font = Enum.Font.Gotham,
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = AMBER,
		TextTransparency = 1,
		ZIndex = 11,
	})

	-- Results at the top of the tower.
	local results = label(gui, "Results", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(420, 360),
		BackgroundColor3 = Color3.fromRGB(12, 12, 15),
		BackgroundTransparency = 0.2,
		Font = Enum.Font.GothamBold,
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		Visible = false,
		ZIndex = 12,
	})
	local resultsCorner = Instance.new("UICorner")
	resultsCorner.CornerRadius = UDim.new(0, 8)
	resultsCorner.Parent = results

	local function refresh()
		local floorNumber = attr("Floor", 0)
		local count = attr("FloorCount", #L.Floors)
		floorLabel.Text = if floorNumber > 0 then string.format("FLOOR %d / %d", floorNumber, count) else ""
		themeLabel.Text = string.upper(attr("FloorTheme", ""))
		local roomsCleared, roomsTotal = attr("RoomsCleared", 0), attr("RoomsTotal", 0)
		roomsLabel.Text = string.format("ROOMS CLEARED  %d / %d", roomsCleared, roomsTotal)
		local goats = attr("EnemiesLeft", 0)
		enemiesLabel.Text = if goats > 0 then string.format("GOATS LEFT  %d", goats) else "NO GOATS LEFT"
		enemiesLabel.TextColor3 = if goats > 0 then Color3.fromRGB(255, 120, 90) else GREEN
		if attr("ExitOpen", false) then
			goalLabel.Text = "Floor clear: get to the stairs"
			goalLabel.TextColor3 = GREEN
			roomsLabel.TextColor3 = GREEN
		else
			goalLabel.Text = "Take down every goat, check every room"
			goalLabel.TextColor3 = AMBER
			roomsLabel.TextColor3 = WHITE
		end
	end
	for _, name in { "Floor", "FloorCount", "FloorTheme", "RoomsCleared", "RoomsTotal", "ExitOpen", "EnemiesLeft" } do
		ReplicatedStorage:GetAttributeChangedSignal(name):Connect(refresh)
	end
	refresh()

	-- Bottom left: health bar. Getting hit flashes the screen edges red.
	local healthBack = Instance.new("Frame")
	healthBack.Name = "Health"
	healthBack.AnchorPoint = Vector2.new(0.5, 1)
	healthBack.Position = UDim2.new(0.5, 0, 1, -26)
	healthBack.Size = UDim2.fromOffset(260, 14)
	healthBack.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
	healthBack.BackgroundTransparency = 0.3
	healthBack.BorderSizePixel = 0
	healthBack.Parent = gui
	local healthFill = Instance.new("Frame")
	healthFill.Size = UDim2.fromScale(1, 1)
	healthFill.BackgroundColor3 = GREEN
	healthFill.BorderSizePixel = 0
	healthFill.Parent = healthBack

	local hurt = Instance.new("Frame")
	hurt.Name = "Hurt"
	hurt.Size = UDim2.fromScale(1, 1)
	hurt.BackgroundTransparency = 1
	hurt.Parent = gui
	local hurtStroke = Instance.new("UIStroke")
	hurtStroke.Color = Color3.fromRGB(220, 30, 30)
	hurtStroke.Thickness = 60
	hurtStroke.Transparency = 1
	hurtStroke.Parent = hurt

	local function watchHealth(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if not humanoid or not humanoid:IsA("Humanoid") then
			return
		end
		local last = humanoid.Health
		local function update()
			local fraction = math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1)
			healthFill.Size = UDim2.fromScale(fraction, 1)
			healthFill.BackgroundColor3 = if fraction > 0.5
				then GREEN
				elseif fraction > 0.25 then AMBER
				else Color3.fromRGB(255, 80, 70)
			if humanoid.Health < last then
				hurtStroke.Transparency = 0.3
				tween(hurtStroke, 0.5, { Transparency = 1 })
			end
			last = humanoid.Health
		end
		humanoid.HealthChanged:Connect(update)
		update()
	end
	local localPlayer = Players.LocalPlayer
	localPlayer.CharacterAdded:Connect(watchHealth)
	if localPlayer.Character then
		task.spawn(watchHealth, localPlayer.Character)
	end

	RunService.RenderStepped:Connect(function()
		local startedAt = attr("FloorStartedAt", 0)
		if startedAt <= 0 then
			timerLabel.Text = ""
			return
		end
		local finishedAt = attr("FloorFinishedAt", 0)
		local now = if finishedAt > 0 then finishedAt else Workspace:GetServerTimeNow()
		timerLabel.Text = formatTime(now - startedAt)
	end)

	local function fadeOut()
		tween(fade, L.FadeTime, { BackgroundTransparency = 0 })
	end

	local function floorStart(floorNumber: number, count: number, theme: string)
		results.Visible = false
		fade.BackgroundTransparency = 0
		title.Text = if floorNumber == count then "TOP FLOOR" else "FLOOR " .. floorNumber
		subtitle.Text = string.upper(theme) .. "  ·  TAKE DOWN THE GOATS, THEN TAKE THE STAIRS"
		title.TextTransparency = 0
		subtitle.TextTransparency = 0
		tween(fade, L.FadeTime * 1.5, { BackgroundTransparency = 1 })
		task.delay(L.TitleHold, function()
			tween(title, 0.4, { TextTransparency = 1 })
			tween(subtitle, 0.4, { TextTransparency = 1 })
		end)
	end

	local function towerCleared(
		totalTime: number,
		floorTimes: { number },
		doorsKicked: number,
		kills: number,
		restarts: number
	)
		local lines = { "TOWER CLEARED", "" }
		for i, seconds in floorTimes do
			table.insert(lines, string.format("Floor %d     %s", i, formatTime(seconds)))
		end
		table.insert(lines, "")
		table.insert(lines, "Total time     " .. formatTime(totalTime))
		table.insert(lines, "Goats taken down     " .. kills)
		table.insert(lines, "Doors kicked     " .. doorsKicked)
		table.insert(lines, "Times you went down     " .. restarts)
		table.insert(lines, "")
		table.insert(lines, "A new tower starts in a moment...")
		results.Text = table.concat(lines, "\n")
		results.Visible = true
	end

	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local remote = remotes:WaitForChild("LevelEvent") :: RemoteEvent
	remote.OnClientEvent:Connect(function(kind: string, ...)
		if kind == "FadeOut" then
			fadeOut()
		elseif kind == "FloorStart" then
			floorStart(...)
		elseif kind == "RoomCleared" then
			local roomsCleared, roomsTotal = ...
			showBanner(string.format("ROOM CLEAR  %d / %d", roomsCleared, roomsTotal), WHITE, 1)
		elseif kind == "ExitOpen" then
			showBanner("FLOOR CLEAR: GET TO THE STAIRS", GREEN, 2.5)
		elseif kind == "Down" then
			showBanner("YOU'RE DOWN: RESTARTING THE FLOOR", Color3.fromRGB(255, 80, 70), Config.Player.RestartDelay)
		elseif kind == "TowerCleared" then
			towerCleared(...)
		end
	end)
end

return LevelHud
