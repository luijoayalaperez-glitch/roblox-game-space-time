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

-- ===== Animals =====
local Animals = (function()
	-- Chunky low-poly animals, built from plain blocks so they keep that old
	-- console look. Each one is about 5 studs tall, stands with its feet at the
	-- model's origin, and faces -Z (the way a CFrame looks).
	--
	-- Players wear one as a costume (server/Avatar.luau): duck cops by default.
	-- The goat gang are the enemies (server/Enemies.luau).

	local Animals = {}

	type Kind = "Monkey" | "Duck" | "Sheep" | "Squirrel" | "Goat"

	local NAVY = Color3.fromRGB(30, 36, 54)
	local BLACK = Color3.fromRGB(22, 22, 26)
	local WHITE = Color3.fromRGB(245, 245, 240)

	-- Colour of the paws you see holding the gun in first person.
	Animals.PawColor = {
		Monkey = Color3.fromRGB(232, 206, 160),
		Duck = Color3.fromRGB(150, 140, 125),
		Sheep = BLACK,
		Squirrel = Color3.fromRGB(200, 104, 44),
		Goat = Color3.fromRGB(50, 44, 40),
	} :: { [string]: Color3 }

	type Builder = (add: (name: string, size: Vector3, position: Vector3, color: Color3, rotation: CFrame?) -> Part) -> ()

	local function eyes(add, x: number, y: number, z: number, size: Vector3?, color: Color3?)
		for _, side in { -1, 1 } do
			add("Eye", size or Vector3.new(0.22, 0.3, 0.1), Vector3.new(side * x, y, z), color or BLACK)
		end
	end

	local BUILDERS: { [string]: Builder } = {
		Monkey = function(add)
			local brown = Color3.fromRGB(122, 64, 32)
			local beige = Animals.PawColor.Monkey
			for _, side in { -1, 1 } do
				add("Leg", Vector3.new(0.8, 1.2, 0.8), Vector3.new(side * 0.55, 0.6, 0), brown)
				add("Arm", Vector3.new(0.6, 1.8, 0.6), Vector3.new(side * 1.45, 2.25, 0), brown)
				add("Hand", Vector3.new(0.7, 0.5, 0.7), Vector3.new(side * 1.45, 1.15, 0), beige)
				add("Ear", Vector3.new(0.3, 0.8, 0.7), Vector3.new(side * 1.15, 4.2, 0), beige)
				add("Blush", Vector3.new(0.25, 0.14, 0.1), Vector3.new(side * 0.55, 3.9, -1.0), Color3.fromRGB(236, 150, 150))
			end
			add("Body", Vector3.new(2.2, 2.0, 1.6), Vector3.new(0, 2.2, 0), brown)
			add("Vest", Vector3.new(2.35, 1.3, 1.75), Vector3.new(0, 2.4, 0), NAVY)
			add("Head", Vector3.new(2.0, 1.8, 1.8), Vector3.new(0, 4.1, 0), brown)
			add("Face", Vector3.new(1.5, 1.2, 0.2), Vector3.new(0, 3.95, -0.85), beige)
			eyes(add, 0.32, 4.25, -0.98)
			add("Mouth", Vector3.new(0.5, 0.1, 0.1), Vector3.new(0, 3.65, -0.98), Color3.fromRGB(90, 40, 30))
			add("Cap", Vector3.new(2.1, 0.4, 1.9), Vector3.new(0, 5.15, 0), NAVY)
			add("Brim", Vector3.new(2.1, 0.15, 0.8), Vector3.new(0, 5.0, -1.25), NAVY)
		end,

		Duck = function(add)
			local grey = Animals.PawColor.Duck
			local orange = Color3.fromRGB(236, 140, 40)
			for _, side in { -1, 1 } do
				add("Leg", Vector3.new(0.25, 0.9, 0.25), Vector3.new(side * 0.5, 0.45, 0), orange)
				add("Foot", Vector3.new(0.7, 0.12, 0.9), Vector3.new(side * 0.5, 0.06, -0.25), orange)
				add("Wing", Vector3.new(0.3, 1.2, 2.0), Vector3.new(side * 1.3, 2.0, 0.1), grey)
				add("Eye", Vector3.new(0.1, 0.22, 0.22), Vector3.new(side * 0.66, 3.95, -0.95), BLACK)
			end
			add("Body", Vector3.new(2.4, 1.9, 2.8), Vector3.new(0, 1.85, 0.1), grey)
			add("Chest", Vector3.new(2.2, 1.2, 0.4), Vector3.new(0, 1.9, -1.25), Color3.fromRGB(112, 70, 50))
			add("Vest", Vector3.new(2.5, 1.1, 3.1), Vector3.new(0, 2.05, 0.05), NAVY)
			add("Badge", Vector3.new(0.4, 0.4, 0.1), Vector3.new(-0.55, 2.2, -1.53), Color3.fromRGB(230, 190, 70))
			add("Neck", Vector3.new(1.1, 0.2, 1.1), Vector3.new(0, 3.0, -0.6), WHITE)
			add("Head", Vector3.new(1.3, 1.4, 1.4), Vector3.new(0, 3.75, -0.6), Color3.fromRGB(40, 112, 62))
			add("Beak", Vector3.new(0.8, 0.3, 0.9), Vector3.new(0, 3.55, -1.6), Color3.fromRGB(232, 192, 60))
			add("Cap", Vector3.new(1.4, 0.3, 1.5), Vector3.new(0, 4.6, -0.6), NAVY)
		end,

		Sheep = function(add)
			for _, x in { -1, 1 } do
				for _, z in { -1, 1 } do
					add("Leg", Vector3.new(0.5, 1.2, 0.5), Vector3.new(x * 0.7, 0.6, z * 0.8), BLACK)
				end
				add("Ear", Vector3.new(0.7, 0.3, 0.4), Vector3.new(x * 0.95, 3.9, -1.7), BLACK)
				add("Pupil", Vector3.new(0.14, 0.18, 0.1), Vector3.new(x * 0.32, 3.78, -2.5), BLACK)
			end
			add("Wool", Vector3.new(2.8, 2.4, 3.0), Vector3.new(0, 2.4, 0), Color3.fromRGB(226, 232, 245))
			add("Vest", Vector3.new(2.9, 1.0, 3.1), Vector3.new(0, 2.3, 0), NAVY)
			add("Head", Vector3.new(1.3, 1.5, 1.3), Vector3.new(0, 3.6, -1.8), BLACK)
			eyes(add, 0.32, 3.8, -2.46, Vector3.new(0.32, 0.26, 0.1), WHITE)
			add("Cap", Vector3.new(1.4, 0.35, 1.4), Vector3.new(0, 4.5, -1.8), NAVY)
		end,

		Squirrel = function(add)
			local orange = Animals.PawColor.Squirrel
			local cream = Color3.fromRGB(240, 222, 182)
			for _, side in { -1, 1 } do
				add("Leg", Vector3.new(0.7, 1.0, 0.8), Vector3.new(side * 0.5, 0.5, 0), orange)
				add("Arm", Vector3.new(0.5, 1.4, 0.5), Vector3.new(side * 1.2, 2.3, -0.1), orange)
				add("Ear", Vector3.new(0.35, 0.6, 0.3), Vector3.new(side * 0.55, 5.0, 0), orange)
			end
			add("Body", Vector3.new(1.9, 2.2, 1.6), Vector3.new(0, 2.1, 0), orange)
			add("Belly", Vector3.new(1.3, 1.6, 0.2), Vector3.new(0, 2.0, -0.82), cream)
			add("Vest", Vector3.new(2.0, 1.2, 1.7), Vector3.new(0, 2.45, 0), NAVY)
			add("Head", Vector3.new(1.7, 1.6, 1.6), Vector3.new(0, 3.95, 0), orange)
			add("Muzzle", Vector3.new(0.9, 0.6, 0.3), Vector3.new(0, 3.7, -0.9), cream)
			eyes(add, 0.45, 4.15, -0.82, Vector3.new(0.25, 0.3, 0.1))
			add("Tail", Vector3.new(1.4, 3.2, 1.2), Vector3.new(0, 2.9, 1.5), orange, CFrame.Angles(math.rad(-15), 0, 0))
			add("TailTip", Vector3.new(1.5, 1.2, 1.4), Vector3.new(0, 4.6, 2.05), orange)
			add("Cap", Vector3.new(1.75, 0.35, 1.65), Vector3.new(0, 4.85, 0), NAVY)
		end,

		-- The enemy: a gang goat with a red bandana.
		Goat = function(add)
			local coat = Color3.fromRGB(226, 220, 206)
			local tan = Color3.fromRGB(196, 182, 156)
			local hoof = Color3.fromRGB(50, 44, 40)
			local horn = Color3.fromRGB(92, 86, 78)
			for _, side in { -1, 1 } do
				add("Leg", Vector3.new(0.6, 1.3, 0.7), Vector3.new(side * 0.5, 0.65, 0), tan)
				add("Hoof", Vector3.new(0.65, 0.3, 0.75), Vector3.new(side * 0.5, 0.15, -0.02), hoof)
				add("Arm", Vector3.new(0.55, 1.7, 0.55), Vector3.new(side * 1.3, 2.5, 0), coat)
				add("Hand", Vector3.new(0.6, 0.35, 0.6), Vector3.new(side * 1.3, 1.55, 0), hoof)
				add("Eye", Vector3.new(0.1, 0.3, 0.3), Vector3.new(side * 0.66, 4.55, -0.55), Color3.fromRGB(236, 196, 60))
				-- Goats have sideways pupils.
				add("Pupil", Vector3.new(0.12, 0.08, 0.24), Vector3.new(side * 0.67, 4.55, -0.55), BLACK)
				add("Ear", Vector3.new(0.8, 0.25, 0.4), Vector3.new(side * 0.95, 4.45, 0), tan, CFrame.Angles(0, 0, side * -0.4))
				add("Horn", Vector3.new(0.3, 1.1, 0.3), Vector3.new(side * 0.4, 5.3, 0.3), horn, CFrame.Angles(math.rad(35), 0, 0))
				add("Horn", Vector3.new(0.25, 0.6, 0.25), Vector3.new(side * 0.4, 5.62, 0.9), horn, CFrame.Angles(math.rad(85), 0, 0))
			end
			add("Body", Vector3.new(2.0, 2.2, 1.6), Vector3.new(0, 2.4, 0), coat)
			add("Bandana", Vector3.new(2.05, 0.35, 1.65), Vector3.new(0, 3.5, 0), Color3.fromRGB(190, 40, 40))
			add("Head", Vector3.new(1.3, 1.4, 1.7), Vector3.new(0, 4.35, -0.2), coat)
			add("Snout", Vector3.new(1.0, 0.8, 0.8), Vector3.new(0, 4.05, -1.2), tan)
			add("Nose", Vector3.new(0.5, 0.2, 0.1), Vector3.new(0, 4.25, -1.62), hoof)
			add("Beard", Vector3.new(0.4, 0.6, 0.3), Vector3.new(0, 3.5, -1.3), tan)
			add("Gun", Vector3.new(0.3, 0.45, 1.4), Vector3.new(1.3, 2.0, -0.9), BLACK)
		end,
	}

	function Animals.kinds(): { string }
		local list = {}
		for kind in BUILDERS do
			table.insert(list, kind)
		end
		table.sort(list)
		return list
	end

	-- Build an animal. Every part is anchored and unwelded; callers weld or move it.
	function Animals.build(kind: string): Model
		local builder = BUILDERS[kind] or BUILDERS.Monkey
		local model = Instance.new("Model")
		model.Name = kind

		local function add(name: string, size: Vector3, position: Vector3, color: Color3, rotation: CFrame?): Part
			local part = Instance.new("Part")
			part.Name = name
			part.Size = size
			part.CFrame = CFrame.new(position) * (rotation or CFrame.identity)
			part.Color = color
			part.Material = Enum.Material.SmoothPlastic
			part.TopSurface = Enum.SurfaceType.Smooth
			part.BottomSurface = Enum.SurfaceType.Smooth
			part.Anchored = true
			part.CanCollide = false
			part.CanTouch = false
			part.Parent = model
			return part
		end

		builder(add)
		model.WorldPivot = CFrame.identity
		return model
	end

	return Animals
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

-- ===== Avatar =====
local Avatar = (function()
	-- Dresses every player as their Animal SWAT animal. The normal Roblox body
	-- stays underneath (it does the walking and gets hit), but it's made
	-- invisible and the low-poly animal is welded on top.

	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local StarterPlayer = game:GetService("StarterPlayer")


	local Avatar = {}

	local function dress(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10)
		local root = character:WaitForChild("HumanoidRootPart", 10)
		if not humanoid or not humanoid:IsA("Humanoid") or not root or not root:IsA("BasePart") then
			return
		end

		humanoid.MaxHealth = Config.Player.MaxHealth
		humanoid.Health = Config.Player.MaxHealth
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None

		-- Hide the normal body, hats, clothes and face.
		for _, item in character:GetDescendants() do
			if item:IsA("Accessory") or item:IsA("Clothing") or item:IsA("ShirtGraphic") then
				item:Destroy()
			elseif item:IsA("Decal") and item.Parent and item.Parent.Name == "Head" then
				item:Destroy()
			elseif item:IsA("BasePart") then
				item.Transparency = 1
			end
		end
		character.DescendantAdded:Connect(function(item)
			if item:IsA("Accessory") then
				task.defer(item.Destroy, item)
			end
		end)

		local kind = character:GetAttribute("Animal") or Config.PlayerAnimal
		local costume = Animals.build(kind)
		costume.Name = "Costume"

		-- Feet of the costume on the floor, under the root part.
		local feetDrop = humanoid.HipHeight + root.Size.Y / 2
		if humanoid.RigType == Enum.HumanoidRigType.R6 then
			feetDrop = root.Size.Y / 2 + 2 -- R6 legs are 2 studs
		end
		costume:PivotTo(root.CFrame * CFrame.new(0, -feetDrop, 0))

		for _, part in costume:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = false
				part.Massless = true
				part.CanQuery = false -- shots hit the (invisible) body underneath
				part.CastShadow = true
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = root
				weld.Part1 = part
				weld.Parent = part
			end
		end
		costume.Parent = character
	end

	function Avatar.start()
		-- An empty "Health" script switches off Roblox's slow health regen.
		local characterScripts = StarterPlayer:FindFirstChildOfClass("StarterCharacterScripts")
		if characterScripts and not characterScripts:FindFirstChild("Health") then
			local noRegen = Instance.new("Script")
			noRegen.Name = "Health"
			noRegen.Parent = characterScripts
		end

		local function onPlayer(player: Player)
			player.CharacterAdded:Connect(function(character)
				task.spawn(dress, character)
			end)
			if player.Character then
				task.spawn(dress, player.Character)
			end
		end
		Players.PlayerAdded:Connect(onPlayer)
		for _, player in Players:GetPlayers() do
			onPlayer(player)
		end
	end

	return Avatar
end)()

-- ===== Enemies =====
local Enemies = (function()
	-- The goat gang. Each goat stands guard in a room, looking around.
	-- When it sees you (or hears a door get kicked nearby) it turns, takes a
	-- moment to react, then shoots. Everything it does runs on game time, so
	-- slow motion after a breach gives you a window to drop them, and their
	-- bullets crawl through the air where you can dodge them.

	local CollectionService = game:GetService("CollectionService")
	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")
	local SoundService = game:GetService("SoundService")
	local Workspace = game:GetService("Workspace")


	local E = Config.Enemies

	local Enemies = {}

	type Enemy = {
		model: Model,
		room: number,
		position: Vector3, -- feet
		yaw: number, -- facing, radians
		homeYaw: number,
		health: number,
		alive: boolean,
		alertTimer: number?, -- counts down to the first shot
		target: Player?,
		fireTimer: number,
		lookTimer: number,
		fallen: number, -- 0..1 how far it has toppled after dying
	}

	type Bullet = {
		part: BasePart,
		position: Vector3,
		velocity: Vector3,
		travelled: number,
	}

	local enemies: { Enemy } = {}
	local bullets: { Bullet } = {}
	local folder: Folder? = nil
	local deathListeners: { (number) -> () } = {}

	local SHOT_SOUND = "rbxasset://sounds/paintball.wav"
	local HIT_SOUND = "rbxasset://sounds/hit.wav"
	local EYE_HEIGHT = 4.4

	local function playSound(id: string, at: BasePart, speed: number, volume: number)
		local sound = Instance.new("Sound")
		sound.SoundId = id
		sound.PlaybackSpeed = speed
		sound.Volume = volume
		sound.RollOffMaxDistance = 150
		local group = SoundService:FindFirstChild("World")
		if group and group:IsA("SoundGroup") then
			sound.SoundGroup = group
		end
		sound.Parent = at
		sound:Play()
		task.delay(3, function()
			sound:Destroy()
		end)
	end

	local function headOf(player: Player): (BasePart?, Humanoid?)
		local character = player.Character
		local head = character and character:FindFirstChild("Head")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if head and head:IsA("BasePart") and humanoid and humanoid.Health > 0 then
			return head, humanoid
		end
		return nil, nil
	end

	local function rayParams(): RaycastParams
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local exclude: { Instance } = {}
		if folder then
			table.insert(exclude, folder)
		end
		params.FilterDescendantsInstances = exclude
		return params
	end

	local function canSee(enemy: Enemy, player: Player): boolean
		local head = headOf(player)
		if not head then
			return false
		end
		local eye = enemy.position + Vector3.new(0, EYE_HEIGHT, 0)
		local toPlayer = head.Position - eye
		if toPlayer.Magnitude > E.SightRange then
			return false
		end
		local facing = Vector3.new(-math.sin(enemy.yaw), 0, -math.cos(enemy.yaw))
		local flat = Vector3.new(toPlayer.X, 0, toPlayer.Z)
		local close = flat.Magnitude < 6
		if not close and flat.Unit:Dot(facing) < math.cos(math.rad(E.SightAngle)) then
			return false
		end
		local result = Workspace:Raycast(eye, toPlayer, rayParams())
		return result ~= nil and result.Instance:IsDescendantOf(player.Character :: Model)
	end

	local function alert(enemy: Enemy, player: Player, reaction: number)
		if not enemy.alive then
			return
		end
		enemy.target = player
		if enemy.alertTimer == nil then
			enemy.alertTimer = reaction
			enemy.fireTimer = 0
		end
	end

	local function place(enemy: Enemy)
		local tilt = CFrame.Angles(-enemy.fallen * math.pi / 2, 0, 0)
		enemy.model:PivotTo(CFrame.new(enemy.position) * CFrame.Angles(0, enemy.yaw, 0) * tilt)
	end

	local function fire(enemy: Enemy, head: BasePart)
		local muzzle = enemy.model:FindFirstChild("Gun") :: BasePart?
		local origin = if muzzle
			then (muzzle.CFrame * CFrame.new(0, 0, -muzzle.Size.Z / 2 - 0.3)).Position
			else enemy.position + Vector3.new(0, 2.7, 0)
		local aim = (head.Position - Vector3.new(0, 0.6, 0) - origin).Unit
		local spread = math.rad(E.Spread)
		local wobble = CFrame.Angles((math.random() - 0.5) * 2 * spread, (math.random() - 0.5) * 2 * spread, 0)
		local direction = (CFrame.lookAt(Vector3.zero, aim) * wobble).LookVector

		local part = Instance.new("Part")
		part.Name = "Bullet"
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Size = Vector3.new(0.22, 0.22, 1.8)
		part.Material = Enum.Material.Neon
		part.Color = Color3.fromRGB(255, 214, 90)
		part.CFrame = CFrame.lookAt(origin, origin + direction)
		part.Parent = folder

		table.insert(bullets, { part = part, position = origin, velocity = direction * E.BulletSpeed, travelled = 0 })
		if muzzle then
			playSound(SHOT_SOUND, muzzle, 0.8, 0.8)
		end
	end

	local function updateEnemy(enemy: Enemy, step: number)
		if not enemy.alive then
			if enemy.fallen < 1 then
				enemy.fallen = math.min(1, enemy.fallen + step * 3)
				place(enemy)
			end
			return
		end

		-- Look for players.
		if enemy.target == nil or not headOf(enemy.target) then
			enemy.target = nil
			enemy.alertTimer = nil
			for _, player in Players:GetPlayers() do
				if canSee(enemy, player) then
					alert(enemy, player, E.ReactionTime)
					break
				end
			end
		end

		local desiredYaw = enemy.homeYaw
		local target = enemy.target
		local head = target and headOf(target)
		if head then
			local flat = head.Position - enemy.position
			desiredYaw = math.atan2(-flat.X, -flat.Z)
		else
			-- Idle: glance around now and then.
			enemy.lookTimer -= step
			if enemy.lookTimer <= 0 then
				enemy.lookTimer = 2 + math.random() * 3
				enemy.homeYaw += (math.random() - 0.5) * math.rad(120)
			end
		end

		local diff = (desiredYaw - enemy.yaw + math.pi) % (2 * math.pi) - math.pi
		local turn = math.clamp(diff, -E.TurnSpeed * step, E.TurnSpeed * step)
		enemy.yaw += turn
		place(enemy)

		if head and enemy.alertTimer then
			enemy.alertTimer -= step
			if enemy.alertTimer <= 0 and math.abs(diff) < math.rad(25) then
				enemy.fireTimer -= step
				if enemy.fireTimer <= 0 and target and canSee(enemy, target) then
					enemy.fireTimer = E.FireInterval * (0.8 + math.random() * 0.4)
					fire(enemy, head)
				end
			end
		end
	end

	local function updateBullets(step: number)
		local params = rayParams()
		for i = #bullets, 1, -1 do
			local bullet = bullets[i]
			local move = bullet.velocity * step
			local result = Workspace:Raycast(bullet.position, move, params)
			local done = false
			if result then
				local model = result.Instance:FindFirstAncestorOfClass("Model")
				local humanoid = model and model:FindFirstChildOfClass("Humanoid")
				if humanoid and Players:GetPlayerFromCharacter(model) then
					humanoid:TakeDamage(E.BulletDamage)
					playSound(HIT_SOUND, result.Instance :: BasePart, 1.1, 0.7)
				end
				done = true
			else
				bullet.position += move
				bullet.travelled += move.Magnitude
				bullet.part.CFrame = CFrame.lookAt(bullet.position, bullet.position + bullet.velocity)
				done = bullet.travelled > 250
			end
			if done then
				bullet.part:Destroy()
				table.remove(bullets, i)
			end
		end
	end

	-- Put a goat at each of the given floor spots in a room, facing random ways.
	function Enemies.spawn(parent: Instance, roomIndex: number, spots: { Vector3 }, rng: Random)
		if not folder or folder.Parent ~= parent then
			local f = Instance.new("Folder")
			f.Name = "Enemies"
			f.Parent = parent
			folder = f
		end
		for _, spot in spots do
			local model = Animals.build("Goat")
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") then
					part.CanQuery = true -- so shots can hit it
				end
			end
			CollectionService:AddTag(model, Config.EnemyTag)
			local yaw = rng:NextNumber(0, math.pi * 2)
			local enemy: Enemy = {
				model = model,
				room = roomIndex,
				position = Vector3.new(spot.X, 0, spot.Z),
				yaw = yaw,
				homeYaw = yaw,
				health = E.Health,
				alive = true,
				alertTimer = nil,
				target = nil,
				fireTimer = 0,
				lookTimer = rng:NextNumber(1, 4),
				fallen = 0,
			}
			model:SetAttribute("Health", enemy.health)
			place(enemy)
			model.Parent = folder
			table.insert(enemies, enemy)
		end
	end

	-- Remove every goat and bullet (before a floor is thrown away).
	function Enemies.clear()
		for _, bullet in bullets do
			bullet.part:Destroy()
		end
		table.clear(bullets)
		table.clear(enemies)
		if folder then
			folder:Destroy()
			folder = nil
		end
	end

	function Enemies.aliveIn(roomIndex: number): number
		local count = 0
		for _, enemy in enemies do
			if enemy.alive and enemy.room == roomIndex then
				count += 1
			end
		end
		return count
	end

	function Enemies.totalIn(roomIndex: number): number
		local count = 0
		for _, enemy in enemies do
			if enemy.room == roomIndex then
				count += 1
			end
		end
		return count
	end

	function Enemies.aliveCount(): number
		local count = 0
		for _, enemy in enemies do
			if enemy.alive then
				count += 1
			end
		end
		return count
	end

	function Enemies.onDeath(listener: (number) -> ())
		table.insert(deathListeners, listener)
	end

	local function find(model: Model): Enemy?
		for _, enemy in enemies do
			if enemy.model == model then
				return enemy
			end
		end
		return nil
	end

	-- Called by Combat when a player's shot lands. Returns true if it killed.
	function Enemies.damage(model: Model, amount: number, shooter: Player?): boolean
		local enemy = find(model)
		if not enemy or not enemy.alive then
			return false
		end
		enemy.health -= amount
		model:SetAttribute("Health", math.max(0, enemy.health))
		if enemy.health > 0 then
			-- Getting shot means you know where the shooter is.
			if shooter then
				alert(enemy, shooter, E.ReactionTime * 0.6)
			end
			return false
		end
		enemy.alive = false
		CollectionService:RemoveTag(model, Config.EnemyTag)
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.CanQuery = false
			end
		end
		local body = model:FindFirstChild("Body")
		if body and body:IsA("BasePart") then
			playSound(HIT_SOUND, body, 0.7, 1)
		end
		for _, listener in deathListeners do
			task.spawn(listener, enemy.room)
		end
		return true
	end

	-- A door got kicked: goats close enough hear it and turn to face the kicker.
	function Enemies.heardBreach(player: Player, at: Vector3)
		for _, enemy in enemies do
			if enemy.alive and (enemy.position - at).Magnitude <= E.HearKickRange then
				alert(enemy, player, E.KickReactionTime)
			end
		end
	end

	function Enemies.start()
		RunService.Heartbeat:Connect(function(dt)
			local step = dt * TimeScale.get()
			for _, enemy in enemies do
				updateEnemy(enemy, step)
			end
			updateBullets(step)
		end)
	end

	return Enemies
end)()

-- ===== Combat =====
local Combat = (function()
	-- Server side of the player's gun: checks each shot and applies damage.
	-- The client shows the shot right away; the server re-traces it from the
	-- player's head so nobody can hit what they can't see.

	local CollectionService = game:GetService("CollectionService")
	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Workspace = game:GetService("Workspace")


	local G = Config.Gun

	local Combat = {}

	local lastShot: { [Player]: number } = {}
	local killListeners: { (Player) -> () } = {}

	local function onShoot(player: Player, origin: unknown, direction: unknown)
		if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" then
			return
		end
		local character = player.Character
		local head = character and character:FindFirstChild("Head")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not character or not head or not head:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
			return
		end
		-- Allow a little lag, but not shots from across the map or faster than the gun fires.
		local now = os.clock()
		if now - (lastShot[player] or 0) < G.FireInterval * 0.7 then
			return
		end
		lastShot[player] = now
		if (origin - head.Position).Magnitude > 8 or direction.Magnitude < 0.5 then
			return
		end

		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { character }
		local result = Workspace:Raycast(origin, direction.Unit * G.Range, params)
		if not result then
			return
		end
		local model = result.Instance:FindFirstAncestorOfClass("Model")
		if not model or not CollectionService:HasTag(model, Config.EnemyTag) then
			return
		end
		-- Anything from the bandana up counts as the head (enemies stand with their feet at the pivot).
		local headshot = result.Position.Y - model:GetPivot().Position.Y >= 3.7
		local damage = G.Damage * (if headshot then G.HeadshotMultiplier else 1)
		local killed = Enemies.damage(model, damage, player)

		local remote = ReplicatedStorage.Remotes:FindFirstChild("ShotHit")
		if remote and remote:IsA("RemoteEvent") then
			remote:FireClient(player, killed, headshot)
		end
		if killed then
			for _, listener in killListeners do
				task.spawn(listener, player)
			end
		end
	end

	function Combat.onKill(listener: (Player) -> ())
		table.insert(killListeners, listener)
	end

	function Combat.start()
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		if not remotes then
			remotes = Instance.new("Folder")
			remotes.Name = "Remotes"
			remotes.Parent = ReplicatedStorage
		end
		local shoot = Instance.new("RemoteEvent")
		shoot.Name = "Shoot"
		shoot.Parent = remotes
		local hit = Instance.new("RemoteEvent")
		hit.Name = "ShotHit"
		hit.Parent = remotes

		shoot.OnServerEvent:Connect(onShoot)
		Players.PlayerRemoving:Connect(function(player)
			lastShot[player] = nil
		end)
	end

	return Combat
end)()

-- ===== Build =====
local Build = (function()
	-- Small building helpers shared by the test hallway and the tower floors:
	-- plain blocks, walls with doorways, kickable doors, lamps, crates and signs.

	local CollectionService = game:GetService("CollectionService")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")


	local Build = {}

	Build.WALL_HEIGHT = 14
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

	-- New Studio places come with an Atmosphere that fills indoor scenes with
	-- haze. At night that haze turns everything black, so thin it right out.
	function Build.clearAtmosphere()
		for _, item in game:GetService("Lighting"):GetChildren() do
			if item:IsA("Atmosphere") then
				item.Density = 0
				item.Haze = 0
				item.Glare = 0
			end
		end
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

-- ===== Furniture =====
local Furniture = (function()
	-- Office furniture, built from blocks in the same chunky low-poly style as
	-- the animals: desks with typewriters and old monitors, chairs, filing
	-- cabinets, potted plants and fluorescent strip lights.
	--
	-- Every piece is built at a floor position with a yaw (turn) in radians,
	-- and faces -Z before turning.


	local Furniture = {}

	local DESK_TOP = Color3.fromRGB(198, 188, 162)
	local DESK_BODY = Color3.fromRGB(176, 166, 140)
	local METAL = Color3.fromRGB(48, 50, 54)
	local DRAWER_LINE = Color3.fromRGB(110, 104, 88)
	local CABINET = Color3.fromRGB(184, 178, 160)
	local POT = Color3.fromRGB(96, 60, 42)
	local LEAF = Color3.fromRGB(52, 96, 48)

	local function piece(
		parent: Instance,
		name: string,
		size: Vector3,
		base: CFrame,
		offset: Vector3,
		color: Color3,
		material: Enum.Material?,
		rotation: CFrame?
	): Part
		return Build.block(parent, name, size, base * CFrame.new(offset) * (rotation or CFrame.identity), color, material)
	end

	-- A desk facing -Z: you sit on its +Z side. About 6 x 3 studs.
	function Furniture.desk(parent: Instance, position: Vector3, yaw: number, rng: Random)
		local base = CFrame.new(position) * CFrame.Angles(0, yaw, 0)
		piece(parent, "DeskTop", Vector3.new(6, 0.3, 2.8), base, Vector3.new(0, 3.05, 0), DESK_TOP, Enum.Material.Wood)
		-- Drawer pedestal on one side, a metal leg panel on the other.
		local side = if rng:NextNumber() < 0.5 then 1 else -1
		piece(parent, "Drawers", Vector3.new(2, 2.9, 2.6), base, Vector3.new(side * 1.9, 1.45, 0), DESK_BODY)
		for i = 1, 3 do
			piece(
				parent,
				"DrawerLine",
				Vector3.new(1.8, 0.08, 0.05),
				base,
				Vector3.new(side * 1.9, 0.3 + i * 0.85, 1.31),
				DRAWER_LINE
			)
		end
		piece(parent, "DeskLeg", Vector3.new(0.3, 2.9, 2.4), base, Vector3.new(-side * 2.75, 1.45, 0), METAL, Enum.Material.Metal)
		piece(parent, "ModestyPanel", Vector3.new(5.6, 1.4, 0.15), base, Vector3.new(0, 2.2, -1.2), DESK_BODY)

		-- Something on the desk.
		local roll = rng:NextNumber()
		if roll < 0.4 then
			-- Typewriter.
			piece(parent, "Typewriter", Vector3.new(1.8, 0.5, 1.3), base, Vector3.new(-0.6, 3.45, 0.2), METAL)
			piece(parent, "Paper", Vector3.new(1.2, 0.8, 0.05), base, Vector3.new(-0.6, 3.95, -0.25), Color3.fromRGB(236, 232, 220))
		elseif roll < 0.8 then
			-- Chunky old monitor.
			piece(parent, "Monitor", Vector3.new(1.7, 1.4, 1.5), base, Vector3.new(-0.4, 3.9, -0.3), Color3.fromRGB(206, 200, 180))
			local screen = piece(
				parent,
				"Screen",
				Vector3.new(1.3, 1.0, 0.05),
				base,
				Vector3.new(-0.4, 3.95, 0.46),
				Color3.fromRGB(60, 140, 90),
				Enum.Material.Neon
			)
			screen.Transparency = 0.15
		else
			-- Paper trays and a phone.
			piece(parent, "Tray", Vector3.new(1.3, 0.4, 1.0), base, Vector3.new(1.4, 3.4, -0.4), METAL)
			piece(parent, "Phone", Vector3.new(0.9, 0.3, 0.7), base, Vector3.new(-1.2, 3.35, 0.3), Color3.fromRGB(30, 30, 34))
		end

		-- Chair on the sitting side, a bit pushed out or turned.
		if rng:NextNumber() < 0.85 then
			local chairYaw = math.rad(rng:NextNumber(-25, 25))
			local chair = base * CFrame.new(rng:NextNumber(-0.6, 0.6), 0, 2.4) * CFrame.Angles(0, chairYaw, 0)
			piece(parent, "Seat", Vector3.new(1.7, 0.3, 1.6), chair, Vector3.new(0, 1.8, 0), Color3.fromRGB(70, 64, 58), Enum.Material.Fabric)
			piece(parent, "ChairBack", Vector3.new(1.7, 1.7, 0.25), chair, Vector3.new(0, 2.9, 0.75), Color3.fromRGB(70, 64, 58), Enum.Material.Fabric)
			piece(parent, "ChairPost", Vector3.new(0.3, 1.6, 0.3), chair, Vector3.new(0, 0.85, 0), METAL, Enum.Material.Metal)
			piece(parent, "ChairFoot", Vector3.new(1.6, 0.15, 1.6), chair, Vector3.new(0, 0.08, 0), METAL, Enum.Material.Metal)
		end
	end

	-- A tall filing cabinet with its drawers facing -Z.
	function Furniture.cabinet(parent: Instance, position: Vector3, yaw: number)
		local base = CFrame.new(position) * CFrame.Angles(0, yaw, 0)
		piece(parent, "Cabinet", Vector3.new(2.2, 4.6, 2.0), base, Vector3.new(0, 2.3, 0), CABINET, Enum.Material.Metal)
		for i = 1, 3 do
			piece(parent, "DrawerLine", Vector3.new(2.0, 0.08, 0.05), base, Vector3.new(0, i * 1.45, -1.01), DRAWER_LINE)
			piece(parent, "DrawerHandle", Vector3.new(0.6, 0.15, 0.1), base, Vector3.new(0, i * 1.45 - 0.6, -1.03), METAL)
		end
	end

	-- A potted plant: a pot with a few big leaves sticking out at angles.
	function Furniture.plant(parent: Instance, position: Vector3, rng: Random)
		local base = CFrame.new(position) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
		piece(parent, "Pot", Vector3.new(1.5, 1.5, 1.5), base, Vector3.new(0, 0.75, 0), POT, Enum.Material.Concrete)
		local leaves = rng:NextInteger(4, 6)
		for i = 1, leaves do
			local turn = (i / leaves) * math.pi * 2
			local lean = math.rad(rng:NextNumber(18, 38))
			local height = rng:NextNumber(2.2, 3.4)
			local leaf = base * CFrame.Angles(0, turn, 0) * CFrame.new(0, 1.5, 0) * CFrame.Angles(lean, 0, 0)
			Build.block(parent, "Leaf", Vector3.new(0.9, height, 0.15), leaf * CFrame.new(0, height / 2, 0), LEAF, Enum.Material.Grass)
		end
	end

	-- A fluorescent strip light on the ceiling. Only some cast shadows, to keep it fast.
	function Furniture.stripLight(parent: Instance, position: Vector3, along: "X" | "Z", color: Color3, shadows: boolean)
		local size = if along == "X" then Vector3.new(6, 0.2, 0.7) else Vector3.new(0.7, 0.2, 6)
		local strip = Build.block(
			parent,
			"StripLight",
			size,
			CFrame.new(position.X, Build.WALL_HEIGHT - 0.1, position.Z),
			Color3.fromRGB(240, 248, 240),
			Enum.Material.Neon
		)
		strip.CanCollide = false
		strip.CastShadow = false
		local light = Instance.new("SurfaceLight")
		light.Face = Enum.NormalId.Bottom
		light.Angle = 120
		light.Range = 24
		light.Brightness = 1.1
		light.Color = color
		light.Shadows = shadows
		light.Parent = strip
	end

	return Furniture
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
		Build.clearAtmosphere()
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
		doorways: { Vector3 }, -- doorway centres on this room's walls
		blocked: { { number } }, -- furniture footprints {x0, x1, z0, z1}, for placing goats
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
			name = "Offices",
			wall = Color3.fromRGB(92, 102, 76),
			wallMaterial = Enum.Material.SmoothPlastic,
			floor = Color3.fromRGB(70, 72, 76),
			floorMaterial = Enum.Material.Fabric,
			ceiling = Color3.fromRGB(56, 58, 54),
			door = Color3.fromRGB(104, 80, 58),
			light = Color3.fromRGB(214, 232, 222),
			ambient = Color3.fromRGB(40, 46, 40),
		},
		{
			name = "Apartments",
			wall = Color3.fromRGB(150, 146, 136),
			wallMaterial = Enum.Material.Concrete,
			floor = Color3.fromRGB(62, 64, 68),
			floorMaterial = Enum.Material.Slate,
			ceiling = Color3.fromRGB(110, 108, 102),
			door = Color3.fromRGB(52, 78, 82),
			light = Color3.fromRGB(255, 226, 180),
			ambient = Color3.fromRGB(46, 46, 52),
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
			ambient = Color3.fromRGB(44, 40, 36),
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

	local function nearDoorway(room: Room, x: number, z: number, distance: number): boolean
		for _, doorway in room.doorways do
			if math.abs(doorway.X - x) < distance and math.abs(doorway.Z - z) < distance then
				return true
			end
		end
		return false
	end

	-- Things that stand against the walls: filing cabinets, and plants in the corners.
	-- Nothing goes within reach of a doorway.
	local function furnishWalls(parent: Instance, room: Room, rng: Random, cabinets: boolean)
		local inset = 1.6
		for _, corner in {
			Vector3.new(room.x0 + inset, 0, room.z0 + inset),
			Vector3.new(room.x1 - inset, 0, room.z0 + inset),
			Vector3.new(room.x0 + inset, 0, room.z1 - inset),
			Vector3.new(room.x1 - inset, 0, room.z1 - inset),
		} do
			if rng:NextNumber() < 0.55 and not nearDoorway(room, corner.X, corner.Z, 6) then
				Furniture.plant(parent, corner, rng)
			end
		end
		if not cabinets then
			return
		end

		-- A run of cabinets along one or two walls, facing into the room.
		local walls = {
			{ axis = "X", fixed = room.z0 + 1.5, from = room.x0, to = room.x1, yaw = math.pi },
			{ axis = "X", fixed = room.z1 - 1.5, from = room.x0, to = room.x1, yaw = 0 },
			{ axis = "Z", fixed = room.x0 + 1.5, from = room.z0, to = room.z1, yaw = -math.pi / 2 },
			{ axis = "Z", fixed = room.x1 - 1.5, from = room.z0, to = room.z1, yaw = math.pi / 2 },
		}
		shuffle(walls, rng)
		for w = 1, rng:NextInteger(1, 2) do
			local wall = walls[w]
			local count = rng:NextInteger(2, 4)
			local length = count * 2.3
			local span = wall.to - wall.from - 8
			if span > length then
				local start = wall.from + 4 + rng:NextNumber(0, span - length)
				for i = 0, count - 1 do
					local along = start + 1.15 + i * 2.3
					local x = if wall.axis == "X" then along else wall.fixed
					local z = if wall.axis == "X" then wall.fixed else along
					if not nearDoorway(room, x, z, 6) then
						Furniture.cabinet(parent, Vector3.new(x, 0, z), wall.yaw)
					end
				end
			end
		end
	end

	-- Office rooms: open-plan desk rows, a manager's office, or a records room.
	local function furnishOffice(parent: Instance, room: Room, rng: Random)
		local ix0, ix1 = room.x0 + 5, room.x1 - 5
		local iz0, iz1 = room.z0 + 5, room.z1 - 5
		local width, depth = ix1 - ix0, iz1 - iz0
		local cx, cz = room.center.X, room.center.Z
		local roll = rng:NextNumber()

		if roll < 0.6 and width >= 8 and depth >= 7 then
			-- Open plan: rows of desks with aisles between.
			local columns = math.max(1, math.floor((width + 4) / 10))
			local rows = math.max(1, math.floor((depth + 4) / 8.5))
			local stepX = if columns > 1 then (width - 6) / (columns - 1) else 0
			local stepZ = if rows > 1 then (depth - 4) / (rows - 1) else 0
			for c = 0, columns - 1 do
				for r = 0, rows - 1 do
					local x = if columns > 1 then ix0 + 3 + c * stepX else cx
					local z = if rows > 1 then iz0 + 2 + r * stepZ else cz
					if rng:NextNumber() < 0.88 and not nearDoorway(room, x, z, 8) then
						local yaw = (if r % 2 == 0 then 0 else math.pi) + math.rad(rng:NextNumber(-4, 4))
						Furniture.desk(parent, Vector3.new(x, 0, z), yaw, rng)
					end
				end
			end
			furnishWalls(parent, room, rng, rng:NextNumber() < 0.5)
		elseif roll < 0.85 then
			-- Manager's office: one desk in the middle, cabinets and plants round the edge.
			local yaw = rng:NextInteger(0, 3) * math.pi / 2
			Furniture.desk(parent, Vector3.new(cx, 0, cz), yaw, rng)
			furnishWalls(parent, room, rng, true)
		else
			-- Records room: back-to-back rows of filing cabinets.
			local alongX = width >= depth
			local lines = math.max(1, math.floor((if alongX then depth else width) / 9))
			for l = 1, lines do
				local t = l / (lines + 1)
				local length = (if alongX then width else depth) * 0.7
				local count = math.max(1, math.floor(length / 2.3))
				for i = 0, count - 1 do
					local along = -length / 2 + 1.15 + i * 2.3
					for _, back in { -1, 1 } do
						local position = if alongX
							then Vector3.new(cx + along, 0, iz0 + depth * t + back * 1.05)
							else Vector3.new(ix0 + width * t + back * 1.05, 0, cz + along)
						local yaw = if alongX then (if back > 0 then 0 else math.pi) else (if back > 0 then -math.pi / 2 else math.pi / 2)
						Furniture.cabinet(parent, position, yaw)
					end
				end
			end
			furnishWalls(parent, room, rng, false)
		end
	end

	-- Record where furniture stands so goats aren't put inside a desk.
	local function recordBlocked(room: Room, folder: Instance)
		for _, part in folder:GetDescendants() do
			if part:IsA("BasePart") and part.Position.Y < 6 then
				-- World-space footprint of the (possibly turned) part.
				local cf, half = part.CFrame, part.Size / 2
				local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
				local ex = math.abs(r.X) * half.X + math.abs(u.X) * half.Y + math.abs(l.X) * half.Z
				local ez = math.abs(r.Z) * half.X + math.abs(u.Z) * half.Y + math.abs(l.Z) * half.Z
				local p = cf.Position
				table.insert(room.blocked, { p.X - ex, p.X + ex, p.Z - ez, p.Z + ez })
			end
		end
	end

	-- A random clear spot in a room, away from walls, doorways and furniture.
	function FloorGen.freeSpot(room: Room, rng: Random, clearance: number): Vector3
		local margin = 5
		local best = room.center
		for _ = 1, 40 do
			local x = rng:NextNumber(room.x0 + margin, room.x1 - margin)
			local z = rng:NextNumber(room.z0 + margin, room.z1 - margin)
			local ok = not nearDoorway(room, x, z, 4)
			if ok then
				for _, rect in room.blocked do
					if x > rect[1] - clearance and x < rect[2] + clearance and z > rect[3] - clearance and z < rect[4] + clearance then
						ok = false
						break
					end
				end
			end
			if ok then
				return Vector3.new(x, 0, z)
			end
			best = Vector3.new(x, 0, z)
		end
		return best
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
					doorways = {},
					blocked = {},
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
				table.insert(rooms[edge.a].doorways, doorway.Position)
				table.insert(rooms[edge.b].doorways, doorway.Position)
				Build.doorTrim(structure, doorway)
				if rng:NextNumber() < settings.doorChance then
					doorCount += 1
					Build.door(doors, doorway, "Door" .. doorCount, theme.door)
				end
			end
			Build.wall(structure, edge.axis, edge.fixed, edge.from, edge.to, gaps, theme.wall, theme.wallMaterial)
		end

		-- Rooms: strip lights in a grid, then furniture. The start and stairs rooms
		-- keep their middle clear and only get things along the walls.
		for _, room in rooms do
			local width, depth = room.x1 - room.x0, room.z1 - room.z0
			local along: "X" | "Z" = if width >= depth then "X" else "Z"
			local nx = math.max(1, math.floor(width / 14 + 0.5))
			local nz = math.max(1, math.floor(depth / 14 + 0.5))
			for i = 1, nx do
				for j = 1, nz do
					local x = room.x0 + width * (i - 0.5) / nx
					local z = room.z0 + depth * (j - 0.5) / nz
					-- Only the light nearest the middle casts shadows, to keep it fast.
					local shadows = i == math.ceil(nx / 2) and j == math.ceil(nz / 2)
					Furniture.stripLight(props, Vector3.new(x, 0, z), along, theme.light, shadows)
				end
			end

			local folder = Instance.new("Folder")
			folder.Name = "Room" .. room.index
			folder.Parent = props
			if room.index == startRoom or room.index == exitRoom then
				furnishWalls(folder, room, rng, theme.name == "Offices")
			elseif theme.name == "Offices" then
				furnishOffice(folder, room, rng)
			else
				furnish(folder, room, rng, theme)
				furnishWalls(folder, room, rng, false)
			end
			recordBlocked(room, folder)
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
		Build.clearAtmosphere()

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
	-- A room is cleared once every goat in it is down. Rooms with nobody in
	-- them clear when a player walks in. If every player goes down, the floor
	-- restarts with the same layout.
	--
	-- The HUD reads these attributes on ReplicatedStorage:
	--   Floor, FloorCount, FloorTheme, RoomsCleared, RoomsTotal, ExitOpen, EnemiesLeft,
	--   FloorStartedAt, FloorFinishedAt (server time, 0 while the floor is running)
	-- and the "LevelEvent" remote sends one-off moments: FadeOut, FloorStart,
	-- RoomCleared, ExitOpen, Down, TowerCleared.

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
	local visited: { [number]: boolean } = {}
	local clearedCount = 0
	local exitOpen = false
	local busy = true -- true while switching floors

	-- Stats for the results screen.
	local runStartedAt = 0
	local floorTimes: { number } = {}
	local doorsKicked = 0
	local kills = 0
	local restarts = 0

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

	-- A room is clear when all its goats are down, and you've been in it
	-- (or it had goats, which you dropped from the doorway).
	local function isRoomClear(room: any): boolean
		if Enemies.aliveIn(room.index) > 0 then
			return false
		end
		return visited[room.index] == true or Enemies.totalIn(room.index) > 0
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
		Enemies.clear()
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
		local rng = Random.new(seed + number * 7919)
		floor = FloorGen.build(tower, number, rng)
		cleared = {}
		visited = {}
		clearedCount = 0
		exitOpen = false

		local info = floor :: any

		-- Goats in every room but the one you arrive in.
		local E = Config.Enemies
		local bonus = E.PerFloorBonus * (number - 1)
		local low = math.floor(E.PerRoomMin + bonus)
		local high = math.max(low, math.floor(E.PerRoomMax + bonus))
		-- A clear spot between the furniture; each goat then blocks its own spot.
		local function spotsFor(room: any, count: number): { Vector3 }
			local spots = {}
			for _ = 1, count do
				local spot = FloorGen.freeSpot(room, rng, 1.5)
				table.insert(spots, spot)
				table.insert(room.blocked, { spot.X - 1.5, spot.X + 1.5, spot.Z - 1.5, spot.Z + 1.5 })
			end
			return spots
		end
		for _, room in info.rooms do
			if room.index ~= info.startRoom then
				Enemies.spawn(tower, room.index, spotsFor(room, rng:NextInteger(low, high)), rng)
			end
		end
		-- Never an empty floor: at least one goat more than the floor number.
		local others = {}
		for _, room in info.rooms do
			if room.index ~= info.startRoom then
				table.insert(others, room)
			end
		end
		while Enemies.aliveCount() < number + 1 and #others > 0 do
			local room = others[rng:NextInteger(1, #others)]
			Enemies.spawn(tower, room.index, spotsFor(room, 1), rng)
		end
		setAttribute("EnemiesLeft", Enemies.aliveCount())
		setAttribute("Floor", number)
		setAttribute("FloorCount", #L.Floors)
		setAttribute("FloorTheme", info.theme)
		setAttribute("RoomsTotal", #info.rooms)
		setAttribute("RoomsCleared", 0)
		setAttribute("ExitOpen", false)
		setAttribute("FloorFinishedAt", 0)

		-- You start in the arrival room, so it's already clear.
		visited[info.startRoom] = true
		markCleared(info.rooms[info.startRoom])
	end

	local function startFloor(number: number, withFade: boolean, respawn: boolean?)
		busy = true
		if withFade then
			remote:FireAllClients("FadeOut")
			task.wait(L.FadeTime + 0.1)
		end
		buildFloor(number)
		for _, player in Players:GetPlayers() do
			if respawn then
				player:LoadCharacter() -- new character appears on the new spawn
			else
				placeCharacter(player)
			end
		end
		local now = Workspace:GetServerTimeNow()
		setAttribute("FloorStartedAt", now)
		if number == 1 and not respawn then
			runStartedAt = now
			floorTimes = {}
			doorsKicked = 0
			kills = 0
			restarts = 0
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
		remote:FireAllClients("TowerCleared", now - runStartedAt, floorTimes, doorsKicked, kills, restarts)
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

		for _, room in info.rooms do
			if not cleared[room.index] and isRoomClear(room) then
				markCleared(room)
			end
		end

		for _, player in Players:GetPlayers() do
			local root = rootOf(player)
			if root then
				local position = root.Position
				for _, room in info.rooms do
					if inside(room, position) then
						visited[room.index] = true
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

		Doors.onBreach(function(player, door)
			doorsKicked += 1
			local panel = door.PrimaryPart
			if panel then
				Enemies.heardBreach(player, panel.Position)
			end
		end)
		Combat.onKill(function()
			kills += 1
		end)
		Enemies.onDeath(function()
			setAttribute("EnemiesLeft", Enemies.aliveCount())
		end)

		-- Everyone down: restart this floor with the same layout.
		local function onDown()
			if busy then
				return
			end
			for _, player in Players:GetPlayers() do
				if rootOf(player) then
					return
				end
			end
			busy = true
			restarts += 1
			remote:FireAllClients("Down")
			task.wait(Config.Player.RestartDelay)
			startFloor(floorNumber, true, true)
		end
		local function watch(player: Player)
			player.CharacterAdded:Connect(function(character)
				local humanoid = character:WaitForChild("Humanoid", 10)
				if humanoid and humanoid:IsA("Humanoid") then
					humanoid.Died:Connect(function()
						task.defer(onDown)
					end)
				end
			end)
		end
		Players.PlayerAdded:Connect(watch)
		for _, player in Players:GetPlayers() do
			watch(player)
		end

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
Avatar.start()
Combat.start()
Enemies.start()
if Config.Levels.Mode == "Sandbox" then
	TestMap.build(Doors.resetAll)
else
	Levels.start()
end
