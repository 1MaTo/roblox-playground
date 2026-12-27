--!strict
local world = require(game:GetService("ReplicatedStorage").Shared.ecs.world)
local config = require(script.Parent["crowd-config"])
export type Agent = {
	entity: world.Entity,
	position: Vector3,
	desired: Vector3,
	radius: number,
	priority: number,
	yielding: boolean,
	holding: boolean,
	speed: number,
	correction: Vector3,
	proposed: Vector3,
	unresolved: Vector3,
	turn: Vector3?,
}

local grid: { [Vector3]: { Agent } } = {}
local claims: { [Vector3]: { Vector3 } } = {}
local spatial = { buckets = grid }
local horizontal = Vector3.new(1, 0, 1)

function spatial.cell(point: Vector3): Vector3
	return Vector3.new(math.floor(point.X / config.cellSize), 0, math.floor(point.Z / config.cellSize))
end

-- Short-lived reservations spread simultaneous orders before bodies arrive.
function spatial.reserve(point: Vector3): ()
	local cell = spatial.cell(point)
	local bucket = claims[cell]
	if not bucket then
		bucket = {}
		claims[cell] = bucket
	end
	table.insert(bucket, point)
end

function spatial.clearReservations(): ()
	table.clear(claims)
end

-- Tactical decisions use the previous tick's snapshot before crowd rebuilds it.
function spatial.congestion(point: Vector3, ignore: world.Entity?): number
	local total = 0
	local center = spatial.cell(point)
	local reach = math.ceil(6 / config.cellSize)
	for x = -reach, reach do
		for z = -reach, reach do
			local cell = center + Vector3.new(x, 0, z)
			local reserved = claims[cell]
			if reserved then
				for _, goal in reserved do
					local distance = (goal - point).Magnitude
					if distance < 3.5 then
						total += 4 * (3.5 - distance)
					end
				end
			end
			local bucket = grid[cell]
			if not bucket then
				continue
			end
			for _, agent in bucket do
				if agent.entity == ignore or math.abs(point.Y - agent.proposed.Y) >= config.height then
					continue
				end
				local distance = ((point - agent.proposed) * horizontal).Magnitude
				if distance < 6 then
					total += (6 - distance) * (if distance < agent.radius * 2 then 2 else 0.5)
				end
			end
		end
	end
	return total
end

return spatial
