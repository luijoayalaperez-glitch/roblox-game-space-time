--!strict
-- Dresses every player as their Animal SWAT animal. The normal Roblox body
-- stays underneath (it does the walking and gets hit), but it's made
-- invisible and the low-poly animal is welded on top.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Animals = require(ReplicatedStorage.Shared.Animals)
local Config = require(ReplicatedStorage.Shared.Config)

local Avatar = {}

local function dress(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not humanoid or not humanoid:IsA("Humanoid") or not root or not root:IsA("BasePart") then
		return
	end

	humanoid.MaxHealth = Config.Player.MaxHealth
	humanoid.Health = Config.Player.MaxHealth
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None

	-- Hide the normal body, hats, clothes and face.
	for _, item in character:GetDescendants() do
		if item:IsA("Accessory") or item:IsA("Clothing") or item:IsA("ShirtGraphic") then
			item:Destroy()
		elseif item:IsA("Decal") and item.Parent and item.Parent.Name == "Head" then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Transparency = 1
		end
	end
	character.DescendantAdded:Connect(function(item)
		if item:IsA("Accessory") then
			task.defer(item.Destroy, item)
		end
	end)

	local kind = character:GetAttribute("Animal") or Config.PlayerAnimal
	local costume = Animals.build(kind)
	costume.Name = "Costume"

	-- Feet of the costume on the floor, under the root part.
	local feetDrop = humanoid.HipHeight + root.Size.Y / 2
	if humanoid.RigType == Enum.HumanoidRigType.R6 then
		feetDrop = root.Size.Y / 2 + 2 -- R6 legs are 2 studs
	end
	costume:PivotTo(root.CFrame * CFrame.new(0, -feetDrop, 0))

	for _, part in costume:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.Massless = true
			part.CanQuery = false -- shots hit the (invisible) body underneath
			part.CastShadow = true
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = part
			weld.Parent = part
		end
	end
	costume.Parent = character
end

function Avatar.start()
	-- An empty "Health" script switches off Roblox's slow health regen.
	local characterScripts = StarterPlayer:FindFirstChildOfClass("StarterCharacterScripts")
	if characterScripts and not characterScripts:FindFirstChild("Health") then
		local noRegen = Instance.new("Script")
		noRegen.Name = "Health"
		noRegen.Parent = characterScripts
	end

	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function(character)
			task.spawn(dress, character)
		end)
		if player.Character then
			task.spawn(dress, player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

return Avatar
