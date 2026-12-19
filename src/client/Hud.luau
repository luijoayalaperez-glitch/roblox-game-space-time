--!strict
-- Minimal on-screen UI: crosshair dot, "kick" prompt, and a controls hint.

local Players = game:GetService("Players")

local Hud = {}

local prompt: TextLabel? = nil

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

function Hud.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "FloorbreakHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local dot = Instance.new("Frame")
	dot.Name = "Crosshair"
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromOffset(4, 4)
	dot.BackgroundColor3 = Color3.new(1, 1, 1)
	dot.BorderSizePixel = 0
	corner(dot, 2)
	dot.Parent = gui

	local label = Instance.new("TextLabel")
	label.Name = "KickPrompt"
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.new(0.5, 0, 0.5, 28)
	label.Size = UDim2.fromOffset(160, 28)
	label.BackgroundColor3 = Color3.fromRGB(15, 15, 18)
	label.BackgroundTransparency = 0.35
	label.TextColor3 = Color3.fromRGB(255, 196, 64)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 16
	label.Text = "[F]  KICK DOOR"
	label.Visible = false
	corner(label, 4)
	label.Parent = gui
	prompt = label

	local help = Instance.new("TextLabel")
	help.Name = "Controls"
	help.AnchorPoint = Vector2.new(0, 1)
	help.Position = UDim2.new(0, 16, 1, -16)
	help.Size = UDim2.fromOffset(300, 140)
	help.BackgroundTransparency = 1
	help.TextColor3 = Color3.fromRGB(220, 220, 220)
	help.TextTransparency = 0.25
	help.TextXAlignment = Enum.TextXAlignment.Left
	help.TextYAlignment = Enum.TextYAlignment.Bottom
	help.Font = Enum.Font.Gotham
	help.TextSize = 14
	help.Text =
		"WASD  move\nShift  sprint\nCtrl (hold) / C (toggle)  crouch\nCrouch while sprinting  slide\nSpace  jump (keeps slide speed)\nF  kick door\nClick  shoot    R  reload"
	help.Parent = gui
end

function Hud.setPromptVisible(visible: boolean)
	if prompt then
		prompt.Visible = visible
	end
end

return Hud
