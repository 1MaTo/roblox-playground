--!strict
local server = require(script.Parent.components)
local spatial = require(script.Parent["spatial-grid"])
local world = require(game:GetService("ReplicatedStorage").Shared.ecs.world)
local traversal = require(script.Parent.traversal)
local horizontal = Vector3.new(1, 0, 1)
local directions = 16
local probesPerUpdate = 3

local function inRange(point: Vector3, center: Vector3, range: server.AttackRange): boolean
	local distance = ((point - center) * horizontal).Magnitude
	return distance >= range.minimum and distance <= range.maximum
end

-- Try both sides of the obstruction, starting on the unit's current side.
-- Only the winning candidate is handed to the existing pathfinding system.
local function firingPosition(
	entity: world.Entity,
	position: Vector3,
	center: Vector3,
	range: server.AttackRange,
	positioning: server.RangedPositioning,
	destination: Vector3?
): Vector3?
	local now = os.clock()
	local search = positioning.search
	if not search or (center - search.target).Magnitude > 4 then
		search = { cursor = 0, origin = position, target = center, checkAt = now }
		positioning.search = search
	elseif destination and inRange(destination, center, range) then
		if now < search.checkAt then
			return destination
		end
		if (position - search.origin).Magnitude > 0.75 and traversal.clearShot(destination, center) then
			search.origin = position
			search.checkAt = now + 0.6
			return destination
		end
	elseif not destination and now < search.checkAt then
		return nil
	end
	assert(search)
	local outward = (position - center) * horizontal
	local best: Vector3? = nil
	local bestCost = math.huge
	local bearing = math.atan2(outward.Z, outward.X)
	local radius = assert(world:get(entity, server.crowdRadius))
	for _ = 1, probesPerUpdate do
		local cursor = search.cursor
		search.cursor = (cursor + 1) % (directions * 3)
		local index = (cursor * 3) % directions
		local side = if index % 2 == 0 then -1 else 1
		local angle = bearing + side * math.ceil(index / 2) * 2 * math.pi / directions
		local distance = if cursor < directions
			then range.maximum - 0.6
			elseif cursor < 2 * directions then positioning.retreatUntil
			else positioning.chaseUntil
		local candidate = traversal.slotGround(center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * distance)
		if candidate and traversal.clearShot(candidate, center) then
			local cost = (candidate - position).Magnitude + spatial.congestion(candidate, entity) * 2
			if not traversal.clear(position, candidate, radius) then
				cost += 12
			end
			if destination and (destination - candidate).Magnitude < 2 then
				cost += 15
			end
			if cost < bestCost then
				best = candidate
				bestCost = cost
			end
		end
	end
	if best then
		search.origin = position
		search.checkAt = now + 0.6
		return best
	end
	search.checkAt = now + 0.18
	return nil
end

return firingPosition
