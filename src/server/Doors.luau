--!strict
-- Server side of breaching: checks a kick is legit, sends the door flying,
-- and starts slow motion.
--
-- A kickable door is a Model tagged "BreachDoor" whose PrimaryPart is the
-- door panel. The door flight is moved by script (not Roblox physics) so it
-- slows down with everything else during slow motion.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local TimeScale = require(ReplicatedStorage.Shared.TimeScale)
local SlowMo = require(script.Parent.SlowMo)

local B = Config.Breach

local Doors = {}

local IMPACT_SOUND = "rbxasset://sounds/collide.wav"

-- Doors currently flying, so a reset can stop them mid-air.
local flights: { [BasePart]: RBXScriptConnection } = {}

-- Called with (player, door) after every successful kick. The tower uses it to count breaches.
local breachListeners: { (Player, Model) -> () } = {}

local function playImpact(at: BasePart)
	local sound = Instance.new("Sound")
	sound.SoundId = IMPACT_SOUND
	sound.Volume = 1.2
	sound.PlaybackSpeed = 0.7
	sound.RollOffMaxDistance = 120
	local group = game:GetService("SoundService"):FindFirstChild("World")
	if group and group:IsA("SoundGroup") then
		sound.SoundGroup = group
	end
	sound.Parent = at
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
end

-- Fly the panel away from the kicker, tumbling forward, until it lands flat.
local function launch(panel: BasePart, kickerPosition: Vector3)
	local start = panel.CFrame
	local normal = start.LookVector
	local toDoor = panel.Position - kickerPosition
	local side = if toDoor:Dot(normal) >= 0 then 1 else -1
	local direction = normal * side

	-- Yaw-only base rotation; we tip the panel around its own X axis.
	local base = start - start.Position
	local halfHeight = panel.Size.Y / 2
	local halfThick = panel.Size.Z / 2
	local floorY = panel.Position.Y - halfHeight

	local position = panel.Position
	local velocity = direction * B.DoorLaunchSpeed + Vector3.new(0, B.DoorLaunchUp, 0)
	local angle = 0

	panel.CanCollide = false
	panel.CanQuery = false

	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function(dt)
		local step = dt * TimeScale.get()
		velocity -= Vector3.new(0, B.Gravity * step, 0)
		-- Air drag so it doesn't sail across the whole room.
		velocity = Vector3.new(velocity.X * (1 - 2.2 * step), velocity.Y, velocity.Z * (1 - 2.2 * step))
		position += velocity * step
		angle = math.min(angle + B.DoorSpinSpeed * step, math.pi / 2)

		local rotation = CFrame.Angles(-side * angle, 0, 0)
		local lowest = position.Y - math.abs(math.cos(angle)) * halfHeight - math.abs(math.sin(angle)) * halfThick
		if lowest <= floorY and velocity.Y < 0 then
			-- Settle flat on the floor.
			rotation = CFrame.Angles(-side * math.pi / 2, 0, 0)
			position = Vector3.new(position.X, floorY + halfThick, position.Z)
			panel.CFrame = CFrame.new(position) * base * rotation
			panel.CanCollide = true
			connection:Disconnect()
			flights[panel] = nil
			playImpact(panel)
			return
		end
		panel.CFrame = CFrame.new(position) * base * rotation
	end)
	flights[panel] = connection
end

local function onKick(player: Player, door: unknown)
	if typeof(door) ~= "Instance" or not door:IsA("Model") then
		return
	end
	if not CollectionService:HasTag(door, Config.DoorTag) or door:GetAttribute("Open") then
		return
	end
	local panel = door.PrimaryPart
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not panel or not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return
	end

	-- Distance to the closest point on the panel, so wide doors work too.
	local localPoint = panel.CFrame:PointToObjectSpace(root.Position)
	local half = panel.Size / 2
	local clamped = Vector3.new(
		math.clamp(localPoint.X, -half.X, half.X),
		math.clamp(localPoint.Y, -half.Y, half.Y),
		math.clamp(localPoint.Z, -half.Z, half.Z)
	)
	local distance = (panel.CFrame:PointToWorldSpace(clamped) - root.Position).Magnitude
	if distance > B.Range + B.ServerRangeSlack then
		return
	end

	door:SetAttribute("Open", true)
	playImpact(panel)
	launch(panel, root.Position)
	SlowMo.trigger()
	for _, listener in breachListeners do
		task.spawn(listener, player, door)
	end
end

function Doors.onBreach(listener: (Player, Model) -> ())
	table.insert(breachListeners, listener)
end

-- Stop every door that's still flying. Call before throwing a floor away.
function Doors.stopFlights()
	for panel, flight in flights do
		flight:Disconnect()
		flights[panel] = nil
	end
end

function Doors.start()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	local kickRemote = Instance.new("RemoteEvent")
	kickRemote.Name = "KickDoor"
	kickRemote.Parent = remotes

	kickRemote.OnServerEvent:Connect(onKick)
end

-- Put every kicked door back. Handy for testing (see the reset pad in the map).
function Doors.resetAll()
	for _, door in CollectionService:GetTagged(Config.DoorTag) do
		if door:IsA("Model") and door.PrimaryPart then
			local original = door:GetAttribute("ClosedCFrame")
			if typeof(original) == "CFrame" then
				local flight = flights[door.PrimaryPart]
				if flight then
					flight:Disconnect()
					flights[door.PrimaryPart] = nil
				end
				door.PrimaryPart.CFrame = original
				door.PrimaryPart.CanCollide = true
				door.PrimaryPart.CanQuery = true
				door:SetAttribute("Open", false)
			end
		end
	end
end

return Doors
