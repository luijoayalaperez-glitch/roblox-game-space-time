--!strict
-- Camera "feel": head bob, strafe/slide tilt, landing dip, FOV changes, kick punch.
--
-- Roblox's own camera script runs first each frame. We add our offset right
-- after it, then remove that offset again right before it runs next frame, so
-- the offsets never build up or fight the player's mouse.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local TimeScale = require(ReplicatedStorage.Shared.TimeScale)
local Movement = require(script.Parent.Movement)

local C = Config.Camera
local M = Config.Movement
local state = Movement.state

local CameraFeel = {}

local appliedOffset = CFrame.identity
local bobPhase = 0
local bobStrength = 0
local tilt = 0
local landingDip = 0
local fov = C.BaseFov

-- Kick punch: a quick pitch/roll jolt that springs back.
local punchPitch = 0
local punchRoll = 0
local punchPitchVel = 0
local punchRollVel = 0
local PUNCH_STIFFNESS = 140
local PUNCH_DAMPING = 14

local function approach(current: number, target: number, speed: number, dt: number): number
	return current + (target - current) * (1 - math.exp(-speed * dt))
end

-- Called by the breach code when the player kicks.
function CameraFeel.punch(pitchDegrees: number, rollDegrees: number)
	punchPitchVel += math.rad(pitchDegrees) * 18
	punchRollVel += math.rad(rollDegrees) * 18
end

local function removeOffset()
	local camera = Workspace.CurrentCamera
	if camera then
		camera.CFrame = camera.CFrame * appliedOffset:Inverse()
	end
	appliedOffset = CFrame.identity
end

local function applyOffset(dt: number)
	local camera = Workspace.CurrentCamera
	local humanoid = state.humanoid
	if not camera or not humanoid or humanoid.Health <= 0 then
		return
	end

	local scale = TimeScale.get()
	local slowMo = math.clamp((1 - scale) / (1 - Config.Breach.SlowMoScale), 0, 1)

	-- Head bob: grows with speed, off in the air or while sliding.
	local speedRatio = math.clamp(state.horizontalSpeed / M.WalkSpeed, 0, 1.6)
	local bobTarget = if state.grounded and not state.sliding then speedRatio else 0
	bobStrength = approach(bobStrength, bobTarget, 10, dt)
	if state.grounded and not state.sliding then
		local stepRate = C.BobFrequency * math.max(speedRatio, 0.6) * (1 - 0.35 * state.crouchAlpha)
		bobPhase = (bobPhase + dt * stepRate * (0.5 + 0.5 * scale)) % (math.pi * 4)
	end
	local bobY = math.sin(bobPhase) * C.BobVertical * bobStrength
	local bobX = math.cos(bobPhase * 0.5) * C.BobHorizontal * bobStrength

	-- Tilt: lean into strafes, tilt harder while sliding.
	local tiltTarget = -state.strafe * C.StrafeTilt
	if state.sliding then
		tiltTarget = C.SlideTilt * (0.4 + 0.6 * state.slideAlpha)
	end
	tilt = approach(tilt, tiltTarget, C.TiltSpeed, dt)

	-- Landing dip: drop, then recover.
	if state.landingImpulse > 0 then
		landingDip = math.max(landingDip, state.landingImpulse)
		state.landingImpulse = 0
	end
	landingDip = approach(landingDip, 0, C.LandingRecover, dt)

	-- Punch spring.
	punchPitchVel += (-punchPitch * PUNCH_STIFFNESS - punchPitchVel * PUNCH_DAMPING) * dt
	punchRollVel += (-punchRoll * PUNCH_STIFFNESS - punchRollVel * PUNCH_DAMPING) * dt
	punchPitch += punchPitchVel * dt
	punchRoll += punchRollVel * dt

	-- Field of view.
	local fovTarget = C.BaseFov
	if state.sliding then
		fovTarget = C.SlideFov
	elseif state.sprinting then
		fovTarget = C.SprintFov
	end
	fovTarget -= 8 * slowMo -- narrow a little in slow motion, feels focused
	fov = approach(fov, fovTarget, C.FovSpeed, dt)
	camera.FieldOfView = fov

	appliedOffset = CFrame.new(bobX, bobY - landingDip * C.LandingDip, 0)
		* CFrame.Angles(punchPitch, 0, math.rad(tilt) + punchRoll)
	camera.CFrame = camera.CFrame * appliedOffset
end

function CameraFeel.start()
	RunService:BindToRenderStep("FloorbreakCameraUndo", Enum.RenderPriority.Camera.Value - 1, removeOffset)
	RunService:BindToRenderStep("FloorbreakCameraFeel", Enum.RenderPriority.Camera.Value + 1, applyOffset)
end

return CameraFeel
