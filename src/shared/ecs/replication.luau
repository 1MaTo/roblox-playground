--!strict
local replecs = require(game:GetService("ReplicatedStorage").Packages.replecs)
local world = require(script.Parent.world)
-- Both peers must register the shared schema before initializing Replecs.
require(script.Parent.components)

return replecs.create(world)
