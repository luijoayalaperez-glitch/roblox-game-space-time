--!strict
-- Starts every client system. Runs once when the player joins.

local Movement = require(script.Parent.Movement)
local CameraFeel = require(script.Parent.CameraFeel)
local SlowMoEffects = require(script.Parent.SlowMoEffects)
local Hud = require(script.Parent.Hud)
local Breach = require(script.Parent.Breach)
local LevelHud = require(script.Parent.LevelHud)
local Gun = require(script.Parent.Gun)

Hud.start()
Movement.start()
CameraFeel.start()
Breach.start()
task.spawn(LevelHud.start) -- waits for the server's tower events
task.spawn(Gun.start) -- waits for the server's hit events
SlowMoEffects.start() -- last: it may wait briefly for the server's sound group
