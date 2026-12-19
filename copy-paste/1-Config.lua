-- Floorbreak CONFIG. Put this in a ModuleScript named "Config" inside ReplicatedStorage.
--!strict
-- All the numbers that shape how the game feels, in one place.
-- Change a value here, then press Play in Studio to try it.

local Config = {}

Config.Movement = {
	WalkSpeed = 14, -- studs per second while walking
	SprintSpeed = 22, -- studs per second while holding Shift
	CrouchSpeed = 7, -- studs per second while crouched
	JumpPower = 38,

	-- How fast speed catches up to the target speed (higher = snappier).
	Acceleration = 18,

	-- Camera height offset while crouched or sliding (negative = lower).
	CrouchCameraDrop = -1.6,
	CrouchTransitionSpeed = 12,

	-- Slide: press crouch while sprinting.
	SlideStartSpeed = 34, -- burst speed at the start of the slide
	SlideEndSpeed = 10, -- speed when the slide runs out
	SlideDuration = 0.75, -- seconds
	SlideCooldown = 0.6, -- seconds before you can slide again
	SlideMinSpeed = 16, -- must be moving at least this fast to start a slide
}

Config.Camera = {
	BaseFov = 78,
	SprintFov = 86,
	SlideFov = 92,
	FovSpeed = 8,

	-- Head bob while moving.
	BobFrequency = 9, -- steps per second at walk speed
	BobVertical = 0.11, -- studs
	BobHorizontal = 0.07, -- studs

	-- Camera roll when strafing left/right, in degrees.
	StrafeTilt = 2.2,
	SlideTilt = 6,
	TiltSpeed = 8,

	-- Camera dip when landing from a jump or fall.
	LandingDip = 0.45, -- studs at full strength
	LandingRecover = 10,
}

Config.Breach = {
	Key = Enum.KeyCode.F,
	Range = 7, -- how close you must be to a door to kick it, in studs
	ServerRangeSlack = 4, -- extra distance the server allows for lag

	-- Slow motion after a kick.
	SlowMoScale = 0.25, -- 0.25 = world runs at quarter speed
	SlowMoHold = 2.2, -- real seconds at full slow motion
	SlowMoRampOut = 0.6, -- real seconds to blend back to normal speed

	-- How hard the door flies when kicked.
	DoorLaunchSpeed = 55,
	DoorLaunchUp = 8,
	DoorSpinSpeed = 9, -- radians per second
	Gravity = 120,
}

-- The tower: a run of floors, each one built fresh from a random layout.
-- Clear every room on a floor to unlock the stairs, then take them up.
Config.Levels = {
	-- "Tower" plays the floor-by-floor run. "Sandbox" loads the old test hallway.
	Mode = "Tower",

	-- 0 = a new random tower every run. Any other number always builds the same tower.
	Seed = 0,

	-- One entry per floor, bottom to top. Columns x rows of rooms, and the chance
	-- that a doorway between two rooms has a kickable door (the rest are open).
	Floors = {
		{ columns = 3, rows = 2, doorChance = 0.6 },
		{ columns = 3, rows = 3, doorChance = 0.65 },
		{ columns = 4, rows = 3, doorChance = 0.7 },
		{ columns = 4, rows = 4, doorChance = 0.75 },
		{ columns = 5, rows = 4, doorChance = 0.8 },
	},

	RoomMinSize = 18, -- studs; each row and column gets a random size in this range
	RoomMaxSize = 30,
	ExtraConnections = 0.25, -- share of leftover walls that get a second doorway (loops to flank through)

	FadeTime = 0.45, -- seconds to fade to black between floors
	TitleHold = 1.4, -- seconds the "FLOOR 2" title stays on screen
	TowerClearedHold = 7, -- seconds the results screen shows before a new tower starts
}

-- Animal SWAT: who you play. The bad guys are always goats. "Monkey", "Duck", "Sheep" or "Squirrel".
Config.PlayerAnimal = "Duck"

-- Your gun.
Config.Gun = {
	Damage = 34, -- three body shots drop a goat
	HeadshotMultiplier = 3, -- one shot to the head
	FireInterval = 0.16, -- seconds between shots (real time, so you shoot fast in slow motion)
	Magazine = 12,
	ReloadTime = 1.1, -- seconds
	ReloadKey = Enum.KeyCode.R,
	Range = 300,
}

-- The goat gang (the bad guys).
Config.Enemies = {
	-- How many goats per room (not counting the room you arrive in).
	-- min/max grow by PerFloorBonus each floor you climb, rounded down.
	PerRoomMin = 0,
	PerRoomMax = 1.5,
	PerFloorBonus = 0.2,

	Health = 100,
	SightRange = 80, -- studs
	SightAngle = 70, -- degrees either side of where they face
	HearKickRange = 34, -- a kicked door this close alerts them
	ReactionTime = 0.75, -- seconds from spotting you to first shot (game time: longer in slow motion)
	KickReactionTime = 1.1, -- a breach surprises them, so they take longer
	FireInterval = 1.1, -- seconds between shots (game time)
	TurnSpeed = 4, -- radians per second (game time)
	Spread = 3.5, -- degrees of aim wobble
	BulletSpeed = 120, -- studs per second (game time: bullets crawl in slow motion)
	BulletDamage = 12,
}

Config.Player = {
	MaxHealth = 100,
	RestartDelay = 2.5, -- seconds after everyone is down before the floor restarts
}

-- CollectionService tag on every living enemy model.
Config.EnemyTag = "Enemy"

-- Name of the attribute on ReplicatedStorage that holds the current time scale.
-- 1 = normal speed, 0.25 = slow motion. Every system that moves things over time
-- should multiply its delta time by this, so slow motion affects everything.
Config.TimeScaleAttribute = "TimeScale"

-- CollectionService tag that marks a model as a kickable door.
Config.DoorTag = "BreachDoor"

return Config
