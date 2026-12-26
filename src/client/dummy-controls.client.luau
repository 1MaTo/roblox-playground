--!strict
local inputService = game:GetService("UserInputService")
local player = game:GetService("Players").LocalPlayer
local command = game:GetService("ReplicatedStorage").DummyCommand

local function aim(move: boolean): ()
	local camera = workspace.CurrentCamera
	local mobs = workspace:FindFirstChild("Mobs")
	if not camera or not mobs then
		return
	end
	local center = camera.ViewportSize / 2
	local ray = camera:ViewportPointToRay(center.X, center.Y)
	local params = RaycastParams.new()
	local exclusions: { Instance } = {}
	if player.Character then
		table.insert(exclusions, player.Character)
	end
	if move then
		table.insert(exclusions, mobs)
		params.RespectCanCollide = true
	end
	params.FilterDescendantsInstances = exclusions
	local hit = workspace:Raycast(ray.Origin, ray.Direction * 140, params)
	if not hit then
		return
	end
	if move then
		if hit.Normal.Y >= 0.65 then
			command:FireServer("move", hit.Position)
		end
	elseif hit.Instance.Parent == mobs then
		command:FireServer("damage", hit.Position, hit.Instance:GetAttribute("ServerEntity"))
	end
end

inputService.InputBegan:Connect(function(input: InputObject, processed: boolean): ()
	if processed or inputService:GetFocusedTextBox() then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		aim(false)
	elseif input.UserInputType == Enum.UserInputType.MouseButton3 then
		aim(true)
	end
end)
