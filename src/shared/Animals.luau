--!strict
-- Chunky low-poly animals, built from plain blocks so they keep that old
-- console look. Each one is about 5 studs tall, stands with its feet at the
-- model's origin, and faces -Z (the way a CFrame looks).
--
-- Players wear one as a costume (server/Avatar.luau): duck cops by default.
-- The goat gang are the enemies (server/Enemies.luau).

local Animals = {}

export type Kind = "Monkey" | "Duck" | "Sheep" | "Squirrel" | "Goat"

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
