--!strict
local ecs = game:GetService("ReplicatedStorage").Shared.ecs
local world = require(ecs.world)
local shared = require(ecs.components)
local server = require(script.Parent.Parent.components)
local traversal = require(script.Parent.Parent.traversal)
local agents = world
	:query(shared.position, server.movementSpeed, server.arrivalRadius, server.desiredVelocity, server.crowdRadius)
	:cached()

local horizontal = Vector3.new(1, 0, 1)

local function steering(deltaTime: number): ()
	for entity, position, speed, arrival, previous, radius in agents do
		local route = world:get(entity, server.route)
		local desired = Vector3.zero
		if route and world:has(entity, server.destination) and speed > 0 then
			if route.detour then
				local offset = (route.detour - position) * horizontal
				if offset.Magnitude > 0.35 then
					desired = offset.Unit * math.min(speed, offset.Magnitude / deltaTime)
				else
					route.detour = nil
				end
			end
			while not route.detour and route.nextIndex <= #route.waypoints do
				local final = route.nextIndex == #route.waypoints
				local offset = (route.waypoints[route.nextIndex].Position - position) * horizontal
				local distance = offset.Magnitude
				-- Don't fight a neighbor for an exact navmesh sample if the next leg is clear.
				if
					route.path
					and not final
					and distance < radius
					and traversal.direct(position, route.waypoints[route.nextIndex + 1].Position, radius)
				then
					route.nextIndex += 1
					continue
				end
				if distance > (if final then arrival else 0.01) then
					desired = offset.Unit * math.min(speed, distance / deltaTime)
					break
				end
				route.nextIndex += 1
			end
		end
		if desired ~= previous then
			world:set(entity, server.desiredVelocity, desired)
		end
	end
end

return steering
