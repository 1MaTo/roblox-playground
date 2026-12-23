local Players = game:GetService("Players")
local player = Players.LocalPlayer

local ZOOM_DISTANCE = 12
local FOCUS_OFFSET = Vector3.new(0, 4, 0)

player.CameraMinZoomDistance = ZOOM_DISTANCE
player.CameraMaxZoomDistance = ZOOM_DISTANCE

local function setCharacterOffset(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.CameraOffset = FOCUS_OFFSET
end

if player.Character then
	setCharacterOffset(player.Character)
end

player.CharacterAdded:Connect(setCharacterOffset)
