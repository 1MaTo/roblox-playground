--!strict
local ecs = game:GetService("ReplicatedStorage").Shared.ecs
local world = require(ecs.world)
local shared = require(ecs.components)
local server = require(script.Parent.Parent.components)
local trackProgress = require(script.Parent.Parent["track-progress"])
world:removed(server.destination, function(entity: world.Entity): ()
	local progress = world:get(entity, server.progress)
	if progress then
		progress.waiting = 0
		progress.reroute = nil
		progress.previousGoal = nil
	end
end)
local crowd = require(script.Parent.crowd)
local traversal = require(script.Parent.Parent.traversal)
local horizontal = Vector3.new(1, 0, 1)

local function supportedPosition(origin: Vector3, proposed: Vector3, radius: number): Vector3
	if (proposed - origin).Magnitude < 0.0001 then
		return origin
	end
	local ground = traversal.ground(proposed)
	if not ground then
		return origin
	end
	local hit = traversal.obstacle(origin, ground.Position, radius)
	if not hit then
		return ground.Position
	end
	-- Keep the component parallel to the wall when the crowd pushes us into it.
	local step = proposed - origin
	local slide = step - hit.Normal * step:Dot(hit.Normal)
	if slide.Magnitude > 0.001 then
		local along = traversal.ground(origin + slide * horizontal)
		if along and traversal.clear(origin, along.Position, radius) then
			return along.Position
		end
	end
	return origin
end

local function movement(deltaTime: number, agents: { crowd.Agent }): ()
	for _, agent in agents do
		local entity = agent.entity
		local route = world:get(entity, server.route)
		local origin = agent.position
		local position: Vector3
		if agent.turn and route then
			-- Check each leg separately so the sweep cannot cut through the corner.
			position = supportedPosition(origin, agent.turn, agent.radius)
			if ((position - agent.turn) * horizontal).Magnitude < 0.01 then
				route.nextIndex += 1
				origin = position
				position = supportedPosition(origin, origin + (agent.proposed - agent.turn), agent.radius)
			end
		else
			position = supportedPosition(origin, agent.proposed, agent.radius)
		end
		local velocity = (position - origin) * horizontal / deltaTime
		if position ~= agent.position then
			world:set(entity, shared.position, position)
			-- Contact corrections should not spin a blocked unit to face a shove.
			if not agent.yielding and velocity.Magnitude > 0.5 and (agent.turn or velocity:Dot(agent.desired) > 0) then
				local yaw = math.atan2(-velocity.X, -velocity.Z)
				if world:get(entity, shared.rotation) ~= yaw then
					world:set(entity, shared.rotation, yaw)
				end
			end
		end
		if not route then
			continue
		end
		local destination = world:get(entity, server.destination)
		if not destination or route.nextIndex > #route.waypoints then
			if destination == route.destination then
				world:remove(entity, server.destination)
			end
			world:remove(entity, server.route)
		else
			trackProgress(agent, position, route, deltaTime)
		end
	end
end

return movement
