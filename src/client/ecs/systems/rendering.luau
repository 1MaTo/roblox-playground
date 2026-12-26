--!strict
local replicatedStorage = game:GetService("ReplicatedStorage")
local ecs = replicatedStorage.Shared.ecs
local world = require(ecs.world)
local components = require(ecs.components)
local replicator = require(ecs.replication)
local vide = require(replicatedStorage.Packages.vide)
local mountHealthText = require(script.Parent.Parent.Parent.ui["health-text"])
local template: MeshPart = replicatedStorage.Assets.Mobs.dummy
local mobs = Instance.new("Folder")
mobs.Name = "Mobs"
mobs.Parent = workspace

type Visual = { mesh: MeshPart, updateHealth: (number) -> number, unmount: () -> () }
local visuals: { [world.Entity]: Visual } = {}
local query = world:query(components.position, components.rotation, components.health):cached()

world:changed(components.health, function(entity: world.Entity, _component: world.Component<number>, health: number): ()
	local visual = visuals[entity]
	if visual then
		visual.updateHealth(health)
	end
end)

local function removeVisual(entity: world.Entity): ()
	local visual = visuals[entity]
	if visual then
		visual.unmount()
		visual.mesh:Destroy()
		visuals[entity] = nil
	end
end
world:removed(components.position, removeVisual)
world:removed(components.health, removeVisual)
world:removed(components.rotation, removeVisual)

local function renderUnits(deltaTime: number): ()
	for entity, position, rotation, health in query do
		local target = CFrame.new(position) * CFrame.Angles(0, rotation, 0)
		local visual = visuals[entity]
		if not visual then
			local clone = template:Clone()
			clone.Anchored = true
			clone.CanCollide = false
			clone.CanTouch = false
			clone.CanQuery = true
			clone:SetAttribute("ServerEntity", replicator.client:get_server_entity(entity))
			clone:PivotTo(target)
			clone.Parent = mobs
			local healthSource = vide.source(health)
			visuals[entity] =
				{ mesh = clone, updateHealth = healthSource, unmount = mountHealthText(clone, healthSource) }
		else
			local current = visual.mesh:GetPivot()
			if current ~= target then
				visual.mesh:PivotTo(
					if current:FuzzyEq(target, 0.0001)
						then target
						else current:Lerp(target, 1 - math.exp(-22 * deltaTime))
				)
			end
		end
	end
end

return renderUnits
