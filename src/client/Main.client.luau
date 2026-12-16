--!strict
-- Starts every client system. Runs once when the player joins.

local Movement = require(script.Parent.Movement)
local CameraFeel = require(script.Parent.CameraFeel)
local SlowMoEffects = require(script.Parent.SlowMoEffects)
local Hud = require(script.Parent.Hud)
local Breach = require(script.Parent.Breach)

Hud.start()
Movement.start()
CameraFeel.start()
Breach.start()
SlowMoEffects.start() -- last: it may wait briefly for the server's sound group
