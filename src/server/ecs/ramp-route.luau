--!strict
local spatial = require(script.Parent["spatial-grid"])
local traversal = require(script.Parent.traversal)

-- A navmesh waypoint can enter the vertical side of a wedge above step height.
-- Approach its low edge first, using the same ground and body checks as movement.
local function rampRoute(origin: Vector3, destination: Vector3, radius: number): { PathWaypoint }?
	local ascending = destination.Y > origin.Y
	local low = if ascending then origin else destination
	local high = if ascending then destination else origin
	if high.Y - low.Y < 0.1 or (high - low).Magnitude > 60 then
		return nil
	end
	local hit = traversal.obstacle(low, high, radius)
	if not hit or not hit.Instance:IsA("WedgePart") then
		return nil
	end
	local ramp = hit.Instance
	local frame = ramp.CFrame
	local half = ramp.Size / 2
	local start = frame:PointToObjectSpace(low)
	local finish = frame:PointToObjectSpace(high)
	if
		frame.UpVector.Y < 0.999
		or math.abs(start.Y + half.Y) > 0.1
		or math.abs(finish.X) > half.X
		or half.X <= radius
	then
		return nil
	end
	local width = half.X - radius
	local lane = math.clamp(finish.X, -width, width)
	local points: { Vector3 } = {}
	local entry: Vector3? = nil
	local approach: Vector3? = nil
	local best = math.huge
	-- Spread traffic across the low edge instead of sending the group to a corner.
	for _, x in { lane, -width, 0, width } do
		local candidate = frame:PointToWorldSpace(Vector3.new(x, -half.Y, -half.Z))
		local via: Vector3? = nil
		local cost = math.abs(x - lane) + spatial.congestion(candidate, nil) * 2
		if cost >= best then
			continue
		end
		if not traversal.direct(low, candidate, radius) then
			local approachPoint = frame:PointToWorldSpace(Vector3.new(start.X, -half.Y, -half.Z - radius * 1.5))
			if
				not traversal.direct(low, approachPoint, radius)
				or not traversal.direct(approachPoint, candidate, radius)
			then
				continue
			end
			via = approachPoint
			cost += spatial.congestion(approachPoint, nil)
		end
		if cost < best then
			best = cost
			entry = candidate
			approach = via
		end
	end
	if not entry then
		return nil
	end
	if approach then
		table.insert(points, approach)
	end
	table.insert(points, entry)
	local previous = entry
	local count = math.ceil((high - entry).Magnitude)
	for index = 1, count do
		local sample = entry:Lerp(high, index / count)
		local ground = traversal.ground(Vector3.new(sample.X, previous.Y, sample.Z))
		if not ground or not traversal.clear(previous, ground.Position, radius) then
			return nil
		end
		previous = ground.Position
	end
	if math.abs(previous.Y - high.Y) > 0.1 then
		return nil
	end
	local waypoints: { PathWaypoint } = {}
	for index = 1, #points do
		local point = points[if ascending then index else #points - index + 1]
		table.insert(waypoints, PathWaypoint.new(point, Enum.PathWaypointAction.Walk))
	end
	table.insert(waypoints, PathWaypoint.new(destination, Enum.PathWaypointAction.Walk))
	return waypoints
end

return rampRoute
