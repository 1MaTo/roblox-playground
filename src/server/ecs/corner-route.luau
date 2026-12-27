--!strict
local traversal = require(script.Parent.traversal)

-- Try the visible corners of one box before asking the coarser navigation mesh.
local function cornerRoute(origin: Vector3, destination: Vector3, radius: number): { PathWaypoint }?
	if (origin - destination).Magnitude > 80 or math.abs(origin.Y - destination.Y) > 0.05 then
		return nil
	end
	local hit = traversal.obstacle(origin, destination, radius)
	if not hit then
		return nil
	end
	local part = hit.Instance
	if not part:IsA("Part") or part.Shape ~= Enum.PartType.Block or math.abs(part.CFrame.UpVector.Y) < 0.999 then
		return nil
	end
	local frame = part.CFrame
	local padding = (radius + 0.09) * (math.abs(frame.RightVector.X) + math.abs(frame.RightVector.Z))
	local corners: { Vector3 } = {}
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			local corner = frame:PointToWorldSpace(
				Vector3.new(x * (part.Size.X / 2 + padding), 0, z * (part.Size.Z / 2 + padding))
			)
			local ground = traversal.ground(Vector3.new(corner.X, origin.Y, corner.Z))
			if ground then
				table.insert(corners, ground.Position)
			end
		end
	end
	local shortest = math.huge
	local best: { PathWaypoint }? = nil
	for _, first in corners do
		if not traversal.direct(origin, first, radius) then
			continue
		end
		for _, last in corners do
			local length = (origin - first).Magnitude + (first - last).Magnitude + (last - destination).Magnitude
			if length >= shortest or not traversal.direct(last, destination, radius) then
				continue
			end
			if first ~= last and not traversal.direct(first, last, radius) then
				continue
			end
			local points = { PathWaypoint.new(first, Enum.PathWaypointAction.Walk) }
			if first ~= last then
				table.insert(points, PathWaypoint.new(last, Enum.PathWaypointAction.Walk))
			end
			table.insert(points, PathWaypoint.new(destination, Enum.PathWaypointAction.Walk))
			best = points
			shortest = length
		end
	end
	return best
end

return cornerRoute
