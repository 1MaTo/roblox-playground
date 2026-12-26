--!strict
local ecs = game:GetService("ReplicatedStorage").Shared.ecs
local world = require(ecs.world)
local components = require(ecs.components)
local server = require(script.Parent.ecs.components)
local replication = require(script.Parent.ecs.systems.replication)

type Entity = world.Entity
local maxHealth = 100
local defaultMovementSpeed = 10
local units = {}

function units.setHealth(entity: Entity, health: number): ()
	assert(not math.isnan(health), "Health cannot be NaN")
	world:set(entity, components.health, math.clamp(health, 0, maxHealth))
end

function units.spawn(position: Vector3, rotation: number, health: number): Entity
	local entity = world:entity()
	world:set(entity, components.position, position)
	world:set(entity, components.rotation, rotation)
	units.setHealth(entity, health)
	world:set(entity, server.movementSpeed, defaultMovementSpeed)
	replication.trackUnit(entity)
	return entity
end

function units.despawn(entity: Entity): ()
	world:delete(entity)
end

-- Acceptance only. Pathfinding runs asynchronously on the next simulation tick.
function units.moveTo(entity: Entity, destination: Vector3): boolean
	if
		not world:contains(entity)
		or not world:has(entity, components.position)
		or not world:has(entity, server.movementSpeed)
	then
		return false
	end
	world:set(entity, server.destination, destination)
	return true
end

return units
