--!strict
-- Server side of the player's gun: checks each shot and applies damage.
-- The client shows the shot right away; the server re-traces it from the
-- player's head so nobody can hit what they can't see.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Enemies = require(script.Parent.Enemies)

local G = Config.Gun

local Combat = {}

local lastShot: { [Player]: number } = {}
local killListeners: { (Player) -> () } = {}

local function onShoot(player: Player, origin: unknown, direction: unknown)
	if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" then
		return
	end
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not head or not head:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return
	end
	-- Allow a little lag, but not shots from across the map or faster than the gun fires.
	local now = os.clock()
	if now - (lastShot[player] or 0) < G.FireInterval * 0.7 then
		return
	end
	lastShot[player] = now
	if (origin - head.Position).Magnitude > 8 or direction.Magnitude < 0.5 then
		return
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local result = Workspace:Raycast(origin, direction.Unit * G.Range, params)
	if not result then
		return
	end
	local model = result.Instance:FindFirstAncestorOfClass("Model")
	if not model or not CollectionService:HasTag(model, Config.EnemyTag) then
		return
	end
	-- Anything from the bandana up counts as the head (enemies stand with their feet at the pivot).
	local headshot = result.Position.Y - model:GetPivot().Position.Y >= 3.7
	local damage = G.Damage * (if headshot then G.HeadshotMultiplier else 1)
	local killed = Enemies.damage(model, damage, player)

	local remote = ReplicatedStorage.Remotes:FindFirstChild("ShotHit")
	if remote and remote:IsA("RemoteEvent") then
		remote:FireClient(player, killed, headshot)
	end
	if killed then
		for _, listener in killListeners do
			task.spawn(listener, player)
		end
	end
end

function Combat.onKill(listener: (Player) -> ())
	table.insert(killListeners, listener)
end

function Combat.start()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	local shoot = Instance.new("RemoteEvent")
	shoot.Name = "Shoot"
	shoot.Parent = remotes
	local hit = Instance.new("RemoteEvent")
	hit.Name = "ShotHit"
	hit.Parent = remotes

	shoot.OnServerEvent:Connect(onShoot)
	Players.PlayerRemoving:Connect(function(player)
		lastShot[player] = nil
	end)
end

return Combat
