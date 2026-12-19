--!strict
-- Screen look during slow motion: drained colour, cold tint, soft edges.
-- Strength follows the shared time scale, so it fades in and out smoothly.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage.Shared.Config)
local TimeScale = require(ReplicatedStorage.Shared.TimeScale)

local SlowMoEffects = {}

local function makeEffect(className: string, name: string): any
	local existing = Lighting:FindFirstChild(name)
	if existing then
		existing:Destroy()
	end
	local effect = Instance.new(className :: any)
	effect.Name = name
	effect.Parent = Lighting
	return effect
end

function SlowMoEffects.start()
	local color = makeEffect("ColorCorrectionEffect", "SlowMoColor") :: ColorCorrectionEffect
	local blur = makeEffect("BlurEffect", "SlowMoBlur") :: BlurEffect
	blur.Size = 0

	-- Every sound in the "World" group (made by the server) gets pitched down in slow motion.
	local group = SoundService:WaitForChild("World", 10)
	if not group then
		local newGroup = Instance.new("SoundGroup")
		newGroup.Name = "World"
		newGroup.Parent = SoundService
		group = newGroup
	end
	local pitch = Instance.new("PitchShiftSoundEffect")
	pitch.Octave = 1
	pitch.Parent = group

	local intensity = 0
	RunService.RenderStepped:Connect(function(dt)
		local scale = TimeScale.get()
		local target = math.clamp((1 - scale) / (1 - Config.Breach.SlowMoScale), 0, 1)
		intensity += (target - intensity) * (1 - math.exp(-10 * dt))

		color.Saturation = -0.55 * intensity
		color.Contrast = 0.18 * intensity
		color.Brightness = -0.03 * intensity
		color.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(205, 225, 255), intensity)
		blur.Size = 2 * intensity
		pitch.Octave = 1 - 0.35 * intensity
	end)
end

return SlowMoEffects
