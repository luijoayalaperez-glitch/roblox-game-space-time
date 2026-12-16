-- Floorbreak SERVER. Put this in a Script named "Server" inside ServerScriptService.
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Config"))

-- ===== TimeScale =====
local TimeScale = (function()
	-- Shared game clock. The server sets the scale; everyone reads it.
	-- Roblox physics can't be slowed down, so anything that should feel slow
	-- motion (door debris, player speed, later enemies and bullets) multiplies
	-- its delta time by TimeScale.get().

	local ReplicatedStorage = game:GetService("ReplicatedStorage")

	local TimeScale = {}

	function TimeScale.get(): number
		local value = ReplicatedStorage:GetAttribute(Config.TimeScaleAttribute)
		if typeof(value) == "number" then
			return value
		end
		return 1
	end

	function TimeScale.changed(callback: (number) -> ()): RBXScriptConnection
		return ReplicatedStorage:GetAttributeChangedSignal(Config.TimeScaleAttribute):Connect(function()
			callback(TimeScale.get())
		end)
	end

	return TimeScale
end)()

-- ===== SlowMo =====
local SlowMo = (function()
	-- Owns the shared time scale. A breach calls SlowMo.trigger(); the scale drops,
	-- holds, then eases back to 1. Kicking again during slow motion restarts it.

	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")
	local SoundService = game:GetService("SoundService")

	local B = Config.Breach

	local SlowMo = {}

	local running: RBXScriptConnection? = nil

	local function setScale(value: number)
		ReplicatedStorage:SetAttribute(Config.TimeScaleAttribute, value)
	end

	function SlowMo.trigger()
		if running then
			running:Disconnect()
		end
		setScale(B.SlowMoScale)

		local elapsed = 0
		local connection: RBXScriptConnection
		connection = RunService.Heartbeat:Connect(function(dt)
			elapsed += dt -- real time, not scaled
			if elapsed < B.SlowMoHold then
				return
			end
			local t = math.clamp((elapsed - B.SlowMoHold) / B.SlowMoRampOut, 0, 1)
			local smooth = t * t * (3 - 2 * t)
			setScale(B.SlowMoScale + (1 - B.SlowMoScale) * smooth)
			if t >= 1 then
				connection:Disconnect()
				running = nil
			end
		end)
		running = connection
	end

	function SlowMo.start()
		setScale(1)
		-- Sounds in this group get pitched down by each client during slow motion.
		if not SoundService:FindFirstChild("World") then
			local group = Instance.new("SoundGroup")
			group.Name = "World"
			group.Parent = SoundService
		end
	end

	return SlowMo
end)()

-- ===== Doors =====
local Doors = (function()
	-- Server side of breaching: checks a kick is legit, sends the door flying,
	-- and starts slow motion.
	--
	-- A kickable door is a Model tagged "BreachDoor" whose PrimaryPart is the
	-- door panel. The door flight is moved by script (not Roblox physics) so it
	-- slows down with everything else during slow motion.

	local CollectionService = game:GetService("CollectionService")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")

	local B = Config.Breach

	local Doors = {}

	local IMPACT_SOUND = "rbxasset://sounds/collide.wav"

	-- Doors currently flying, so a reset can stop them mid-air.
	local flights: { [BasePart]: RBXScriptConnection } = {}

	local function playImpact(at: BasePart)
		local sound = Instance.new("Sound")
		sound.SoundId = IMPACT_SOUND
		sound.Volume = 1.2
		sound.PlaybackSpeed = 0.7
		sound.RollOffMaxDistance = 120
		local group = game:GetService("SoundService"):FindFirstChild("World")
		if group and group:IsA("SoundGroup") then
			sound.SoundGroup = group
		end
		sound.Parent = at
		sound:Play()
		sound.Ended:Once(function()
			sound:Destroy()
		end)
	end

	-- Fly the panel away from the kicker, tumbling forward, until it lands flat.
	local function launch(panel: BasePart, kickerPosition: Vector3)
		local start = panel.CFrame
		local normal = start.LookVector
		local toDoor = panel.Position - kickerPosition
		local side = if toDoor:Dot(normal) >= 0 then 1 else -1
		local direction = normal * side

		-- Yaw-only base rotation; we tip the panel around its own X axis.
		local base = start - start.Position
		local halfHeight = panel.Size.Y / 2
		local halfThick = panel.Size.Z / 2
		local floorY = panel.Position.Y - halfHeight

		local position = panel.Position
		local velocity = direction * B.DoorLaunchSpeed + Vector3.new(0, B.DoorLaunchUp, 0)
		local angle = 0

		panel.CanCollide = false
		panel.CanQuery = false

		local connection: RBXScriptConnection
		connection = RunService.Heartbeat:Connect(function(dt)
			local step = dt * TimeScale.get()
			velocity -= Vector3.new(0, B.Gravity * step, 0)
			-- Air drag so it doesn't sail across the whole room.
			velocity = Vector3.new(velocity.X * (1 - 2.2 * step), velocity.Y, velocity.Z * (1 - 2.2 * step))
			position += velocity * step
			angle = math.min(angle + B.DoorSpinSpeed * step, math.pi / 2)

			local rotation = CFrame.Angles(-side * angle, 0, 0)
			local lowest = position.Y - math.abs(math.cos(angle)) * halfHeight - math.abs(math.sin(angle)) * halfThick
			if lowest <= floorY and velocity.Y < 0 then
				-- Settle flat on the floor.
				rotation = CFrame.Angles(-side * math.pi / 2, 0, 0)
				position = Vector3.new(position.X, floorY + halfThick, position.Z)
				panel.CFrame = CFrame.new(position) * base * rotation
				panel.CanCollide = true
				connection:Disconnect()
				flights[panel] = nil
				playImpact(panel)
				return
			end
			panel.CFrame = CFrame.new(position) * base * rotation
		end)
		flights[panel] = connection
	end

	local function onKick(player: Player, door: unknown)
		if typeof(door) ~= "Instance" or not door:IsA("Model") then
			return
		end
		if not CollectionService:HasTag(door, Config.DoorTag) or door:GetAttribute("Open") then
			return
		end
		local panel = door.PrimaryPart
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not panel or not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
			return
		end

		-- Distance to the closest point on the panel, so wide doors work too.
		local localPoint = panel.CFrame:PointToObjectSpace(root.Position)
		local half = panel.Size / 2
		local clamped = Vector3.new(
			math.clamp(localPoint.X, -half.X, half.X),
			math.clamp(localPoint.Y, -half.Y, half.Y),
			math.clamp(localPoint.Z, -half.Z, half.Z)
		)
		local distance = (panel.CFrame:PointToWorldSpace(clamped) - root.Position).Magnitude
		if distance > B.Range + B.ServerRangeSlack then
			return
		end

		door:SetAttribute("Open", true)
		playImpact(panel)
		launch(panel, root.Position)
		SlowMo.trigger()
	end

	function Doors.start()
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		if not remotes then
			remotes = Instance.new("Folder")
			remotes.Name = "Remotes"
			remotes.Parent = ReplicatedStorage
		end
		local kickRemote = Instance.new("RemoteEvent")
		kickRemote.Name = "KickDoor"
		kickRemote.Parent = remotes

		kickRemote.OnServerEvent:Connect(onKick)
	end

	-- Put every kicked door back. Handy for testing (see the reset pad in the map).
	function Doors.resetAll()
		for _, door in CollectionService:GetTagged(Config.DoorTag) do
			if door:IsA("Model") and door.PrimaryPart then
				local original = door:GetAttribute("ClosedCFrame")
				if typeof(original) == "CFrame" then
					local flight = flights[door.PrimaryPart]
					if flight then
						flight:Disconnect()
						flights[door.PrimaryPart] = nil
					end
					door.PrimaryPart.CFrame = original
					door.PrimaryPart.CanCollide = true
					door.PrimaryPart.CanQuery = true
					door:SetAttribute("Open", false)
				end
			end
		end
	end

	return Doors
end)()

-- ===== TestMap =====
local TestMap = (function()
	-- Builds a grey-box test floor when the game starts: one long hallway with
	-- eight rooms off it, each behind a kickable door. It's a placeholder for the
	-- procedurally generated floors that come later.
	--
	-- Layout (top view, X runs left to right):
	--
	--   +-----+-----+-----+-----+
	--   |  R  |  R  |  R  |  R  |
	--   +--D--+--D--+--D--+--D--+
	--   S          hallway         (S = spawn, west end)
	--   +--D--+--D--+--D--+--D--+
	--   |  R  |  R  |  R  |  R  |
	--   +-----+-----+-----+-----+

	local CollectionService = game:GetService("CollectionService")
	local Lighting = game:GetService("Lighting")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Workspace = game:GetService("Workspace")

	local TestMap = {}

	local WALL_HEIGHT = 12
	local WALL_THICK = 1
	local HALL_HALF_WIDTH = 5 -- hallway walls at z = +/-5
	local ROOM_DEPTH = 22 -- outer room walls at z = +/-27
	local ROOM_WIDTH = 24
	local ROOM_COUNT = 4 -- per side
	local HALL_START_X = -12
	local HALL_END_X = ROOM_WIDTH * ROOM_COUNT + 12
	local DOOR_WIDTH = 5
	local DOOR_HEIGHT = 8

	local WALL_COLOR = Color3.fromRGB(150, 146, 136)
	local FLOOR_COLOR = Color3.fromRGB(62, 64, 68)
	local CEILING_COLOR = Color3.fromRGB(110, 108, 102)
	local DOOR_COLOR = Color3.fromRGB(52, 78, 82)
	local TRIM_COLOR = Color3.fromRGB(205, 200, 188)
	local CRATE_COLOR = Color3.fromRGB(120, 92, 60)

	local function block(
		parent: Instance,
		name: string,
		size: Vector3,
		cframe: CFrame,
		color: Color3,
		material: Enum.Material?
	): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.Size = size
		part.CFrame = cframe
		part.Color = color
		part.Material = material or Enum.Material.SmoothPlastic
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = parent
		return part
	end

	-- A wall along the X axis at depth z, from x0 to x1, with door gaps at the given centres.
	local function wallAlongX(parent: Instance, z: number, x0: number, x1: number, doorCenters: { number })
		local edges = { x0 }
		for _, cx in doorCenters do
			table.insert(edges, cx - DOOR_WIDTH / 2)
			table.insert(edges, cx + DOOR_WIDTH / 2)
		end
		table.insert(edges, x1)

		for i = 1, #edges - 1, 2 do
			local a, b = edges[i], edges[i + 1]
			if b - a > 0.01 then
				block(
					parent,
					"Wall",
					Vector3.new(b - a, WALL_HEIGHT, WALL_THICK),
					CFrame.new((a + b) / 2, WALL_HEIGHT / 2, z),
					WALL_COLOR,
					Enum.Material.Concrete
				)
			end
		end
		for _, cx in doorCenters do
			local lintelHeight = WALL_HEIGHT - DOOR_HEIGHT
			block(
				parent,
				"Lintel",
				Vector3.new(DOOR_WIDTH, lintelHeight, WALL_THICK),
				CFrame.new(cx, DOOR_HEIGHT + lintelHeight / 2, z),
				WALL_COLOR,
				Enum.Material.Concrete
			)
		end
	end

	-- A wall along the Z axis at x, from z0 to z1 (no doors).
	local function wallAlongZ(parent: Instance, x: number, z0: number, z1: number)
		block(
			parent,
			"Wall",
			Vector3.new(WALL_THICK, WALL_HEIGHT, math.abs(z1 - z0)),
			CFrame.new(x, WALL_HEIGHT / 2, (z0 + z1) / 2),
			WALL_COLOR,
			Enum.Material.Concrete
		)
	end

	local function door(parent: Instance, cx: number, z: number, index: number)
		local model = Instance.new("Model")
		model.Name = "Door" .. index

		local panel = block(
			model,
			"Panel",
			Vector3.new(DOOR_WIDTH - 0.2, DOOR_HEIGHT - 0.1, 0.35),
			CFrame.new(cx, (DOOR_HEIGHT - 0.1) / 2, z),
			DOOR_COLOR,
			Enum.Material.Wood
		)
		-- A handle so you can tell which way is "door".
		local handle = block(
			model,
			"Handle",
			Vector3.new(0.5, 0.15, 0.6),
			panel.CFrame * CFrame.new(DOOR_WIDTH / 2 - 0.7, -0.3, 0),
			Color3.fromRGB(190, 170, 110),
			Enum.Material.Metal
		)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = panel
		weld.Part1 = handle
		weld.Parent = panel
		handle.Anchored = false
		handle.CanCollide = false
		handle.Massless = true

		model.PrimaryPart = panel
		model:SetAttribute("Open", false)
		model:SetAttribute("ClosedCFrame", panel.CFrame)
		CollectionService:AddTag(model, Config.DoorTag)
		model.Parent = parent

		-- Frame trim around the doorway, both sides of the wall.
		for _, side in { -1, 1 } do
			local face = z + side * (WALL_THICK / 2 + 0.1)
			block(
				parent,
				"Trim",
				Vector3.new(0.4, DOOR_HEIGHT, 0.2),
				CFrame.new(cx - DOOR_WIDTH / 2 - 0.2, DOOR_HEIGHT / 2, face),
				TRIM_COLOR
			)
			block(
				parent,
				"Trim",
				Vector3.new(0.4, DOOR_HEIGHT, 0.2),
				CFrame.new(cx + DOOR_WIDTH / 2 + 0.2, DOOR_HEIGHT / 2, face),
				TRIM_COLOR
			)
			block(
				parent,
				"Trim",
				Vector3.new(DOOR_WIDTH + 0.8, 0.4, 0.2),
				CFrame.new(cx, DOOR_HEIGHT + 0.2, face),
				TRIM_COLOR
			)
		end
	end

	local function lamp(parent: Instance, position: Vector3, range: number)
		local fixture = block(
			parent,
			"Lamp",
			Vector3.new(3, 0.2, 0.8),
			CFrame.new(position.X, WALL_HEIGHT - 0.1, position.Z),
			Color3.fromRGB(255, 240, 210),
			Enum.Material.Neon
		)
		fixture.CanCollide = false
		local light = Instance.new("PointLight")
		light.Range = range
		light.Brightness = 1.4
		light.Color = Color3.fromRGB(255, 226, 180)
		light.Shadows = true
		light.Parent = fixture
	end

	local function crate(parent: Instance, position: Vector3, size: number)
		block(
			parent,
			"Crate",
			Vector3.new(size, size, size),
			CFrame.new(position.X, size / 2, position.Z) * CFrame.Angles(0, math.rad((position.X * 7) % 20 - 10), 0),
			CRATE_COLOR,
			Enum.Material.WoodPlanks
		)
	end

	-- Something different in each room so every kind of movement can be tried.
	local function furnishRoom(parent: Instance, roomIndex: number, x0: number, zSign: number)
		local cx = x0 + ROOM_WIDTH / 2
		local zNear = zSign * (HALL_HALF_WIDTH + 2)
		local zMid = zSign * (HALL_HALF_WIDTH + ROOM_DEPTH / 2)
		local zFar = zSign * (HALL_HALF_WIDTH + ROOM_DEPTH - 3)

		local kind = roomIndex % 4
		if kind == 0 then
			-- Cover: crates to duck behind.
			crate(parent, Vector3.new(cx - 6, 0, zMid), 4)
			crate(parent, Vector3.new(cx + 5, 0, zMid + zSign * 4), 3)
			crate(parent, Vector3.new(cx + 7, 0, zNear + zSign * 3), 4)
		elseif kind == 1 then
			-- Platform with a ramp: run up, jump off, feel the landing.
			local platformHeight = 5
			block(
				parent,
				"Platform",
				Vector3.new(10, platformHeight, 8),
				CFrame.new(cx + 5, platformHeight / 2, zFar - zSign * 2),
				Color3.fromRGB(96, 98, 102),
				Enum.Material.Concrete
			)
			local ramp = Instance.new("WedgePart")
			ramp.Name = "Ramp"
			ramp.Anchored = true
			ramp.Size = Vector3.new(8, platformHeight, 10)
			-- A wedge's tall end is its back (+Z). Turn it so the tall end meets the platform (+X).
			ramp.CFrame = CFrame.new(cx - 5, platformHeight / 2, zFar - zSign * 2) * CFrame.Angles(0, math.rad(90), 0)
			ramp.Color = Color3.fromRGB(96, 98, 102)
			ramp.Material = Enum.Material.Concrete
			ramp.Parent = parent
		elseif kind == 2 then
			-- Long and empty: room to sprint and slide.
			crate(parent, Vector3.new(cx + 9, 0, zFar), 3)
		else
			-- Table and low cover: crouch height.
			block(
				parent,
				"Table",
				Vector3.new(8, 3, 3),
				CFrame.new(cx, 1.5, zMid),
				Color3.fromRGB(80, 62, 46),
				Enum.Material.Wood
			)
			crate(parent, Vector3.new(cx - 8, 0, zFar), 3)
		end

		lamp(parent, Vector3.new(cx, 0, zMid), 22)
	end

	local function setupLighting()
		Lighting.ClockTime = 0
		Lighting.Brightness = 0
		Lighting.Ambient = Color3.fromRGB(46, 48, 54)
		Lighting.OutdoorAmbient = Color3.fromRGB(30, 32, 38)
		Lighting.EnvironmentDiffuseScale = 0.3
		Lighting.EnvironmentSpecularScale = 0.3
		Lighting.FogColor = Color3.fromRGB(20, 22, 26)
		Lighting.FogStart = 60
		Lighting.FogEnd = 220
	end

	function TestMap.build(onResetPad: () -> ())
		local old = Workspace:FindFirstChild("TestFloor")
		if old then
			old:Destroy()
		end
		-- Studio's Baseplate template has its own spawn; remove it so you start in the hallway.
		for _, item in Workspace:GetChildren() do
			if item:IsA("SpawnLocation") then
				item:Destroy()
			end
		end

		local root = Instance.new("Folder")
		root.Name = "TestFloor"

		local structure = Instance.new("Folder")
		structure.Name = "Structure"
		structure.Parent = root
		local doors = Instance.new("Folder")
		doors.Name = "Doors"
		doors.Parent = root
		local props = Instance.new("Folder")
		props.Name = "Props"
		props.Parent = root

		local length = HALL_END_X - HALL_START_X
		local midX = (HALL_START_X + HALL_END_X) / 2
		local outerZ = HALL_HALF_WIDTH + ROOM_DEPTH
		local roomsEndX = ROOM_WIDTH * ROOM_COUNT

		-- Floor and ceiling.
		block(
			structure,
			"Floor",
			Vector3.new(length, 1, outerZ * 2),
			CFrame.new(midX, -0.5, 0),
			FLOOR_COLOR,
			Enum.Material.Slate
		)
		block(
			structure,
			"Ceiling",
			Vector3.new(length, 1, outerZ * 2),
			CFrame.new(midX, WALL_HEIGHT + 0.5, 0),
			CEILING_COLOR,
			Enum.Material.Concrete
		)

		-- Hallway walls with door gaps.
		local doorCenters = {}
		for i = 0, ROOM_COUNT - 1 do
			table.insert(doorCenters, i * ROOM_WIDTH + ROOM_WIDTH / 2)
		end
		wallAlongX(structure, HALL_HALF_WIDTH, HALL_START_X, HALL_END_X, doorCenters)
		wallAlongX(structure, -HALL_HALF_WIDTH, HALL_START_X, HALL_END_X, doorCenters)

		-- Hallway end caps.
		wallAlongZ(structure, HALL_START_X, -HALL_HALF_WIDTH, HALL_HALF_WIDTH)
		wallAlongZ(structure, HALL_END_X, -HALL_HALF_WIDTH, HALL_HALF_WIDTH)

		-- Rooms on both sides.
		local doorIndex = 0
		for _, zSign in { 1, -1 } do
			wallAlongX(structure, zSign * outerZ, 0, roomsEndX, {})
			for i = 0, ROOM_COUNT do
				wallAlongZ(structure, i * ROOM_WIDTH, zSign * HALL_HALF_WIDTH, zSign * outerZ)
			end
			for i = 0, ROOM_COUNT - 1 do
				doorIndex += 1
				door(doors, doorCenters[i + 1], zSign * HALL_HALF_WIDTH, doorIndex)
				furnishRoom(props, i + (if zSign > 0 then 0 else 2), i * ROOM_WIDTH, zSign)
			end
		end

		-- Hallway lights.
		for x = HALL_START_X + 6, HALL_END_X - 6, 14 do
			lamp(props, Vector3.new(x, 0, 0), 20)
		end

		-- Spawn at the west end, facing down the hallway.
		local spawn = Instance.new("SpawnLocation")
		spawn.Name = "Spawn"
		spawn.Anchored = true
		spawn.Neutral = true
		spawn.Duration = 0
		spawn.Size = Vector3.new(3, 0.2, 3)
		spawn.CFrame = CFrame.lookAt(Vector3.new(HALL_START_X + 4, 0.1, 0), Vector3.new(HALL_END_X, 0.1, 0))
		spawn.Color = Color3.fromRGB(70, 72, 76)
		spawn.Material = Enum.Material.SmoothPlastic
		spawn.Parent = root

		-- Step on this pad to put all doors back.
		local pad = block(
			props,
			"ResetDoorsPad",
			Vector3.new(3, 0.2, 3),
			CFrame.new(HALL_START_X + 2.5, 0.1, HALL_HALF_WIDTH - 1.6),
			Color3.fromRGB(80, 220, 120),
			Enum.Material.Neon
		)
		pad.CanCollide = false
		local billboard = Instance.new("BillboardGui")
		billboard.Size = UDim2.fromOffset(140, 30)
		billboard.StudsOffset = Vector3.new(0, 2.5, 0)
		billboard.AlwaysOnTop = false
		billboard.Parent = pad
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.TextColor3 = Color3.fromRGB(80, 220, 120)
		text.Font = Enum.Font.GothamBold
		text.TextSize = 16
		text.Text = "RESET DOORS"
		text.Parent = billboard

		local cooldown = false
		pad.Touched:Connect(function(hit)
			if cooldown then
				return
			end
			local model = hit:FindFirstAncestorOfClass("Model")
			if model and model:FindFirstChildOfClass("Humanoid") then
				cooldown = true
				onResetPad()
				task.delay(1.5, function()
					cooldown = false
				end)
			end
		end)

		setupLighting()
		root.Parent = Workspace
	end

	return TestMap
end)()

-- ===== Main =====
-- Starts every server system: builds the test floor, sets up players,
-- and turns on door breaching and slow motion.

local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")

-- First person only, like a breach-and-clear shooter.
StarterPlayer.CameraMode = Enum.CameraMode.LockFirstPerson
StarterPlayer.CharacterWalkSpeed = Config.Movement.WalkSpeed
StarterPlayer.CharacterUseJumpPower = true
StarterPlayer.CharacterJumpPower = Config.Movement.JumpPower

local function setupPlayer(player: Player)
	player.CameraMode = Enum.CameraMode.LockFirstPerson
	player.CameraMaxZoomDistance = 0.5
end

Players.PlayerAdded:Connect(setupPlayer)
for _, player in Players:GetPlayers() do
	setupPlayer(player)
end

SlowMo.start()
Doors.start()
TestMap.build(Doors.resetAll)
