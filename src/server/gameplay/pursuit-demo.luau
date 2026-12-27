--!strict
local players = game:GetService("Players")
local world = require(game:GetService("ReplicatedStorage").Shared.ecs.world)
local units = require(script.Parent.Parent.units)
local server = require(script.Parent.Parent.ecs.components)
local ringSlot = require(script.Parent.Parent.ecs["ring-slot"])

local groupSize = 10
local melee: server.AttackRange = { minimum = 0, maximum = 7 }
local ranged: server.AttackRange = { minimum = 8, maximum = 24 }

local function startPursuitDemo(): ()
	local pad = workspace:WaitForChild("SpawnLocation") :: SpawnLocation
	local currentTarget: Player? = nil
	local participants: { world.Entity } = {}

	local function startGroup(player: Player): ()
		if currentTarget then
			return
		end
		currentTarget = player
		for _, range in { melee, ranged } do
			for index = 0, groupSize - 1 do
				local point = ringSlot(pad.Position, index, groupSize, if range == ranged then 38 else 26, 3.5)
				local floor = workspace:Raycast(point + Vector3.yAxis * 5, -Vector3.yAxis * 50)
				if not floor then
					continue
				end
				local offset = floor.Position - pad.Position
				local entity = units.spawn(
					floor.Position,
					math.atan2(offset.X, offset.Z),
					100,
					if range == ranged then "rangedDummy" else "dummy"
				)
				world:set(entity, server.attackRange, table.clone(range))
				local positioning: server.Positioning = if range == ranged
					then { mode = "maintainDistance", chaseUntil = 20, retreatUntil = 11, motion = "hold" }
					else { mode = "surround", maxHeight = 2.5, distance = 6, index = index, count = groupSize }
				world:set(entity, server.positioning, positioning)
				world:set(entity, server.pursuit, { target = player })
				table.insert(participants, entity)
			end
		end
	end

	players.PlayerAdded:Connect(startGroup)
	players.PlayerRemoving:Connect(function(player: Player): ()
		if currentTarget ~= player then
			return
		end
		currentTarget = nil
		for _, entity in participants do
			if world:contains(entity) then
				units.despawn(entity)
			end
		end
		table.clear(participants)
		for _, other in players:GetPlayers() do
			if other ~= player then
				startGroup(other)
				break
			end
		end
	end)
	for _, player in players:GetPlayers() do
		startGroup(player)
	end
end

return startPursuitDemo
