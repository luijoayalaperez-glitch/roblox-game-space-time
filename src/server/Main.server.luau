--!strict
-- Starts every server system: builds the test floor, sets up players,
-- and turns on door breaching and slow motion.

local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Doors = require(script.Parent.Doors)
local SlowMo = require(script.Parent.SlowMo)
local TestMap = require(script.Parent.TestMap)

-- First person only, like a breach-and-clear shooter.
StarterPlayer.CameraMode = Enum.CameraMode.LockFirstPerson
StarterPlayer.CharacterWalkSpeed = Config.Movement.WalkSpeed
StarterPlayer.CharacterUseJumpPower = true
StarterPlayer.CharacterJumpPower = Config.Movement.JumpPower

local function setupPlayer(player: Player)
	player.CameraMode = Enum.CameraMode.LockFirstPerson
	player.CameraMaxZoomDistance = 0.5
end

Players.PlayerAdded:Connect(setupPlayer)
for _, player in Players:GetPlayers() do
	setupPlayer(player)
end

SlowMo.start()
Doors.start()
TestMap.build(Doors.resetAll)
