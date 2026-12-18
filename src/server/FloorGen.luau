--!strict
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

local Config = require(ReplicatedStorage.Shared.Config)
local Build = require(script.Parent.Build)

local L = Config.Levels

local FloorGen = {}

export type Room = {
	index: number,
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	center: Vector3,
}

export type FloorInfo = {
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
