--!strict
local players = game:GetService("Players")
local replicatedStorage = game:GetService("ReplicatedStorage")
local command = replicatedStorage.DummyCommand
local template = replicatedStorage.Assets.Mobs.dummy
local world = require(replicatedStorage.Shared.ecs.world)
local components = require(replicatedStorage.Shared.ecs.components)
local server = require(script.Parent.Parent.ecs.components)
local traversal = require(script.Parent.Parent.ecs.traversal)
local units = require(script.Parent.Parent.units)

type Entity = world.Entity
local dummies =
	world:query(components.position, components.health):with(components.rotation, server.movementSpeed):cached()
local selected: { [Player]: Entity } = {}
local lastDamage: { [Player]: number } = {}
local pendingMoves: { [Player]: Vector3 } = {}
local damagePerHit = 10
local maxRange = 120

local function moveTarget(player: Player): Entity?
	local selection = selected[player]
	local onlyDummy: Entity? = nil
	local count = 0
	for entity in dummies do
		if entity == selection then
			return entity
		end
		onlyDummy = entity
		count += 1
	end
	return if count == 1 then onlyDummy else nil
end

local function applyCommand(player: Player, action: string, point: Vector3, targetId: number?): ()
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not head or not head:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return
	end
	if typeof(point) ~= "Vector3" or not ((point - head.Position).Magnitude <= maxRange) then
		return
	end

	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	local obstruction = workspace:Raycast(head.Position, point - head.Position, params)
	if obstruction and (obstruction.Position - point).Magnitude > 0.5 then
		return
	end

	if action == "move" then
		local target = moveTarget(player)
		local ground = workspace:Raycast(point + Vector3.yAxis, -Vector3.yAxis * 2, params)
		if target and ground and ground.Normal.Y >= 0.65 and (ground.Position - point).Magnitude < 0.5 then
			world:remove(target, server.demoPatrol)
			local pursuit = world:get(target, server.pursuit)
			if pursuit then
				pursuit.manual = true
			end
			units.moveTo(target, traversal.fitGoal(ground.Position, assert(world:get(target, server.crowdRadius))))
		end
	elseif action == "damage" and typeof(targetId) == "number" then
		-- Client meshes have no physical server counterpart. Check the reported
		-- surface point against the server's dummy bounds with movement tolerance.
		for entity, position, health in dummies do
			if (entity :: unknown) == targetId then
				local center = position + Vector3.yAxis * (template.Size.Y / 2)
				local radius = math.max(template.Size.X, template.Size.Z) / 2
				local offset = point - center
				if
					math.abs(offset.Y) <= template.Size.Y / 2 + 0.25
					and Vector2.new(offset.X, offset.Z).Magnitude <= radius + 0.75
				then
					selected[player] = entity
					units.setHealth(entity, health - damagePerHit)
				end
				return
			end
		end
	end
end

local function handleCommand(player: Player, action: string, point: Vector3, targetId: number?): ()
	if action == "move" and typeof(point) == "Vector3" then
		-- Keep only the latest input per player until the next simulation tick.
		pendingMoves[player] = point
	elseif action == "damage" then
		local now = os.clock()
		if now - (lastDamage[player] or -1) >= 0.12 then
			lastDamage[player] = now
			applyCommand(player, action, point, targetId)
		end
	end
end

local function processMoves(): ()
	for player, point in pendingMoves do
		applyCommand(player, "move", point, nil)
	end
	table.clear(pendingMoves)
end

local function startDummyControls(): () -> ()
	command.OnServerEvent:Connect(handleCommand)
	players.PlayerRemoving:Connect(function(player: Player): ()
		selected[player] = nil
		lastDamage[player] = nil
		pendingMoves[player] = nil
	end)
	return processMoves
end

return startDummyControls
