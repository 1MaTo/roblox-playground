--!strict
local packages = game:GetService("ReplicatedStorage").Packages
local jecs = require(packages.jecs)
-- Replecs must register its internal components before Jecs creates the world.
require(packages.replecs)

local world = jecs.world()
export type Entity = typeof(world:entity())
-- Wally's forwarding module does not re-export Jecs' Component<T> type.
export type Component<T> = { __T: T }

return world
