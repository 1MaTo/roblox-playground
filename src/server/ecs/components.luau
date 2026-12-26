--!strict
local replicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(replicatedStorage.Packages.jecs)
local world = require(replicatedStorage.Shared.ecs.world)

type Component<T> = world.Component<T>
export type Route = {
	path: Path?,
	destination: Vector3,
	waypoints: { PathWaypoint },
	nextIndex: number,
}

local function component<T>(name: string): Component<T>
	local id: Component<T> = world:component()
	world:set(id, jecs.Name, name)
	return id
end

local destination: Component<Vector3> = component("destination")
local movementSpeed: Component<number> = component("movementSpeed")
local pathfinding: Component<Path> = component("pathfinding")
local route: Component<Route> = component("route")

return {
	destination = destination,
	movementSpeed = movementSpeed,
	pathfinding = pathfinding,
	route = route,
}
