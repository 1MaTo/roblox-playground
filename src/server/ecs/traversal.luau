--!strict
local players = game:GetService("Players")
local config = require(script.Parent["crowd-config"])
local traversal = {}
local params = RaycastParams.new()
params.RespectCanCollide = true
local up = Vector3.yAxis
local horizontal = Vector3.new(1, 0, 1)

-- Characters are moving actors, never a walking surface or a permanent wall.
local function refreshFilter(): ()
	local characters: { Instance } = {}
	for _, player in players:GetPlayers() do
		if player.Character then
			table.insert(characters, player.Character)
		end
	end
	params.FilterDescendantsInstances = characters
end
local function watchPlayer(player: Player): ()
	player.CharacterAdded:Connect(refreshFilter)
	player.CharacterRemoving:Connect(function(): ()
		task.defer(refreshFilter)
	end)
	refreshFilter()
end
players.PlayerAdded:Connect(watchPlayer)
for _, player in players:GetPlayers() do
	watchPlayer(player)
end

function traversal.obstacle(origin: Vector3, destination: Vector3, radius: number): RaycastResult?
	local direction = (destination - origin) * horizontal
	if direction.Magnitude < 0.0001 then
		return nil
	end
	-- Leave room under the torso for a step, including the leading edge of a ramp.
	local bottom = config.stepHeight + 0.05
	local top = config.height + math.max(0, destination.Y - origin.Y)
	return workspace:Blockcast(
		CFrame.new(origin + up * ((top + bottom) / 2)),
		Vector3.new(radius * 2, top - bottom, radius * 2),
		direction,
		params
	)
end

function traversal.clear(origin: Vector3, destination: Vector3, radius: number): boolean
	return (destination - origin).Magnitude <= 1024 and traversal.obstacle(origin, destination, radius) == nil
end

function traversal.hasMeleeReach(origin: Vector3, target: Vector3): boolean
	-- Both endpoints are foot positions. Test at torso height above the slope.
	return workspace:Raycast(origin + up * 2, target - origin, params) == nil
end

function traversal.clearShot(feet: Vector3, target: Vector3): boolean
	local muzzle = feet + up * 3.4
	return workspace:Raycast(muzzle, target - muzzle, params) == nil
end

function traversal.slotGround(point: Vector3): Vector3?
	local hit = workspace:Raycast(point + up * 2, -up * 40, params)
	return if hit and hit.Normal.Y >= 0.75 then hit.Position else nil
end

function traversal.ground(point: Vector3): RaycastResult?
	local lift = config.stepHeight + 0.05
	local hit = workspace:Raycast(point + up * lift, -up * (lift * 2), params)
	if not hit or hit.Normal.Y < 0.75 or math.abs(hit.Position.Y - point.Y) > config.stepHeight then
		return nil
	end
	return hit
end

-- A click on walkable floor can still be too close to a wall for the body.
function traversal.fitGoal(point: Vector3, radius: number): Vector3
	local center = point + up * (config.stepHeight + 0.1)
	for _, axis in { Vector3.xAxis, Vector3.zAxis } do
		local positive = workspace:Raycast(center, axis * (radius + 0.2), params)
		local negative = workspace:Raycast(center, -axis * (radius + 0.2), params)
		if positive and negative then
			center += axis * ((positive.Distance - negative.Distance) / 2)
		elseif positive and positive.Distance < radius + 0.08 then
			center -= axis * (radius + 0.08 - positive.Distance)
		elseif negative and negative.Distance < radius + 0.08 then
			center += axis * (radius + 0.08 - negative.Distance)
		end
	end
	local projected = Vector3.new(center.X, point.Y, center.Z)
	local ground = traversal.ground(projected)
	return if ground then ground.Position else point
end

function traversal.direct(origin: Vector3, destination: Vector3, radius: number): boolean
	if math.abs(origin.Y - destination.Y) > config.stepHeight or not traversal.clear(origin, destination, radius) then
		return false
	end
	local start = traversal.ground(origin)
	local finish = traversal.ground(destination)
	if not start or not finish then
		return false
	end
	local floor = start.Instance
	if
		floor == finish.Instance
		and floor:IsA("Part")
		and floor.Shape == Enum.PartType.Block
		and start.Normal.Y > 0.999
		and finish.Normal.Y > 0.999
	then
		return true
	end
	-- Short transitions between supports, such as stepping onto the spawn pad.
	local distance = (destination - origin).Magnitude
	if distance > 48 then
		return false
	end
	local samples = math.ceil(distance)
	local previous = origin
	for index = 1, samples do
		local sample = origin:Lerp(destination, index / samples)
		local hit = traversal.ground(Vector3.new(sample.X, previous.Y, sample.Z))
		if not hit then
			return false
		end
		previous = hit.Position
	end
	return math.abs(previous.Y - destination.Y) < 0.1
end

return traversal
