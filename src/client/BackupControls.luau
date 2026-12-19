--!strict
-- Some places start without Roblox's PlayerModule (the script that normally
-- gives you WASD walking, jumping and the first-person camera). When it's
-- missing, this module does those jobs itself so the game still plays.
-- When the PlayerModule is there, this does nothing.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Movement = require(script.Parent.Movement)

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
