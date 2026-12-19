--!strict
-- The goat gang. Each goat stands guard in a room, looking around.
-- When it sees you (or hears a door get kicked nearby) it turns, takes a
-- moment to react, then shoots. Everything it does runs on game time, so
-- slow motion after a breach gives you a window to drop them, and their
-- bullets crawl through the air where you can dodge them.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Animals = require(ReplicatedStorage.Shared.Animals)
local Config = require(ReplicatedStorage.Shared.Config)
local TimeScale = require(ReplicatedStorage.Shared.TimeScale)

local E = Config.Enemies

local Enemies = {}

type Enemy = {
	model: Model,
	room: number,
	position: Vector3, -- feet
	yaw: number, -- facing, radians
	homeYaw: number,
	health: number,
	alive: boolean,
	alertTimer: number?, -- counts down to the first shot
	target: Player?,
	fireTimer: number,
	lookTimer: number,
	fallen: number, -- 0..1 how far it has toppled after dying
}

type Bullet = {
	part: BasePart,
	position: Vector3,
	velocity: Vector3,
	travelled: number,
}

local enemies: { Enemy } = {}
local bullets: { Bullet } = {}
local folder: Folder? = nil
local deathListeners: { (number) -> () } = {}

local SHOT_SOUND = "rbxasset://sounds/paintball.wav"
local HIT_SOUND = "rbxasset://sounds/hit.wav"
local EYE_HEIGHT = 4.4

local function playSound(id: string, at: BasePart, speed: number, volume: number)
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.PlaybackSpeed = speed
	sound.Volume = volume
	sound.RollOffMaxDistance = 150
	local group = SoundService:FindFirstChild("World")
	if group and group:IsA("SoundGroup") then
		sound.SoundGroup = group
	end
	sound.Parent = at
	sound:Play()
	task.delay(3, function()
		sound:Destroy()
	end)
end

local function headOf(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if head and head:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return head, humanoid
	end
	return nil, nil
end

local function rayParams(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = {}
	if folder then
		table.insert(exclude, folder)
	end
	params.FilterDescendantsInstances = exclude
	return params
end

local function canSee(enemy: Enemy, player: Player): boolean
	local head = headOf(player)
	if not head then
		return false
	end
	local eye = enemy.position + Vector3.new(0, EYE_HEIGHT, 0)
	local toPlayer = head.Position - eye
	if toPlayer.Magnitude > E.SightRange then
		return false
	end
	local facing = Vector3.new(-math.sin(enemy.yaw), 0, -math.cos(enemy.yaw))
	local flat = Vector3.new(toPlayer.X, 0, toPlayer.Z)
	local close = flat.Magnitude < 6
	if not close and flat.Unit:Dot(facing) < math.cos(math.rad(E.SightAngle)) then
		return false
	end
	local result = Workspace:Raycast(eye, toPlayer, rayParams())
	return result ~= nil and result.Instance:IsDescendantOf(player.Character :: Model)
end

local function alert(enemy: Enemy, player: Player, reaction: number)
	if not enemy.alive then
		return
	end
	enemy.target = player
	if enemy.alertTimer == nil then
		enemy.alertTimer = reaction
		enemy.fireTimer = 0
	end
end

local function place(enemy: Enemy)
	local tilt = CFrame.Angles(-enemy.fallen * math.pi / 2, 0, 0)
	enemy.model:PivotTo(CFrame.new(enemy.position) * CFrame.Angles(0, enemy.yaw, 0) * tilt)
end

local function fire(enemy: Enemy, head: BasePart)
	local muzzle = enemy.model:FindFirstChild("Gun") :: BasePart?
	local origin = if muzzle
		then (muzzle.CFrame * CFrame.new(0, 0, -muzzle.Size.Z / 2 - 0.3)).Position
		else enemy.position + Vector3.new(0, 2.7, 0)
	local aim = (head.Position - Vector3.new(0, 0.6, 0) - origin).Unit
	local spread = math.rad(E.Spread)
	local wobble = CFrame.Angles((math.random() - 0.5) * 2 * spread, (math.random() - 0.5) * 2 * spread, 0)
	local direction = (CFrame.lookAt(Vector3.zero, aim) * wobble).LookVector

	local part = Instance.new("Part")
	part.Name = "Bullet"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Size = Vector3.new(0.22, 0.22, 1.8)
	part.Material = Enum.Material.Neon
	part.Color = Color3.fromRGB(255, 214, 90)
	part.CFrame = CFrame.lookAt(origin, origin + direction)
	part.Parent = folder

	table.insert(bullets, { part = part, position = origin, velocity = direction * E.BulletSpeed, travelled = 0 })
	if muzzle then
		playSound(SHOT_SOUND, muzzle, 0.8, 0.8)
	end
end

local function updateEnemy(enemy: Enemy, step: number)
	if not enemy.alive then
		if enemy.fallen < 1 then
			enemy.fallen = math.min(1, enemy.fallen + step * 3)
			place(enemy)
		end
		return
	end

	-- Look for players.
	if enemy.target == nil or not headOf(enemy.target) then
		enemy.target = nil
		enemy.alertTimer = nil
		for _, player in Players:GetPlayers() do
			if canSee(enemy, player) then
				alert(enemy, player, E.ReactionTime)
				break
			end
		end
	end

	local desiredYaw = enemy.homeYaw
	local target = enemy.target
	local head = target and headOf(target)
	if head then
		local flat = head.Position - enemy.position
		desiredYaw = math.atan2(-flat.X, -flat.Z)
	else
		-- Idle: glance around now and then.
		enemy.lookTimer -= step
		if enemy.lookTimer <= 0 then
			enemy.lookTimer = 2 + math.random() * 3
			enemy.homeYaw += (math.random() - 0.5) * math.rad(120)
		end
	end

	local diff = (desiredYaw - enemy.yaw + math.pi) % (2 * math.pi) - math.pi
	local turn = math.clamp(diff, -E.TurnSpeed * step, E.TurnSpeed * step)
	enemy.yaw += turn
	place(enemy)

	if head and enemy.alertTimer then
		enemy.alertTimer -= step
		if enemy.alertTimer <= 0 and math.abs(diff) < math.rad(25) then
			enemy.fireTimer -= step
			if enemy.fireTimer <= 0 and target and canSee(enemy, target) then
				enemy.fireTimer = E.FireInterval * (0.8 + math.random() * 0.4)
				fire(enemy, head)
			end
		end
	end
end

local function updateBullets(step: number)
	local params = rayParams()
	for i = #bullets, 1, -1 do
		local bullet = bullets[i]
		local move = bullet.velocity * step
		local result = Workspace:Raycast(bullet.position, move, params)
		local done = false
		if result then
			local model = result.Instance:FindFirstAncestorOfClass("Model")
			local humanoid = model and model:FindFirstChildOfClass("Humanoid")
			if humanoid and Players:GetPlayerFromCharacter(model) then
				humanoid:TakeDamage(E.BulletDamage)
				playSound(HIT_SOUND, result.Instance :: BasePart, 1.1, 0.7)
			end
			done = true
		else
			bullet.position += move
			bullet.travelled += move.Magnitude
			bullet.part.CFrame = CFrame.lookAt(bullet.position, bullet.position + bullet.velocity)
			done = bullet.travelled > 250
		end
		if done then
			bullet.part:Destroy()
			table.remove(bullets, i)
		end
	end
end

-- Put `count` goats in a room at random spots, facing random ways.
function Enemies.spawn(
	parent: Instance,
	roomIndex: number,
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	count: number,
	rng: Random
)
	if not folder or folder.Parent ~= parent then
		local f = Instance.new("Folder")
		f.Name = "Enemies"
		f.Parent = parent
		folder = f
	end
	local margin = 3
	for _ = 1, count do
		local model = Animals.build("Goat")
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.CanQuery = true -- so shots can hit it
			end
		end
		CollectionService:AddTag(model, Config.EnemyTag)
		local yaw = rng:NextNumber(0, math.pi * 2)
		local enemy: Enemy = {
			model = model,
			room = roomIndex,
			position = Vector3.new(rng:NextNumber(x0 + margin, x1 - margin), 0, rng:NextNumber(z0 + margin, z1 - margin)),
			yaw = yaw,
			homeYaw = yaw,
			health = E.Health,
			alive = true,
			alertTimer = nil,
			target = nil,
			fireTimer = 0,
			lookTimer = rng:NextNumber(1, 4),
			fallen = 0,
		}
		model:SetAttribute("Health", enemy.health)
		place(enemy)
		model.Parent = folder
		table.insert(enemies, enemy)
	end
end

-- Remove every goat and bullet (before a floor is thrown away).
function Enemies.clear()
	for _, bullet in bullets do
		bullet.part:Destroy()
	end
	table.clear(bullets)
	table.clear(enemies)
	if folder then
		folder:Destroy()
		folder = nil
	end
end

function Enemies.aliveIn(roomIndex: number): number
	local count = 0
	for _, enemy in enemies do
		if enemy.alive and enemy.room == roomIndex then
			count += 1
		end
	end
	return count
end

function Enemies.totalIn(roomIndex: number): number
	local count = 0
	for _, enemy in enemies do
		if enemy.room == roomIndex then
			count += 1
		end
	end
	return count
end

function Enemies.aliveCount(): number
	local count = 0
	for _, enemy in enemies do
		if enemy.alive then
			count += 1
		end
	end
	return count
end

function Enemies.onDeath(listener: (number) -> ())
	table.insert(deathListeners, listener)
end

local function find(model: Model): Enemy?
	for _, enemy in enemies do
		if enemy.model == model then
			return enemy
		end
	end
	return nil
end

-- Called by Combat when a player's shot lands. Returns true if it killed.
function Enemies.damage(model: Model, amount: number, shooter: Player?): boolean
	local enemy = find(model)
	if not enemy or not enemy.alive then
		return false
	end
	enemy.health -= amount
	model:SetAttribute("Health", math.max(0, enemy.health))
	if enemy.health > 0 then
		-- Getting shot means you know where the shooter is.
		if shooter then
			alert(enemy, shooter, E.ReactionTime * 0.6)
		end
		return false
	end
	enemy.alive = false
	CollectionService:RemoveTag(model, Config.EnemyTag)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanQuery = false
		end
	end
	local body = model:FindFirstChild("Body")
	if body and body:IsA("BasePart") then
		playSound(HIT_SOUND, body, 0.7, 1)
	end
	for _, listener in deathListeners do
		task.spawn(listener, enemy.room)
	end
	return true
end

-- A door got kicked: goats close enough hear it and turn to face the kicker.
function Enemies.heardBreach(player: Player, at: Vector3)
	for _, enemy in enemies do
		if enemy.alive and (enemy.position - at).Magnitude <= E.HearKickRange then
			alert(enemy, player, E.KickReactionTime)
		end
	end
end

function Enemies.start()
	RunService.Heartbeat:Connect(function(dt)
		local step = dt * TimeScale.get()
		for _, enemy in enemies do
			updateEnemy(enemy, step)
		end
		updateBullets(step)
	end)
end

return Enemies
