--!strict
local pathfindingService = game:GetService("PathfindingService")
local ecs = game:GetService("ReplicatedStorage").Shared.ecs
local world = require(ecs.world)
local shared = require(ecs.components)
local server = require(script.Parent.Parent.components)

type Entity = world.Entity
local orders =
	world:query(shared.position, server.destination):with(server.movementSpeed):without(server.pathfinding):cached()

-- Removing a route also disconnects its Blocked listener, including on despawn.
world:removed(server.route, function(entity: Entity): ()
	local route = world:get(entity, server.route)
	if route and route.path then
		route.path:Destroy()
	end
end)

local rampRoute = require(script.Parent.Parent["ramp-route"])
local cornerRoute = require(script.Parent.Parent["corner-route"])
local traversal = require(script.Parent.Parent.traversal)

local function replaceRoute(entity: Entity, route: server.Route): ()
	-- Setting over a component doesn't trigger its removal hook.
	local previous = world:get(entity, server.route)
	if previous and previous.path then
		previous.path:Destroy()
	end
	world:set(entity, server.route, route)
end

local function compute(entity: Entity, origin: Vector3, destination: Vector3, retries: number): ()
	if
		not world:contains(entity)
		or world:get(entity, server.destination) ~= destination
		or world:has(entity, server.pathfinding)
	then
		return
	end
	local radius = assert(world:get(entity, server.crowdRadius))
	if traversal.direct(origin, destination, radius) then
		replaceRoute(entity, {
			path = nil,
			destination = destination,
			waypoints = { PathWaypoint.new(destination, Enum.PathWaypointAction.Walk) },
			nextIndex = 1,
		})
		return
	end
	local corners = rampRoute(origin, destination, radius) or cornerRoute(origin, destination, radius)
	if corners then
		replaceRoute(entity, { path = nil, destination = destination, waypoints = corners, nextIndex = 1 })
		return
	end
	local path = pathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = false })
	world:set(entity, server.pathfinding, path)
	local success = pcall(function(): ()
		path:ComputeAsync(origin, destination)
	end)

	-- ComputeAsync yields. Only the current request can install a route.
	if not world:contains(entity) or world:get(entity, server.pathfinding) ~= path then
		path:Destroy()
		return
	end
	world:remove(entity, server.pathfinding)
	if world:get(entity, server.destination) ~= destination then
		path:Destroy()
		return
	end
	local waypoints = if success and path.Status == Enum.PathStatus.Success then path:GetWaypoints() else {}
	if #waypoints < 2 then
		path:Destroy()
		world:remove(entity, server.destination)
		return
	end

	local current = world:get(entity, shared.position)
	if not current then
		path:Destroy()
		return
	end
	-- The old route may have advanced during ComputeAsync. Avoid cutting a corner.
	local firstStep = waypoints[2].Position
	local joinPoint = Vector3.new(firstStep.X, current.Y, firstStep.Z)
	if (current - origin).Magnitude > 0.1 and not traversal.clear(current, joinPoint, radius) then
		path:Destroy()
		world:remove(entity, server.route)
		return
	end
	local route: server.Route = { path = path, destination = destination, waypoints = waypoints, nextIndex = 2 }
	replaceRoute(entity, route)
	path.Blocked:Connect(function(blockedIndex: number): ()
		if blockedIndex < route.nextIndex or not world:contains(entity) or world:get(entity, server.route) ~= route then
			return
		end
		world:remove(entity, server.route)
		local position = world:get(entity, shared.position)
		if world:get(entity, server.destination) ~= destination then
			return
		end
		if retries > 0 and position then
			task.defer(compute, entity, position, destination, retries - 1)
		else
			world:remove(entity, server.destination)
		end
	end)
end

local requests: { Entity } = {}
local function pathfinding(): ()
	-- Collect first so installing a path never changes an archetype mid-query.
	for entity, _, destination in orders do
		local route = world:get(entity, server.route)
		if not route or route.destination ~= destination then
			table.insert(requests, entity)
		end
	end
	for _, entity in requests do
		local position, destination = world:get(entity, shared.position, server.destination)
		if position and destination then
			task.spawn(compute, entity, position, destination, 1)
		end
	end
	table.clear(requests)
end

return pathfinding
