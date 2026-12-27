--!strict
local packages = game:GetService("ReplicatedStorage").Packages
local jecs = require(packages.jecs)
local replecs = require(packages.replecs)
local world = require(script.Parent.world)

type Component<T> = world.Component<T>

local function shared<T>(name: string): Component<T>
	local component: Component<T> = world:component()
	world:set(component, jecs.Name, name)
	world:add(component, replecs.shared)
	return component
end

-- Position is the foot pivot in studs. Rotation is yaw in radians.
local position: Component<Vector3> = shared("position")
local rotation: Component<number> = shared("rotation")
export type MobTemplate = "dummy" | "rangedDummy"
local mobTemplate: Component<MobTemplate> = shared("mobTemplate")
local health: Component<number> = shared("health")

return {
	mobTemplate = mobTemplate,
	position = position,
	rotation = rotation,
	health = health,
}
