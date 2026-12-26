--!strict
local ecs = game:GetService("ReplicatedStorage").Shared.ecs
local world = require(ecs.world)
local shared = require(ecs.components)
local server = require(script.Parent.Parent.components)

local moving = world:query(shared.position, server.route, server.movementSpeed):cached()
local groundParams = RaycastParams.new()
groundParams.RespectCanCollide = true

local function advance(entity: world.Entity, position: Vector3, route: server.Route, remaining: number): boolean
	local current = position
	local yaw = world:get(entity, shared.rotation)
	while remaining > 0 and route.nextIndex <= #route.waypoints do
		local waypoint = route.waypoints[route.nextIndex]
		local delta = (waypoint.Position - current) * Vector3.new(1, 0, 1)
		local distance = delta.Magnitude
		if distance > 0.0001 then
			local travel = math.min(remaining, distance)
			local nextPosition = current + delta.Unit * travel
			local ground = workspace:Raycast(nextPosition + Vector3.yAxis * 2, -Vector3.yAxis * 5, groundParams)
			if not ground then
				return false
			end
			current = ground.Position
			yaw = math.atan2(-delta.X, -delta.Z)
			remaining -= travel
			if travel < distance then
				break
			end
		end
		route.nextIndex += 1
	end
	if current ~= position then
		world:set(entity, shared.position, current)
	end
	if yaw and world:get(entity, shared.rotation) ~= yaw then
		world:set(entity, shared.rotation, yaw)
	end
	return route.nextIndex <= #route.waypoints
end

local finished: { world.Entity } = {}
local obstructed: { world.Entity } = {}
local function movement(deltaTime: number): ()
	for entity, position, route, speed in moving do
		local step = speed * deltaTime
		local direction = route.destination - position
		-- Direct routes have no Path.Blocked signal. Check for new obstructions.
		if not route.path and step > 0 and direction.Magnitude > 0.001 and workspace:Blockcast(
			CFrame.new(position + Vector3.yAxis * 2.55),
			Vector3.new(4, 4.9, 4),
			direction.Unit * math.min(step, direction.Magnitude),
			groundParams
		) then
			table.insert(obstructed, entity)
		elseif not world:has(entity, server.destination) or not advance(entity, position, route, step) then
			table.insert(finished, entity)
		end
	end
	-- Removing components during iteration could skip another unit in the same archetype.
	for _, entity in obstructed do
		world:remove(entity, server.route)
	end
	table.clear(obstructed)
	for _, entity in finished do
		local route = world:get(entity, server.route)
		if route and world:get(entity, server.destination) == route.destination then
			world:remove(entity, server.destination)
		end
		world:remove(entity, server.route)
	end
	table.clear(finished)
end

return movement
