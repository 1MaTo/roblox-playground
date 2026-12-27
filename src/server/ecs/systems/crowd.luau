--!strict
local ecs = game:GetService("ReplicatedStorage").Shared.ecs
local world = require(ecs.world)
local shared = require(ecs.components)
local server = require(script.Parent.Parent.components)
local config = require(script.Parent.Parent["crowd-config"])

local spatial = require(script.Parent.Parent["spatial-grid"])
export type Agent = spatial.Agent
type Pair = { a: Agent, b: Agent, share: number }
local query = world
	:query(shared.position, server.desiredVelocity, server.crowdRadius, server.pushPriority, server.movementSpeed)
	:cached()
local agents: { Agent } = {}
local pairsInRange: { Pair } = {}
local grid = spatial.buckets
local horizontal = Vector3.new(1, 0, 1)

local function limit(vector: Vector3, maximum: number): Vector3
	return if vector.Magnitude > maximum then vector.Unit * maximum else vector
end

-- A melee unit in reach keeps its footing against ordinary traffic.
-- Higher push priority still displaces it, and two holders can separate.
local function correctionShare(a: Agent, b: Agent): number
	if a.holding ~= b.holding then
		if a.holding and a.priority >= b.priority then
			return 0
		end
		if b.holding and b.priority >= a.priority then
			return 1
		end
	end
	return b.priority / (a.priority + b.priority)
end

local function steer(a: Agent, b: Agent, gap: Vector3): ()
	local closing = a.desired - b.desired
	local squared = closing:Dot(closing)
	if squared < 0.001 or gap:Dot(closing) <= 0 then
		return
	end
	local time = math.min(config.horizon, gap:Dot(closing) / squared)
	local miss = gap - closing * time
	local clearance = a.radius + b.radius + config.preferredGap
	if miss.Magnitude >= clearance then
		return
	end
	-- At a merge, braking behind the leader keeps the entrance clear.
	if a.desired:Dot(b.desired) > 0 then
		-- At high speed the prediction horizon covers several body lengths.
		-- Only yield near a merge, otherwise queues back up far from the opening.
		if gap.Magnitude > clearance * 1.7 then
			return
		end
		local forward = (a.desired.Unit + b.desired.Unit).Unit
		local lead = gap:Dot(forward)
		local aYields = if math.abs(lead) > 0.05 then lead > 0 else gap:Dot(forward:Cross(Vector3.yAxis)) > 0
		local follower = if aYields then a else b
		-- Waiting can break a side-by-side tie, never reverse a single-file queue.
		if math.abs(lead) < clearance * 0.6 and math.abs(a.priority - b.priority) > 0.25 then
			follower = if a.priority < b.priority then a else b
		end
		follower.yielding = true
		return
	end
	-- Identical head-on approaches both pass on their own right.
	local side = closing.Unit:Cross(Vector3.yAxis)
	if miss:Dot(side) > 0.15 then
		side = -side
	end
	local adjustment = side * ((clearance - miss.Magnitude) / math.max(0.2, time))
	local share = correctionShare(a, b)
	a.correction += adjustment * share
	b.correction -= adjustment * (1 - share)
end

-- One transient snapshot. Each pair is visited once, before inserting the new agent.
local function collect(deltaTime: number): ()
	table.clear(agents)
	table.clear(grid)
	table.clear(pairsInRange)
	local reach = 0
	for entity, position, desired, radius, priority, speed in query do
		local positioning = world:get(entity, server.positioning)
		local progress = world:get(entity, server.progress)
		local waiting = if progress and desired.Magnitude > 0 then progress.waiting else 0
		local agent: Agent = {
			holding = desired == Vector3.zero
				and positioning ~= nil
				and positioning.mode == "surround"
				and positioning.holding == true,
			entity = entity,
			position = position,
			desired = desired,
			radius = radius,
			priority = priority * (1 + math.clamp((waiting - 0.5) * 1.5, 0, 2)),
			yielding = false,
			speed = math.max(0, speed),
			correction = Vector3.zero,
			proposed = position,
			unresolved = position,
		}
		table.insert(agents, agent)
		reach = math.max(reach, radius + agent.speed * math.max(config.horizon, deltaTime))
	end
	local range = 2 * reach + config.preferredGap
	local cells = math.ceil(range / config.cellSize)
	for _, a in agents do
		local cell = spatial.cell(a.position)
		for x = -cells, cells do
			for z = -cells, cells do
				local neighbors = grid[cell + Vector3.new(x, 0, z)]
				if not neighbors then
					continue
				end
				for _, b in neighbors do
					local offset = b.position - a.position
					if math.abs(offset.Y) >= config.height then
						continue
					end
					local gap = offset * horizontal
					local distance = gap.Magnitude
					if distance > range then
						continue
					end
					steer(a, b, gap)
					-- A prediction pair needs iterative separation only if the two bodies
					-- can meet this tick, including up to one radius of correction each.
					if
						distance
						<= 2 * (a.radius + b.radius) + (a.speed + b.speed) * deltaTime + config.contactMargin
					then
						table.insert(pairsInRange, { a = a, b = b, share = correctionShare(a, b) })
					end
				end
			end
		end
		local bucket = grid[cell]
		if not bucket then
			bucket = {}
			grid[cell] = bucket
		end
		table.insert(bucket, a)
	end
end

local function separate(pair: Pair): boolean
	local a, b = pair.a, pair.b
	local offset = (a.proposed - b.proposed) * horizontal
	local distance = offset.Magnitude
	local overlap = a.radius + b.radius + config.contactMargin - distance
	if overlap < 0.001 then
		return false
	end
	local normal = if distance > 0.0001 then offset.Unit else Vector3.xAxis
	local correction = normal * overlap
	-- Movers steer around holders first. Allow some give on actual contact
	-- so a line of attackers cannot permanently seal a ramp.
	local share = if pair.share == 0 or pair.share == 1
		then (if a.holding
			then b.priority / (4 * a.priority + b.priority)
			else 4 * b.priority / (a.priority + 4 * b.priority))
		else pair.share
	a.correction += correction * share
	b.correction -= correction * (1 - share)
	return true
end

-- Spend unused travel on the next segment before resolving contacts.
local function continueTurn(agent: Agent, deltaTime: number): ()
	local remaining = agent.speed * deltaTime - (agent.proposed - agent.position).Magnitude
	if remaining < 0.001 then
		return
	end
	local route = world:get(agent.entity, server.route)
	if not route or route.detour or route.nextIndex >= #route.waypoints then
		return
	end
	local nextOffset = (route.waypoints[route.nextIndex + 1].Position - agent.proposed) * horizontal
	if nextOffset.Magnitude < 0.001 then
		return
	end
	agent.turn = agent.proposed
	agent.proposed += limit(nextOffset, remaining)
end

local function crowd(deltaTime: number): { Agent }
	collect(deltaTime)
	for _, agent in agents do
		if agent.desired.Magnitude > 0 then
			-- A short final step must not become a full-speed sideways dodge.
			if agent.desired.Magnitude < agent.speed - 0.001 then
				agent.correction = Vector3.zero
			end
			local target = if agent.yielding
				then Vector3.zero
				else limit(agent.desired + agent.correction, agent.desired.Magnitude)
			agent.proposed += target * deltaTime
			if
				not agent.yielding
				and agent.correction == Vector3.zero
				and agent.desired.Magnitude < agent.speed - 0.001
			then
				continueTurn(agent, deltaTime)
			end
		end
		agent.correction = Vector3.zero
		agent.unresolved = agent.proposed
	end
	-- Jacobi iterations apply all corrections together to avoid query order bias.
	for _ = 1, config.iterations do
		local overlap = false
		for _, pair in pairsInRange do
			if separate(pair) then
				overlap = true
			end
		end
		if not overlap then
			break
		end
		for _, agent in agents do
			agent.proposed = agent.unresolved
				+ limit(agent.proposed - agent.unresolved + limit(agent.correction, agent.radius * 0.5), agent.radius)
			agent.correction = Vector3.zero
		end
	end
	return agents
end

return crowd
