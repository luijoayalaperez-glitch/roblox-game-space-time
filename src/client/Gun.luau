--!strict
-- Your gun: click to shoot, R to reload. In first person you see your
-- animal's paws (wing tips for a duck) holding a chunky pistol.
-- Shots feel instant here; the server re-checks them and deals the damage.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Animals = require(ReplicatedStorage.Shared.Animals)
local Config = require(ReplicatedStorage.Shared.Config)
local CameraFeel = require(script.Parent.CameraFeel)
local Movement = require(script.Parent.Movement)

local G = Config.Gun
local player = Players.LocalPlayer

local Gun = {}

Gun.state = {
	ammo = G.Magazine,
	reloading = false,
}

local lastShot = -math.huge
local triggerHeld = false
local recoil = 0 -- 0..1, kicks the viewmodel back
local focusedAt = os.clock() -- when the game window last got focus

-- Clicking into the window to focus it, or clicking while the mouse isn't
-- locked to the crosshair yet, shouldn't fire or reload.
local function inputAllowed(): boolean
	if os.clock() - focusedAt < 0.5 then
		return false
	end
	return UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
end
local bobTime = 0

local viewmodel: Model? = nil
local muzzle: BasePart? = nil
local flash: BasePart? = nil
local ammoLabel: TextLabel? = nil
local hitMarker: Frame? = nil

local SHOT_SOUND = "rbxasset://sounds/paintball.wav"
local RELOAD_SOUND = "rbxasset://sounds/clickfast.wav"
local HIT_SOUND = "rbxasset://sounds/electronicpingshort.wav"

local function playLocal(id: string, speed: number, volume: number)
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.PlaybackSpeed = speed
	sound.Volume = volume
	sound.Parent = SoundService
	sound:Play()
	task.delay(2, function()
		sound:Destroy()
	end)
end

local function part(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

-- The paws and pistol, built around the origin. Moved in front of the camera every frame.
local function buildViewmodel(): Model
	local model = Instance.new("Model")
	model.Name = "Viewmodel"
	local kind = Config.PlayerAnimal
	local paw = Animals.PawColor[kind] or Animals.PawColor.Duck
	local gunColor = Color3.fromRGB(34, 36, 42)

	part(model, "Slide", Vector3.new(0.32, 0.32, 1.5), CFrame.new(0, 0.18, -0.45), gunColor, Enum.Material.Metal)
	part(model, "Grip", Vector3.new(0.28, 0.65, 0.38), CFrame.new(0, -0.22, 0.1) * CFrame.Angles(math.rad(-12), 0, 0), gunColor)
	part(model, "Sight", Vector3.new(0.08, 0.08, 0.1), CFrame.new(0, 0.38, -1.1), Color3.fromRGB(255, 196, 64), Enum.Material.Neon)
	muzzle = part(model, "Muzzle", Vector3.new(0.1, 0.1, 0.1), CFrame.new(0, 0.18, -1.25), gunColor)
	local f = part(model, "Flash", Vector3.new(0.45, 0.45, 0.6), CFrame.new(0, 0.18, -1.55), Color3.fromRGB(255, 220, 120), Enum.Material.Neon)
	f.Transparency = 1
	flash = f

	-- Right paw on the grip, left paw cupping it. A duck gets flat wing tips.
	local pawSize = if kind == "Duck" then Vector3.new(0.5, 0.32, 0.9) else Vector3.new(0.5, 0.5, 0.6)
	part(model, "RightPaw", pawSize, CFrame.new(0.12, -0.25, 0.25), paw)
	part(model, "LeftPaw", pawSize, CFrame.new(-0.25, -0.2, 0.05) * CFrame.Angles(0, math.rad(25), 0), paw)
	-- Navy sleeves so it reads as a cop uniform.
	local navy = Color3.fromRGB(30, 36, 54)
	part(model, "RightSleeve", Vector3.new(0.55, 0.55, 1.4), CFrame.new(0.3, -0.45, 1.05) * CFrame.Angles(math.rad(10), math.rad(-8), 0), navy)
	part(model, "LeftSleeve", Vector3.new(0.55, 0.55, 1.4), CFrame.new(-0.6, -0.4, 0.8) * CFrame.Angles(math.rad(10), math.rad(30), 0), navy)

	model.WorldPivot = CFrame.identity
	return model
end

local function tracer(from: Vector3, to: Vector3)
	local length = (to - from).Magnitude
	if length < 0.5 then
		return
	end
	local beam = part(
		Workspace,
		"Tracer",
		Vector3.new(0.08, 0.08, length),
		CFrame.lookAt(from, to) * CFrame.new(0, 0, -length / 2),
		Color3.fromRGB(255, 230, 150),
		Enum.Material.Neon
	)
	beam.Transparency = 0.3
	task.delay(0.05, function()
		beam:Destroy()
	end)
end

local function spark(at: Vector3)
	local s = part(Workspace, "Spark", Vector3.new(0.35, 0.35, 0.35), CFrame.new(at), Color3.fromRGB(255, 200, 90), Enum.Material.Neon)
	task.delay(0.08, function()
		s:Destroy()
	end)
end

local function updateAmmo()
	if ammoLabel then
		ammoLabel.Text = if Gun.state.reloading then "RELOADING..." else string.format("%d / %d", Gun.state.ammo, G.Magazine)
		ammoLabel.TextColor3 = if Gun.state.ammo == 0 or Gun.state.reloading
			then Color3.fromRGB(255, 120, 90)
			else Color3.fromRGB(235, 235, 235)
	end
end

local function reload()
	if Gun.state.reloading or Gun.state.ammo == G.Magazine then
		return
	end
	Gun.state.reloading = true
	updateAmmo()
	playLocal(RELOAD_SOUND, 0.8, 0.6)
	task.delay(G.ReloadTime, function()
		Gun.state.ammo = G.Magazine
		Gun.state.reloading = false
		playLocal(RELOAD_SOUND, 1.1, 0.6)
		updateAmmo()
	end)
end

local function alive(): boolean
	local humanoid = Movement.state.humanoid
	return humanoid ~= nil and humanoid.Health > 0
end

local function shoot()
	if Gun.state.reloading or not alive() then
		return
	end
	if Gun.state.ammo <= 0 then
		reload()
		return
	end
	local now = os.clock()
	if now - lastShot < G.FireInterval then
		return
	end
	lastShot = now
	Gun.state.ammo -= 1
	updateAmmo()

	local camera = Workspace.CurrentCamera
	local origin = camera.CFrame.Position
	local direction = camera.CFrame.LookVector

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = {}
	if player.Character then
		table.insert(exclude, player.Character)
	end
	if viewmodel then
		table.insert(exclude, viewmodel)
	end
	params.FilterDescendantsInstances = exclude
	local result = Workspace:Raycast(origin, direction * G.Range, params)
	local hitPoint = if result then result.Position else origin + direction * G.Range

	-- Feel it now.
	recoil = 1
	CameraFeel.punch(-2.2, (math.random() - 0.5) * 1.5)
	playLocal(SHOT_SOUND, 1 + (math.random() - 0.5) * 0.1, 0.9)
	if flash then
		flash.Transparency = 0
		task.delay(0.04, function()
			if flash then
				flash.Transparency = 1
			end
		end)
	end
	if muzzle then
		tracer(muzzle.Position, hitPoint)
	end
	if result then
		spark(hitPoint)
	end

	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local remote = remotes and remotes:FindFirstChild("Shoot")
	if remote and remote:IsA("RemoteEvent") then
		remote:FireServer(origin, direction)
	end

	if Gun.state.ammo == 0 then
		task.delay(0.25, reload)
	end
end

local function showHit(killed: boolean, headshot: boolean)
	playLocal(HIT_SOUND, if killed then 0.8 else 1.4, 0.5)
	local marker = hitMarker
	if not marker then
		return
	end
	local color = if killed then Color3.fromRGB(255, 80, 70) else Color3.new(1, 1, 1)
	for _, line in marker:GetChildren() do
		if line:IsA("Frame") then
			line.BackgroundColor3 = color
		end
	end
	marker.Size = if headshot then UDim2.fromOffset(30, 30) else UDim2.fromOffset(22, 22)
	marker.Visible = true
	task.delay(0.12, function()
		marker.Visible = false
	end)
end

local function buildHud()
	local gui = Instance.new("ScreenGui")
	gui.Name = "FloorbreakGun"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Parent = player:WaitForChild("PlayerGui")

	local label = Instance.new("TextLabel")
	label.Name = "Ammo"
	label.AnchorPoint = Vector2.new(1, 1)
	label.Position = UDim2.new(1, -24, 1, -22)
	label.Size = UDim2.fromOffset(200, 36)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextSize = 30
	label.TextXAlignment = Enum.TextXAlignment.Right
	label.Parent = gui
	ammoLabel = label

	-- An X that flashes on the crosshair when a shot lands.
	local marker = Instance.new("Frame")
	marker.Name = "HitMarker"
	marker.AnchorPoint = Vector2.new(0.5, 0.5)
	marker.Position = UDim2.fromScale(0.5, 0.5)
	marker.Size = UDim2.fromOffset(22, 22)
	marker.BackgroundTransparency = 1
	marker.Visible = false
	marker.Parent = gui
	for _, angle in { 45, -45 } do
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Position = UDim2.fromScale(0.5, 0.5)
		line.Size = UDim2.new(1, 0, 0, 2)
		line.Rotation = angle
		line.BorderSizePixel = 0
		line.Parent = marker
	end
	hitMarker = marker
	updateAmmo()
end

function Gun.start()
	buildHud()

	local model = buildViewmodel()
	viewmodel = model
	model.Parent = Workspace.CurrentCamera

	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then
			return
		end
		if not inputAllowed() then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			triggerHeld = true
			shoot()
		elseif input.KeyCode == G.ReloadKey then
			reload()
		end
	end)
	UserInputService.WindowFocused:Connect(function()
		focusedAt = os.clock()
		triggerHeld = false
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		triggerHeld = false
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			triggerHeld = false
		end
	end)

	player.CharacterAdded:Connect(function()
		Gun.state.ammo = G.Magazine
		Gun.state.reloading = false
		updateAmmo()
	end)

	RunService.RenderStepped:Connect(function(dt)
		local camera = Workspace.CurrentCamera
		if model.Parent ~= camera then
			model.Parent = camera
		end
		-- Hold the trigger for semi-auto fire at the gun's pace.
		-- Ask the mouse itself rather than trusting our own flag: if the
		-- button-up event ever goes missing (focus changes, tools that send
		-- clicks), the gun must not keep firing on its own.
		if triggerHeld and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
			triggerHeld = false
		end
		if triggerHeld and inputAllowed() then
			shoot()
		end

		recoil = math.max(0, recoil - dt * 9)
		local speed = Movement.state.horizontalSpeed
		bobTime += dt * (1 + speed / 6)
		local bob = math.min(speed / 22, 1)
		local reloadDip = if Gun.state.reloading then 0.5 else 0

		local offset = CFrame.new(
			1.0 + math.sin(bobTime * 4.5) * 0.04 * bob,
			-1.05 - math.abs(math.cos(bobTime * 4.5)) * 0.05 * bob - reloadDip,
			-2.7 + recoil * 0.25
		) * CFrame.Angles(math.rad(recoil * 7 + reloadDip * 40), 0, 0)

		model:PivotTo(camera.CFrame * offset)
		-- Never let your own animal costume block the first-person view.
		local costume = player.Character and player.Character:FindFirstChild("Costume")
		if costume then
			for _, p in costume:GetChildren() do
				if p:IsA("BasePart") then
					p.LocalTransparencyModifier = 1
				end
			end
		end
		local visible = alive()
		for _, p in model:GetChildren() do
			if p:IsA("BasePart") and p.Name ~= "Flash" then
				p.LocalTransparencyModifier = if visible then 0 else 1
			end
		end
	end)

	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local hit = remotes:WaitForChild("ShotHit") :: RemoteEvent
	hit.OnClientEvent:Connect(showHit)
end

return Gun
