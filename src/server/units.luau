--!strict
local ecs = game:GetService("ReplicatedStorage").Shared.ecs
local world = require(ecs.world)
local components = require(ecs.components)
local server = require(script.Parent.ecs.components)
local replication = require(script.Parent.ecs.systems.replication)

type Entity = world.Entity
local maxHealth = 100
local defaultMovementSpeed = 20
local units = {}

function units.setHealth(entity: Entity, health: number): ()
	assert(not math.isnan(health), "Health cannot be NaN")
	world:set(entity, components.health, math.clamp(health, 0, maxHealth))
end

function units.spawn(position: Vector3, rotation: number, health: number, template: components.MobTemplate?): Entity
	local entity = world:entity()
	world:set(entity, components.position, position)
	world:set(entity, components.rotation, rotation)
	units.setHealth(entity, health)
	world:set(entity, components.mobTemplate, template or "dummy")
	world:set(entity, server.movementSpeed, defaultMovementSpeed)
	world:set(entity, server.crowdRadius, 1.55)
	world:set(entity, server.pushPriority, 1)
	world:set(entity, server.progress, { waiting = 0 })
	world:set(entity, server.desiredVelocity, Vector3.zero)
	world:set(entity, server.arrivalRadius, 0.25)
	replication.trackUnit(entity)
	return entity
end

function units.setPushPriority(entity: Entity, priority: number): ()
	assert(priority > 0 and priority < math.huge, "Push priority must be positive and finite")
	world:set(entity, server.pushPriority, priority)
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
