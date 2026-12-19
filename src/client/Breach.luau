--!strict
-- Door kicking on the player's side: find the door you're looking at,
-- show the prompt, and on F play the kick feel and ask the server to breach.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local CameraFeel = require(script.Parent.CameraFeel)
local Hud = require(script.Parent.Hud)
local Movement = require(script.Parent.Movement)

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
