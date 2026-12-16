-- Floorbreak CLIENT. Put this in a LocalScript named "Client" inside StarterPlayer > StarterPlayerScripts.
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

-- ===== Movement =====
local Movement = (function()
	-- First-person movement: walk, sprint, crouch, slide, and landing.
	-- Other client modules read Movement.state to drive the camera and HUD.

	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")
	local UserInputService = game:GetService("UserInputService")
	local Workspace = game:GetService("Workspace")

	local M = Config.Movement
	local player = Players.LocalPlayer
	local DEFAULT_GRAVITY = 196.2

	local Movement = {}

	type State = {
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

	local controls: any = nil
	local function getControls(): any
		if controls == nil then
			local ok, playerModule = pcall(function()
				return require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule") :: ModuleScript) :: any
			end)
			if ok and playerModule then
				controls = playerModule:GetControls()
			end
		end
		return controls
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

			local target = if state.crouching
				then M.CrouchSpeed
				elseif state.sprinting then M.SprintSpeed
				else M.WalkSpeed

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
end)()

-- ===== Hud =====
local Hud = (function()
	-- Minimal on-screen UI: crosshair dot, "kick" prompt, and a controls hint.

	local Players = game:GetService("Players")

	local Hud = {}

	local prompt: TextLabel? = nil

	local function corner(parent: Instance, radius: number)
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, radius)
		c.Parent = parent
	end

	function Hud.start()
		local gui = Instance.new("ScreenGui")
		gui.Name = "FloorbreakHud"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

		local dot = Instance.new("Frame")
		dot.Name = "Crosshair"
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Position = UDim2.fromScale(0.5, 0.5)
		dot.Size = UDim2.fromOffset(4, 4)
		dot.BackgroundColor3 = Color3.new(1, 1, 1)
		dot.BorderSizePixel = 0
		corner(dot, 2)
		dot.Parent = gui

		local label = Instance.new("TextLabel")
		label.Name = "KickPrompt"
		label.AnchorPoint = Vector2.new(0.5, 0)
		label.Position = UDim2.new(0.5, 0, 0.5, 28)
		label.Size = UDim2.fromOffset(160, 28)
		label.BackgroundColor3 = Color3.fromRGB(15, 15, 18)
		label.BackgroundTransparency = 0.35
		label.TextColor3 = Color3.fromRGB(255, 196, 64)
		label.Font = Enum.Font.GothamBold
		label.TextSize = 16
		label.Text = "[F]  KICK DOOR"
		label.Visible = false
		corner(label, 4)
		label.Parent = gui
		prompt = label

		local help = Instance.new("TextLabel")
		help.Name = "Controls"
		help.AnchorPoint = Vector2.new(0, 1)
		help.Position = UDim2.new(0, 16, 1, -16)
		help.Size = UDim2.fromOffset(300, 110)
		help.BackgroundTransparency = 1
		help.TextColor3 = Color3.fromRGB(220, 220, 220)
		help.TextTransparency = 0.25
		help.TextXAlignment = Enum.TextXAlignment.Left
		help.TextYAlignment = Enum.TextYAlignment.Bottom
		help.Font = Enum.Font.Gotham
		help.TextSize = 14
		help.Text =
			"WASD  move\nShift  sprint\nCtrl (hold) / C (toggle)  crouch\nCrouch while sprinting  slide\nSpace  jump (keeps slide speed)\nF  kick door"
		help.Parent = gui
	end

	function Hud.setPromptVisible(visible: boolean)
		if prompt then
			prompt.Visible = visible
		end
	end

	return Hud
end)()

-- ===== CameraFeel =====
local CameraFeel = (function()
	-- Camera "feel": head bob, strafe/slide tilt, landing dip, FOV changes, kick punch.
	--
	-- Roblox's own camera script runs first each frame. We add our offset right
	-- after it, then remove that offset again right before it runs next frame, so
	-- the offsets never build up or fight the player's mouse.

	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")
	local Workspace = game:GetService("Workspace")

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
end)()

-- ===== SlowMoEffects =====
local SlowMoEffects = (function()
	-- Screen look during slow motion: drained colour, cold tint, soft edges.
	-- Strength follows the shared time scale, so it fades in and out smoothly.

	local Lighting = game:GetService("Lighting")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")
	local SoundService = game:GetService("SoundService")

	local SlowMoEffects = {}

	local function makeEffect(className: string, name: string): any
		local existing = Lighting:FindFirstChild(name)
		if existing then
			existing:Destroy()
		end
		local effect = Instance.new(className :: any)
		effect.Name = name
		effect.Parent = Lighting
		return effect
	end

	function SlowMoEffects.start()
		local color = makeEffect("ColorCorrectionEffect", "SlowMoColor") :: ColorCorrectionEffect
		local blur = makeEffect("BlurEffect", "SlowMoBlur") :: BlurEffect
		blur.Size = 0

		-- Every sound in the "World" group (made by the server) gets pitched down in slow motion.
		local group = SoundService:WaitForChild("World", 10)
		if not group then
			local newGroup = Instance.new("SoundGroup")
			newGroup.Name = "World"
			newGroup.Parent = SoundService
			group = newGroup
		end
		local pitch = Instance.new("PitchShiftSoundEffect")
		pitch.Octave = 1
		pitch.Parent = group

		local intensity = 0
		RunService.RenderStepped:Connect(function(dt)
			local scale = TimeScale.get()
			local target = math.clamp((1 - scale) / (1 - Config.Breach.SlowMoScale), 0, 1)
			intensity += (target - intensity) * (1 - math.exp(-10 * dt))

			color.Saturation = -0.55 * intensity
			color.Contrast = 0.18 * intensity
			color.Brightness = -0.03 * intensity
			color.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(205, 225, 255), intensity)
			blur.Size = 2 * intensity
			pitch.Octave = 1 - 0.35 * intensity
		end)
	end

	return SlowMoEffects
end)()

-- ===== Breach =====
local Breach = (function()
	-- Door kicking on the player's side: find the door you're looking at,
	-- show the prompt, and on F play the kick feel and ask the server to breach.

	local CollectionService = game:GetService("CollectionService")
	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")
	local UserInputService = game:GetService("UserInputService")
	local Workspace = game:GetService("Workspace")

	local B = Config.Breach
	local player = Players.LocalPlayer

	local Breach = {}

	local KICK_COOLDOWN = 0.6
	local lastKick = -math.huge
	local target: Model? = nil

	local function findDoorModel(part: Instance): Model?
		local current: Instance? = part
		while current and current ~= Workspace do
			if current:IsA("Model") and CollectionService:HasTag(current, Config.DoorTag) then
				return current
			end
			current = current.Parent
		end
		return nil
	end

	local function findTarget(): Model?
		local camera = Workspace.CurrentCamera
		local character = player.Character
		if not camera or not character then
			return nil
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { character }

		local origin = camera.CFrame.Position
		local result = Workspace:Raycast(origin, camera.CFrame.LookVector * B.Range, params)
		if not result then
			return nil
		end
		local door = findDoorModel(result.Instance)
		if door and not door:GetAttribute("Open") then
			return door
		end
		return nil
	end

	local function kick()
		local door = target
		if not door or os.clock() - lastKick < KICK_COOLDOWN then
			return
		end
		local humanoid = Movement.state.humanoid
		if not humanoid or humanoid.Health <= 0 then
			return
		end
		lastKick = os.clock()

		-- Feel it right away, before the server answers.
		CameraFeel.punch(-7, 3)

		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local remote = remotes and remotes:FindFirstChild("KickDoor")
		if remote and remote:IsA("RemoteEvent") then
			remote:FireServer(door)
		end
	end

	function Breach.start()
		UserInputService.InputBegan:Connect(function(input, gameProcessed)
			if not gameProcessed and input.KeyCode == B.Key then
				kick()
			end
		end)

		RunService.RenderStepped:Connect(function()
			target = findTarget()
			Hud.setPromptVisible(target ~= nil)
		end)
	end

	return Breach
end)()

-- ===== Main =====
-- Starts every client system. Runs once when the player joins.

Hud.start()
Movement.start()
CameraFeel.start()
Breach.start()
SlowMoEffects.start() -- last: it may wait briefly for the server's sound group
