--!strict
-- Office furniture, built from blocks in the same chunky low-poly style as
-- the animals: desks with typewriters and old monitors, chairs, filing
-- cabinets, potted plants and fluorescent strip lights.
--
-- Every piece is built at a floor position with a yaw (turn) in radians,
-- and faces -Z before turning.

local Build = require(script.Parent.Build)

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
