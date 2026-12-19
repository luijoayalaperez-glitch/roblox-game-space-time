--!strict
-- The tower run: builds floor 1, watches which rooms players have cleared,
-- opens the stairs once every room is clear, and takes everyone up to the
-- next floor. After the top floor it shows the results and starts a new tower.
--
-- A room is cleared once every goat in it is down. Rooms with nobody in
-- them clear when a player walks in. If every player goes down, the floor
-- restarts with the same layout.
--
-- The HUD reads these attributes on ReplicatedStorage:
--   Floor, FloorCount, FloorTheme, RoomsCleared, RoomsTotal, ExitOpen, EnemiesLeft,
--   FloorStartedAt, FloorFinishedAt (server time, 0 while the floor is running)
-- and the "LevelEvent" remote sends one-off moments: FadeOut, FloorStart,
-- RoomCleared, ExitOpen, Down, TowerCleared.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Combat = require(script.Parent.Combat)
local Doors = require(script.Parent.Doors)
local Enemies = require(script.Parent.Enemies)
local FloorGen = require(script.Parent.FloorGen)

local L = Config.Levels

local Levels = {}

local CHECK_INTERVAL = 0.15 -- seconds between "who is in which room" checks

local remote: RemoteEvent
local seed = 0
local floorNumber = 0
local floor: FloorGen.FloorInfo? = nil
local cleared: { [number]: boolean } = {}
local visited: { [number]: boolean } = {}
local clearedCount = 0
local exitOpen = false
local busy = true -- true while switching floors

-- Stats for the results screen.
local runStartedAt = 0
local floorTimes: { number } = {}
local doorsKicked = 0
local kills = 0
local restarts = 0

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

-- A room is clear when all its goats are down, and you've been in it
-- (or it had goats, which you dropped from the doorway).
local function isRoomClear(room: FloorGen.Room): boolean
	if Enemies.aliveIn(room.index) > 0 then
		return false
	end
	return visited[room.index] == true or Enemies.totalIn(room.index) > 0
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
	Enemies.clear()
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
	local rng = Random.new(seed + number * 7919)
	floor = FloorGen.build(tower, number, rng)
	cleared = {}
	visited = {}
	clearedCount = 0
	exitOpen = false

	local info = floor :: FloorGen.FloorInfo

	-- Goats in every room but the one you arrive in.
	local E = Config.Enemies
	local bonus = E.PerFloorBonus * (number - 1)
	local low = math.floor(E.PerRoomMin + bonus)
	local high = math.max(low, math.floor(E.PerRoomMax + bonus))
	-- A clear spot between the furniture; each goat then blocks its own spot.
	local function spotsFor(room: FloorGen.Room, count: number): { Vector3 }
		local spots = {}
		for _ = 1, count do
			local spot = FloorGen.freeSpot(room, rng, 1.5)
			table.insert(spots, spot)
			table.insert(room.blocked, { spot.X - 1.5, spot.X + 1.5, spot.Z - 1.5, spot.Z + 1.5 })
		end
		return spots
	end
	for _, room in info.rooms do
		if room.index ~= info.startRoom then
			Enemies.spawn(tower, room.index, spotsFor(room, rng:NextInteger(low, high)), rng)
		end
	end
	-- Never an empty floor: at least one goat more than the floor number.
	local others = {}
	for _, room in info.rooms do
		if room.index ~= info.startRoom then
			table.insert(others, room)
		end
	end
	while Enemies.aliveCount() < number + 1 and #others > 0 do
		local room = others[rng:NextInteger(1, #others)]
		Enemies.spawn(tower, room.index, spotsFor(room, 1), rng)
	end
	setAttribute("EnemiesLeft", Enemies.aliveCount())
	setAttribute("Floor", number)
	setAttribute("FloorCount", #L.Floors)
	setAttribute("FloorTheme", info.theme)
	setAttribute("RoomsTotal", #info.rooms)
	setAttribute("RoomsCleared", 0)
	setAttribute("ExitOpen", false)
	setAttribute("FloorFinishedAt", 0)

	-- You start in the arrival room, so it's already clear.
	visited[info.startRoom] = true
	markCleared(info.rooms[info.startRoom])
end

local function startFloor(number: number, withFade: boolean, respawn: boolean?)
	busy = true
	if withFade then
		remote:FireAllClients("FadeOut")
		task.wait(L.FadeTime + 0.1)
	end
	buildFloor(number)
	for _, player in Players:GetPlayers() do
		if respawn then
			player:LoadCharacter() -- new character appears on the new spawn
		else
			placeCharacter(player)
		end
	end
	local now = Workspace:GetServerTimeNow()
	setAttribute("FloorStartedAt", now)
	if number == 1 and not respawn then
		runStartedAt = now
		floorTimes = {}
		doorsKicked = 0
		kills = 0
		restarts = 0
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
	remote:FireAllClients("TowerCleared", now - runStartedAt, floorTimes, doorsKicked, kills, restarts)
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

	for _, room in info.rooms do
		if not cleared[room.index] and isRoomClear(room) then
			markCleared(room)
		end
	end

	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root then
			local position = root.Position
			for _, room in info.rooms do
				if inside(room, position) then
					visited[room.index] = true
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

	Doors.onBreach(function(player, door)
		doorsKicked += 1
		local panel = door.PrimaryPart
		if panel then
			Enemies.heardBreach(player, panel.Position)
		end
	end)
	Combat.onKill(function()
		kills += 1
	end)
	Enemies.onDeath(function()
		setAttribute("EnemiesLeft", Enemies.aliveCount())
	end)

	-- Everyone down: restart this floor with the same layout.
	local function onDown()
		if busy then
			return
		end
		for _, player in Players:GetPlayers() do
			if rootOf(player) then
				return
			end
		end
		busy = true
		restarts += 1
		remote:FireAllClients("Down")
		task.wait(Config.Player.RestartDelay)
		startFloor(floorNumber, true, true)
	end
	local function watch(player: Player)
		player.CharacterAdded:Connect(function(character)
			local humanoid = character:WaitForChild("Humanoid", 10)
			if humanoid and humanoid:IsA("Humanoid") then
				humanoid.Died:Connect(function()
					task.defer(onDown)
				end)
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end

	newSeed()
	startFloor(1, false)
	RunService.Heartbeat:Connect(check)
end

return Levels
