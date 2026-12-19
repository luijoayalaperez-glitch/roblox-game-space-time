--!strict
-- Small building helpers shared by the test hallway and the tower floors:
-- plain blocks, walls with doorways, kickable doors, lamps, crates and signs.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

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

export type Gap = { center: number, width: number }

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
