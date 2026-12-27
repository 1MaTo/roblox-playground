--!strict
-- Stable zero-based slots. Expand the ring until adjacent centers fit.
local function ringSlot(center: Vector3, index: number, count: number, radius: number, spacing: number): Vector3
	assert(count >= 1 and index >= 0 and index < count)
	local angle = (index + 0.5) * 2 * math.pi / count
	local minimum = if count > 1 then spacing / (2 * math.sin(math.pi / count)) else 0
	return center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * math.max(radius, minimum)
end

return ringSlot
