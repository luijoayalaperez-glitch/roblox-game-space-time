--!strict
-- Shared game clock. The server sets the scale; everyone reads it.
-- Roblox physics can't be slowed down, so anything that should feel slow
-- motion (door debris, player speed, later enemies and bullets) multiplies
-- its delta time by TimeScale.get().

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(script.Parent.Config)

local TimeScale = {}

function TimeScale.get(): number
	local value = ReplicatedStorage:GetAttribute(Config.TimeScaleAttribute)
	if typeof(value) == "number" then
		return value
	end
	return 1
end

function TimeScale.changed(callback: (number) -> ()): RBXScriptConnection
	return ReplicatedStorage:GetAttributeChangedSignal(Config.TimeScaleAttribute):Connect(function()
		callback(TimeScale.get())
	end)
end

return TimeScale
