--!strict
local server = require(script.Parent.Parent.ecs.components)
local units = require(script.Parent.Parent.units)
local world = require(game:GetService("ReplicatedStorage").Shared.ecs.world)
local components = require(game:GetService("ReplicatedStorage").Shared.ecs.components)
local ringSlot = require(script.Parent.Parent.ecs["ring-slot"])

type Participant = { entity: world.Entity, offset: Vector3, slot: Vector3 }

local function startCrowdDemo(courseCenter: Vector3): (number) -> ()
	local ground = assert(workspace:Raycast(courseCenter + Vector3.yAxis * 5, -Vector3.yAxis * 50))
	local center = ground.Position
	local participants: { Participant } = {}
	for index = 0, 7 do
		local slot = ringSlot(center, index, 8, 5.6, 3.5)
		local radial = slot - center
		local offset = Vector3.new(
			math.sign(radial.X) * 12,
			0,
			math.sign(radial.Z) * (if math.abs(radial.Z) > 4 then 7.8 else 2.6)
		)
		local entity = units.spawn(center + offset, -math.sign(offset.X) * math.pi / 2, 100)
		world:add(entity, server.demoPatrol)
		table.insert(participants, { entity = entity, offset = offset, slot = slot })
	end

	-- Cross in opposing lanes, gather on the arrival side, then spread out again.
	local phase = 0
	local side = 1
	local elapsed = 0
	local settled = 0
	local function goal(unit: Participant): Vector3
		local offset = if phase == 2 then unit.slot - center else unit.offset
		return center + offset * Vector3.new(side, 1, 1)
	end
	local function updateDemo(deltaTime: number): ()
		elapsed += deltaTime
		for _, unit in participants do
			if not world:has(unit.entity, server.demoPatrol) then
				continue
			end
			local position = world:get(unit.entity, components.position)
			if position and (position - goal(unit)).Magnitude > 0.35 then
				settled = 0
				if elapsed < 7 then
					return
				end
				break
			end
		end
		settled += deltaTime
		if settled < 1.4 and elapsed < 7 then
			return
		end
		phase = phase % 3 + 1
		if phase == 1 then
			side = -side
		end
		for _, unit in participants do
			if not world:has(unit.entity, server.demoPatrol) then
				continue
			end
			units.moveTo(unit.entity, goal(unit))
		end
		elapsed, settled = 0, 0
	end
	return updateDemo
end

return startCrowdDemo
