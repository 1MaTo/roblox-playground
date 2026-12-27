--!strict
local replicatedStorage = game:GetService("ReplicatedStorage")
local ecs = replicatedStorage.Shared.ecs
local world = require(ecs.world)
local components = require(ecs.components)
local replicator = require(ecs.replication)
local vide = require(replicatedStorage.Packages.vide)
local mountHealthText = require(script.Parent.Parent.Parent.ui["health-text"])
local templates = replicatedStorage.Assets.Mobs
local mobs = Instance.new("Folder")
mobs.Name = "Mobs"
mobs.Parent = workspace

type Visual = { mesh: MeshPart, updateHealth: (number) -> number, unmount: () -> () }
local visuals: { [world.Entity]: Visual } = {}
local query = world:query(components.position, components.rotation, components.health, components.mobTemplate):cached()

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
world:removed(components.mobTemplate, removeVisual)
world:changed(components.mobTemplate, removeVisual)
world:removed(components.position, removeVisual)
world:removed(components.health, removeVisual)
world:removed(components.rotation, removeVisual)

local function renderUnits(deltaTime: number): ()
	local positionAlpha = 1 - math.exp(-22 * deltaTime)
	-- Cover 95% of a turn in about 90 ms, independent of frame rate.
	local rotationAlpha = 1 - math.exp(-34 * deltaTime)
	for entity, position, rotation, health, templateName in query do
		local target = CFrame.new(position) * CFrame.Angles(0, rotation, 0)
		local visual = visuals[entity]
		if not visual then
			local template: MeshPart = if templateName == "rangedDummy" then templates.rangedDummy else templates.dummy
			local clone: MeshPart = template:Clone()
			if clone.MeshId == "" and templateName == "rangedDummy" then
				clone:ApplyMesh(templates.dummy)
			end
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
						else CFrame.new(current.Position:Lerp(position, positionAlpha)) * current.Rotation:Lerp(
							target.Rotation,
							rotationAlpha
						)
				)
			end
		end
	end
end

return renderUnits
