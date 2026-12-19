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

-- ===== Animals =====
local Animals = (function()
	-- Chunky low-poly animals, built from plain blocks so they keep that old
	-- console look. Each one is about 5 studs tall, stands with its feet at the
	-- model's origin, and faces -Z (the way a CFrame looks).
	--
	-- Players wear one as a costume (server/Avatar.luau): duck cops by default.
	-- The goat gang are the enemies (server/Enemies.luau).

	local Animals = {}

	type Kind = "Monkey" | "Duck" | "Sheep" | "Squirrel" | "Goat"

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
		help.Size = UDim2.fromOffset(300, 140)
		help.BackgroundTransparency = 1
		help.TextColor3 = Color3.fromRGB(220, 220, 220)
		help.TextTransparency = 0.25
		help.TextXAlignment = Enum.TextXAlignment.Left
		help.TextYAlignment = Enum.TextYAlignment.Bottom
		help.Font = Enum.Font.Gotham
		help.TextSize = 14
		help.Text =
			"WASD  move\nShift  sprint\nCtrl (hold) / C (toggle)  crouch\nCrouch while sprinting  slide\nSpace  jump (keeps slide speed)\nF  kick door\nClick  shoot    R  reload"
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

-- ===== LevelHud =====
local LevelHud = (function()
	-- Tower HUD: floor number, rooms cleared, goats left, health, floor timer,
	-- banners, the fade between floors, and the results screen at the top.
	-- It reads the attributes and events that server/Levels.luau sends.

	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")
	local TweenService = game:GetService("TweenService")
	local Workspace = game:GetService("Workspace")


	local L = Config.Levels

	local LevelHud = {}

	local AMBER = Color3.fromRGB(255, 196, 64)
	local GREEN = Color3.fromRGB(80, 230, 120)
	local WHITE = Color3.fromRGB(235, 235, 235)

	local function label(parent: Instance, name: string, props: { [string]: any }): TextLabel
		local l = Instance.new("TextLabel")
		l.Name = name
		l.BackgroundTransparency = 1
		l.TextColor3 = WHITE
		l.Font = Enum.Font.GothamBold
		l.TextSize = 16
		l.TextXAlignment = Enum.TextXAlignment.Left
		for key, value in props do
			(l :: any)[key] = value
		end
		l.Parent = parent
		return l
	end

	local function formatTime(seconds: number): string
		seconds = math.max(0, seconds)
		local minutes = math.floor(seconds / 60)
		local rest = seconds - minutes * 60
		return string.format("%d:%04.1f", minutes, rest)
	end

	local function attr(name: string, default: any): any
		local value = ReplicatedStorage:GetAttribute(name)
		if value == nil then
			return default
		end
		return value
	end

	local function tween(instance: Instance, seconds: number, goal: { [string]: any }): Tween
		local t = TweenService:Create(instance, TweenInfo.new(seconds, Enum.EasingStyle.Quad), goal)
		t:Play()
		return t
	end

	function LevelHud.start()
		if L.Mode == "Sandbox" then
			return
		end

		local gui = Instance.new("ScreenGui")
		gui.Name = "FloorbreakTower"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = 5
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

		-- Top left: where you are and what's left.
		local panel = Instance.new("Frame")
		panel.Name = "FloorPanel"
		panel.Position = UDim2.fromOffset(18, 64)
		panel.Size = UDim2.fromOffset(260, 118)
		panel.BackgroundTransparency = 1
		panel.Parent = gui

		local floorLabel = label(panel, "Floor", {
			Size = UDim2.new(1, 0, 0, 30),
			Font = Enum.Font.GothamBlack,
			TextSize = 26,
		})
		local themeLabel = label(panel, "Theme", {
			Position = UDim2.fromOffset(0, 30),
			Size = UDim2.new(1, 0, 0, 16),
			Font = Enum.Font.Gotham,
			TextSize = 13,
			TextTransparency = 0.35,
		})
		local roomsLabel = label(panel, "Rooms", {
			Position = UDim2.fromOffset(0, 52),
			Size = UDim2.new(1, 0, 0, 20),
			TextSize = 17,
		})
		local enemiesLabel = label(panel, "Enemies", {
			Position = UDim2.fromOffset(0, 74),
			Size = UDim2.new(1, 0, 0, 20),
			TextSize = 17,
		})
		local goalLabel = label(panel, "Goal", {
			Position = UDim2.fromOffset(0, 96),
			Size = UDim2.new(1, 0, 0, 18),
			Font = Enum.Font.Gotham,
			TextSize = 14,
		})

		-- Top right: floor timer.
		local timerLabel = label(gui, "Timer", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -18, 0, 64),
			Size = UDim2.fromOffset(160, 30),
			Font = Enum.Font.GothamBlack,
			TextSize = 26,
			TextXAlignment = Enum.TextXAlignment.Right,
		})

		-- Middle of the screen: short banners.
		local banner = label(gui, "Banner", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.3),
			Size = UDim2.fromOffset(600, 40),
			Font = Enum.Font.GothamBlack,
			TextSize = 30,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextTransparency = 1,
			TextStrokeTransparency = 1,
		})
		local bannerId = 0
		local function showBanner(text: string, color: Color3, hold: number)
			bannerId += 1
			local id = bannerId
			banner.Text = text
			banner.TextColor3 = color
			banner.TextTransparency = 1
			banner.TextStrokeTransparency = 1
			tween(banner, 0.15, { TextTransparency = 0, TextStrokeTransparency = 0.6 })
			task.delay(hold, function()
				if id == bannerId then
					tween(banner, 0.5, { TextTransparency = 1, TextStrokeTransparency = 1 })
				end
			end)
		end

		-- Full screen black for floor changes, with the floor title on top.
		local fade = Instance.new("Frame")
		fade.Name = "Fade"
		fade.Size = UDim2.fromScale(1, 1)
		fade.BackgroundColor3 = Color3.new(0, 0, 0)
		fade.BackgroundTransparency = 1
		fade.BorderSizePixel = 0
		fade.ZIndex = 10
		fade.Parent = gui

		local title = label(gui, "Title", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.45),
			Size = UDim2.fromOffset(600, 70),
			Font = Enum.Font.GothamBlack,
			TextSize = 60,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextTransparency = 1,
			ZIndex = 11,
		})
		local subtitle = label(gui, "Subtitle", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.45, 50),
			Size = UDim2.fromOffset(600, 24),
			Font = Enum.Font.Gotham,
			TextSize = 18,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextColor3 = AMBER,
			TextTransparency = 1,
			ZIndex = 11,
		})

		-- Results at the top of the tower.
		local results = label(gui, "Results", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(420, 360),
			BackgroundColor3 = Color3.fromRGB(12, 12, 15),
			BackgroundTransparency = 0.2,
			Font = Enum.Font.GothamBold,
			TextSize = 18,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			Visible = false,
			ZIndex = 12,
		})
		local resultsCorner = Instance.new("UICorner")
		resultsCorner.CornerRadius = UDim.new(0, 8)
		resultsCorner.Parent = results

		local function refresh()
			local floorNumber = attr("Floor", 0)
			local count = attr("FloorCount", #L.Floors)
			floorLabel.Text = if floorNumber > 0 then string.format("FLOOR %d / %d", floorNumber, count) else ""
			themeLabel.Text = string.upper(attr("FloorTheme", ""))
			local roomsCleared, roomsTotal = attr("RoomsCleared", 0), attr("RoomsTotal", 0)
			roomsLabel.Text = string.format("ROOMS CLEARED  %d / %d", roomsCleared, roomsTotal)
			local goats = attr("EnemiesLeft", 0)
			enemiesLabel.Text = if goats > 0 then string.format("GOATS LEFT  %d", goats) else "NO GOATS LEFT"
			enemiesLabel.TextColor3 = if goats > 0 then Color3.fromRGB(255, 120, 90) else GREEN
			if attr("ExitOpen", false) then
				goalLabel.Text = "Floor clear: get to the stairs"
				goalLabel.TextColor3 = GREEN
				roomsLabel.TextColor3 = GREEN
			else
				goalLabel.Text = "Take down every goat, check every room"
				goalLabel.TextColor3 = AMBER
				roomsLabel.TextColor3 = WHITE
			end
		end
		for _, name in { "Floor", "FloorCount", "FloorTheme", "RoomsCleared", "RoomsTotal", "ExitOpen", "EnemiesLeft" } do
			ReplicatedStorage:GetAttributeChangedSignal(name):Connect(refresh)
		end
		refresh()

		-- Bottom left: health bar. Getting hit flashes the screen edges red.
		local healthBack = Instance.new("Frame")
		healthBack.Name = "Health"
		healthBack.AnchorPoint = Vector2.new(0.5, 1)
		healthBack.Position = UDim2.new(0.5, 0, 1, -26)
		healthBack.Size = UDim2.fromOffset(260, 14)
		healthBack.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
		healthBack.BackgroundTransparency = 0.3
		healthBack.BorderSizePixel = 0
		healthBack.Parent = gui
		local healthFill = Instance.new("Frame")
		healthFill.Size = UDim2.fromScale(1, 1)
		healthFill.BackgroundColor3 = GREEN
		healthFill.BorderSizePixel = 0
		healthFill.Parent = healthBack

		local hurt = Instance.new("Frame")
		hurt.Name = "Hurt"
		hurt.Size = UDim2.fromScale(1, 1)
		hurt.BackgroundTransparency = 1
		hurt.Parent = gui
		local hurtStroke = Instance.new("UIStroke")
		hurtStroke.Color = Color3.fromRGB(220, 30, 30)
		hurtStroke.Thickness = 60
		hurtStroke.Transparency = 1
		hurtStroke.Parent = hurt

		local function watchHealth(character: Model)
			local humanoid = character:WaitForChild("Humanoid", 10)
			if not humanoid or not humanoid:IsA("Humanoid") then
				return
			end
			local last = humanoid.Health
			local function update()
				local fraction = math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1)
				healthFill.Size = UDim2.fromScale(fraction, 1)
				healthFill.BackgroundColor3 = if fraction > 0.5
					then GREEN
					elseif fraction > 0.25 then AMBER
					else Color3.fromRGB(255, 80, 70)
				if humanoid.Health < last then
					hurtStroke.Transparency = 0.3
					tween(hurtStroke, 0.5, { Transparency = 1 })
				end
				last = humanoid.Health
			end
			humanoid.HealthChanged:Connect(update)
			update()
		end
		local localPlayer = Players.LocalPlayer
		localPlayer.CharacterAdded:Connect(watchHealth)
		if localPlayer.Character then
			task.spawn(watchHealth, localPlayer.Character)
		end

		RunService.RenderStepped:Connect(function()
			local startedAt = attr("FloorStartedAt", 0)
			if startedAt <= 0 then
				timerLabel.Text = ""
				return
			end
			local finishedAt = attr("FloorFinishedAt", 0)
			local now = if finishedAt > 0 then finishedAt else Workspace:GetServerTimeNow()
			timerLabel.Text = formatTime(now - startedAt)
		end)

		local function fadeOut()
			tween(fade, L.FadeTime, { BackgroundTransparency = 0 })
		end

		local function floorStart(floorNumber: number, count: number, theme: string)
			results.Visible = false
			fade.BackgroundTransparency = 0
			title.Text = if floorNumber == count then "TOP FLOOR" else "FLOOR " .. floorNumber
			subtitle.Text = string.upper(theme) .. "  ·  TAKE DOWN THE GOATS, THEN TAKE THE STAIRS"
			title.TextTransparency = 0
			subtitle.TextTransparency = 0
			tween(fade, L.FadeTime * 1.5, { BackgroundTransparency = 1 })
			task.delay(L.TitleHold, function()
				tween(title, 0.4, { TextTransparency = 1 })
				tween(subtitle, 0.4, { TextTransparency = 1 })
			end)
		end

		local function towerCleared(
			totalTime: number,
			floorTimes: { number },
			doorsKicked: number,
			kills: number,
			restarts: number
		)
			local lines = { "TOWER CLEARED", "" }
			for i, seconds in floorTimes do
				table.insert(lines, string.format("Floor %d     %s", i, formatTime(seconds)))
			end
			table.insert(lines, "")
			table.insert(lines, "Total time     " .. formatTime(totalTime))
			table.insert(lines, "Goats taken down     " .. kills)
			table.insert(lines, "Doors kicked     " .. doorsKicked)
			table.insert(lines, "Times you went down     " .. restarts)
			table.insert(lines, "")
			table.insert(lines, "A new tower starts in a moment...")
			results.Text = table.concat(lines, "\n")
			results.Visible = true
		end

		local remotes = ReplicatedStorage:WaitForChild("Remotes")
		local remote = remotes:WaitForChild("LevelEvent") :: RemoteEvent
		remote.OnClientEvent:Connect(function(kind: string, ...)
			if kind == "FadeOut" then
				fadeOut()
			elseif kind == "FloorStart" then
				floorStart(...)
			elseif kind == "RoomCleared" then
				local roomsCleared, roomsTotal = ...
				showBanner(string.format("ROOM CLEAR  %d / %d", roomsCleared, roomsTotal), WHITE, 1)
			elseif kind == "ExitOpen" then
				showBanner("FLOOR CLEAR: GET TO THE STAIRS", GREEN, 2.5)
			elseif kind == "Down" then
				showBanner("YOU'RE DOWN: RESTARTING THE FLOOR", Color3.fromRGB(255, 80, 70), Config.Player.RestartDelay)
			elseif kind == "TowerCleared" then
				towerCleared(...)
			end
		end)
	end

	return LevelHud
end)()

-- ===== Gun =====
local Gun = (function()
	-- Your gun: click to shoot, R to reload. In first person you see your
	-- animal's paws (wing tips for a duck) holding a chunky pistol.
	-- Shots feel instant here; the server re-checks them and deals the damage.

	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local RunService = game:GetService("RunService")
	local SoundService = game:GetService("SoundService")
	local UserInputService = game:GetService("UserInputService")
	local Workspace = game:GetService("Workspace")


	local G = Config.Gun
	local player = Players.LocalPlayer

	local Gun = {}

	Gun.state = {
		ammo = G.Magazine,
		reloading = false,
	}

	local lastShot = -math.huge
	local triggerHeld = false
	local recoil = 0 -- 0..1, kicks the viewmodel back
	local focusedAt = os.clock() -- when the game window last got focus

	-- Clicking into the window to focus it, or clicking while the mouse isn't
	-- locked to the crosshair yet, shouldn't fire or reload.
	local function inputAllowed(): boolean
		if os.clock() - focusedAt < 0.5 then
			return false
		end
		return UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
	end
	local bobTime = 0

	local viewmodel: Model? = nil
	local muzzle: BasePart? = nil
	local flash: BasePart? = nil
	local ammoLabel: TextLabel? = nil
	local hitMarker: Frame? = nil

	local SHOT_SOUND = "rbxasset://sounds/paintball.wav"
	local RELOAD_SOUND = "rbxasset://sounds/clickfast.wav"
	local HIT_SOUND = "rbxasset://sounds/electronicpingshort.wav"

	local function playLocal(id: string, speed: number, volume: number)
		local sound = Instance.new("Sound")
		sound.SoundId = id
		sound.PlaybackSpeed = speed
		sound.Volume = volume
		sound.Parent = SoundService
		sound:Play()
		task.delay(2, function()
			sound:Destroy()
		end)
	end

	local function part(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cframe
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = parent
		return p
	end

	-- The paws and pistol, built around the origin. Moved in front of the camera every frame.
	local function buildViewmodel(): Model
		local model = Instance.new("Model")
		model.Name = "Viewmodel"
		local kind = Config.PlayerAnimal
		local paw = Animals.PawColor[kind] or Animals.PawColor.Duck
		local gunColor = Color3.fromRGB(34, 36, 42)

		part(model, "Slide", Vector3.new(0.32, 0.32, 1.5), CFrame.new(0, 0.18, -0.45), gunColor, Enum.Material.Metal)
		part(model, "Grip", Vector3.new(0.28, 0.65, 0.38), CFrame.new(0, -0.22, 0.1) * CFrame.Angles(math.rad(-12), 0, 0), gunColor)
		part(model, "Sight", Vector3.new(0.08, 0.08, 0.1), CFrame.new(0, 0.38, -1.1), Color3.fromRGB(255, 196, 64), Enum.Material.Neon)
		muzzle = part(model, "Muzzle", Vector3.new(0.1, 0.1, 0.1), CFrame.new(0, 0.18, -1.25), gunColor)
		local f = part(model, "Flash", Vector3.new(0.45, 0.45, 0.6), CFrame.new(0, 0.18, -1.55), Color3.fromRGB(255, 220, 120), Enum.Material.Neon)
		f.Transparency = 1
		flash = f

		-- Right paw on the grip, left paw cupping it. A duck gets flat wing tips.
		local pawSize = if kind == "Duck" then Vector3.new(0.5, 0.32, 0.9) else Vector3.new(0.5, 0.5, 0.6)
		part(model, "RightPaw", pawSize, CFrame.new(0.12, -0.25, 0.25), paw)
		part(model, "LeftPaw", pawSize, CFrame.new(-0.25, -0.2, 0.05) * CFrame.Angles(0, math.rad(25), 0), paw)
		-- Navy sleeves so it reads as a cop uniform.
		local navy = Color3.fromRGB(30, 36, 54)
		part(model, "RightSleeve", Vector3.new(0.55, 0.55, 1.4), CFrame.new(0.3, -0.45, 1.05) * CFrame.Angles(math.rad(10), math.rad(-8), 0), navy)
		part(model, "LeftSleeve", Vector3.new(0.55, 0.55, 1.4), CFrame.new(-0.6, -0.4, 0.8) * CFrame.Angles(math.rad(10), math.rad(30), 0), navy)

		model.WorldPivot = CFrame.identity
		return model
	end

	local function tracer(from: Vector3, to: Vector3)
		local length = (to - from).Magnitude
		if length < 0.5 then
			return
		end
		local beam = part(
			Workspace,
			"Tracer",
			Vector3.new(0.08, 0.08, length),
			CFrame.lookAt(from, to) * CFrame.new(0, 0, -length / 2),
			Color3.fromRGB(255, 230, 150),
			Enum.Material.Neon
		)
		beam.Transparency = 0.3
		task.delay(0.05, function()
			beam:Destroy()
		end)
	end

	local function spark(at: Vector3)
		local s = part(Workspace, "Spark", Vector3.new(0.35, 0.35, 0.35), CFrame.new(at), Color3.fromRGB(255, 200, 90), Enum.Material.Neon)
		task.delay(0.08, function()
			s:Destroy()
		end)
	end

	local function updateAmmo()
		if ammoLabel then
			ammoLabel.Text = if Gun.state.reloading then "RELOADING..." else string.format("%d / %d", Gun.state.ammo, G.Magazine)
			ammoLabel.TextColor3 = if Gun.state.ammo == 0 or Gun.state.reloading
				then Color3.fromRGB(255, 120, 90)
				else Color3.fromRGB(235, 235, 235)
		end
	end

	local function reload()
		if Gun.state.reloading or Gun.state.ammo == G.Magazine then
			return
		end
		Gun.state.reloading = true
		updateAmmo()
		playLocal(RELOAD_SOUND, 0.8, 0.6)
		task.delay(G.ReloadTime, function()
			Gun.state.ammo = G.Magazine
			Gun.state.reloading = false
			playLocal(RELOAD_SOUND, 1.1, 0.6)
			updateAmmo()
		end)
	end

	local function alive(): boolean
		local humanoid = Movement.state.humanoid
		return humanoid ~= nil and humanoid.Health > 0
	end

	local function shoot()
		if Gun.state.reloading or not alive() then
			return
		end
		if Gun.state.ammo <= 0 then
			reload()
			return
		end
		local now = os.clock()
		if now - lastShot < G.FireInterval then
			return
		end
		lastShot = now
		Gun.state.ammo -= 1
		updateAmmo()

		local camera = Workspace.CurrentCamera
		local origin = camera.CFrame.Position
		local direction = camera.CFrame.LookVector

		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local exclude: { Instance } = {}
		if player.Character then
			table.insert(exclude, player.Character)
		end
		if viewmodel then
			table.insert(exclude, viewmodel)
		end
		params.FilterDescendantsInstances = exclude
		local result = Workspace:Raycast(origin, direction * G.Range, params)
		local hitPoint = if result then result.Position else origin + direction * G.Range

		-- Feel it now.
		recoil = 1
		CameraFeel.punch(-2.2, (math.random() - 0.5) * 1.5)
		playLocal(SHOT_SOUND, 1 + (math.random() - 0.5) * 0.1, 0.9)
		if flash then
			flash.Transparency = 0
			task.delay(0.04, function()
				if flash then
					flash.Transparency = 1
				end
			end)
		end
		if muzzle then
			tracer(muzzle.Position, hitPoint)
		end
		if result then
			spark(hitPoint)
		end

		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local remote = remotes and remotes:FindFirstChild("Shoot")
		if remote and remote:IsA("RemoteEvent") then
			remote:FireServer(origin, direction)
		end

		if Gun.state.ammo == 0 then
			task.delay(0.25, reload)
		end
	end

	local function showHit(killed: boolean, headshot: boolean)
		playLocal(HIT_SOUND, if killed then 0.8 else 1.4, 0.5)
		local marker = hitMarker
		if not marker then
			return
		end
		local color = if killed then Color3.fromRGB(255, 80, 70) else Color3.new(1, 1, 1)
		for _, line in marker:GetChildren() do
			if line:IsA("Frame") then
				line.BackgroundColor3 = color
			end
		end
		marker.Size = if headshot then UDim2.fromOffset(30, 30) else UDim2.fromOffset(22, 22)
		marker.Visible = true
		task.delay(0.12, function()
			marker.Visible = false
		end)
	end

	local function buildHud()
		local gui = Instance.new("ScreenGui")
		gui.Name = "FloorbreakGun"
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		gui.Parent = player:WaitForChild("PlayerGui")

		local label = Instance.new("TextLabel")
		label.Name = "Ammo"
		label.AnchorPoint = Vector2.new(1, 1)
		label.Position = UDim2.new(1, -24, 1, -22)
		label.Size = UDim2.fromOffset(200, 36)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBlack
		label.TextSize = 30
		label.TextXAlignment = Enum.TextXAlignment.Right
		label.Parent = gui
		ammoLabel = label

		-- An X that flashes on the crosshair when a shot lands.
		local marker = Instance.new("Frame")
		marker.Name = "HitMarker"
		marker.AnchorPoint = Vector2.new(0.5, 0.5)
		marker.Position = UDim2.fromScale(0.5, 0.5)
		marker.Size = UDim2.fromOffset(22, 22)
		marker.BackgroundTransparency = 1
		marker.Visible = false
		marker.Parent = gui
		for _, angle in { 45, -45 } do
			local line = Instance.new("Frame")
			line.AnchorPoint = Vector2.new(0.5, 0.5)
			line.Position = UDim2.fromScale(0.5, 0.5)
			line.Size = UDim2.new(1, 0, 0, 2)
			line.Rotation = angle
			line.BorderSizePixel = 0
			line.Parent = marker
		end
		hitMarker = marker
		updateAmmo()
	end

	function Gun.start()
		buildHud()

		local model = buildViewmodel()
		viewmodel = model
		model.Parent = Workspace.CurrentCamera

		UserInputService.InputBegan:Connect(function(input, gameProcessed)
			if gameProcessed then
				return
			end
			if not inputAllowed() then
				return
			end
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				triggerHeld = true
				shoot()
			elseif input.KeyCode == G.ReloadKey then
				reload()
			end
		end)
		UserInputService.WindowFocused:Connect(function()
			focusedAt = os.clock()
			triggerHeld = false
		end)
		UserInputService.WindowFocusReleased:Connect(function()
			triggerHeld = false
		end)
		UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				triggerHeld = false
			end
		end)

		player.CharacterAdded:Connect(function()
			Gun.state.ammo = G.Magazine
			Gun.state.reloading = false
			updateAmmo()
		end)

		RunService.RenderStepped:Connect(function(dt)
			local camera = Workspace.CurrentCamera
			if model.Parent ~= camera then
				model.Parent = camera
			end
			-- Hold the trigger for semi-auto fire at the gun's pace.
			-- Ask the mouse itself rather than trusting our own flag: if the
			-- button-up event ever goes missing (focus changes, tools that send
			-- clicks), the gun must not keep firing on its own.
			if triggerHeld and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
				triggerHeld = false
			end
			if triggerHeld and inputAllowed() then
				shoot()
			end

			recoil = math.max(0, recoil - dt * 9)
			local speed = Movement.state.horizontalSpeed
			bobTime += dt * (1 + speed / 6)
			local bob = math.min(speed / 22, 1)
			local reloadDip = if Gun.state.reloading then 0.5 else 0

			local offset = CFrame.new(
				1.0 + math.sin(bobTime * 4.5) * 0.04 * bob,
				-1.05 - math.abs(math.cos(bobTime * 4.5)) * 0.05 * bob - reloadDip,
				-2.7 + recoil * 0.25
			) * CFrame.Angles(math.rad(recoil * 7 + reloadDip * 40), 0, 0)

			model:PivotTo(camera.CFrame * offset)
			-- Never let your own animal costume block the first-person view.
			local costume = player.Character and player.Character:FindFirstChild("Costume")
			if costume then
				for _, p in costume:GetChildren() do
					if p:IsA("BasePart") then
						p.LocalTransparencyModifier = 1
					end
				end
			end
			local visible = alive()
			for _, p in model:GetChildren() do
				if p:IsA("BasePart") and p.Name ~= "Flash" then
					p.LocalTransparencyModifier = if visible then 0 else 1
				end
			end
		end)

		local remotes = ReplicatedStorage:WaitForChild("Remotes")
		local hit = remotes:WaitForChild("ShotHit") :: RemoteEvent
		hit.OnClientEvent:Connect(showHit)
	end

	return Gun
end)()

-- ===== BackupControls =====
local BackupControls = (function()
	-- Some places start without Roblox's PlayerModule (the script that normally
	-- gives you WASD walking, jumping and the first-person camera). When it's
	-- missing, this module does those jobs itself so the game still plays.
	-- When the PlayerModule is there, this does nothing.

	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local UserInputService = game:GetService("UserInputService")
	local Workspace = game:GetService("Workspace")


	local player = Players.LocalPlayer

	local BackupControls = {}

	BackupControls.active = false

	local MOUSE_SENSITIVITY = 0.0035 -- radians per pixel
	local MAX_PITCH = math.rad(85)
	local EYE_HEIGHT = 1.5 -- above the root part's centre

	local yaw = 0
	local pitch = 0

	local function keyAxis(positive: Enum.KeyCode, negative: Enum.KeyCode): number
		local value = 0
		if UserInputService:IsKeyDown(positive) then
			value += 1
		end
		if UserInputService:IsKeyDown(negative) then
			value -= 1
		end
		return value
	end

	local function updateCamera()
		local camera = Workspace.CurrentCamera
		local humanoid = Movement.state.humanoid
		local root = Movement.state.rootPart
		if not camera or not humanoid or not root then
			return
		end
		camera.CameraType = Enum.CameraType.Scriptable
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false

		local delta = UserInputService:GetMouseDelta()
		yaw -= delta.X * MOUSE_SENSITIVITY
		pitch = math.clamp(pitch - delta.Y * MOUSE_SENSITIVITY, -MAX_PITCH, MAX_PITCH)

		local eye = root.Position + Vector3.new(0, EYE_HEIGHT, 0) + humanoid.CameraOffset
		camera.CFrame = CFrame.new(eye) * CFrame.fromOrientation(pitch, yaw, 0)

		-- Face the body where you look, like a shooter.
		if humanoid.Health > 0 then
			humanoid.AutoRotate = false
			root.CFrame = CFrame.new(root.Position) * CFrame.fromOrientation(0, yaw, 0)
		end
	end

	local function updateWalk()
		local humanoid = Movement.state.humanoid
		if not humanoid or humanoid.Health <= 0 or Movement.state.sliding then
			return
		end
		if UserInputService:GetFocusedTextBox() then
			humanoid:Move(Vector3.zero, false)
			return
		end
		local forward = keyAxis(Enum.KeyCode.W, Enum.KeyCode.S)
		local right = keyAxis(Enum.KeyCode.D, Enum.KeyCode.A)
		local look = CFrame.fromOrientation(0, yaw, 0)
		local direction = look.LookVector * forward + look.RightVector * right
		if direction.Magnitude > 1 then
			direction = direction.Unit
		end
		humanoid:Move(direction, false)
	end

	function BackupControls.start()
		if Movement.hasDefaultControls() then
			return
		end
		BackupControls.active = true
		warn("[Floorbreak] Roblox's PlayerModule is missing, so Floorbreak is running its own controls and camera.")

		local camera = Workspace.CurrentCamera
		if camera then
			local _, startYaw = camera.CFrame:ToOrientation()
			yaw = startYaw
		end
		player.CharacterAdded:Connect(function(character)
			-- Look the way the spawn faces.
			local root = character:WaitForChild("HumanoidRootPart", 10)
			if root and root:IsA("BasePart") then
				local _, spawnYaw = root.CFrame:ToOrientation()
				yaw, pitch = spawnYaw, 0
			end
		end)

		UserInputService.InputBegan:Connect(function(input, gameProcessed)
			if gameProcessed then
				return
			end
			if input.KeyCode == Enum.KeyCode.Space then
				local humanoid = Movement.state.humanoid
				if humanoid and not Movement.state.sliding then
					humanoid.Jump = true
				end
			end
		end)

		RunService:BindToRenderStep("FloorbreakBackupCamera", Enum.RenderPriority.Camera.Value, updateCamera)
		RunService:BindToRenderStep("FloorbreakBackupWalk", Enum.RenderPriority.Input.Value, updateWalk)
	end

	return BackupControls
end)()

-- ===== Main =====
-- Starts every client system. Runs once when the player joins.


Hud.start()
Movement.start()
CameraFeel.start()
Breach.start()
task.spawn(LevelHud.start) -- waits for the server's tower events
task.spawn(Gun.start) -- waits for the server's hit events
task.spawn(BackupControls.start) -- only does anything if Roblox's PlayerModule is missing
SlowMoEffects.start() -- last: it may wait briefly for the server's sound group
