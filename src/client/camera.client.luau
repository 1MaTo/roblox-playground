--!strict
local players = game:GetService("Players")
local player = players.LocalPlayer

local zoomDistance = 12
local focusOffset = Vector3.new(0, 4, 0)

player.CameraMinZoomDistance = zoomDistance
player.CameraMaxZoomDistance = zoomDistance

local function setCharacterOffset(character: Model): ()
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.CameraOffset = focusOffset
end

if player.Character then
	setCharacterOffset(player.Character)
end

player.CharacterAdded:Connect(setCharacterOffset)
