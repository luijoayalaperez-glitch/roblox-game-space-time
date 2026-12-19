--!strict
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

local Build = require(script.Parent.Build)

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
