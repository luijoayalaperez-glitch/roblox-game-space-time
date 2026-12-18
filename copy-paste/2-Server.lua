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

	-- Called with (player, door) after every successful kick. The tower uses it to count breaches.
	local breachListeners: { (Player, Model) -> () } = {}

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
		for _, listener in breachListeners do
			task.spawn(listener, player, door)
		end
	end

	function Doors.onBreach(listener: (Player, Model) -> ())
		table.insert(breachListeners, listener)
	end

	-- Stop every door that's still flying. Call before throwing a floor away.
	function Doors.stopFlights()
		for panel, flight in flights do
			flight:Disconnect()
			flights[panel] = nil
		end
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

-- ===== Build =====
local Build = (function()
	-- Small building helpers shared by the test hallway and the tower floors:
	-- plain blocks, walls with doorways, kickable doors, lamps, crates and signs.

	local CollectionService = game:GetService("CollectionService")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")


	local Build = {}

	Build.WALL_HEIGHT = 12
	Build.WALL_THICK = 1
	Build.DOOR_WIDTH = 5
	Build.DOOR_HEIGHT = 8

	Build.DOOR_COLOR = Color3.fromRGB(52, 78, 82)
	Build.TRIM_COLOR = Color3.fromRGB(205, 200, 188)
	Build.CRATE_COLOR = Color3.fromRGB(120, 92, 60)

	function Build.block(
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

	type Gap = { center: number, width: number }

	-- A straight wall standing on the floor (y = 0).
	-- axis "X": runs along X at depth `fixed`, from `from` to `to`.
	-- axis "Z": runs along Z at x = `fixed`, from `from` to `to`.
	-- Each gap is a doorway (centre along the wall, width) with a lintel above it.
	function Build.wall(
		parent: Instance,
		axis: "X" | "Z",
		fixed: number,
		from: number,
		to: number,
		gaps: { Gap },
		color: Color3,
		material: Enum.Material
	)
		local H, T = Build.WALL_HEIGHT, Build.WALL_THICK
		local a, b = math.min(from, to), math.max(from, to)

		local function piece(name: string, s0: number, s1: number, y0: number, y1: number)
			local length = s1 - s0
			if length < 0.01 or y1 - y0 < 0.01 then
				return
			end
			local mid = (s0 + s1) / 2
			local midY = (y0 + y1) / 2
			if axis == "X" then
				Build.block(parent, name, Vector3.new(length, y1 - y0, T), CFrame.new(mid, midY, fixed), color, material)
			else
				Build.block(parent, name, Vector3.new(T, y1 - y0, length), CFrame.new(fixed, midY, mid), color, material)
			end
		end

		table.sort(gaps, function(g1, g2)
			return g1.center < g2.center
		end)
		local cursor = a
		for _, gap in gaps do
			local g0 = gap.center - gap.width / 2
			local g1 = gap.center + gap.width / 2
			piece("Wall", cursor, g0, 0, H)
			piece("Lintel", g0, g1, Build.DOOR_HEIGHT, H)
			cursor = g1
		end
		piece("Wall", cursor, b, 0, H)
	end

	-- CFrame for a doorway at floor level. Its LookVector is the wall's normal,
	-- which is the direction Doors.luau uses to send a kicked door flying.
	function Build.doorwayCFrame(axis: "X" | "Z", fixed: number, along: number): CFrame
		if axis == "X" then
			return CFrame.new(along, 0, fixed)
		end
		return CFrame.new(fixed, 0, along) * CFrame.Angles(0, math.rad(90), 0)
	end

	-- Frame trim around a doorway, on both faces of the wall.
	function Build.doorTrim(parent: Instance, doorway: CFrame)
		local W, H, T = Build.DOOR_WIDTH, Build.DOOR_HEIGHT, Build.WALL_THICK
		for _, side in { -1, 1 } do
			local face = side * (T / 2 + 0.1)
			Build.block(
				parent,
				"Trim",
				Vector3.new(0.4, H, 0.2),
				doorway * CFrame.new(-W / 2 - 0.2, H / 2, face),
				Build.TRIM_COLOR
			)
			Build.block(
				parent,
				"Trim",
				Vector3.new(0.4, H, 0.2),
				doorway * CFrame.new(W / 2 + 0.2, H / 2, face),
				Build.TRIM_COLOR
			)
			Build.block(
				parent,
				"Trim",
				Vector3.new(W + 0.8, 0.4, 0.2),
				doorway * CFrame.new(0, H + 0.2, face),
				Build.TRIM_COLOR
			)
		end
	end

	-- A kickable door filling the doorway: a Model tagged BreachDoor whose
	-- PrimaryPart is the panel (see Doors.luau).
	function Build.door(parent: Instance, doorway: CFrame, name: string, color: Color3?): Model
		local W, H = Build.DOOR_WIDTH, Build.DOOR_HEIGHT
		local model = Instance.new("Model")
		model.Name = name

		local panel = Build.block(
			model,
			"Panel",
			Vector3.new(W - 0.2, H - 0.1, 0.35),
			doorway * CFrame.new(0, (H - 0.1) / 2, 0),
			color or Build.DOOR_COLOR,
			Enum.Material.Wood
		)
		-- A handle so you can tell which way is "door".
		local handle = Build.block(
			model,
			"Handle",
			Vector3.new(0.5, 0.15, 0.6),
			panel.CFrame * CFrame.new(W / 2 - 0.7, -0.3, 0),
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
		return model
	end

	function Build.lamp(parent: Instance, position: Vector3, range: number, color: Color3?)
		local fixture = Build.block(
			parent,
			"Lamp",
			Vector3.new(3, 0.2, 0.8),
			CFrame.new(position.X, Build.WALL_HEIGHT - 0.1, position.Z),
			Color3.fromRGB(255, 240, 210),
			Enum.Material.Neon
		)
		fixture.CanCollide = false
		local light = Instance.new("PointLight")
		light.Range = range
		light.Brightness = 1.4
		light.Color = color or Color3.fromRGB(255, 226, 180)
		light.Shadows = true
		light.Parent = fixture
	end

	function Build.crate(parent: Instance, position: Vector3, size: number, yaw: number?)
		Build.block(
			parent,
			"Crate",
			Vector3.new(size, size, size),
			CFrame.new(position.X, size / 2, position.Z)
				* CFrame.Angles(0, yaw or math.rad((position.X * 7) % 20 - 10), 0),
			Build.CRATE_COLOR,
			Enum.Material.WoodPlanks
		)
	end

	-- Floating text above a part.
	function Build.sign(part: BasePart, text: string, color: Color3, height: number?): TextLabel
		local billboard = Instance.new("BillboardGui")
		billboard.Name = "Sign"
		billboard.Size = UDim2.fromOffset(180, 34)
		billboard.StudsOffset = Vector3.new(0, height or 2.5, 0)
		billboard.LightInfluence = 0
		billboard.Parent = part
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.TextColor3 = color
		label.Font = Enum.Font.GothamBold
		label.TextSize = 18
		label.Text = text
		label.Parent = billboard
		return label
	end

	return Build
end)()

-- ===== TestMap =====
local TestMap = (function()
	-- Builds a grey-box test floor when the game starts: one long hallway with
	-- eight rooms off it, each behind a kickable door. Used when Config.Levels.Mode
	-- is "Sandbox", for trying out movement without the tower.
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

	local Lighting = game:GetService("Lighting")
	local Workspace = game:GetService("Workspace")


	local TestMap = {}

	local WALL_HEIGHT = Build.WALL_HEIGHT
	local WALL_THICK = Build.WALL_THICK
	local HALL_HALF_WIDTH = 5 -- hallway walls at z = +/-5
	local ROOM_DEPTH = 22 -- outer room walls at z = +/-27
	local ROOM_WIDTH = 24
	local ROOM_COUNT = 4 -- per side
	local HALL_START_X = -12
	local HALL_END_X = ROOM_WIDTH * ROOM_COUNT + 12
	local DOOR_WIDTH = Build.DOOR_WIDTH

	local WALL_COLOR = Color3.fromRGB(150, 146, 136)
	local FLOOR_COLOR = Color3.fromRGB(62, 64, 68)
	local CEILING_COLOR = Color3.fromRGB(110, 108, 102)

	local block = Build.block
	local lamp = Build.lamp
	local crate = Build.crate

	local function wallAlongX(parent: Instance, z: number, x0: number, x1: number, doorCenters: { number })
		local gaps = {}
		for _, cx in doorCenters do
			table.insert(gaps, { center = cx, width = DOOR_WIDTH })
		end
		Build.wall(parent, "X", z, x0, x1, gaps, WALL_COLOR, Enum.Material.Concrete)
	end

	local function wallAlongZ(parent: Instance, x: number, z0: number, z1: number)
		Build.wall(parent, "Z", x, z0, z1, {}, WALL_COLOR, Enum.Material.Concrete)
	end

	local function door(parent: Instance, cx: number, z: number, index: number)
		local doorway = Build.doorwayCFrame("X", z, cx)
		Build.door(parent, doorway, "Door" .. index)
		Build.doorTrim(parent, doorway)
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
		Build.sign(pad, "RESET DOORS", Color3.fromRGB(80, 220, 120))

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

-- ===== FloorGen =====
local FloorGen = (function()
	-- Builds one tower floor from a random layout.
	--
	-- The floor is a grid of rooms. Every column and row gets a random size, so
	-- rooms come out as different shapes. A random maze walk joins every room to
	-- the rest (so the whole floor can always be reached), then a few extra
	-- doorways are added so there's more than one way round. Each doorway is
	-- either a kickable door or an open gap.
	--
	-- You arrive in a corner room. The stairs up are in the room furthest away.

	local Lighting = game:GetService("Lighting")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")


	local L = Config.Levels

	local FloorGen = {}

	type Room = {
		index: number,
		x0: number,
		x1: number,
		z0: number,
		z1: number,
		center: Vector3,
	}

	type FloorInfo = {
		model: Folder,
		rooms: { Room },
		startRoom: number,
		exitRoom: number,
		spawnCFrame: CFrame,
		exitPad: BasePart,
		exitBeam: BasePart,
		exitSign: TextLabel,
		doorCount: number,
		theme: string,
	}

	type Theme = {
		name: string,
		wall: Color3,
		wallMaterial: Enum.Material,
		floor: Color3,
		floorMaterial: Enum.Material,
		ceiling: Color3,
		door: Color3,
		light: Color3,
		ambient: Color3,
	}

	-- Each floor of the tower takes the next look in this list.
	local THEMES: { Theme } = {
		{
			name = "Apartments",
			wall = Color3.fromRGB(150, 146, 136),
			wallMaterial = Enum.Material.Concrete,
			floor = Color3.fromRGB(62, 64, 68),
			floorMaterial = Enum.Material.Slate,
			ceiling = Color3.fromRGB(110, 108, 102),
			door = Color3.fromRGB(52, 78, 82),
			light = Color3.fromRGB(255, 226, 180),
			ambient = Color3.fromRGB(46, 48, 54),
		},
		{
			name = "Offices",
			wall = Color3.fromRGB(178, 182, 186),
			wallMaterial = Enum.Material.SmoothPlastic,
			floor = Color3.fromRGB(56, 64, 82),
			floorMaterial = Enum.Material.Fabric,
			ceiling = Color3.fromRGB(196, 198, 200),
			door = Color3.fromRGB(96, 74, 56),
			light = Color3.fromRGB(222, 236, 255),
			ambient = Color3.fromRGB(50, 54, 62),
		},
		{
			name = "Warehouse",
			wall = Color3.fromRGB(124, 104, 92),
			wallMaterial = Enum.Material.Brick,
			floor = Color3.fromRGB(84, 84, 80),
			floorMaterial = Enum.Material.Concrete,
			ceiling = Color3.fromRGB(70, 70, 72),
			door = Color3.fromRGB(116, 44, 38),
			light = Color3.fromRGB(255, 196, 130),
			ambient = Color3.fromRGB(40, 38, 36),
		},
	}

	local LOCKED_COLOR = Color3.fromRGB(230, 70, 60)
	FloorGen.OPEN_COLOR = Color3.fromRGB(80, 230, 120)

	local PROP_MARGIN = 4 -- keep props this far from walls so every doorway stays reachable

	type Edge = {
		a: number,
		b: number,
		axis: "X" | "Z",
		fixed: number,
		from: number,
		to: number,
		open: boolean,
	}

	local function shuffle<T>(list: { T }, rng: Random)
		for i = #list, 2, -1 do
			local j = rng:NextInteger(1, i)
			list[i], list[j] = list[j], list[i]
		end
	end

	-- Something to play with in each room.
	local function furnish(parent: Instance, room: Room, rng: Random, theme: Theme)
		local ix0, ix1 = room.x0 + PROP_MARGIN, room.x1 - PROP_MARGIN
		local iz0, iz1 = room.z0 + PROP_MARGIN, room.z1 - PROP_MARGIN
		local width, depth = ix1 - ix0, iz1 - iz0
		local cx, cz = room.center.X, room.center.Z

		-- A random spot whose prop (up to `reach` studs from its centre) stays inside the prop area.
		local function randomSpot(reach: number): Vector3
			local function pick(low: number, high: number): number
				if high - low <= 2 * reach then
					return (low + high) / 2
				end
				return rng:NextNumber(low + reach, high - reach)
			end
			return Vector3.new(pick(ix0, ix1), 0, pick(iz0, iz1))
		end

		local kind = rng:NextInteger(1, 6)
		if kind == 1 then
			-- Cover: crates to duck behind.
			for _ = 1, rng:NextInteger(2, 4) do
				local size = rng:NextInteger(3, 4)
				Build.crate(parent, randomSpot(size * 0.75), size, math.rad(rng:NextNumber(-15, 15)))
			end
		elseif kind == 2 then
			-- Table in the middle: crouch height.
			Build.block(
				parent,
				"Table",
				Vector3.new(math.min(8, width), 3, 3),
				CFrame.new(cx, 1.5, cz) * CFrame.Angles(0, if rng:NextNumber() < 0.5 then 0 else math.rad(90), 0),
				Color3.fromRGB(80, 62, 46),
				Enum.Material.Wood
			)
		elseif kind == 3 and width >= 14 and depth >= 6 then
			-- Platform with a ramp: run up, jump off, feel the landing.
			local h = 4
			local flip = if rng:NextNumber() < 0.5 then 1 else -1
			Build.block(
				parent,
				"Platform",
				Vector3.new(6, h, 6),
				CFrame.new(cx + 4 * flip, h / 2, cz),
				theme.ceiling,
				Enum.Material.Concrete
			)
			local ramp = Instance.new("WedgePart")
			ramp.Name = "Ramp"
			ramp.Anchored = true
			ramp.Size = Vector3.new(6, h, 8)
			-- A wedge's tall end is its back (+Z). Turn it so the tall end meets the platform.
			ramp.CFrame = CFrame.new(cx - 3 * flip, h / 2, cz) * CFrame.Angles(0, math.rad(90 * flip), 0)
			ramp.Color = theme.ceiling
			ramp.Material = Enum.Material.Concrete
			ramp.Parent = parent
		elseif kind == 4 then
			-- Pillars to slide between.
			for _, offset in { -1, 1 } do
				Build.block(
					parent,
					"Pillar",
					Vector3.new(2, Build.WALL_HEIGHT, 2),
					CFrame.new(cx + offset * width / 4, Build.WALL_HEIGHT / 2, cz + offset * depth / 4),
					theme.wall,
					theme.wallMaterial
				)
			end
		elseif kind == 5 then
			-- Shelving rows.
			local along = width >= depth
			for _, offset in { -1, 1 } do
				local size = if along
					then Vector3.new(width * 0.7, 5, 1.5)
					else Vector3.new(1.5, 5, depth * 0.7)
				local pos = if along
					then Vector3.new(cx, 2.5, cz + offset * depth / 4)
					else Vector3.new(cx + offset * width / 4, 2.5, cz)
				if (along and depth >= 8) or (not along and width >= 8) then
					Build.block(
						parent,
						"Shelf",
						size,
						CFrame.new(pos),
						Color3.fromRGB(90, 92, 96),
						Enum.Material.DiamondPlate
					)
				end
			end
		else
			-- Mostly empty: room to sprint and slide.
			Build.crate(parent, randomSpot(2.25), 3)
		end
	end

	function FloorGen.build(parent: Instance, floorNumber: number, rng: Random): FloorInfo
		local settings = L.Floors[math.clamp(floorNumber, 1, #L.Floors)]
		local columns, rows = settings.columns, settings.rows
		local theme = THEMES[(floorNumber - 1) % #THEMES + 1]

		local root = Instance.new("Folder")
		root.Name = "Floor" .. floorNumber
		local structure = Instance.new("Folder")
		structure.Name = "Structure"
		structure.Parent = root
		local doors = Instance.new("Folder")
		doors.Name = "Doors"
		doors.Parent = root
		local props = Instance.new("Folder")
		props.Name = "Props"
		props.Parent = root

		-- Column and row edges, starting at 0.
		local xEdges, zEdges = { 0 }, { 0 }
		for c = 1, columns do
			xEdges[c + 1] = xEdges[c] + rng:NextInteger(L.RoomMinSize, L.RoomMaxSize)
		end
		for r = 1, rows do
			zEdges[r + 1] = zEdges[r] + rng:NextInteger(L.RoomMinSize, L.RoomMaxSize)
		end
		local totalX, totalZ = xEdges[columns + 1], zEdges[rows + 1]

		local function cellId(c: number, r: number): number
			return (r - 1) * columns + c
		end

		local rooms: { Room } = {}
		for r = 1, rows do
			for c = 1, columns do
				local x0, x1, z0, z1 = xEdges[c], xEdges[c + 1], zEdges[r], zEdges[r + 1]
				rooms[cellId(c, r)] = {
					index = cellId(c, r),
					x0 = x0,
					x1 = x1,
					z0 = z0,
					z1 = z1,
					center = Vector3.new((x0 + x1) / 2, 0, (z0 + z1) / 2),
				}
			end
		end

		-- Every wall between two neighbouring rooms.
		local edges: { Edge } = {}
		local edgesOf: { [number]: { Edge } } = {}
		local function addEdge(edge: Edge)
			table.insert(edges, edge)
			edgesOf[edge.a] = edgesOf[edge.a] or {}
			edgesOf[edge.b] = edgesOf[edge.b] or {}
			table.insert(edgesOf[edge.a], edge)
			table.insert(edgesOf[edge.b], edge)
		end
		for r = 1, rows do
			for c = 1, columns do
				if c < columns then
					addEdge({
						a = cellId(c, r),
						b = cellId(c + 1, r),
						axis = "Z",
						fixed = xEdges[c + 1],
						from = zEdges[r],
						to = zEdges[r + 1],
						open = false,
					})
				end
				if r < rows then
					addEdge({
						a = cellId(c, r),
						b = cellId(c, r + 1),
						axis = "X",
						fixed = zEdges[r + 1],
						from = xEdges[c],
						to = xEdges[c + 1],
						open = false,
					})
				end
			end
		end

		-- Start in a random corner.
		local corners = { cellId(1, 1), cellId(columns, 1), cellId(1, rows), cellId(columns, rows) }
		local startRoom = corners[rng:NextInteger(1, #corners)]

		-- Maze walk: guarantees every room is reachable.
		local visited = { [startRoom] = true }
		local stack = { startRoom }
		while #stack > 0 do
			local current = stack[#stack]
			local options = {}
			for _, edge in edgesOf[current] or {} do
				local other = if edge.a == current then edge.b else edge.a
				if not visited[other] then
					table.insert(options, edge)
				end
			end
			if #options == 0 then
				table.remove(stack)
			else
				local edge = options[rng:NextInteger(1, #options)]
				edge.open = true
				local other = if edge.a == current then edge.b else edge.a
				visited[other] = true
				table.insert(stack, other)
			end
		end

		-- A few extra doorways so there's more than one route.
		local leftovers = {}
		for _, edge in edges do
			if not edge.open then
				table.insert(leftovers, edge)
			end
		end
		shuffle(leftovers, rng)
		for i = 1, math.floor(#leftovers * L.ExtraConnections + 0.5) do
			leftovers[i].open = true
		end

		-- Stairs go in the room furthest from the start (by number of doorways).
		local distance = { [startRoom] = 0 }
		local queue = { startRoom }
		local head = 1
		local exitRoom = startRoom
		while head <= #queue do
			local current = queue[head]
			head += 1
			if distance[current] > distance[exitRoom] then
				exitRoom = current
			end
			for _, edge in edgesOf[current] or {} do
				if edge.open then
					local other = if edge.a == current then edge.b else edge.a
					if distance[other] == nil then
						distance[other] = distance[current] + 1
						table.insert(queue, other)
					end
				end
			end
		end

		-- Floor slab and ceiling.
		Build.block(
			structure,
			"Floor",
			Vector3.new(totalX, 1, totalZ),
			CFrame.new(totalX / 2, -0.5, totalZ / 2),
			theme.floor,
			theme.floorMaterial
		)
		Build.block(
			structure,
			"Ceiling",
			Vector3.new(totalX, 1, totalZ),
			CFrame.new(totalX / 2, Build.WALL_HEIGHT + 0.5, totalZ / 2),
			theme.ceiling,
			Enum.Material.Concrete
		)

		-- Outer walls.
		Build.wall(structure, "X", 0, 0, totalX, {}, theme.wall, theme.wallMaterial)
		Build.wall(structure, "X", totalZ, 0, totalX, {}, theme.wall, theme.wallMaterial)
		Build.wall(structure, "Z", 0, 0, totalZ, {}, theme.wall, theme.wallMaterial)
		Build.wall(structure, "Z", totalX, 0, totalZ, {}, theme.wall, theme.wallMaterial)

		-- Inner walls, doorways and doors.
		local doorCount = 0
		local endClear = Build.DOOR_WIDTH / 2 + 2 -- keep doorways off the corners
		for _, edge in edges do
			local gaps = {}
			if edge.open then
				local low, high = edge.from + endClear, edge.to - endClear
				local center = if high > low then rng:NextNumber(low, high) else (edge.from + edge.to) / 2
				center = math.floor(center * 2 + 0.5) / 2
				table.insert(gaps, { center = center, width = Build.DOOR_WIDTH })

				local doorway = Build.doorwayCFrame(edge.axis, edge.fixed, center)
				Build.doorTrim(structure, doorway)
				if rng:NextNumber() < settings.doorChance then
					doorCount += 1
					Build.door(doors, doorway, "Door" .. doorCount, theme.door)
				end
			end
			Build.wall(structure, edge.axis, edge.fixed, edge.from, edge.to, gaps, theme.wall, theme.wallMaterial)
		end

		-- Rooms: a lamp each, and props everywhere but the start and the stairs.
		for _, room in rooms do
			local size = math.max(room.x1 - room.x0, room.z1 - room.z0)
			Build.lamp(props, room.center, size + 4, theme.light)
			if room.index ~= startRoom and room.index ~= exitRoom then
				furnish(props, room, rng, theme)
			end
		end

		-- Where you arrive, facing the middle of the floor.
		local start = rooms[startRoom]
		local middle = Vector3.new(totalX / 2, 0.1, totalZ / 2)
		local spawnPosition = start.center + Vector3.new(0, 0.1, 0)
		local spawnCFrame = CFrame.lookAt(spawnPosition, Vector3.new(middle.X, spawnPosition.Y, middle.Z))
		local spawn = Instance.new("SpawnLocation")
		spawn.Name = "Spawn"
		spawn.Anchored = true
		spawn.Neutral = true
		spawn.Duration = 0
		spawn.Size = Vector3.new(4, 0.2, 4)
		spawn.CFrame = spawnCFrame
		spawn.Color = theme.floor:Lerp(Color3.new(1, 1, 1), 0.15)
		spawn.Material = Enum.Material.SmoothPlastic
		spawn.Parent = root

		-- The stairs up: a pad with a light beam that turns green once the floor is clear.
		local exit = rooms[exitRoom]
		local exitPad = Build.block(
			props,
			"StairsPad",
			Vector3.new(5, 0.2, 5),
			CFrame.new(exit.center + Vector3.new(0, 0.1, 0)),
			LOCKED_COLOR,
			Enum.Material.Neon
		)
		exitPad.CanCollide = false
		local exitBeam = Build.block(
			props,
			"StairsBeam",
			Vector3.new(4.6, Build.WALL_HEIGHT - 0.4, 4.6),
			CFrame.new(exit.center + Vector3.new(0, Build.WALL_HEIGHT / 2, 0)),
			LOCKED_COLOR,
			Enum.Material.Neon
		)
		exitBeam.CanCollide = false
		exitBeam.CanQuery = false
		exitBeam.CastShadow = false
		exitBeam.Transparency = 0.85
		local exitSign = Build.sign(exitPad, "STAIRS: LOCKED", LOCKED_COLOR, 5)

		Lighting.ClockTime = 0
		Lighting.Brightness = 0
		Lighting.Ambient = theme.ambient
		Lighting.OutdoorAmbient = theme.ambient
		Lighting.EnvironmentDiffuseScale = 0.3
		Lighting.EnvironmentSpecularScale = 0.3
		Lighting.FogColor = Color3.fromRGB(20, 22, 26)
		Lighting.FogStart = 60
		Lighting.FogEnd = 240

		root.Parent = parent

		return {
			model = root,
			rooms = rooms,
			startRoom = startRoom,
			exitRoom = exitRoom,
			spawnCFrame = spawnCFrame,
			exitPad = exitPad,
			exitBeam = exitBeam,
			exitSign = exitSign,
			doorCount = doorCount,
			theme = theme.name,
		}
	end

	return FloorGen
end)()

-- ===== Levels =====
local Levels = (function()
	-- The tower run: builds floor 1, watches which rooms players have cleared,
	-- opens the stairs once every room is clear, and takes everyone up to the
	-- next floor. After the top floor it shows the results and starts a new tower.
	--
	-- For now a room counts as cleared once a player walks into it. When enemies
	-- arrive, a room will also need every enemy in it down (see isRoomClear).
	--
	-- The HUD reads these attributes on ReplicatedStorage:
	--   Floor, FloorCount, FloorTheme, RoomsCleared, RoomsTotal, ExitOpen,
	--   FloorStartedAt, FloorFinishedAt (server time, 0 while the floor is running)
	-- and the "LevelEvent" remote sends one-off moments: FadeOut, FloorStart,
	-- RoomCleared, ExitOpen, TowerCleared.

	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")
	local Workspace = game:GetService("Workspace")


	local L = Config.Levels

	local Levels = {}

	local CHECK_INTERVAL = 0.15 -- seconds between "who is in which room" checks

	local remote: RemoteEvent
	local seed = 0
	local floorNumber = 0
	local floor: any? = nil
	local cleared: { [number]: boolean } = {}
	local clearedCount = 0
	local exitOpen = false
	local busy = true -- true while switching floors

	-- Stats for the results screen.
	local runStartedAt = 0
	local floorTimes: { number } = {}
	local doorsKicked = 0

	local function setAttribute(name: string, value: any)
		ReplicatedStorage:SetAttribute(name, value)
	end

	local function rootOf(player: Player): BasePart?
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
			return root
		end
		return nil
	end

	local function inside(room: any, position: Vector3): boolean
		-- A little inset so standing in a doorway doesn't count for the next room.
		local inset = 1.5
		return position.X > room.x0 + inset
			and position.X < room.x1 - inset
			and position.Z > room.z0 + inset
			and position.Z < room.z1 - inset
	end

	-- Hook for later: enemies left alive in this room keep it from clearing.
	local function isRoomClear(_room: any): boolean
		return true
	end

	local function openExit()
		exitOpen = true
		setAttribute("ExitOpen", true)
		if floor then
			floor.exitPad.Color = FloorGen.OPEN_COLOR
			floor.exitBeam.Color = FloorGen.OPEN_COLOR
			floor.exitBeam.Transparency = 0.7
			floor.exitSign.Text = "STAIRS UP"
			floor.exitSign.TextColor3 = FloorGen.OPEN_COLOR
		end
		remote:FireAllClients("ExitOpen")
	end

	local function markCleared(room: any)
		if cleared[room.index] then
			return
		end
		cleared[room.index] = true
		clearedCount += 1
		setAttribute("RoomsCleared", clearedCount)
		local info = floor
		if not info then
			return
		end
		if clearedCount >= #info.rooms then
			openExit()
		elseif room.index ~= info.startRoom then
			remote:FireAllClients("RoomCleared", clearedCount, #info.rooms)
		end
	end

	local function placeCharacter(player: Player)
		local info = floor
		local root = rootOf(player)
		if not info or not root then
			return
		end
		local index = table.find(Players:GetPlayers(), player) or 1
		-- Spread players out a little so they don't stack.
		local offset = Vector3.new(((index - 1) % 3 - 1) * 3, 3, math.floor((index - 1) / 3) * 3)
		local character = player.Character :: Model
		character:PivotTo(info.spawnCFrame + info.spawnCFrame:VectorToWorldSpace(offset))
		root.AssemblyLinearVelocity = Vector3.zero
	end

	local function buildFloor(number: number)
		Doors.stopFlights()
		local old = Workspace:FindFirstChild("Tower")
		if old then
			old:Destroy()
		end
		-- Remove any other spawn (Studio's Baseplate template has one) so you start in the tower.
		for _, item in Workspace:GetChildren() do
			if item:IsA("SpawnLocation") then
				item:Destroy()
			end
		end

		local tower = Instance.new("Folder")
		tower.Name = "Tower"
		tower.Parent = Workspace

		floorNumber = number
		floor = FloorGen.build(tower, number, Random.new(seed + number * 7919))
		cleared = {}
		clearedCount = 0
		exitOpen = false

		local info = floor :: any
		setAttribute("Floor", number)
		setAttribute("FloorCount", #L.Floors)
		setAttribute("FloorTheme", info.theme)
		setAttribute("RoomsTotal", #info.rooms)
		setAttribute("RoomsCleared", 0)
		setAttribute("ExitOpen", false)
		setAttribute("FloorFinishedAt", 0)

		-- You start in the arrival room, so it's already clear.
		markCleared(info.rooms[info.startRoom])
	end

	local function startFloor(number: number, withFade: boolean)
		busy = true
		if withFade then
			remote:FireAllClients("FadeOut")
			task.wait(L.FadeTime + 0.1)
		end
		buildFloor(number)
		for _, player in Players:GetPlayers() do
			placeCharacter(player)
		end
		local now = Workspace:GetServerTimeNow()
		setAttribute("FloorStartedAt", now)
		if number == 1 then
			runStartedAt = now
			floorTimes = {}
			doorsKicked = 0
		end
		local info = floor :: any
		remote:FireAllClients("FloorStart", number, #L.Floors, info.theme)
		busy = false
	end

	local function newSeed()
		seed = if L.Seed ~= 0 then L.Seed else Random.new():NextInteger(1, 2 ^ 30)
	end

	local function finishFloor()
		busy = true
		local now = Workspace:GetServerTimeNow()
		setAttribute("FloorFinishedAt", now)
		table.insert(floorTimes, now - (ReplicatedStorage:GetAttribute("FloorStartedAt") :: number))

		if floorNumber < #L.Floors then
			startFloor(floorNumber + 1, true)
			return
		end

		-- Top of the tower.
		remote:FireAllClients("TowerCleared", now - runStartedAt, floorTimes, doorsKicked)
		task.wait(L.TowerClearedHold)
		newSeed()
		startFloor(1, true)
	end

	local elapsed = 0
	local function check(dt: number)
		elapsed += dt
		if elapsed < CHECK_INTERVAL then
			return
		end
		elapsed = 0
		local info = floor
		if busy or not info then
			return
		end

		for _, player in Players:GetPlayers() do
			local root = rootOf(player)
			if root then
				local position = root.Position
				for _, room in info.rooms do
					if not cleared[room.index] and inside(room, position) and isRoomClear(room) then
						markCleared(room)
					end
				end

				if exitOpen then
					local pad = info.exitPad
					local offset = pad.CFrame:PointToObjectSpace(position)
					if math.abs(offset.X) < pad.Size.X / 2 + 0.5 and math.abs(offset.Z) < pad.Size.Z / 2 + 0.5 then
						task.spawn(finishFloor)
						return
					end
				end
			end
		end
	end

	function Levels.start()
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		if not remotes then
			remotes = Instance.new("Folder")
			remotes.Name = "Remotes"
			remotes.Parent = ReplicatedStorage
		end
		remote = Instance.new("RemoteEvent")
		remote.Name = "LevelEvent"
		remote.Parent = remotes

		Doors.onBreach(function()
			doorsKicked += 1
		end)

		newSeed()
		startFloor(1, false)
		RunService.Heartbeat:Connect(check)
	end

	return Levels
end)()

-- ===== Main =====
-- Starts every server system: sets up players, turns on door breaching and
-- slow motion, then starts the tower (or the test hallway in Sandbox mode).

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
if Config.Levels.Mode == "Sandbox" then
	TestMap.build(Doors.resetAll)
else
	Levels.start()
end
