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

-- Name of the attribute on ReplicatedStorage that holds the current time scale.
-- 1 = normal speed, 0.25 = slow motion. Every system that moves things over time
-- should multiply its delta time by this, so slow motion affects everything.
Config.TimeScaleAttribute = "TimeScale"

-- CollectionService tag that marks a model as a kickable door.
Config.DoorTag = "BreachDoor"

return Config
