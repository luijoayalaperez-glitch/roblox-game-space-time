--!strict
-- First-person movement: walk, sprint, crouch, slide, and landing.
-- Other client modules read Movement.state to drive the camera and HUD.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local TimeScale = require(ReplicatedStorage.Shared.TimeScale)

local M = Config.Movement
local player = Players.LocalPlayer
local DEFAULT_GRAVITY = 196.2

local Movement = {}

export type State = {
	sprinting: boolean,
	crouching: boolean,
	sliding: boolean,
	grounded: boolean,
	crouchAlpha: number, -- 0 standing, 1 fully crouched (smoothed)
	horizontalSpeed: number,
	strafe: number, -- -1 (left) .. 1 (right)
	landingImpulse: number, -- 0..1, set on landing, decays in the camera
	slideAlpha: number, -- 1 at slide start, 0 at slide end
	humanoid: Humanoid?,
	rootPart: BasePart?,
}

Movement.state = {
	sprinting = false,
	crouching = false,
	sliding = false,
	grounded = true,
	crouchAlpha = 0,
	horizontalSpeed = 0,
	strafe = 0,
	landingImpulse = 0,
	slideAlpha = 0,
	humanoid = nil,
	rootPart = nil,
} :: State

local state = Movement.state

-- Input flags
local sprintHeld = false
local crouchHeld = false -- Left Ctrl (hold)
local crouchToggled = false -- C (toggle)

-- Slide data
local slideTime = 0
local slideDirection = Vector3.zero
local lastSlideEnd = -math.huge

local currentSpeed = M.WalkSpeed
local lastVerticalVelocity = 0

-- Roblox's own control module, if this place has it. Some places start
-- without it (see BackupControls.luau), so never wait on it for long.
local controls: any = nil
local controlsChecked = false
local function getControls(): any
	if not controlsChecked then
		controlsChecked = true
		local scripts = player:WaitForChild("PlayerScripts", 5)
		local module = scripts and scripts:WaitForChild("PlayerModule", 4)
		if module and module:IsA("ModuleScript") then
			local ok, playerModule = pcall(require, module)
			if ok and playerModule then
				controls = (playerModule :: any):GetControls()
			end
		end
	end
	return controls
end

-- True once we know Roblox's control module is there.
function Movement.hasDefaultControls(): boolean
	getControls()
	return controls ~= nil
end

local function wantsCrouch(): boolean
	return crouchHeld or crouchToggled
end

-- Player keeps a bit of speed in slow motion so a breach still feels in control.
local function playerTimeMultiplier(): number
	local scale = TimeScale.get()
	return 0.5 + 0.5 * scale
end

local function flatLook(): Vector3
	local camera = Workspace.CurrentCamera
	if not camera then
		return Vector3.zAxis
	end
	local look = camera.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-3 then
		return Vector3.zAxis
	end
	return flat.Unit
end

local function endSlide(keepMomentum: boolean)
	if not state.sliding then
		return
	end
	state.sliding = false
	state.slideAlpha = 0
	lastSlideEnd = os.clock()
	local c = getControls()
	if c then
		c:Enable()
	end
	if not keepMomentum then
		currentSpeed = math.min(currentSpeed, M.CrouchSpeed + 4)
	end
	-- Stay crouched if the player is still asking for it.
	state.crouching = wantsCrouch()
end

local function startSlide()
	local root = state.rootPart
	local humanoid = state.humanoid
	if not root or not humanoid then
		return
	end
	local velocity = root.AssemblyLinearVelocity
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	slideDirection = if flat.Magnitude > 1 then flat.Unit else flatLook()

	state.sliding = true
	state.sprinting = false
	state.crouching = true
	slideTime = 0
	currentSpeed = M.SlideStartSpeed

	local c = getControls()
	if c then
		c:Disable()
	end
end

local function canSlide(): boolean
	return state.grounded
		and state.sprinting
		and not state.sliding
		and state.horizontalSpeed >= M.SlideMinSpeed
		and os.clock() - lastSlideEnd >= M.SlideCooldown
end

local function onCrouchPressed()
	if canSlide() then
		startSlide()
	end
end

local function onJumpPressed()
	-- Jumping out of a slide keeps the speed: a "slide hop".
	if state.sliding and state.humanoid then
		endSlide(true)
		state.crouching = false
		crouchToggled = false
		state.humanoid.Jump = true
	end
end

local function bindInput()
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then
			return
		end
		local key = input.KeyCode
		if key == Enum.KeyCode.LeftShift then
			sprintHeld = true
			-- Sprinting cancels a toggled crouch, like most shooters.
			crouchToggled = false
		elseif key == Enum.KeyCode.LeftControl then
			crouchHeld = true
			onCrouchPressed()
		elseif key == Enum.KeyCode.C then
			if not canSlide() then
				crouchToggled = not crouchToggled
			end
			onCrouchPressed()
		elseif key == Enum.KeyCode.Space then
			onJumpPressed()
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		local key = input.KeyCode
		if key == Enum.KeyCode.LeftShift then
			sprintHeld = false
		elseif key == Enum.KeyCode.LeftControl then
			crouchHeld = false
		end
	end)
end

local function onCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart

	endSlide(false)
	state.humanoid = humanoid
	state.rootPart = root
	state.crouching = false
	state.crouchAlpha = 0
	crouchToggled = false
	currentSpeed = M.WalkSpeed

	humanoid.UseJumpPower = true
	humanoid.JumpPower = M.JumpPower
	humanoid.WalkSpeed = M.WalkSpeed

	humanoid.StateChanged:Connect(function(_, newState)
		if newState == Enum.HumanoidStateType.Landed then
			-- Stronger dip for harder landings.
			local impact = math.clamp((-lastVerticalVelocity - 20) / 60, 0, 1)
			state.landingImpulse = math.max(state.landingImpulse, impact)
		end
	end)

	humanoid.Died:Connect(function()
		endSlide(false)
	end)
end

local function update(dt: number)
	local humanoid = state.humanoid
	local root = state.rootPart
	if not humanoid or not root or humanoid.Health <= 0 then
		return
	end

	local scale = TimeScale.get()
	local timeMult = playerTimeMultiplier()
	local scaledDt = dt * timeMult

	-- Lighter gravity in slow motion makes jumps float. Only affects this client.
	Workspace.Gravity = DEFAULT_GRAVITY * (0.35 + 0.65 * scale)

	local velocity = root.AssemblyLinearVelocity
	local flatVelocity = Vector3.new(velocity.X, 0, velocity.Z)
	state.horizontalSpeed = flatVelocity.Magnitude / timeMult
	lastVerticalVelocity = velocity.Y
	state.grounded = humanoid.FloorMaterial ~= Enum.Material.Air

	-- Strafe amount for the camera tilt.
	local camera = Workspace.CurrentCamera
	if camera then
		local right = camera.CFrame.RightVector
		local walk = math.max(M.WalkSpeed * timeMult, 1)
		state.strafe = math.clamp(flatVelocity:Dot(right) / walk, -1, 1)
	end

	if state.sliding then
		slideTime += scaledDt
		local t = math.clamp(slideTime / M.SlideDuration, 0, 1)
		local eased = 1 - (1 - t) * (1 - t) -- ease out: fast start, gentle stop
		currentSpeed = M.SlideStartSpeed + (M.SlideEndSpeed - M.SlideStartSpeed) * eased
		state.slideAlpha = 1 - t
		humanoid.WalkSpeed = currentSpeed * timeMult
		humanoid:Move(slideDirection, false)
		if t >= 1 or not state.grounded and slideTime > 0.15 then
			endSlide(false)
		end
	else
		local moving = humanoid.MoveDirection.Magnitude > 0.1
		local forwardish = humanoid.MoveDirection:Dot(flatLook()) > 0.5
		state.crouching = wantsCrouch()
		state.sprinting = sprintHeld and moving and forwardish and not state.crouching

		local target = if state.crouching then M.CrouchSpeed elseif state.sprinting then M.SprintSpeed else M.WalkSpeed

		-- Smoothly chase the target speed (exponential approach).
		local alpha = 1 - math.exp(-M.Acceleration * dt)
		currentSpeed += (target - currentSpeed) * alpha
		humanoid.WalkSpeed = currentSpeed * timeMult
	end

	-- Crouch camera height (CameraOffset moves the first-person camera).
	local crouchTarget = if state.crouching or state.sliding then 1 else 0
	local crouchLerp = 1 - math.exp(-M.CrouchTransitionSpeed * dt)
	state.crouchAlpha += (crouchTarget - state.crouchAlpha) * crouchLerp
	humanoid.CameraOffset = Vector3.new(0, M.CrouchCameraDrop * state.crouchAlpha, 0)
end

function Movement.start()
	task.spawn(getControls) -- load Roblox's control module early so the first slide doesn't wait
	bindInput()
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	player.CharacterAdded:Connect(onCharacter)
	RunService.Heartbeat:Connect(update)
end

return Movement
