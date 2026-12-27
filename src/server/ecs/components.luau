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
	bestDistance: number?,
	trackedIndex: number?,
	detour: Vector3?,
}

local function component<T>(name: string): Component<T>
	local id: Component<T> = world:component()
	world:set(id, jecs.Name, name)
	return id
end

export type Progress = { waiting: number, reroute: boolean?, previousGoal: Vector3? }
local progress: Component<Progress> = component("progress")
export type AttackRange = { minimum: number, maximum: number }
export type SightSearch = { cursor: number, origin: Vector3, target: Vector3, checkAt: number }
export type RangedPositioning = {
	mode: "maintainDistance",
	chaseUntil: number,
	retreatUntil: number,
	motion: "chase" | "retreat" | "hold",
	search: SightSearch?,
}
export type Positioning = {
	mode: "surround",
	distance: number,
	index: number,
	count: number,
	maxHeight: number,
	holding: boolean?,
	targetCenter: Vector3?,
	retryAt: number?,
} | RangedPositioning
local positioning: Component<Positioning> = component("positioning")
export type Pursuit = { target: Player, manual: boolean? }
local attackRange: Component<AttackRange> = component("attackRange")
local pursuit: Component<Pursuit> = component("pursuit")
local demoPatrol = world:entity()
world:set(demoPatrol, jecs.Name, "demoPatrol")
local destination: Component<Vector3> = component("destination")
local movementSpeed: Component<number> = component("movementSpeed")
local pathfinding: Component<Path> = component("pathfinding")
local route: Component<Route> = component("route")
local crowdRadius: Component<number> = component("crowdRadius")
local pushPriority: Component<number> = component("pushPriority")
local desiredVelocity: Component<Vector3> = component("desiredVelocity")
local arrivalRadius: Component<number> = component("arrivalRadius")

return {
	progress = progress,
	attackRange = attackRange,
	positioning = positioning,
	pursuit = pursuit,
	demoPatrol = demoPatrol,
	crowdRadius = crowdRadius,
	pushPriority = pushPriority,
	desiredVelocity = desiredVelocity,
	arrivalRadius = arrivalRadius,
	destination = destination,
	movementSpeed = movementSpeed,
	pathfinding = pathfinding,
	route = route,
}
