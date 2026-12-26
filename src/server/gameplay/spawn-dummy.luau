--!strict
local units = require(script.Parent.Parent.units)

local function spawnDummy(): ()
	local spawnPad = workspace:WaitForChild("SpawnLocation") :: SpawnLocation
	local ahead = spawnPad.Position + spawnPad.CFrame.LookVector * 12
	local ground = workspace:Raycast(ahead + Vector3.yAxis * 5, -Vector3.yAxis * 50)
	assert(ground, "No ground near the spawn pad")

	local _, yaw = CFrame.lookAt(ground.Position, spawnPad.Position):ToOrientation()
	units.spawn(ground.Position, yaw, 100)
end

return spawnDummy
