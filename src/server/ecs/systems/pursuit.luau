--!strict
local ecs = game:GetService("ReplicatedStorage").Shared.ecs
local world = require(ecs.world)
local shared = require(ecs.components)
local server = require(script.Parent.Parent.components)
local firingPosition = require(script.Parent.Parent["firing-position"])
local spatial = require(script.Parent.Parent["spatial-grid"])
local ringSlot = require(script.Parent.Parent["ring-slot"])
local traversal = require(script.Parent.Parent.traversal)
local followers =
	world:query(shared.position, shared.rotation, server.pursuit, server.attackRange, server.positioning):cached()
local horizontal = Vector3.new(1, 0, 1)
local elapsed = 0
local orders: { [world.Entity]: Vector3 } = {}
local stops: { world.Entity } = {}

local function movementGoal(
	entity: world.Entity,
	position: Vector3,
	center: Vector3,
	range: server.AttackRange,
	positioning: server.Positioning,
	destination: Vector3?
): Vector3?
	local outward = (position - center) * horizontal
	local distance = outward.Magnitude
	if positioning.mode == "surround" then
		local separation = position - center
		if
			math.abs(separation.Y) <= positioning.maxHeight
			and separation.Magnitude >= range.minimum
			and separation.Magnitude <= range.maximum
			and traversal.hasMeleeReach(position, center)
		then
			positioning.holding = true
			return nil
		end
		-- Slots guide the approach only. Never leave an already usable position.
		return center
	end

	-- Test the actual shot before accepting a ranged position. Keep following a
	-- detour even if it briefly takes the unit outside its normal attack band.
	if distance <= range.maximum + 12 or positioning.search then
		if not traversal.clearShot(position, center) or (positioning.search and distance > range.maximum) then
			return firingPosition(entity, position, center, range, positioning, destination)
		end
		if positioning.search then
			positioning.motion = "hold"
		end
	end
	positioning.search = nil

	-- Separate start and stop thresholds prevent oscillation at the attack boundary.
	if distance > range.maximum then
		positioning.motion = "chase"
	elseif distance < range.minimum then
		positioning.motion = "retreat"
	elseif
		(positioning.motion == "chase" and distance <= positioning.chaseUntil)
		or (positioning.motion == "retreat" and distance >= positioning.retreatUntil)
	then
		positioning.motion = "hold"
	end
	if positioning.motion == "hold" then
		return nil
	end
	local direction = if distance > 0.001 then outward.Unit else Vector3.xAxis
	-- Aim slightly past the threshold to account for the movement arrival tolerance.
	local goalDistance = if positioning.motion == "chase"
		then positioning.chaseUntil - 0.35
		else positioning.retreatUntil + 0.35
	return center + direction * goalDistance
end

local function approachGround(
	entity: world.Entity,
	position: Vector3,
	center: Vector3,
	positioning: server.Positioning,
	destination: Vector3?,
	progress: server.Progress
): Vector3?
	if positioning.mode == "maintainDistance" then
		return if positioning.search then center else traversal.slotGround(center)
	end
	local now = os.clock()
	local previous = positioning.targetCenter
	if
		not progress.reroute
		and previous
		and (
			(center - previous).Magnitude < 1.5
			or (now < (positioning.retryAt or 0) and (center - previous).Magnitude < 5)
		)
	then
		if destination then
			return destination
		end
		if now < (positioning.retryAt or 0) then
			return nil
		end
	end
	positioning.targetCenter = center
	positioning.retryAt = now + 0.4
	local count = positioning.count
	local index = positioning.index
	if progress.reroute or (not destination and previous and (center - previous).Magnitude < 1.5) then
		index = (index + math.ceil(count / 3)) % count
	end
	local best: Vector3? = nil
	local bestCost = math.huge
	local chosen = index
	-- Spacing comes from the crowd solver. Never expand a large group's
	-- approach ring beyond melee reach.
	local stride = math.max(1, math.floor(count / 6))
	for _, shift in { 0, stride, -stride, 2 * stride, -2 * stride } do
		local candidateIndex = (index + shift) % count
		local point = ringSlot(center, candidateIndex, count, positioning.distance, 0)
		local floor = traversal.slotGround(point)
		if
			not floor
			or math.abs(floor.Y - center.Y) > positioning.maxHeight
			or not traversal.hasMeleeReach(floor, center)
		then
			continue
		end
		local cost = (floor - position).Magnitude + spatial.congestion(floor, entity) * 2
		if shift ~= 0 then
			cost += 3
		end
		if progress.previousGoal and (progress.previousGoal - floor).Magnitude < 3 then
			cost += 30
		end
		if cost < bestCost then
			bestCost = cost
			best = floor
			chosen = candidateIndex
		end
	end
	positioning.index = chosen
	return best or traversal.slotGround(center)
end

local function pursuit(deltaTime: number): ()
	elapsed += deltaTime
	if elapsed < 0.1 then
		return
	end
	elapsed = 0
	for entity, position, rotation, intent, range, positioning in followers do
		local destination = world:get(entity, server.destination)
		if positioning.mode == "surround" then
			positioning.holding = false
		end
		if intent.manual and destination then
			continue
		end
		if intent.manual and positioning.mode == "maintainDistance" then
			positioning.motion = "hold"
			positioning.search = nil
		end
		intent.manual = nil
		local character = intent.target.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
			if positioning.mode == "maintainDistance" then
				positioning.motion = "hold"
				positioning.search = nil
			end
			if destination then
				table.insert(stops, entity)
			end
			continue
		end
		local center = root.Position
		if positioning.mode == "surround" then
			local leg = character and character:FindFirstChild("Left Leg")
			local legHeight = if humanoid.RigType == Enum.HumanoidRigType.R6
					and leg
					and leg:IsA("BasePart")
				then leg.Size.Y
				else 0
			center -= Vector3.yAxis * (humanoid.HipHeight + root.Size.Y / 2 + legHeight)
		end
		local progress = assert(world:get(entity, server.progress))
		if progress.reroute and positioning.mode == "maintainDistance" then
			if positioning.search then
				positioning.search.checkAt = 0
				positioning.search.origin = position
			end
		end
		local goal = movementGoal(entity, position, center, range, positioning, destination)
		if not goal then
			local offset = (center - position) * horizontal
			if destination then
				table.insert(stops, entity)
			end
			local yaw = math.atan2(-offset.X, -offset.Z)
			if math.abs(yaw - rotation) > 0.01 then
				world:set(entity, shared.rotation, yaw)
			end
		else
			local ground = approachGround(entity, position, goal, positioning, destination, progress)
			if ground then
				spatial.reserve(ground)
				if not destination or (ground - destination).Magnitude > 0.45 then
					orders[entity] = ground
				end
			elseif destination then
				table.insert(stops, entity)
			end
		end
		progress.reroute = nil
		progress.previousGoal = nil
	end
	-- Adding or removing destinations changes archetypes. Finish the query first.
	for _, entity in stops do
		world:remove(entity, server.destination)
	end
	for entity, point in orders do
		world:set(entity, server.destination, point)
	end
	spatial.clearReservations()
	table.clear(orders)
	table.clear(stops)
end

return pursuit
