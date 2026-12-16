--!strict
-- Owns the shared time scale. A breach calls SlowMo.trigger(); the scale drops,
-- holds, then eases back to 1. Kicking again during slow motion restarts it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage.Shared.Config)

local B = Config.Breach

local SlowMo = {}

local running: RBXScriptConnection? = nil

local function setScale(value: number)
	ReplicatedStorage:SetAttribute(Config.TimeScaleAttribute, value)
end

function SlowMo.trigger()
	if running then
		running:Disconnect()
	end
	setScale(B.SlowMoScale)

	local elapsed = 0
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function(dt)
		elapsed += dt -- real time, not scaled
		if elapsed < B.SlowMoHold then
			return
		end
		local t = math.clamp((elapsed - B.SlowMoHold) / B.SlowMoRampOut, 0, 1)
		local smooth = t * t * (3 - 2 * t)
		setScale(B.SlowMoScale + (1 - B.SlowMoScale) * smooth)
		if t >= 1 then
			connection:Disconnect()
			running = nil
		end
	end)
	running = connection
end

function SlowMo.start()
	setScale(1)
	-- Sounds in this group get pitched down by each client during slow motion.
	if not SoundService:FindFirstChild("World") then
		local group = Instance.new("SoundGroup")
		group.Name = "World"
		group.Parent = SoundService
	end
end

return SlowMo
