--!strict
local units = require(script.Parent.Parent.units)
local server = require(script.Parent.Parent.ecs.components)
local world = require(game:GetService("ReplicatedStorage").Shared.ecs.world)

type Walker = { entity: world.Entity, start: Vector3, finish: Vector3 }
type Patrol = { walkers: { Walker }, outbound: boolean, pause: number }

local function startTerrainDemo(courseCenter: Vector3): (number) -> ()
	local ground = assert(workspace:Raycast(courseCenter + Vector3.yAxis * 5, -Vector3.yAxis * 50))
	local base = ground.Position
	local course = Instance.new("Folder")
	course.Name = "TerrainDemo"
	course.Parent = workspace
	local patrols: { Patrol } = {}

	local function obstacle(name: string, size: Vector3, offset: Vector3, color: Color3, ramp: boolean?): ()
		local part: BasePart = if ramp then Instance.new("WedgePart") else Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.Size = size
		part.Position = base + offset + Vector3.yAxis * size.Y / 2
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.Parent = course
	end

	local function lane(x: number, startZ: number, endZ: number, count: number, endHeight: number?): ()
		local walkers: { Walker } = {}
		for index = 0, count - 1 do
			local laneX = x + (index - (count - 1) / 2) * 4.5
			local start = base + Vector3.new(laneX, 0, startZ)
			local finish = base + Vector3.new(laneX, endHeight or 0, endZ)
			local entity = units.spawn(start, math.pi, 100)
			world:add(entity, server.demoPatrol)
			table.insert(walkers, { entity = entity, start = start, finish = finish })
		end
		table.insert(patrols, { walkers = walkers, outbound = false, pause = 0 })
	end

	local blue = Color3.fromRGB(89, 151, 195)
	local rampHeight = 10
	local rampLength = rampHeight * 3
	local crest = 4
	obstacle("Ramp", Vector3.new(16, rampHeight, rampLength), Vector3.new(-40, 0, crest - rampLength / 2), blue, true)
	obstacle("Platform", Vector3.new(16, rampHeight, 16), Vector3.new(-40, 0, crest + 8), blue)
	for _, x in { -42, -38 } do
		lane(x, crest - rampLength - 6, crest + 8, 1, rampHeight)
	end
	obstacle("LowPad", Vector3.new(9, 0.5, 10), Vector3.new(-24, 0, 0), Color3.fromRGB(85, 175, 139))
	lane(-24, -12, 12, 1)
	obstacle("HighPad", Vector3.new(8, 6, 9), Vector3.new(24, 0, 0), Color3.fromRGB(202, 135, 84))
	lane(24, -13, 13, 1)
	local gap = 3.3
	for _, side in { -1, 1 } do
		obstacle(
			"Wall",
			Vector3.new(9, 5, 12),
			Vector3.new(40 + side * (gap / 2 + 4.5), 0, 0),
			Color3.fromRGB(121, 126, 149)
		)
	end
	lane(40, -17, 17, 3)

	local function updateTerrainDemo(deltaTime: number): ()
		for _, patrol in patrols do
			local ready = true
			for _, walker in patrol.walkers do
				if not world:has(walker.entity, server.demoPatrol) then
					continue
				end
				if world:has(walker.entity, server.destination) then
					ready = false
					break
				end
			end
			if not ready then
				continue
			end
			patrol.pause += deltaTime
			if patrol.pause < 1.2 then
				continue
			end
			patrol.pause = 0
			patrol.outbound = not patrol.outbound
			for _, walker in patrol.walkers do
				if world:has(walker.entity, server.demoPatrol) then
					units.moveTo(walker.entity, if patrol.outbound then walker.finish else walker.start)
				end
			end
		end
	end
	return updateTerrainDemo
end

return startTerrainDemo
