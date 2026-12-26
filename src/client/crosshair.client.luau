--!strict
local players = game:GetService("Players")
local player = players.LocalPlayer

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "Crosshair"
screenGui.ScreenInsets = Enum.ScreenInsets.None
screenGui.ResetOnSpawn = false
screenGui.Parent = player:WaitForChild("PlayerGui")

local dot = Instance.new("Frame")
dot.Name = "CenterDot"
dot.Size = UDim2.fromOffset(6, 6)
dot.Position = UDim2.fromScale(0.5, 0.5)
dot.AnchorPoint = Vector2.new(0.5, 0.5)
dot.BackgroundColor3 = Color3.new(1, 1, 1)
dot.BorderSizePixel = 0
dot.Parent = screenGui

local round = Instance.new("UICorner")
round.CornerRadius = UDim.new(1, 0)
round.Parent = dot
