--!strict
local world = require(game:GetService("ReplicatedStorage").Shared.ecs.world)
local server = require(script.Parent.components)
local spatial = require(script.Parent["spatial-grid"])
local traversal = require(script.Parent.traversal)
local horizontal = Vector3.new(1, 0, 1)

-- A temporary bypass leaves the path and its Path.Blocked indices intact.
local function bypass(agent: spatial.Agent, position: Vector3, offset: Vector3): Vector3?
	if offset.Magnitude < 0.01 then
		return nil
	end
	local forward = offset.Unit
	local side = forward:Cross(Vector3.yAxis)
	local best: Vector3? = nil
	local cost = math.huge
	for _, sign in { -1, 1 } do
		local point = position + side * (sign * agent.radius * 2.3) + forward * math.min(1.5, offset.Magnitude)
		local floor = traversal.slotGround(point)
		if not floor or not traversal.direct(position, floor, agent.radius) then
			continue
		end
		local score = spatial.congestion(floor, agent.entity)
		if score < cost then
			best = floor
			cost = score
		end
	end
	return best
end

local function trackProgress(agent: spatial.Agent, position: Vector3, route: server.Route, deltaTime: number): ()
	local progress = world:get(agent.entity, server.progress)
	if not progress or agent.speed <= 0 then
		return
	end
	local waypoint = route.waypoints[route.nextIndex].Position
	local offset = (waypoint - position) * horizontal
	if route.trackedIndex ~= route.nextIndex then
		if route.trackedIndex then
			progress.waiting = 0
		end
		route.trackedIndex = route.nextIndex
		route.bestDistance = ((waypoint - agent.position) * horizontal).Magnitude
	end
	-- Measure net advance, including ticks spent yielding or getting pushed back.
	if offset.Magnitude <= assert(route.bestDistance) - math.min(0.5, agent.speed * 0.2) then
		route.bestDistance = offset.Magnitude
		progress.waiting = 0
		route.detour = nil
		return
	end
	local previous = progress.waiting
	progress.waiting += deltaTime
	if previous < 1 and progress.waiting >= 1 then
		route.detour = bypass(agent, position, offset)
	elseif progress.waiting >= 2 then
		progress.waiting = 0
		local intent = world:get(agent.entity, server.pursuit)
		if intent and not intent.manual then
			progress.reroute = true
			progress.previousGoal = route.destination
		end
		world:remove(agent.entity, server.route)
	end
end

return trackProgress
