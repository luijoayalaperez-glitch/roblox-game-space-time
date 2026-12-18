--!strict
-- The tower run: builds floor 1, watches which rooms players have cleared,
-- opens the stairs once every room is clear, and takes everyone up to the
-- next floor. After the top floor it shows the results and starts a new tower.
--
-- For now a room counts as cleared once a player walks into it. When enemies
-- arrive, a room will also need every enemy in it down (see isRoomClear).
--
-- The HUD reads these attributes on ReplicatedStorage:
--   Floor, FloorCount, FloorTheme, RoomsCleared, RoomsTotal, ExitOpen,
--   FloorStartedAt, FloorFinishedAt (server time, 0 while the floor is running)
-- and the "LevelEvent" remote sends one-off moments: FadeOut, FloorStart,
-- RoomCleared, ExitOpen, TowerCleared.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Doors = require(script.Parent.Doors)
local FloorGen = require(script.Parent.FloorGen)

local L = Config.Levels

local Levels = {}

local CHECK_INTERVAL = 0.15 -- seconds between "who is in which room" checks

local remote: RemoteEvent
local seed = 0
local floorNumber = 0
local floor: FloorGen.FloorInfo? = nil
local cleared: { [number]: boolean } = {}
local clearedCount = 0
local exitOpen = false
local busy = true -- true while switching floors

-- Stats for the results screen.
local runStartedAt = 0
local floorTimes: { number } = {}
local doorsKicked = 0

local function setAttribute(name: string, value: any)
	ReplicatedStorage:SetAttribute(name, value)
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return root
	end
	return nil
end

local function inside(room: FloorGen.Room, position: Vector3): boolean
	-- A little inset so standing in a doorway doesn't count for the next room.
	local inset = 1.5
	return position.X > room.x0 + inset
		and position.X < room.x1 - inset
		and position.Z > room.z0 + inset
		and position.Z < room.z1 - inset
end

-- Hook for later: enemies left alive in this room keep it from clearing.
local function isRoomClear(_room: FloorGen.Room): boolean
	return true
end

local function openExit()
	exitOpen = true
	setAttribute("ExitOpen", true)
	if floor then
		floor.exitPad.Color = FloorGen.OPEN_COLOR
		floor.exitBeam.Color = FloorGen.OPEN_COLOR
		floor.exitBeam.Transparency = 0.7
		floor.exitSign.Text = "STAIRS UP"
		floor.exitSign.TextColor3 = FloorGen.OPEN_COLOR
	end
	remote:FireAllClients("ExitOpen")
end

local function markCleared(room: FloorGen.Room)
	if cleared[room.index] then
		return
	end
	cleared[room.index] = true
	clearedCount += 1
	setAttribute("RoomsCleared", clearedCount)
	local info = floor
	if not info then
		return
	end
	if clearedCount >= #info.rooms then
		openExit()
	elseif room.index ~= info.startRoom then
		remote:FireAllClients("RoomCleared", clearedCount, #info.rooms)
	end
end

local function placeCharacter(player: Player)
	local info = floor
	local root = rootOf(player)
	if not info or not root then
		return
	end
	local index = table.find(Players:GetPlayers(), player) or 1
	-- Spread players out a little so they don't stack.
	local offset = Vector3.new(((index - 1) % 3 - 1) * 3, 3, math.floor((index - 1) / 3) * 3)
	local character = player.Character :: Model
	character:PivotTo(info.spawnCFrame + info.spawnCFrame:VectorToWorldSpace(offset))
	root.AssemblyLinearVelocity = Vector3.zero
end

local function buildFloor(number: number)
	Doors.stopFlights()
	local old = Workspace:FindFirstChild("Tower")
	if old then
		old:Destroy()
	end
	-- Remove any other spawn (Studio's Baseplate template has one) so you start in the tower.
	for _, item in Workspace:GetChildren() do
		if item:IsA("SpawnLocation") then
			item:Destroy()
		end
	end

	local tower = Instance.new("Folder")
	tower.Name = "Tower"
	tower.Parent = Workspace

	floorNumber = number
	floor = FloorGen.build(tower, number, Random.new(seed + number * 7919))
	cleared = {}
	clearedCount = 0
	exitOpen = false

	local info = floor :: FloorGen.FloorInfo
	setAttribute("Floor", number)
	setAttribute("FloorCount", #L.Floors)
	setAttribute("FloorTheme", info.theme)
	setAttribute("RoomsTotal", #info.rooms)
	setAttribute("RoomsCleared", 0)
	setAttribute("ExitOpen", false)
	setAttribute("FloorFinishedAt", 0)

	-- You start in the arrival room, so it's already clear.
	markCleared(info.rooms[info.startRoom])
end

local function startFloor(number: number, withFade: boolean)
	busy = true
	if withFade then
		remote:FireAllClients("FadeOut")
		task.wait(L.FadeTime + 0.1)
	end
	buildFloor(number)
	for _, player in Players:GetPlayers() do
		placeCharacter(player)
	end
	local now = Workspace:GetServerTimeNow()
	setAttribute("FloorStartedAt", now)
	if number == 1 then
		runStartedAt = now
		floorTimes = {}
		doorsKicked = 0
	end
	local info = floor :: FloorGen.FloorInfo
	remote:FireAllClients("FloorStart", number, #L.Floors, info.theme)
	busy = false
end

local function newSeed()
	seed = if L.Seed ~= 0 then L.Seed else Random.new():NextInteger(1, 2 ^ 30)
end

local function finishFloor()
	busy = true
	local now = Workspace:GetServerTimeNow()
	setAttribute("FloorFinishedAt", now)
	table.insert(floorTimes, now - (ReplicatedStorage:GetAttribute("FloorStartedAt") :: number))

	if floorNumber < #L.Floors then
		startFloor(floorNumber + 1, true)
		return
	end

	-- Top of the tower.
	remote:FireAllClients("TowerCleared", now - runStartedAt, floorTimes, doorsKicked)
	task.wait(L.TowerClearedHold)
	newSeed()
	startFloor(1, true)
end

local elapsed = 0
local function check(dt: number)
	elapsed += dt
	if elapsed < CHECK_INTERVAL then
		return
	end
	elapsed = 0
	local info = floor
	if busy or not info then
		return
	end

	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root then
			local position = root.Position
			for _, room in info.rooms do
				if not cleared[room.index] and inside(room, position) and isRoomClear(room) then
					markCleared(room)
				end
			end

			if exitOpen then
				local pad = info.exitPad
				local offset = pad.CFrame:PointToObjectSpace(position)
				if math.abs(offset.X) < pad.Size.X / 2 + 0.5 and math.abs(offset.Z) < pad.Size.Z / 2 + 0.5 then
					task.spawn(finishFloor)
					return
				end
			end
		end
	end
end

function Levels.start()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	remote = Instance.new("RemoteEvent")
	remote.Name = "LevelEvent"
	remote.Parent = remotes

	Doors.onBreach(function()
		doorsKicked += 1
	end)

	newSeed()
	startFloor(1, false)
	RunService.Heartbeat:Connect(check)
end

return Levels
